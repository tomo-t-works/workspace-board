# Workspace Board - server for your own PC.
#
#   Local mode (default): boards and files are kept in a folder on this PC. No cloud, no internet needed.
#     powershell -ExecutionPolicy Bypass -File tools\serve.ps1
#   Share it on your network (other PCs, tablets and phones on the same Wi-Fi / LAN):
#     powershell -ExecutionPolicy Bypass -File tools\serve.ps1 -Lan
#   Cloud mode: only serves the app; boards are stored in the Supabase project set in cloud.js.
#     powershell -ExecutionPolicy Bypass -File tools\serve.ps1 -Cloud
#
# Options: -Port 5173   -DataDir <folder>   -MasterPassword <8+ characters> (or the MASTER_PASSWORD environment variable)
param(
  [switch]$Cloud,
  [switch]$Lan,
  [int]$Port = 5173,
  [string]$DataDir = '',
  [string]$MasterPassword = $env:MASTER_PASSWORD
)

$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'office-to-pdf.ps1')
$local = -not $Cloud
if (-not $DataDir) { $DataDir = Join-Path $root 'data' }
$boardsDir = Join-Path $DataDir 'boards'
$filesDir = Join-Path $DataDir 'files'
if ($local) { New-Item -ItemType Directory -Force $boardsDir, $filesDir | Out-Null; $filesDir = (Resolve-Path $filesDir).Path }

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($(if ($Lan) { "http://+:$Port/" } else { "http://localhost:$Port/" }))
try { $listener.Start() } catch {
  Write-Host "Could not start the server on port $Port : $($_.Exception.Message)" -ForegroundColor Red
  if ($Lan) {
    Write-Host "Sharing on the network needs a one-time permission. Run PowerShell as administrator once and enter:" -ForegroundColor Yellow
    Write-Host "  netsh http add urlacl url=http://+:$Port/ user=Everyone"
    Write-Host "  netsh advfirewall firewall add rule name=`"Workspace Board`" dir=in action=allow protocol=TCP localport=$Port"
  }
  exit 1
}

$types = @{ ".html"="text/html; charset=utf-8"; ".js"="text/javascript; charset=utf-8"; ".mjs"="text/javascript; charset=utf-8"; ".css"="text/css; charset=utf-8"; ".svg"="image/svg+xml"; ".json"="application/json"; ".webmanifest"="application/manifest+json"; ".png"="image/png"; ".jpg"="image/jpeg"; ".jpeg"="image/jpeg"; ".gif"="image/gif"; ".webp"="image/webp"; ".pdf"="application/pdf"; ".txt"="text/plain; charset=utf-8"; ".csv"="text/csv; charset=utf-8"; ".mp4"="video/mp4" }
$officeExt = '.docx', '.docm', '.dotx', '.doc', '.pptx', '.pptm', '.ppsx', '.potx', '.ppt', '.xlsx', '.xlsm', '.xltx', '.xls'
$maxUpload = 100MB
$maxFile = 500MB
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Send-Bytes($ctx, [byte[]]$bytes, [string]$type) {
  $ctx.Response.ContentType = $type
  $ctx.Response.Headers.Add("Cache-Control", "no-store")
  $ctx.Response.ContentLength64 = $bytes.Length
  if ($ctx.Request.HttpMethod -ne "HEAD") { try { $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length) } catch {} }
}

# ---------------------------------------------------------------- JSON (no size limit, works in Windows PowerShell 5.1 and PowerShell 7)
if ($PSVersionTable.PSVersion.Major -lt 6) {
  Add-Type -AssemblyName System.Web.Extensions
  $serializer = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  $serializer.MaxJsonLength = [int]::MaxValue
  $serializer.RecursionLimit = 1000
}
function ConvertFrom-BoardJson([string]$text) {
  if (-not $text) { return @{} }
  if ($serializer) { return $serializer.DeserializeObject($text) }
  return ($text | ConvertFrom-Json -AsHashtable -Depth 1000)
}
function ConvertTo-BoardJson($value) {
  if ($serializer) { return $serializer.Serialize($value) }
  return (ConvertTo-Json -InputObject $value -Depth 100 -Compress)
}
function Send-Json($ctx, $value, [int]$status = 200) {
  $ctx.Response.StatusCode = $status
  Send-Bytes $ctx ($utf8.GetBytes((ConvertTo-BoardJson $value))) "application/json; charset=utf-8"
}
function Get-Sha256([string]$value) {
  $sha = [Security.Cryptography.SHA256]::Create()
  try { return (($sha.ComputeHash($utf8.GetBytes($value)) | ForEach-Object { $_.ToString('x2') }) -join '') } finally { $sha.Dispose() }
}
function Get-NowIso([datetime]$t = [datetime]::UtcNow) { return $t.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'") }
function Test-Future($iso) { if (-not $iso) { return $false }; return ([datetimeoffset]::Parse([string]$iso).UtcDateTime -gt [datetime]::UtcNow) }

# ---------------------------------------------------------------- local board store: data\boards\<id>.json and data\files\<id>\...
function Get-BoardPath([string]$id) { return (Join-Path $boardsDir "$id.json") }
function Read-Board([string]$id) {
  $p = Get-BoardPath $id
  if (-not (Test-Path -LiteralPath $p)) { return $null }
  return (ConvertFrom-BoardJson ([IO.File]::ReadAllText($p, $utf8)))
}
function Write-Board($record) {
  $p = Get-BoardPath $record['id']; $tmp = "$p.tmp"
  [IO.File]::WriteAllText($tmp, (ConvertTo-BoardJson $record), $utf8)
  if (Test-Path -LiteralPath $p) { [IO.File]::Replace($tmp, $p, [NullString]::Value) } else { [IO.File]::Move($tmp, $p) }
}
# Arrays are returned with "," so PowerShell does not unroll them (an empty list would otherwise turn into $null).
function Get-Field($map, [string]$key) { if ($map -and $map.ContainsKey($key)) { $v = $map[$key]; if ($v -is [array]) { return ,$v }; return $v }; return $null }
function Get-Access($record) {
  $a = Get-Field $record['data'] 'access'
  return @{ viewerPasscodeRequired = ((Get-Field $a 'viewerPasscodeRequired') -eq $true); adminPasscodeRequired = ((Get-Field $a 'adminPasscodeRequired') -eq $true) }
}
function Get-BoardId($req) {
  $id = ("" + $req.Headers["x-board-id"]) -replace '[^a-zA-Z0-9_-]', ''
  if ($id.Length -gt 64) { $id = $id.Substring(0, 64) }
  if (-not $id) { $id = 'main' }
  return $id
}
function Read-Body($req) {
  $reader = New-Object IO.StreamReader($req.InputStream, $utf8)
  try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
}
$uploads = @{}

function Invoke-LocalCreate($ctx) {
  $id = ("" + $ctx.Request.Headers["x-board-id"]).ToLower()
  if ($id -notmatch '^[0-9a-f-]{36}$') { Send-Json $ctx @{ error = "Invalid board id" } 400; return }
  if (Read-Board $id) { Send-Json $ctx @{ ok = $true; board = $id }; return }
  $now = Get-NowIso
  Write-Board @{ id = $id; revision = 1; updated_at = $now; viewer_hash = (Get-Sha256 "${id}:viewer-disabled"); admin_hash = (Get-Sha256 "${id}:admin-disabled"); lock_token = $null; lock_editor = $null; lock_client_id = $null; lock_expires_at = $null
    data = @{ title = "新しいボード"; iconText = "新"; iconColor = "#203c38"; revision = 1; updatedAt = $now; items = @(); strokes = @(); access = @{ viewerPasscodeRequired = $false; adminPasscodeRequired = $false } } }
  Send-Json $ctx @{ ok = $true; board = $id }
}

function Invoke-LocalList($ctx) {
  $boards = New-Object 'System.Collections.Generic.List[object]'
  foreach ($f in Get-ChildItem -LiteralPath $boardsDir -Filter '*.json' -File) {
    $r = ConvertFrom-BoardJson ([IO.File]::ReadAllText($f.FullName, $utf8)); $d = $r['data']; $id = $r['id']
    $dir = Join-Path $filesDir $id
    $files = if (Test-Path -LiteralPath $dir) { @(Get-ChildItem -LiteralPath $dir -File) } else { @() }
    $items = Get-Field $d 'items'
    $boards.Add(@{ id = $id; title = $(if (Get-Field $d 'title') { $d['title'] } else { "名称未設定" }); iconText = $(if (Get-Field $d 'iconText') { $d['iconText'] } else { "資" }); iconColor = $(if (Get-Field $d 'iconColor') { $d['iconColor'] } else { "#203c38" })
      updatedAt = $r['updated_at']; itemCount = $(if ($items) { @($items).Count } else { 0 }); fileCount = $files.Count; bytes = [long](($files | Measure-Object Length -Sum).Sum)
      deletedAt = (Get-Field $d 'deletedAt'); adminRequired = ((Get-Access $r).adminPasscodeRequired) })
  }
  $boards.Sort([Comparison[object]]{ param($a, $b) [string]::CompareOrdinal([string]$b['updatedAt'], [string]$a['updatedAt']) })
  Send-Json $ctx @{ boards = $boards.ToArray() }
}

function Invoke-LocalRead($ctx) {
  $req = $ctx.Request; $r = Read-Board (Get-BoardId $req)
  if (-not $r) { Send-Json $ctx @{ error = "ボードが見つかりません" } 404; return }
  $body = ConvertFrom-BoardJson (Read-Body $req); $access = Get-Access $r; $d = $r['data']
  if ((Get-Field $body 'action') -eq 'access') {
    Send-Json $ctx @{ viewerPasscodeRequired = $access.viewerPasscodeRequired; adminPasscodeRequired = $access.adminPasscodeRequired
      branding = @{ title = $(if (Get-Field $d 'title') { $d['title'] } else { "名称未設定" }); iconText = $(if (Get-Field $d 'iconText') { $d['iconText'] } else { "資" }); iconColor = $(if (Get-Field $d 'iconColor') { $d['iconColor'] } else { "#203c38" }) } }
    return
  }
  if ($access.viewerPasscodeRequired -and (Get-Sha256 ("" + $req.Headers["x-view-passcode"])) -ne $r['viewer_hash']) { Start-Sleep -Seconds 1; Send-Json $ctx @{ error = "閲覧パスコードが違います" } 401; return }
  Send-Json $ctx @{ board = $d; revision = $r['revision']; updatedAt = $r['updated_at']; access = $access }
}

function Invoke-LocalAdmin($ctx) {
  $req = $ctx.Request; $id = Get-BoardId $req; $r = Read-Board $id
  if (-not $r) { Send-Json $ctx @{ error = "ボードが見つかりません" } 404; return }
  $access = Get-Access $r
  try { $body = ConvertFrom-BoardJson (Read-Body $req) } catch { Send-Json $ctx @{ error = "Invalid request" } 400; return }
  $action = Get-Field $body 'action'
  $master = $req.Headers["x-master-password"]
  if ($null -ne $master) {
    if ($action -notin 'trash_board', 'restore_board', 'purge_board', 'unlock_board') { Send-Json $ctx @{ error = "この操作には使えません" } 400; return }
    if (("" + $MasterPassword).Length -lt 8) { Send-Json $ctx @{ error = "全体管理者パスワードがサーバーに設定されていません" } 503; return }
    if ($master -ne $MasterPassword) { Start-Sleep -Milliseconds 1500; Send-Json $ctx @{ error = "全体管理者パスワードが違います" } 401; return }
  } elseif ($access.adminPasscodeRequired -and (Get-Sha256 ("" + $req.Headers["x-admin-password"])) -ne $r['admin_hash']) { Send-Json $ctx @{ error = "管理者パスワードが違います" } 401; return }

  $now = [datetime]::UtcNow; $nowIso = Get-NowIso $now; $expiresAt = Get-NowIso $now.AddMinutes(5)
  $d = $r['data']; $trashed = [bool](Get-Field $d 'deletedAt')
  switch ($action) {
    'trash_board' {
      if (Test-Future $r['lock_expires_at']) { Send-Json $ctx @{ error = "$(if ($r['lock_editor']) { $r['lock_editor'] } else { '別の利用者' })さんが編集中のため、ゴミ箱へ移動できません"; locked = $true } 423; return }
      $d['deletedAt'] = $nowIso; Write-Board $r; Send-Json $ctx @{ ok = $true; deletedAt = $nowIso }; return
    }
    'restore_board' { [void]$d.Remove('deletedAt'); Write-Board $r; Send-Json $ctx @{ ok = $true }; return }
    'unlock_board' {
      $d['access'] = @{ viewerPasscodeRequired = $false; adminPasscodeRequired = $false }
      $r['lock_token'] = $null; $r['lock_editor'] = $null; $r['lock_client_id'] = $null; $r['lock_expires_at'] = $null
      Write-Board $r; Send-Json $ctx @{ ok = $true }; return
    }
    'purge_board' {
      if (-not $trashed) { Send-Json $ctx @{ error = "ゴミ箱にあるボードだけ完全に削除できます" } 400; return }
      $dir = Join-Path $filesDir $id; if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
      Remove-Item -LiteralPath (Get-BoardPath $id) -Force; Send-Json $ctx @{ ok = $true }; return
    }
  }
  if ($trashed -and $action -in 'check', 'save') { Send-Json $ctx @{ error = "このボードはゴミ箱にあります。一覧のゴミ箱から元に戻してください" } 410; return }
  if ($action -eq 'check') {
    $editor = ("" + (Get-Field $body 'editorName')).Trim(); if ($editor.Length -gt 30) { $editor = $editor.Substring(0, 30) }
    $client = ("" + (Get-Field $body 'clientId')) -replace '[^a-zA-Z0-9_-]', ''; if ($client.Length -gt 80) { $client = $client.Substring(0, 80) }
    if (-not $editor) { Send-Json $ctx @{ error = "編集者名を入力してください" } 400; return }
    if (-not $client) { Send-Json $ctx @{ error = "端末を確認できません" } 400; return }
    if ((Test-Future $r['lock_expires_at']) -and $r['lock_client_id'] -ne $client) {
      Send-Json $ctx @{ error = "$(if ($r['lock_editor']) { $r['lock_editor'] } else { '別の利用者' })さんが編集中です"; locked = $true; editor = $r['lock_editor']; expiresAt = $r['lock_expires_at'] } 423; return
    }
    $token = [guid]::NewGuid().ToString(); $r['lock_token'] = $token; $r['lock_editor'] = $editor; $r['lock_client_id'] = $client; $r['lock_expires_at'] = $expiresAt
    Write-Board $r
    Send-Json $ctx @{ ok = $true; board = $d; revision = $r['revision']; updatedAt = $r['updated_at']; lockToken = $token; editor = $editor; expiresAt = $expiresAt; access = $access }; return
  }
  $lockToken = "" + (Get-Field $body 'lockToken')
  if (-not $lockToken -or $lockToken -ne $r['lock_token'] -or -not (Test-Future $r['lock_expires_at'])) { Send-Json $ctx @{ error = "編集権の有効期限が切れました。管理者画面へ入り直してください"; lockLost = $true } 423; return }
  switch ($action) {
    'renew_lock' { $r['lock_expires_at'] = $expiresAt; Write-Board $r; Send-Json $ctx @{ ok = $true; expiresAt = $expiresAt }; return }
    'release_lock' { $r['lock_token'] = $null; $r['lock_editor'] = $null; $r['lock_client_id'] = $null; $r['lock_expires_at'] = $null; Write-Board $r; Send-Json $ctx @{ ok = $true }; return }
    'create_upload' {
      $name = "" + (Get-Field $body 'name'); if (-not $name) { $name = 'file' }; if ($name.Length -gt 180) { $name = $name.Substring(0, 180) }
      $safe = $name.Normalize([Text.NormalizationForm]::FormKC) -replace '[^a-zA-Z0-9._-]', '_'; if (-not $safe) { $safe = 'file' }
      $path = "$id/$([guid]::NewGuid())-$safe"; $token = [guid]::NewGuid().ToString('N')
      $uploads[$token] = @{ path = $path; expires = $now.AddMinutes(30) }
      Send-Json $ctx @{ path = $path; token = $token; url = "files/$path" }; return
    }
    'save' {
      $board = Get-Field $body 'board'; $items = Get-Field $board 'items'; $strokes = Get-Field $board 'strokes'
      if (-not $board -or $null -eq $items -or $null -eq $strokes -or @($items).Count -gt 1000 -or @($strokes).Count -gt 5000) { Send-Json $ctx @{ error = "Invalid board data" } 400; return }
      $revision = [int]$r['revision'] + 1; $board['revision'] = $revision; $board['updatedAt'] = $nowIso
      $r['data'] = $board; $r['revision'] = $revision; $r['updated_at'] = $nowIso; $r['lock_expires_at'] = $expiresAt
      Write-Board $r; Send-Json $ctx @{ ok = $true; revision = $revision; updatedAt = $nowIso; expiresAt = $expiresAt }; return
    }
    'update_access' {
      $d['access'] = @{ viewerPasscodeRequired = ((Get-Field $body 'viewerPasscodeRequired') -eq $true); adminPasscodeRequired = ((Get-Field $body 'adminPasscodeRequired') -eq $true) }
      $vp = Get-Field $body 'viewerPasscode'; $ap = Get-Field $body 'adminPassword'
      if ($vp -is [string] -and $vp.Length -ge 4) { $r['viewer_hash'] = Get-Sha256 $vp }
      if ($ap -is [string] -and $ap.Length -ge 8) { $r['admin_hash'] = Get-Sha256 $ap }
      $r['lock_expires_at'] = $expiresAt; Write-Board $r; Send-Json $ctx @{ ok = $true; access = $d['access'] }; return
    }
    'delete' {
      $p = "" + (Get-Field $body 'path')
      if (-not $p.StartsWith("$id/") -or $p.Contains('..')) { Send-Json $ctx @{ error = "Invalid path" } 400; return }
      $full = Join-Path $filesDir $p; if (Test-Path -LiteralPath $full) { Remove-Item -LiteralPath $full -Force }
      Send-Json $ctx @{ ok = $true }; return
    }
  }
  Send-Json $ctx @{ error = "Unknown action" } 400
}

# PUT /local-upload?path=...&token=...  (body = the file). The token comes from create_upload, so only an editor can upload.
function Invoke-LocalUpload($ctx) {
  $req = $ctx.Request
  $q = @{}; foreach ($pair in $req.Url.Query.TrimStart('?') -split '&') { if ($pair -match '^([^=]+)=(.*)$') { $q[$Matches[1]] = [Uri]::UnescapeDataString($Matches[2]) } }
  $u = $uploads[$q['token']]
  if ($req.HttpMethod -ne 'PUT' -or -not $u -or $u.path -ne $q['path'] -or $u.expires -lt [datetime]::UtcNow) { Send-Json $ctx @{ error = "アップロードの許可が無効です" } 403; return }
  if ($req.ContentLength64 -gt $maxFile) { Send-Json $ctx @{ error = "ファイルが大きすぎます" } 413; return }
  $uploads.Remove($q['token'])
  $full = Join-Path $filesDir $u.path
  New-Item -ItemType Directory -Force (Split-Path -Parent $full) | Out-Null
  $fs = [IO.File]::Create($full); try { $req.InputStream.CopyTo($fs) } finally { $fs.Close() }
  Send-Json $ctx @{ ok = $true; path = $u.path }
}

function Send-StoredFile($ctx, [string]$rel) {
  $full = [IO.Path]::GetFullPath((Join-Path $filesDir $rel))
  if (-not $full.StartsWith($filesDir, [StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $full -PathType Leaf)) { $ctx.Response.StatusCode = 404; return }
  $ext = [IO.Path]::GetExtension($full).ToLower()
  Send-Bytes $ctx ([IO.File]::ReadAllBytes($full)) $(if ($types[$ext]) { $types[$ext] } else { "application/octet-stream" })
}

# ---------------------------------------------------------------- Office -> PDF with the installed Microsoft Office
# POST /office-to-pdf  (body = the Office file, header X-File-Ext = ".pptx" etc.) -> application/pdf
# Only pages of this server may call it, so other websites open in the browser cannot drive Office.
function Invoke-OfficeToPdf($ctx) {
  $req = $ctx.Request
  if ($req.HttpMethod -eq "GET") { $ctx.Response.StatusCode = 204; return }  # availability probe
  $ext = ("" + $req.Headers["X-File-Ext"]).ToLower()
  if ($req.HttpMethod -ne "POST" -or $req.Headers["Origin"] -ne ("http://" + $req.Headers["Host"])) { $ctx.Response.StatusCode = 403; return }
  if ($ext -notin $officeExt -or $req.ContentLength64 -le 0 -or $req.ContentLength64 -gt $maxUpload) { $ctx.Response.StatusCode = 400; return }
  $work = Join-Path $env:TEMP ("workspace-board-" + [guid]::NewGuid())
  New-Item -ItemType Directory $work | Out-Null
  try {
    $in = Join-Path $work ("source" + $ext); $out = Join-Path $work "source.pdf"
    $fs = [IO.File]::Create($in); try { $req.InputStream.CopyTo($fs) } finally { $fs.Close() }
    Convert-OfficeToPdf $in $out
    Send-Bytes $ctx ([IO.File]::ReadAllBytes($out)) "application/pdf"
  } catch {
    $ctx.Response.StatusCode = 500
    Send-Bytes $ctx ($utf8.GetBytes("$_")) "text/plain; charset=utf-8"
  } finally { Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------- link cards
# GET /link-preview?url=https://...  -> JSON { finalUrl, title, description, image, siteName, embeddable }
# Reads the page's OGP tags and whether it allows being shown in an iframe. Same-origin pages only,
# and local/private addresses are refused (checked again on every redirect).
Add-Type -AssemblyName System.Net.Http
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11
$linkHandler = New-Object System.Net.Http.HttpClientHandler
$linkHandler.AllowAutoRedirect = $false
$linkHandler.AutomaticDecompression = [Net.DecompressionMethods]::GZip -bor [Net.DecompressionMethods]::Deflate
$linkClient = New-Object System.Net.Http.HttpClient($linkHandler)
$linkClient.Timeout = [TimeSpan]::FromSeconds(8)
$linkClient.DefaultRequestHeaders.Add("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36")
$linkClient.DefaultRequestHeaders.Add("Accept-Language", "ja,en;q=0.8")

function Test-PublicHost([Uri]$uri) {
  if ($uri.Scheme -notin 'http', 'https') { return $false }
  try { $addrs = [Net.Dns]::GetHostAddresses($uri.DnsSafeHost) } catch { return $false }
  foreach ($a in $addrs) {
    if ([Net.IPAddress]::IsLoopback($a) -or $a.IsIPv6LinkLocal -or $a.IsIPv6SiteLocal) { return $false }
    $b = $a.GetAddressBytes()
    if ($b.Length -eq 4 -and ($b[0] -eq 10 -or $b[0] -eq 0 -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 192 -and $b[1] -eq 168) -or ($b[0] -eq 169 -and $b[1] -eq 254))) { return $false }
  }
  return $true
}

function Invoke-LinkPreview($ctx) {
  $req = $ctx.Request
  if ($req.Headers["Sec-Fetch-Site"] -ne "same-origin") { $ctx.Response.StatusCode = 403; return }
  $uri = $null
  # HttpListener.QueryString decodes with the ANSI code page, so read the raw query as UTF-8 instead.
  $param = @($req.Url.Query.TrimStart('?') -split '&' | Where-Object { $_ -like 'url=*' })[0]
  $target = if ($param) { [Uri]::UnescapeDataString($param.Substring(4)) } else { '' }
  if (-not [Uri]::TryCreate($target, [UriKind]::Absolute, [ref]$uri)) { $ctx.Response.StatusCode = 400; return }
  $res = $null
  for ($hop = 0; $hop -lt 6; $hop++) {
    if (-not (Test-PublicHost $uri)) { $ctx.Response.StatusCode = 400; return }
    $res = $linkClient.GetAsync($uri, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
    $code = [int]$res.StatusCode
    if ($code -ge 300 -and $code -lt 400 -and $res.Headers.Location) { $uri = New-Object Uri($uri, $res.Headers.Location); $res.Dispose(); continue }
    break
  }
  $xfo = (($res.Headers | Where-Object Key -eq 'X-Frame-Options').Value) -join ','
  $csp = (($res.Headers | Where-Object Key -eq 'Content-Security-Policy').Value) -join ';'
  $embeddable = -not $xfo
  if ($csp -match 'frame-ancestors\s+([^;]*)') { if ($Matches[1] -notmatch '(^|\s)\*(\s|$)') { $embeddable = $false } }
  $info = [ordered]@{ finalUrl = $uri.AbsoluteUri; embeddable = $embeddable; title = ''; description = ''; image = ''; siteName = '' }
  $type = "" + $res.Content.Headers.ContentType
  if ($res.IsSuccessStatusCode -and ($type -match 'html' -or -not $type)) {
    $stream = $res.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
    $buf = New-Object byte[] 524288; $len = 0
    while ($len -lt $buf.Length) { $n = $stream.Read($buf, $len, $buf.Length - $len); if ($n -le 0) { break }; $len += $n }
    $ascii = [Text.Encoding]::ASCII.GetString($buf, 0, $len)
    $charset = if ($type -match 'charset=["'']?([\w-]+)') { $Matches[1] } elseif ($ascii -match '<meta[^>]+charset=["'']?([\w-]+)') { $Matches[1] } else { 'utf-8' }
    try { $enc = [Text.Encoding]::GetEncoding($charset) } catch { $enc = [Text.Encoding]::UTF8 }
    $html = $enc.GetString($buf, 0, $len)
    $meta = @{}
    foreach ($m in [regex]::Matches($html, '<meta\s[^>]*>', 'IgnoreCase')) {
      $tag = $m.Value
      if ($tag -match '(?:property|name)\s*=\s*["'']([^"'']+)["'']' ) { $key = $Matches[1].ToLower() } else { continue }
      if ($tag -match 'content\s*=\s*"([^"]*)"' -or $tag -match "content\s*=\s*'([^']*)'") { if (-not $meta.ContainsKey($key)) { $meta[$key] = [Net.WebUtility]::HtmlDecode($Matches[1]).Trim() } }
    }
    $titleTag = if ($html -match '(?is)<title[^>]*>(.*?)</title>') { [Net.WebUtility]::HtmlDecode($Matches[1]).Trim() } else { '' }
    $info.title = @($meta['og:title'], $meta['twitter:title'], $titleTag | Where-Object { $_ })[0]
    $info.description = @($meta['og:description'], $meta['twitter:description'], $meta['description'] | Where-Object { $_ })[0]
    $img = @($meta['og:image'], $meta['twitter:image'] | Where-Object { $_ })[0]
    if ($img) { try { $info.image = (New-Object Uri($uri, $img)).AbsoluteUri } catch {} }
    $info.siteName = "" + $meta['og:site_name']
    foreach ($k in 'title', 'description', 'siteName') { if (-not $info[$k]) { $info[$k] = '' } }
  }
  $res.Dispose()
  Send-Bytes $ctx ($utf8.GetBytes(($info | ConvertTo-Json -Compress))) "application/json; charset=utf-8"
}

# ---------------------------------------------------------------- start
Write-Host ""
Write-Host "Workspace Board - $(if ($local) { 'LOCAL mode: boards are saved in ' + $DataDir } else { 'CLOUD mode: boards are saved in the Supabase project set in cloud.js' })" -ForegroundColor Green
Write-Host "  Open: http://localhost:$Port/"
if ($Lan) {
  foreach ($ip in [Net.Dns]::GetHostAddresses([Net.Dns]::GetHostName()) | Where-Object { $_.AddressFamily -eq 'InterNetwork' -and -not [Net.IPAddress]::IsLoopback($_) }) { Write-Host "  On your network: http://$($ip):$Port/" }
}
if ($local -and ("" + $MasterPassword).Length -lt 8) { Write-Host "  (No master password set: add -MasterPassword to unlock boards whose password was forgotten.)" -ForegroundColor DarkGray }
Write-Host "  Press Ctrl+C to stop."
Write-Host ""

while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  try {
    $path = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath.TrimStart("/"))
    if ($path -eq "office-to-pdf") { Invoke-OfficeToPdf $ctx }
    elseif ($path -eq "link-preview") { try { Invoke-LinkPreview $ctx } catch { $ctx.Response.StatusCode = 502 } }
    elseif ($path -eq "mode.js") { Send-Bytes $ctx ($utf8.GetBytes("window.WORKSPACE_MODE='$(if ($local) { 'local' } else { 'cloud' })';")) "text/javascript; charset=utf-8" }
    elseif ($local -and $path -match '^functions/v1/(workspace-[a-z]+)$') {
      if ($ctx.Request.HttpMethod -ne 'POST') { $ctx.Response.StatusCode = 405 }
      else {
        switch ($Matches[1]) {
          'workspace-create' { Invoke-LocalCreate $ctx }
          'workspace-list' { Invoke-LocalList $ctx }
          'workspace-read' { Invoke-LocalRead $ctx }
          'workspace-admin' { Invoke-LocalAdmin $ctx }
          default { $ctx.Response.StatusCode = 404 }
        }
      }
    }
    elseif ($local -and $path -eq 'local-upload') { Invoke-LocalUpload $ctx }
    elseif ($local -and $path.StartsWith('files/')) { Send-StoredFile $ctx $path.Substring(6) }
    else {
      if ($path -eq "") { $path = "index.html" }
      $file = Join-Path $root $path
      if ($path -notmatch '^(\.claude|\.git|data|tools)([/\\]|$)' -and (Test-Path -LiteralPath $file -PathType Leaf)) {
        $ext = [IO.Path]::GetExtension($file).ToLower()
        Send-Bytes $ctx ([IO.File]::ReadAllBytes($file)) $(if ($types[$ext]) { $types[$ext] } else { "application/octet-stream" })
      } else { $ctx.Response.StatusCode = 404 }
    }
  } catch {
    Write-Host "[error] $($ctx.Request.HttpMethod) $($ctx.Request.Url.AbsolutePath): $($_.Exception.Message)" -ForegroundColor Red
    try { if ($ctx.Response.StatusCode -eq 200) { Send-Json $ctx @{ error = "Server error: $($_.Exception.Message)" } 500 } } catch {}
  }
  try { $ctx.Response.Close() } catch {}
}
