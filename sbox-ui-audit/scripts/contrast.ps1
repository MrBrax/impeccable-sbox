<#
.SYNOPSIS
  WCAG contrast ratio between two colours, for pixels read with sbox-cli ui_pixels.
.EXAMPLE
  pwsh -File contrast.ps1 -Fg "232,230,227" -Bg "38,41,48"
  pwsh -File contrast.ps1 -Fg "#e8e6e3" -Bg "#262930"
#>
param([Parameter(Mandatory)] [string] $Fg, [Parameter(Mandatory)] [string] $Bg)

function ConvertTo-Rgb([string] $c) {
    $c = $c.Trim()
    if ($c -match '^#?([0-9a-fA-F]{6})') { $h = $Matches[1]; return @([Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16)) }
    $p = $c -split '[,\s]+' | Where-Object { $_ } | ForEach-Object { [double]$_ }
    if ($p.Count -ge 3) { return @($p[0], $p[1], $p[2]) }
    throw "Can't read colour '$c' (use r,g,b or #rrggbb)"
}
function Get-Luminance($rgb) {
    $l = $rgb | ForEach-Object { $v = $_ / 255.0; if ($v -le 0.03928) { $v / 12.92 } else { [Math]::Pow(($v + 0.055) / 1.055, 2.4) } }
    return 0.2126 * $l[0] + 0.7152 * $l[1] + 0.0722 * $l[2]
}
$a = Get-Luminance (ConvertTo-Rgb $Fg); $b = Get-Luminance (ConvertTo-Rgb $Bg)
$ratio = ([Math]::Max($a, $b) + 0.05) / ([Math]::Min($a, $b) + 0.05)
$r = [Math]::Round($ratio, 2)
$verdict = if ($ratio -ge 7) { 'AAA' } elseif ($ratio -ge 4.5) { 'AA (body text)' } elseif ($ratio -ge 3) { 'AA large text / UI glyphs only' } else { 'FAIL' }
"$r : 1  $verdict"
