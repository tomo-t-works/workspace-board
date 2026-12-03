# Converts a Word / PowerPoint / Excel file to PDF with the locally installed Microsoft Office,
# so board previews match what Office itself shows (fonts, line breaks, outlines, positions).
# Macros are force-disabled, and Office is only quit when nothing else is open in it
# (PowerPoint in particular reuses the user's running instance).
function Convert-OfficeToPdf([string]$InputPath, [string]$OutputPath) {
  $ext = [IO.Path]::GetExtension($InputPath).ToLower()
  if ($ext -in '.docx', '.docm', '.dotx', '.doc') {
    $app = New-Object -ComObject Word.Application
    try {
      $app.DisplayAlerts = 0; $app.AutomationSecurity = 3
      $doc = $app.Documents.Open($InputPath, $false, $true, $false)
      try { $doc.ExportAsFixedFormat($OutputPath, 17) } finally { $doc.Close(0) }
    } finally { if ($app.Documents.Count -eq 0) { $app.Quit() }; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($app) }
  } elseif ($ext -in '.pptx', '.pptm', '.ppsx', '.potx', '.ppt') {
    $app = New-Object -ComObject PowerPoint.Application
    try {
      $app.AutomationSecurity = 3
      $pres = $app.Presentations.Open($InputPath, -1, 0, 0)
      try { $pres.SaveAs($OutputPath, 32) } finally { $pres.Close() }
    } finally { if ($app.Presentations.Count -eq 0) { $app.Quit() }; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($app) }
  } elseif ($ext -in '.xlsx', '.xlsm', '.xltx', '.xls') {
    $app = New-Object -ComObject Excel.Application
    try {
      $app.DisplayAlerts = $false; $app.AutomationSecurity = 3
      $book = $app.Workbooks.Open($InputPath, 0, $true)
      try { $book.ExportAsFixedFormat(0, $OutputPath) } finally { $book.Close($false) }
    } finally { if ($app.Workbooks.Count -eq 0) { $app.Quit() }; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($app) }
  } else { throw "unsupported: $ext" }
  [GC]::Collect(); [GC]::WaitForPendingFinalizers()
  if (-not (Test-Path $OutputPath)) { throw 'PDF was not produced' }
}
