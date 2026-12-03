$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'office-to-pdf.ps1')
$origin = "http://localhost:5173"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("$origin/")
$listener.Start()
$types = @{ ".html"="text/html; charset=utf-8"; ".js"="text/javascript; charset=utf-8"; ".mjs"="text/javascript; charset=utf-8"; ".css"="text/css; charset=utf-8"; ".svg"="image/svg+xml"; ".json"="application/json"; ".webmanifest"="application/manifest+json"; ".png"="image/png"; ".jpg"="image/jpeg" }
$officeExt = '.docx', '.docm', '.dotx', '.doc', '.pptx', '.pptm', '.ppsx', '.potx', '.ppt', '.xlsx', '.xlsm', '.xltx', '.xls'
$maxUpload = 100MB

function Send-Bytes($ctx, [byte[]]$bytes, [string]$type) {
  $ctx.Response.ContentType = $type
  $ctx.Response.Headers.Add("Cache-Control", "no-store")
  $ctx.Response.ContentLength64 = $bytes.Length
  if ($ctx.Request.HttpMethod -ne "HEAD") { try { $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length) } catch {} }
}

# POST /office-to-pdf  (body = the Office file, header X-File-Ext = ".pptx" etc.) -> application/pdf
# Only same-origin pages may call it, so other websites open in the browser cannot drive Office.
function Invoke-OfficeToPdf($ctx) {
  $req = $ctx.Request
  if ($req.HttpMethod -eq "GET") { $ctx.Response.StatusCode = 204; return }  # availability probe
  $ext = ("" + $req.Headers["X-File-Ext"]).ToLower()
  if ($req.HttpMethod -ne "POST" -or $req.Headers["Origin"] -ne $origin) { $ctx.Response.StatusCode = 403; return }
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
    Send-Bytes $ctx ([Text.Encoding]::UTF8.GetBytes("$_")) "text/plain; charset=utf-8"
  } finally { Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue }
}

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
  Send-Bytes $ctx ([Text.Encoding]::UTF8.GetBytes(($info | ConvertTo-Json -Compress))) "application/json; charset=utf-8"
}

while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  try {
    $path = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath.TrimStart("/"))
    if ($path -eq "office-to-pdf") { Invoke-OfficeToPdf $ctx }
    elseif ($path -eq "link-preview") { try { Invoke-LinkPreview $ctx } catch { $ctx.Response.StatusCode = 502 } }
    else {
      if ($path -eq "") { $path = "index.html" }
      $file = Join-Path $root $path
      if ($path -notmatch '^\.(claude|git)([/\\]|$)' -and (Test-Path $file -PathType Leaf)) {
        $ext = [IO.Path]::GetExtension($file).ToLower()
        Send-Bytes $ctx ([IO.File]::ReadAllBytes($file)) $(if ($types[$ext]) { $types[$ext] } else { "application/octet-stream" })
      } else { $ctx.Response.StatusCode = 404 }
    }
  } catch { try { $ctx.Response.StatusCode = 500 } catch {} }
  try { $ctx.Response.Close() } catch {}
}
