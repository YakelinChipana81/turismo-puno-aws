# Convierte a PDF los manuales .docx de esta carpeta usando Microsoft Word
# Uso: powershell -ExecutionPolicy Bypass -File manuales\convertir-pdf.ps1 [nombre.docx]
param([string]$Solo = '')
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$w = New-Object -ComObject Word.Application
$w.Visible = $false; $w.DisplayAlerts = 0
try {
  Get-ChildItem -Include 'Manual-*.docx','Guia-*.docx' -Path (Join-Path $dir '*') | Where-Object { -not $Solo -or $_.Name -eq $Solo } | ForEach-Object {
    $d = $w.Documents.Open($_.FullName, $false, $true)
    $pdf = [IO.Path]::ChangeExtension($_.FullName, '.pdf')
    $d.ExportAsFixedFormat($pdf, 17)
    "{0}: {1} paginas" -f $_.Name, $d.ComputeStatistics(2)
    $d.Close(0)
  }
} finally { $w.Quit() }
