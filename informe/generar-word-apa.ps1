# Genera el informe en Word con formato APA 7 a partir de contenido-informe.txt
# Uso: powershell -ExecutionPolicy Bypass -File generar-word-apa.ps1
$ErrorActionPreference = 'Stop'
$dir   = Split-Path -Parent $MyInvocation.MyCommand.Path
$src   = Join-Path $dir 'contenido-informe.txt'
$img   = Join-Path $dir 'capturas'
$docx  = Join-Path $dir 'Informe-Turismo-Puno-APA7.docx'
$pdf   = Join-Path $dir 'Informe-Turismo-Puno-APA7.pdf'
$lines = [IO.File]::ReadAllLines($src, [Text.Encoding]::UTF8)

$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$word.ScreenUpdating = $false
# Guardar las opciones del usuario para restaurarlas al final
# (valores normales de Word: todas activadas; se restauran al final)
$optNames = 'CheckSpellingAsYouType','CheckGrammarAsYouType','AutoFormatAsYouTypeReplaceQuotes','AutoFormatAsYouTypeApplyNumberedLists','AutoFormatAsYouTypeApplyBulletedLists','AutoFormatAsYouTypeReplaceHyperlinks'
$word.Options.Pagination = $true
$word.Options.CheckSpellingAsYouType = $false
$word.Options.CheckGrammarAsYouType = $false
$word.Options.AutoFormatAsYouTypeReplaceQuotes = $false
$word.Options.AutoFormatAsYouTypeApplyNumberedLists = $false
$word.Options.AutoFormatAsYouTypeApplyBulletedLists = $false
$word.Options.AutoFormatAsYouTypeReplaceHyperlinks = $false
$doc = $word.Documents.Add()
$doc.ShowSpellingErrors = $false
$doc.ShowGrammaticalErrors = $false
$sel = $word.Selection

# ---------- Página: A4, márgenes de 2,54 cm ----------
$ps = $doc.PageSetup
$ps.PageWidth = 595.3; $ps.PageHeight = 841.9
$ps.TopMargin = 72; $ps.BottomMargin = 72; $ps.LeftMargin = 72; $ps.RightMargin = 72

# ---------- Estilos: Times New Roman 12, doble espacio ----------
function Set-Estilo($st, [bool]$bold, [bool]$italic, [int]$align) {
  $st.Font.Name = 'Times New Roman'; $st.Font.Size = 12; $st.Font.Bold = [int]$bold; $st.Font.Italic = [int]$italic
  $st.Font.Color = 0
  $pf = $st.ParagraphFormat
  $pf.LineSpacingRule = 2; $pf.SpaceBefore = 0; $pf.SpaceAfter = 0
  $pf.FirstLineIndent = 0; $pf.LeftIndent = 0; $pf.Alignment = $align
}
$normal = $doc.Styles.Item(-1); Set-Estilo $normal $false $false 0
$h1 = $doc.Styles.Item(-2); Set-Estilo $h1 $true $false 1; $h1.ParagraphFormat.KeepWithNext = -1
$h2 = $doc.Styles.Item(-3); Set-Estilo $h2 $true $false 0; $h2.ParagraphFormat.KeepWithNext = -1
$h3 = $doc.Styles.Item(-4); Set-Estilo $h3 $true $true 0;  $h3.ParagraphFormat.KeepWithNext = -1
$doc.Content.LanguageID = 10250   # español (Perú)

# Número de página arriba a la derecha
$doc.Sections.Item(1).Headers.Item(1).PageNumbers.Add(2, $true) | Out-Null

# ---------- Ayudantes ----------
function Reset-Par {
  $sel.Style = $normal
  $p = $sel.ParagraphFormat
  $p.Alignment = 0; $p.FirstLineIndent = 0; $p.LeftIndent = 0; $p.LineSpacingRule = 2
  $p.KeepWithNext = 0; $p.Shading.BackgroundPatternColor = -16777216
  $sel.Font.Name = 'Times New Roman'; $sel.Font.Size = 12; $sel.Font.Bold = 0; $sel.Font.Italic = 0
}
function Write-Runs([string]$t) {
  # **negrita** y *cursiva*
  $parts = [regex]::Split($t, '(\*\*[^*]+\*\*|\*[^*]+\*)')
  foreach ($p in $parts) {
    if ($p -eq '') { continue }
    if ($p -match '^\*\*(.+)\*\*$') { $sel.Font.Bold = 1; $sel.TypeText($Matches[1]); $sel.Font.Bold = 0 }
    elseif ($p -match '^\*(.+)\*$') { $sel.Font.Italic = 1; $sel.TypeText($Matches[1]); $sel.Font.Italic = 0 }
    else { $sel.TypeText($p) }
  }
}
function Add-Par([string]$t, [scriptblock]$fmt) {
  Reset-Par; if ($fmt) { & $fmt }
  Write-Runs $t; $sel.TypeParagraph()
}
function Add-Heading([string]$t, $style) { $sel.Style = $style; $sel.TypeText($t); $sel.TypeParagraph(); Reset-Par }

function Add-Table([string]$label, [string]$title, [string[]]$rows, [string]$note) {
  Add-Par $label { $sel.Font.Bold = 1; $sel.ParagraphFormat.KeepWithNext = -1 }
  Add-Par $title { $sel.Font.Italic = 1; $sel.ParagraphFormat.KeepWithNext = -1 }
  $cells = $rows | ForEach-Object { ,($_ -split '\s\|\s') }
  $nr = $cells.Count; $nc = $cells[0].Count
  Reset-Par
  $t = $doc.Tables.Add($sel.Range, $nr, $nc)
  $t.Range.Font.Name = 'Times New Roman'; $t.Range.Font.Size = 10.5
  $t.Range.ParagraphFormat.LineSpacingRule = 0; $t.Range.ParagraphFormat.FirstLineIndent = 0
  $t.Range.ParagraphFormat.SpaceBefore = 2; $t.Range.ParagraphFormat.SpaceAfter = 2
  $t.Borders.Enable = 0
  for ($r = 1; $r -le $nr; $r++) {
    for ($c = 1; $c -le $nc; $c++) { $v = ''; if ($c -le $cells[$r-1].Count) { $v = $cells[$r-1][$c-1].Trim() }; $t.Cell($r, $c).Range.Text = $v }
  }
  $t.Rows.Item(1).Range.Font.Bold = 1
  $t.Rows.Item(1).HeadingFormat = -1
  $t.Rows.Item(1).Borders.Item(-1).LineStyle = 1   # superior
  $t.Rows.Item(1).Borders.Item(-3).LineStyle = 1   # bajo el encabezado
  $t.Rows.Item($nr).Borders.Item(-3).LineStyle = 1 # inferior
  # Anchos de columna proporcionales al texto más largo de cada una (sin columnas aplastadas)
  $t.AllowAutoFit = $false
  $lens = @(); for ($c = 1; $c -le $nc; $c++) { $m = 6; foreach ($row in $cells) { if ($c -le $row.Count) { $m = [Math]::Max($m, [Math]::Min(45, $row[$c-1].Trim().Length)) } }; $lens += $m }
  $sum = ($lens | Measure-Object -Sum).Sum; $total = 451
  for ($c = 1; $c -le $nc; $c++) { $t.Columns.Item($c).Width = [Math]::Max(60, $total * $lens[$c-1] / $sum) }
  $t.Rows.AllowBreakAcrossPages = 0
  # Mantener la tabla completa en una página
  $t.Range.ParagraphFormat.KeepWithNext = -1
  $t.Rows.Item($nr).Range.ParagraphFormat.KeepWithNext = 0
  $sel.EndKey(6) | Out-Null
  if ($note) { Add-Par ("*Nota.* " + $note) $null }
  Add-Par '' $null
}

function Add-Figure([string]$label, [string]$title, [string]$file, [string]$note) {
  Add-Par $label { $sel.Font.Bold = 1; $sel.ParagraphFormat.KeepWithNext = -1 }
  Add-Par $title { $sel.Font.Italic = 1; $sel.ParagraphFormat.KeepWithNext = -1 }
  Reset-Par
  $sel.ParagraphFormat.Alignment = 1; $sel.ParagraphFormat.LineSpacingRule = 0; $sel.ParagraphFormat.KeepWithNext = -1
  $path = Join-Path $img $file
  $pic = $sel.InlineShapes.AddPicture($path)
  $pic.LockAspectRatio = -1
  $maxW = 360; $maxH = 400
  if ($pic.Width -gt $maxW) { $pic.Width = $maxW }
  if ($pic.Height -gt $maxH) { $pic.Height = $maxH }
  $pic.Borders.Enable = -1; $pic.Borders.OutsideLineStyle = 1; $pic.Borders.OutsideColor = 12632256
  $sel.TypeParagraph()
  Add-Par ("*Nota.* " + $note) { $sel.ParagraphFormat.SpaceAfter = 18 }
}

# ---------- Recorrido del contenido ----------
$i = 0
while ($i -lt $lines.Count) {
  $l = $lines[$i]; $i++
  if ($i % 20 -eq 0) { Write-Output ("avance: linea {0} de {1} ({2})" -f $i, $lines.Count, (Get-Date -Format 'HH:mm:ss')) }
  if ($l -match '^\s*$') { continue }
  $tag = ($l -split ' ', 2)[0]; $txt = if ($l.Contains(' ')) { ($l -split ' ', 2)[1] } else { '' }
  switch ($tag) {
    '@TT'   { 1..3 | ForEach-Object { Add-Par '' $null }; Add-Par $txt { $sel.Font.Bold = 1; $sel.ParagraphFormat.Alignment = 1 }; Add-Par '' $null }
    '@C'    { Add-Par $txt { $sel.ParagraphFormat.Alignment = 1 } }
    '@PB'   { Reset-Par; $sel.InsertBreak(7) }
    '@H1'   { Add-Heading $txt $h1 }
    '@H2'   { Add-Heading $txt $h2 }
    '@H3'   { Add-Heading $txt $h3 }
    '@P'    { Add-Par $txt { $sel.ParagraphFormat.FirstLineIndent = 36 } }
    '@N'    { Add-Par $txt { $sel.ParagraphFormat.LeftIndent = 54; $sel.ParagraphFormat.FirstLineIndent = -18; $sel.ParagraphFormat.TabStops.ClearAll(); $sel.ParagraphFormat.TabStops.Add(54) | Out-Null } }
    '@REF'  { Add-Par $txt { $sel.ParagraphFormat.LeftIndent = 36; $sel.ParagraphFormat.FirstLineIndent = -36 } }
    '@CODE' {
      $code = @(); while ($lines[$i] -ne '@END') { $code += $lines[$i]; $i++ }; $i++
      for ($k = 0; $k -lt $code.Count; $k++) {
        $c = $code[$k]
        Reset-Par
        $sel.ParagraphFormat.LeftIndent = 36; $sel.ParagraphFormat.LineSpacingRule = 0
        if ($k -lt $code.Count - 1) { $sel.ParagraphFormat.KeepWithNext = -1 } else { $sel.ParagraphFormat.SpaceAfter = 12 }
        $sel.ParagraphFormat.Shading.BackgroundPatternColor = 15921906
        $sel.Font.Name = 'Consolas'; $sel.Font.Size = 9.5
        $sel.TypeText($c); $sel.TypeParagraph()
      }
      Reset-Par
    }
    '@TABLE' {
      $lab, $tit = $txt -split '\|', 2
      $rows = @(); $note = $null
      while ($lines[$i] -ne '@END') { if ($lines[$i] -like '@NOTE *') { $note = $lines[$i].Substring(6) } else { $rows += $lines[$i] }; $i++ }; $i++
      Add-Table $lab $tit $rows $note
    }
    '@FIG'  { $f = $txt -split '\|', 4; Add-Figure $f[0] $f[1] $f[2] $f[3] }
    default { Write-Warning "Etiqueta desconocida: $l" }
  }
}

# ---------- Guardar ----------
Write-Output "guardando Word $(Get-Date -Format 'HH:mm:ss')"
$word.ScreenUpdating = $true   # con la pantalla congelada, SaveAs2 se queda esperando
$doc.SaveAs2($docx, 16)
$doc.Close(0)
foreach ($n in $optNames) { $word.Options.$n = $true }
$word.ScreenUpdating = $true
$word.Quit()
[Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
Write-Output "Word guardado: $docx $(Get-Date -Format 'HH:mm:ss')"

# PDF en una instancia nueva de Word (para revisar el resultado)
$w2 = New-Object -ComObject Word.Application
$w2.Visible = $false; $w2.DisplayAlerts = 0
$d2 = $w2.Documents.Open($docx, $false, $true)
$d2.ExportAsFixedFormat($pdf, 17)
$pages = $d2.ComputeStatistics(2)
$d2.Close(0); $w2.Quit()
"PDF: $pdf ($pages paginas) $(Get-Date -Format 'HH:mm:ss')"
