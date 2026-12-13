<#
    Erzeugt in jedem Ordner eine index.html wie die Apache-Verzeichnisansicht (Name, Datum, Größe),
    für GitHub Pages. Bilder bekommen eine kleine Vorschau. Eigene index.html-Dateien bleiben unberührt,
    überschrieben werden nur Dateien mit der Markierung <!-- auto-index -->.
    Die Seiten tragen noindex/nofollow, damit Suchmaschinen sie nicht aufnehmen.
    Aufruf:  .\Neu-Index.ps1 -Pfad C:\Git\Login -Ordner wp, thumbs
    -Pfad = Hauptordner des Pages-Repos, -Ordner = nur diese Unterordner auflisten (leer = alles)
#>
param
(
    [string]$Pfad = (Get-Location).Path,
    [string[]]$Ordner = @('wp', 'thumbs'),
    [string]$Titel = 'Index of',
    [switch]$OhneVorschau
)

$Marke   = '<!-- auto-index -->'
$Bilder  = '.jpg', '.jpeg', '.png', '.gif', '.webp', '.svg', '.bmp', '.ico'
$Auslass = '.git', '.github', 'index.html', '.nojekyll', 'Neu-Index.ps1'
$Utf8    = New-Object System.Text.UTF8Encoding($false)

function Groesse([long]$b)
{
    if ($b -ge 1GB) { return '{0:N1} GB' -f ($b / 1GB) }
    if ($b -ge 1MB) { return '{0:N1} MB' -f ($b / 1MB) }
    if ($b -ge 1KB) { return '{0:N1} KB' -f ($b / 1KB) }
    return "$b B"
}

function Html([string]$t) { [System.Net.WebUtility]::HtmlEncode($t) }
function Url([string]$t) { [System.Uri]::EscapeDataString($t) }

function Schreibe-Index([System.IO.DirectoryInfo]$Verz)
{
    $ziel = Join-Path $Verz.FullName 'index.html'
    if ((Test-Path $ziel) -and -not ((Get-Content $ziel -Raw) -like "*$Marke*")) { Write-Host "übersprungen (eigene index.html): $ziel"; return }

    $rel = $Verz.FullName.Substring($Wurzel.Length).Replace('\', '/')
    if (-not $rel) { $rel = '/' } elseif (-not $rel.EndsWith('/')) { $rel += '/' }

    $zeilen = New-Object System.Collections.Generic.List[string]
    if ($Starts -notcontains $Verz.FullName) { $zeilen.Add('<tr><td class="i">&#8617;</td><td><a href="../">Übergeordnetes Verzeichnis</a></td><td></td><td></td></tr>') }

    $inhalt = Get-ChildItem -LiteralPath $Verz.FullName -Force | Where-Object { $Auslass -notcontains $_.Name -and -not $_.Name.StartsWith('.') }
    foreach ($d in ($inhalt | Where-Object PSIsContainer | Sort-Object Name))
    {
        $zeilen.Add(('<tr><td class="i">&#128193;</td><td><a href="{0}/">{1}/</a></td><td>{2}</td><td>-</td></tr>' -f (Url $d.Name), (Html $d.Name), $d.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))
    }
    foreach ($f in ($inhalt | Where-Object { -not $_.PSIsContainer } | Sort-Object Name))
    {
        $bild = $Bilder -contains $f.Extension.ToLower()
        $icon = if ($bild -and -not $OhneVorschau) { '<img loading="lazy" src="{0}" alt="">' -f (Url $f.Name) } elseif ($bild) { '&#128444;' } else { '&#128196;' }
        $zeilen.Add(('<tr><td class="i">{0}</td><td><a href="{1}">{2}</a></td><td>{3}</td><td class="r">{4}</td></tr>' -f $icon, (Url $f.Name), (Html $f.Name), $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm'), (Groesse $f.Length)))
    }

    $html = @"
<!DOCTYPE html>
$Marke
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex, nofollow, noimageindex, noarchive">
<title>$Titel $(Html $rel)</title>
<style>
body{font-family:system-ui,Segoe UI,Arial,sans-serif;margin:2em;background:#fff;color:#222}
h1{font-size:1.4em;font-weight:600}
table{border-collapse:collapse;width:100%;max-width:1100px}
th,td{text-align:left;padding:4px 10px;border-bottom:1px solid #eee;vertical-align:middle}
th{border-bottom:2px solid #ccc}
td.i{width:56px;text-align:center;font-size:1.3em}
td.i img{max-width:48px;max-height:48px;display:block;margin:auto}
.r{text-align:right;white-space:nowrap}
a{color:#0645ad;text-decoration:none}a:hover{text-decoration:underline}
@media(prefers-color-scheme:dark){body{background:#16161c;color:#ddd}a{color:#8ab4ff}th,td{border-color:#333}}
</style></head><body>
<h1>$Titel $(Html $rel)</h1>
<table><tr><th></th><th>Name</th><th>Zuletzt geändert</th><th class="r">Größe</th></tr>
$($zeilen -join "`n")
</table>
</body></html>
"@
    [System.IO.File]::WriteAllText($ziel, $html, $Utf8)
    Write-Host "geschrieben: $ziel"
}

$Wurzel = (Resolve-Path $Pfad).Path.TrimEnd('\', '/')
$nojekyll = Join-Path $Wurzel '.nojekyll'
if (-not (Test-Path $nojekyll)) { [System.IO.File]::WriteAllText($nojekyll, '', $Utf8) }   # Jekyll würde Ordner mit _ ausblenden

$Starts = @(if ($Ordner) { foreach ($n in $Ordner) { (Resolve-Path (Join-Path $Wurzel $n.Trim())).Path.TrimEnd('\', '/') } } else { $Wurzel })
foreach ($s in $Starts)
{
    $Liste = @(Get-Item -LiteralPath $s) + @(Get-ChildItem -LiteralPath $s -Directory -Recurse -Force | Where-Object { $_.FullName -notmatch '[\\/]\.(git|github)([\\/]|$)' })
    foreach ($o in $Liste) { Schreibe-Index $o }
}
