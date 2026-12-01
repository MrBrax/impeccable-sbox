# Adapted from Impeccable (https://github.com/pbakaus/impeccable, Apache-2.0, Copyright 2025 Paul Bakaus); modified for s&box. See NOTICE.md.
# Rule set derived from Impeccable's detector; this implementation is new.
<#
.SYNOPSIS
  Static detector for s&box Razor/SCSS UI: engine-compatibility errors, AI-slop tells,
  legibility and theming problems. The s&box counterpart of `impeccable detect`.

.DESCRIPTION
  Scans .scss, .razor, .razor.cs (and .cs files that subclass Panel/PanelComponent).
  Every finding is a *lead to verify*, not a verdict: open the file, read the context,
  and confirm on the live UI (see reference/live-inspection.md) before reporting it.

  Exit codes: 0 = no findings, 2 = findings, 1 = bad arguments.

.EXAMPLE
  pwsh -File scan.ps1 -Path C:\proj\code\UI
  pwsh -File scan.ps1 -Path . -Json > findings.json
  pwsh -File scan.ps1 -Path . -MinSeverity warn
#>
[CmdletBinding()]
param(
    [string[]] $Path = @('.'),
    [switch] $Json,
    [ValidateSet('info', 'warn', 'error')] [string] $MinSeverity = 'info',
    [string[]] $Ignore = @()
)

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

# --------------------------------------------------------------------------------------------
# Engine facts (verified against Sandbox.Engine/Systems/UI: Styles.Set.cs, BaseStyles*.cs,
# StyleParser.cs, Length.cs, Easing.cs). Unknown property => StyleParser throws
# "Unknown Property" => the WHOLE rule block is skipped with "Skipping malformed rule".
# --------------------------------------------------------------------------------------------
$KnownProperties = @'
align-content align-items align-self animation animation-delay animation-direction animation-duration
animation-fill-mode animation-iteration-count animation-name animation-play-state animation-timing-function
aspect-ratio backdrop-filter backdrop-filter-blur backdrop-filter-brightness backdrop-filter-contrast
backdrop-filter-hue-rotate backdrop-filter-invert backdrop-filter-saturate backdrop-filter-sepia background
background-angle background-blend-mode background-clip background-color background-image background-image-tint
background-playback-state background-position background-position-x background-position-y background-repeat
background-size background-size-x background-size-y background-tint border border-bottom border-bottom-color
border-bottom-left-radius border-bottom-right-radius border-bottom-width border-color border-image
border-image-fill border-image-repeat border-image-tint border-image-width-bottom border-image-width-left
border-image-width-right border-image-width-top border-left border-left-color border-left-width border-radius
border-right border-right-color border-right-width border-shape border-style border-top border-top-color
border-top-left-radius border-top-right-radius border-top-width border-width bottom box-shadow caret-color color
column-gap content cursor display filter filter-blur filter-border-color filter-border-width filter-brightness
filter-contrast filter-drop-shadow filter-hue-rotate filter-invert filter-saturate filter-sepia filter-tint flex
flex-basis flex-direction flex-flow flex-grow flex-shrink flex-wrap font font-color font-family
font-optical-sizing font-size font-smooth font-style font-variant-numeric font-variation-settings font-weight gap
grid-area grid-auto-columns grid-auto-flow grid-auto-rows grid-column grid-column-end grid-column-start grid-row
grid-row-end grid-row-start grid-template grid-template-columns grid-template-rows height image-rendering inset
inset-block inset-block-end inset-block-start inset-inline inset-inline-end inset-inline-start isolation
justify-content justify-items justify-self left letter-spacing line-height margin margin-block margin-block-end
margin-block-start margin-bottom margin-inline margin-inline-end margin-inline-start margin-left margin-right
margin-top mask mask-angle mask-image mask-mode mask-position mask-position-x mask-position-y mask-repeat
mask-scope mask-size mask-size-x mask-size-y max-height max-width min-height min-width mix-blend-mode object-fit
opacity order outline outline-color outline-offset outline-width overflow overflow-x overflow-y
overscroll-behavior overscroll-behavior-x overscroll-behavior-y padding padding-block padding-block-end
padding-block-start padding-bottom padding-inline padding-inline-end padding-inline-start padding-left
padding-right padding-top perspective-origin perspective-origin-x perspective-origin-y place-items place-self
pointer-events position right row-gap scrollbar-color scrollbar-gutter scrollbar-thumb-color
scrollbar-track-color scrollbar-width sound-in sound-out text-align text-background-angle text-decoration
text-decoration-color text-decoration-line text-decoration-skip-ink text-decoration-style
text-decoration-thickness text-filter text-line-through-offset text-overflow text-overline-offset text-shadow
text-stroke text-stroke-color text-stroke-width text-transform text-underline-offset top transform
transform-origin transform-origin-x transform-origin-y transition transition-delay transition-duration
transition-property transition-timing-function white-space width word-break word-spacing z-index
'@ -split '\s+' | Where-Object { $_ }
$Known = @{}; foreach ($p in $KnownProperties) { $Known[$p] = $true }

# Common web properties people reach for that s&box does not have, with the replacement.
$WebOnly = @{
    'visibility'            = 'use display: none, or opacity: 0 + pointer-events: none'
    'text-wrap'             = 'no balance/pretty in s&box; rewrite copy or set a max-width so lines come out even'
    'box-sizing'            = 's&box layout is border-box already; delete it'
    'user-select'           = 'not supported; delete it'
    'will-change'           = 'not supported; delete it'
    'vertical-align'        = 'use align-items / align-self on the flex parent'
    'font-feature-settings' = 'use font-variant-numeric: tabular-nums (the only supported variant)'
    'hyphens'               = 'not supported; widen the measure or edit copy'
    'text-indent'           = 'use padding-left on the label'
    'list-style'            = 'not supported; draw markers with a child panel'
    'grid-gap'              = 'use gap'
    'backface-visibility'   = 'not supported'
    'clip-path'             = 'not supported; use mask-image or border-radius'
    'outline-style'         = 'only outline / outline-color / outline-width / outline-offset exist'
    'animation-composition' = 'not supported'
    'accent-color'          = 'not supported; style the control panels directly'
    'appearance'            = 'not supported; delete it'
    'resize'                = 'not supported'
    'touch-action'          = 'not supported'
    'scroll-behavior'       = 'not supported'
    'transform-style'       = 'not supported'
    'perspective'           = 'only perspective-origin exists; put perspective() inside transform'
}

$EngineFonts = @('roboto', 'roboto condensed', 'roboto mono', 'poppins', 'inter',
    'material icons', 'material icons outlined', 'material icons round', 'material icons sharp',
    'material icons two tone', 'material symbols outlined', 'material symbols rounded',
    'material symbols sharp', 'twemoji mozilla')
$DefaultTrio = @('roboto', 'poppins', 'inter')
$OtherOverused = @('fraunces', 'geist', 'plus jakarta sans', 'space grotesk', 'montserrat', 'open sans', 'lato', 'nunito')

$Buzzwords = 'streamline|empower|supercharge|world-class|enterprise-grade|next-generation|next-gen|cutting-edge|revolutionary|game-changing|seamless(ly)?|unleash|elevate your|unlock your|leverage|synergy|best-in-class|state-of-the-art|blazing(ly)? fast|effortless(ly)?|immersive experience'

$Named = @{
    'white' = @(255, 255, 255); 'black' = @(0, 0, 0); 'red' = @(255, 0, 0); 'green' = @(0, 128, 0)
    'lime' = @(0, 255, 0); 'blue' = @(0, 0, 255); 'yellow' = @(255, 255, 0); 'cyan' = @(0, 255, 255)
    'aqua' = @(0, 255, 255); 'magenta' = @(255, 0, 255); 'fuchsia' = @(255, 0, 255); 'purple' = @(128, 0, 128)
    'violet' = @(238, 130, 238); 'orange' = @(255, 165, 0); 'gray' = @(128, 128, 128); 'grey' = @(128, 128, 128)
    'pink' = @(255, 192, 203); 'indigo' = @(75, 0, 130); 'teal' = @(0, 128, 128); 'navy' = @(0, 0, 128)
}

$SevRank = @{ 'info' = 0; 'warn' = 1; 'error' = 2 }
$Findings = New-Object System.Collections.Generic.List[object]

function Add-Finding($file, $line, $rule, $sev, $msg, $snippet) {
    if ($Ignore -contains $rule) { return }
    if ($SevRank[$sev] -lt $SevRank[$MinSeverity]) { return }
    $Findings.Add([pscustomobject]@{
            file = $file; line = $line; rule = $rule; severity = $sev; message = $msg
            snippet = if ($snippet) { ($snippet -replace '\s+', ' ').Trim() } else { '' }
        })
}

# ---------------------------------------------------------------- colour helpers
function Get-Rgb([string] $c) {
    if (-not $c) { return $null }
    $c = $c.Trim().ToLowerInvariant()
    if ($c -match '^#([0-9a-f]{3,8})$') {
        $h = $Matches[1]
        if ($h.Length -eq 3 -or $h.Length -eq 4) { $h = ($h.ToCharArray() | ForEach-Object { "$_$_" }) -join '' }
        if ($h.Length -lt 6) { return $null }
        return @([Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
    }
    if ($c -match '^rgba?\(\s*([0-9.]+)\s*[, ]\s*([0-9.]+)\s*[, ]\s*([0-9.]+)') {
        return @([double]$Matches[1], [double]$Matches[2], [double]$Matches[3])
    }
    if ($c -match '^rgba?\(\s*([#a-z0-9]+)\s*,') { return Get-Rgb $Matches[1] }   # rgba( white, 0.5 ) / rgba( #333, 0.2 )
    if ($Named.ContainsKey($c)) { return $Named[$c] }
    return $null
}

function Get-Hsl($rgb) {
    $r = $rgb[0] / 255.0; $g = $rgb[1] / 255.0; $b = $rgb[2] / 255.0
    $max = [Math]::Max($r, [Math]::Max($g, $b)); $min = [Math]::Min($r, [Math]::Min($g, $b))
    $l = ($max + $min) / 2; $d = $max - $min
    if ($d -lt 1e-6) { return @(0, 0, $l) }
    $s = if ($l -gt 0.5) { $d / (2 - $max - $min) } else { $d / ($max + $min) }
    if ($max -eq $r) { $h = (($g - $b) / $d) % 6 } elseif ($max -eq $g) { $h = ($b - $r) / $d + 2 } else { $h = ($r - $g) / $d + 4 }
    $h = $h * 60; if ($h -lt 0) { $h += 360 }
    return @($h, $s, $l)
}

$ColorRx = '#[0-9a-fA-F]{3,8}\b|rgba?\([^()]*\)|\b(white|black|red|green|lime|blue|yellow|cyan|aqua|magenta|fuchsia|purple|violet|orange|gray|grey|pink|indigo|teal|navy)\b'

function Get-Colors([string] $v) {
    $out = @()
    foreach ($m in [regex]::Matches($v, $ColorRx)) { $rgb = Get-Rgb $m.Value; if ($rgb) { $out += , $rgb } }
    return , $out
}

function Test-Chromatic($rgb) { $hsl = Get-Hsl $rgb; return ($hsl[1] -gt 0.35 -and $hsl[2] -gt 0.15 -and $hsl[2] -lt 0.9) }
function Test-AiHue($rgb) {
    $hsl = Get-Hsl $rgb
    if ($hsl[1] -lt 0.4 -or $hsl[2] -lt 0.2 -or $hsl[2] -gt 0.85) { return $false }
    return (($hsl[0] -ge 250 -and $hsl[0] -le 300) -or ($hsl[0] -ge 175 -and $hsl[0] -le 200))
}

function Split-TopLevel([string] $v, [char] $sep) {
    $parts = @(); $depth = 0; $cur = ''
    foreach ($ch in $v.ToCharArray()) {
        if ($ch -eq '(') { $depth++ } elseif ($ch -eq ')') { $depth-- }
        if ($ch -eq $sep -and $depth -eq 0) { $parts += $cur; $cur = '' } else { $cur += $ch }
    }
    $parts += $cur
    return , $parts
}

function Get-Px([string] $tok) {
    if ($tok -match '^(-?[0-9]*\.?[0-9]+)(px)?$') { return [double]$Matches[1] }
    return $null
}

# ---------------------------------------------------------------- SCSS parsing
function Remove-Comments([string] $text) {
    # Keep newlines so line numbers survive.
    $text = [regex]::Replace($text, '/\*[\s\S]*?\*/', { param($m) ($m.Value -replace '[^\n]', '') })
    $text = [regex]::Replace($text, '(?m)(?<!:)//.*$', '')
    return $text
}

function Read-ScssBlocks([string] $text) {
    $blocks = New-Object System.Collections.Generic.List[object]
    $top = [pscustomobject]@{ selector = '<top>'; line = 1; decls = (New-Object System.Collections.Generic.List[object]); parent = $null }
    $stack = New-Object System.Collections.Generic.Stack[object]
    $stack.Push($top)
    $buf = New-Object System.Text.StringBuilder
    $line = 1; $bufLine = 1; $paren = 0; $started = $false
    foreach ($ch in $text.ToCharArray()) {
        if ($ch -eq "`n") { $line++ }
        if (-not $started -and -not [char]::IsWhiteSpace($ch) -and $ch -ne '{' -and $ch -ne '}' -and $ch -ne ';') { $bufLine = $line; $started = $true }
        if ($ch -eq '{' -or $ch -eq '}' -or ($ch -eq ';' -and $paren -le 0)) { $started = $false }
        if ($ch -eq '(') { $paren++ } elseif ($ch -eq ')') { $paren-- }
        if ($paren -gt 0) { [void]$buf.Append($ch); continue }
        if ($ch -eq '{') {
            $sel = $buf.ToString().Trim(); [void]$buf.Clear()
            $b = [pscustomobject]@{ selector = $sel; line = $bufLine; decls = (New-Object System.Collections.Generic.List[object]); parent = $stack.Peek() }
            $stack.Push($b); $blocks.Add($b); continue
        }
        if ($ch -eq ';' -or $ch -eq '}') {
            $d = $buf.ToString().Trim(); [void]$buf.Clear()
            if ($d) { $stack.Peek().decls.Add([pscustomobject]@{ text = $d; line = $bufLine }) }
            if ($ch -eq '}' -and $stack.Count -gt 1) { [void]$stack.Pop() }
            continue
        }
        [void]$buf.Append($ch)
    }
    return @{ top = $top; blocks = $blocks }
}

function Resolve-Vars([string] $v, $vars) {
    for ($i = 0; $i -lt 4 -and $v -match '\$[\w-]+'; $i++) {
        $v = [regex]::Replace($v, '\$[\w-]+', { param($m) if ($vars.ContainsKey($m.Value)) { $vars[$m.Value] } else { $m.Value } })
    }
    return $v
}

# Project-wide tallies
$Proj = @{
    fonts = @{}; colors = @{}; spacing = @{}; spacingCount = 0; hasPointerAll = $false
    scssFiles = 0; razorFiles = 0; csFiles = 0; vars = @{}; literalColorDecls = 0; varColorDecls = 0
    fontSizes = @{}; onclickFiles = @(); intro = $false; weakEase = 0; weakEaseAt = $null
    peRules = (New-Object System.Collections.Generic.List[object])   # pointer-events rules: value, compound, state
    sbRules = (New-Object System.Collections.Generic.List[object])   # scrollbar-width rules (it inherits)
    scrollCandidates = (New-Object System.Collections.Generic.List[object])
}

# ---------------------------------------------------------------- selector helpers
function Split-Selectors([string] $sel) { return @(Split-TopLevel $sel ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }

# Full selectors for a nested SCSS block (& substitution, comma cartesian product).
function Get-FullSelectors($b) {
    $mine = Split-Selectors $b.selector
    if (-not $b.parent -or $b.parent.selector -eq '<top>') { return , $mine }
    $out = @()
    foreach ($p in (Get-FullSelectors $b.parent)) {
        foreach ($c in $mine) { if ($c.Contains('&')) { $out += $c.Replace('&', $p) } else { $out += "$p $c" } }
    }
    return , $out
}

# The last compound of a selector, parsed: tag, classes, id, pseudo-classes.
function Get-LastCompound([string] $sel) {
    $s = [regex]::Replace($sel, '\([^()]*\)', '')           # drop :not(...) / :nth-child(...) arguments
    $parts = @($s -split '\s*[>+~]\s*|\s+' | Where-Object { $_ })
    if ($parts.Count -eq 0) { return $null }
    $c = $parts[-1]
    # "X > *" / "X *": the rule reaches X's descendants, so treat it as X, matched on a strict ancestor only.
    $childOf = $false
    if ($c -match '^\*(:[\w-]+)*$' -and $parts.Count -gt 1) { $c = $parts[-2]; $childOf = $true }
    $tag = if ($c -match '^([A-Za-z][\w-]*|\*)') { $Matches[1].ToLowerInvariant() } else { $null }
    $classes = @([regex]::Matches($c, '\.([\w-]+)') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() })
    $id = if ($c -match '#([\w-]+)') { $Matches[1].ToLowerInvariant() } else { $null }
    $pseudo = @([regex]::Matches($c, ':+([\w-]+)') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() })
    return [pscustomobject]@{ tag = $tag; classes = $classes; id = $id; pseudo = $pseudo; text = $c; childOf = $childOf; global = ($c -eq '*' -and $parts.Count -eq 1) }
}

# Does a compound match an element (names = element names it answers to, classes, id)?
function Test-CompoundMatch($cmp, [string[]] $names, [string[]] $classes, [string] $id, [bool] $isSelf = $false, [bool] $dynamicClasses = $false) {
    if (-not $cmp) { return $false }
    if ($cmp.global) { return $true }
    if ($cmp.childOf -and $isSelf) { return $false }
    if ($cmp.tag -and $cmp.tag -ne '*' -and ($names -notcontains $cmp.tag)) { return $false }
    if ($dynamicClasses) {
        # Classes can be added from code (SetClass on <root>, class="@(...)"): a rule like Menu.open still
        # applies once toggled. Require an anchor (the tag, or one class the element really has).
        $present = @($cmp.classes | Where-Object { $classes -contains $_ }).Count
        if (-not $cmp.tag -and $present -eq 0) { return $false }
        if ($cmp.id -and $cmp.id -ne $id) { return $false }
        return $true
    }
    foreach ($k in $cmp.classes) { if ($classes -notcontains $k) { return $false } }
    if ($cmp.id -and $cmp.id -ne $id) { return $false }
    if (-not $cmp.tag -and $cmp.classes.Count -eq 0 -and -not $cmp.id) { return $false }
    return $true
}

# Is $rule the same selector as $base with extra classes on some compounds (Scoreboard.visible vs Scoreboard,
# Menu.open .list vs Menu .list)? Such a rule applies once code toggles the class.
function Test-SelectorVariant([string] $rule, [string] $base) {
    $split = { param($s) @(([regex]::Replace($s, '\([^()]*\)', '')) -split '\s*[>+~]\s*|\s+' | Where-Object { $_ }) }
    $r = @(& $split $rule); $b = @(& $split $base)
    if ($r.Count -ne $b.Count) { return $false }
    for ($i = 0; $i -lt $r.Count; $i++) {
        if ($r[$i] -match ':(hover|active|focus|focus-within|checked)\b') { return $false }
        $rt = if ($r[$i] -match '^([A-Za-z][\w-]*|\*)') { $Matches[1].ToLowerInvariant() } else { '' }
        $bt = if ($b[$i] -match '^([A-Za-z][\w-]*|\*)') { $Matches[1].ToLowerInvariant() } else { '' }
        if ($rt -ne $bt) { return $false }
        $rc = @([regex]::Matches($r[$i], '\.([\w-]+)') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() })
        foreach ($k in ([regex]::Matches($b[$i], '\.([\w-]+)') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() })) { if ($rc -notcontains $k) { return $false } }
    }
    return $true
}

# Parse Razor markup into elements with parent links. Tracks quotes and parentheses so
# attributes like onclick=@(() => Fire()) don't end the tag at '=>'.
function Read-RazorElements([string] $markup) {
    $els = New-Object System.Collections.Generic.List[object]
    $stack = New-Object System.Collections.Generic.List[object]
    $i = 0; $n = $markup.Length
    while ($i -lt $n) {
        $lt = $markup.IndexOf('<', $i); if ($lt -lt 0 -or $lt + 1 -ge $n) { break }
        $next = $markup[$lt + 1]
        if (-not ([char]::IsLetter($next) -or $next -eq '/')) { $i = $lt + 1; continue }
        $j = $lt + 1; $q = [char]0; $depth = 0
        while ($j -lt $n) {
            $ch = $markup[$j]
            if ($q -ne [char]0) { if ($ch -eq $q) { $q = [char]0 } }
            elseif ($ch -eq '"' -or $ch -eq "'") { $q = $ch }
            elseif ($ch -eq '(') { $depth++ } elseif ($ch -eq ')') { $depth-- }
            elseif ($ch -eq '>' -and $depth -le 0) { break }
            $j++
        }
        $tagText = $markup.Substring($lt, [Math]::Min($j, $n - 1) - $lt + 1)
        $i = $j + 1
        if ($tagText -match '^</\s*([\w.-]+)') {
            $nm = $Matches[1].ToLowerInvariant()
            for ($k = $stack.Count - 1; $k -ge 0; $k--) { if ($stack[$k].name -eq $nm) { $stack.RemoveRange($k, $stack.Count - $k); break } }
            continue
        }
        if ($tagText -notmatch '^<([A-Za-z][\w.-]*)') { continue }
        $el = [pscustomobject]@{
            name = $Matches[1].ToLowerInvariant(); attrs = $tagText; line = (Get-LineAt $markup $lt)
            parent = $(if ($stack.Count) { $stack[$stack.Count - 1] } else { $null })
        }
        $els.Add($el)
        if (-not $tagText.EndsWith('/>')) { $stack.Add($el) }
    }
    return , $els
}

function Get-StaticClasses([string] $attrs) {
    if ($attrs -notmatch '\bclass\s*=\s*"([^"]*)"') { return @() }
    $v = [regex]::Replace($Matches[1], '@\([^)]*\)|@[\w.]+', ' ')
    return @($v -split '\s+' | Where-Object { $_ -match '^[\w-]+$' } | ForEach-Object { $_.ToLowerInvariant() })
}

function Test-ScssFile([string] $file, [string] $rel) {
    $raw = [IO.File]::ReadAllText($file)
    $text = Remove-Comments $raw
    $parsed = Read-ScssBlocks $text
    $vars = @{}

    # top-level statements: $vars and at-rules
    foreach ($d in $parsed.top.decls) {
        if ($d.text -match '^(\$[\w-]+)\s*:\s*(.+?)(\s*!default)?$') { $vars[$Matches[1]] = $Matches[2]; $Proj.vars[$Matches[1]] = $Matches[2] }
    }
    foreach ($b in $parsed.blocks) {
        foreach ($d in $b.decls) {
            if ($d.text -match '^(\$[\w-]+)\s*:\s*(.+?)(\s*!default)?$') { $vars[$Matches[1]] = $Matches[2] }
        }
    }
    # at-rules the s&box parser rejects ("Unknown rule" => block skipped)
    foreach ($m in [regex]::Matches($text, '(?m)^\s*(@[a-z-]+)')) {
        $at = $m.Groups[1].Value
        if (@('@import', '@mixin', '@include', '@keyframes') -notcontains $at) {
            $ln = ($text.Substring(0, $m.Index) -split "`n").Count
            Add-Finding $rel $ln 'unsupported-at-rule' 'error' "$at is not supported by the s&box style parser; the whole construct is skipped ('Unknown rule'). No @media/@supports/@font-face/@use/@each/@if/@function. Use a class toggled from C# (SetClass) instead of @media; drop fonts into the project and reference them by family name." $at
        }
    }

    foreach ($b in $parsed.blocks) {
        $sel = $b.selector
        if ($sel -match '^@keyframes|^@mixin') { continue }
        $props = @{}
        foreach ($d in $b.decls) {
            $t = $d.text
            if ($t -match '^\$' -or $t -match '^@include' -or $t -match '^@') { continue }
            $idx = $t.IndexOf(':'); if ($idx -lt 1) { continue }
            $name = $t.Substring(0, $idx).Trim().ToLowerInvariant()
            $value = $t.Substring($idx + 1).Trim()
            if ($name -notmatch '^-?[a-z][a-z-]*$') { continue }
            $rv = Resolve-Vars $value $vars
            $props[$name] = [pscustomobject]@{ value = $value; resolved = $rv; line = $d.line }

            # ---- engine compatibility
            if ($name.StartsWith('--')) {
                Add-Finding $rel $d.line 'css-custom-property' 'error' "CSS custom properties are not supported; this throws 'Unknown Property' and drops the whole rule '$sel'. Use an SCSS `$variable." $t
                continue
            }
            if (-not $Known.ContainsKey($name)) {
                $hint = if ($WebOnly.ContainsKey($name)) { $WebOnly[$name] } else { 'check the property list in reference/sbox-scss.md' }
                Add-Finding $rel $d.line 'unsupported-property' 'error' "'$name' is not an s&box style property. StyleParser throws 'Unknown Property' and the ENTIRE rule '$sel' is skipped (every other declaration in it is lost). Fix: $hint." $t
            }
            if ($value -match 'var\(\s*--') {
                Add-Finding $rel $d.line 'css-var' 'error' "var(--x) is not supported; the declaration fails and the rule '$sel' is dropped. Use an SCSS `$variable." $t
            }
            if ($value -match '!important') {
                Add-Finding $rel $d.line 'important' 'warn' "!important has no meaning in s&box. Lengths ignore it; colours and keywords can fail to parse and drop the rule. Fix the specificity instead." $t
            }
            if ($rv -match '(?<![\w#-])(-?[0-9]*\.?[0-9]+)(ch|ex|pt|pc|cm|mm|in|q|lh|rlh|cqw|cqh|cqi|cqb|fr)\b' -and $name -notmatch '^grid-template|^grid-auto|^grid$|^grid-area') {
                Add-Finding $rel $d.line 'unsupported-unit' 'error' "Unit '$($Matches[2])' is not understood by s&box Length parsing (px % em rem vw vh vmin vmax only, plus calc/min/max/clamp). The value parses to null. For a reading measure use em or px, e.g. max-width: 34em." $t
            }
            if ($name -match '^(overflow|overflow-x|overflow-y)$' -and $value -eq 'auto') {
                Add-Finding $rel $d.line 'overflow-auto' 'info' "overflow: auto maps to scroll in s&box (there is no scroll-only-when-needed mode). Fine for scroll regions; wrong if you meant visible." $t
            }

            # ---- tallies
            if ($name -eq 'pointer-events' -and $value -match '\ball\b') { $Proj.hasPointerAll = $true }
            if ($sel -match ':intro|:outro') { $Proj.intro = $true }
            if ($name -eq 'font-family' -or $name -eq 'font') {
                if ($name -eq 'font-family') {
                    # s&box uses only the first family (SetFontFamily); later ones are dead.
                    $fn = ($rv -split ',')[0].Trim().Trim('"', "'").ToLowerInvariant()
                    if ($fn -and $fn -notmatch '^(inherit|initial|unset)$') { if (-not $Proj.fonts.ContainsKey($fn)) { $Proj.fonts[$fn] = @() }; $Proj.fonts[$fn] += "${rel}:$($d.line)" }
                    if ($rv -match ',') { Add-Finding $rel $d.line 'font-stack' 'info' "s&box reads only the first family in a font-family list; the fallbacks after the comma never apply." $t }
                }
            }
            if ($name -match 'color$|^background$|^border(-\w+)?$|shadow') {
                $isLiteral = $value -match $ColorRx -and $value -notmatch '^\$'
                if ($isLiteral -and $value -notmatch 'gradient') { $Proj.literalColorDecls++ }
                elseif ($value -match '^\$') { $Proj.varColorDecls++ }
                foreach ($m in [regex]::Matches($value, '#[0-9a-fA-F]{3,8}\b')) { $k = $m.Value.ToLowerInvariant(); $Proj.colors[$k] = 1 + $(if ($Proj.colors.ContainsKey($k)) { $Proj.colors[$k] } else { 0 }) }
            }
            if ($name -match '^(padding|margin|gap|row-gap|column-gap)(-\w+)?$') {
                foreach ($tok in ($rv -split '\s+')) { if ($tok -match '^[0-9.]+(px|em|rem)?$' -and $tok -notmatch '^0(px)?$') { $Proj.spacingCount++; $Proj.spacing[$tok] = 1 + $(if ($Proj.spacing.ContainsKey($tok)) { $Proj.spacing[$tok] } else { 0 }) } }
            }
            if ($name -eq 'font-size' -and $rv -match '^([0-9.]+)px$') { $Proj.fontSizes[[double]$Matches[1]] = $true }

            # ---- slop & quality per declaration
            if ($name -match '^(color|font-color)$' -and $rv -match '(linear|radial|conic)-gradient') {
                Add-Finding $rel $d.line 'gradient-text' 'warn' "Gradient text (s&box paints gradients on text through color: linear-gradient). Decorative, a top AI tell on headings and numbers. Use a solid colour; get emphasis from weight or size." $t
                if (@((Get-Colors $rv) | Where-Object { Test-AiHue $_ }).Count -gt 0) {
                    Add-Finding $rel $d.line 'ai-color-palette' 'warn' "Purple/violet or cyan gradient: the most recognisable generated-UI palette. Pick hues from the game's own world." $t
                }
            }
            if ($name -match '^background(-image)?$' -and $rv -match 'gradient\(') {
                $cols = Get-Colors $rv
                $ai = @($cols | Where-Object { Test-AiHue $_ })
                if ($ai.Count -gt 0) {
                    Add-Finding $rel $d.line 'ai-color-palette' 'warn' "Purple/violet or cyan gradient: the most recognisable generated-UI palette. Pick hues from the game's own world (its art, faction colours, materials)." $t
                }
                if ($rv -match 'radial-gradient' -and $rv -match 'transparent|rgba\([^)]*,\s*0(\.0+)?\s*\)' -and (@($cols | Where-Object { Test-Chromatic $_ }).Count -gt 0)) {
                    Add-Finding $rel $d.line 'radial-halo' 'warn' "Chromatic radial gradient fading to transparent: a decorative glow/spotlight behind content. Ground the surface with a solid or subtly shifted colour, or light it with a real material/texture." $t
                }
                if ($rv -match 'repeating-(linear|radial)-gradient') {
                    Add-Finding $rel $d.line 'repeating-stripes-gradient' 'warn' "Repeating-gradient stripes as surface decoration are a generated-UI signature. Use an authored texture (background-image: url(...)) or a plain surface." $t
                }
            }
            if ($name -match '^(box-shadow|text-shadow)$' -and $rv -ne 'none') {
                foreach ($sh in (Split-TopLevel $rv ',')) {
                    $s = $sh -replace '\binset\b', ''
                    $col = [regex]::Match($s, $ColorRx)
                    $rgb = if ($col.Success) { Get-Rgb $col.Value } else { $null }
                    $nums = @(([regex]::Replace($s, $ColorRx, '')).Trim() -split '\s+' | ForEach-Object { Get-Px $_ } | Where-Object { $_ -ne $null })
                    if ($nums.Count -lt 2) { continue }
                    $x = $nums[0]; $y = $nums[1]; $blur = if ($nums.Count -ge 3) { $nums[2] } else { 0 }
                    if ($x -eq 0 -and $y -eq 0 -and $blur -gt 2 -and $rgb -and (Test-Chromatic $rgb)) {
                        Add-Finding $rel $d.line 'dark-glow' 'warn' "Zero-offset coloured glow ($name). The default 'cool' look of generated UI. Use neutral elevation (offset + soft blur, dark colour) or no shadow; reserve glow for a diegetic light source." $t
                        break
                    }
                    elseif (([Math]::Abs($x) -ge 4 -or [Math]::Abs($y) -ge 4) -and $blur -eq 0 -and $name -eq 'box-shadow' -and $sh -notmatch 'inset') {
                        Add-Finding $rel $d.line 'hard-offset-shadow' 'info' "Hard offset shadow (no blur, >=4px offset). Fine in a world that is deliberately neobrutalist / comic / print; a costume anywhere else. Confirm it belongs to the game's art direction." $t
                    }
                    if ($name -eq 'text-shadow' -and $blur -eq 0 -and $x -eq 0 -and $y -eq 0) { }
                }
            }
            if ($name -match 'transition|animation' -and $rv -match '\bbounce-(in|out|in-out)\b|\belastic\b') {
                Add-Finding $rel $d.line 'bounce-easing' 'warn' "Bounce easing (s&box ships bounce-in/out as named easings). Reads dated and toy-like. Use a strong ease-out curve: cubic-bezier(0.16, 1, 0.3, 1) (expo-out) or cubic-bezier(0.25, 1, 0.5, 1) (quart-out)." $t
            }
            if ($rv -match 'cubic-bezier\(\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*\)') {
                $y1 = [double]$Matches[2]; $y2 = [double]$Matches[4]
                if ($y1 -gt 1.05 -or $y2 -gt 1.05 -or $y1 -lt -0.05 -or $y2 -lt -0.05) {
                    Add-Finding $rel $d.line 'bounce-easing' 'info' "Overshooting cubic-bezier (y outside 0..1) = elastic/back easing. Acceptable for a single deliberate 'pop' (pickup, level-up); slop when it is the house curve." $t
                }
            }
            if ($name -match '^(transition|transition-timing-function|animation|animation-timing-function)$' -and $rv -match '(^|[\s,])ease-out\b' -and $rv -notmatch 'cubic-bezier') {
                $Proj.weakEase++; if (-not $Proj.weakEaseAt) { $Proj.weakEaseAt = "${rel}:$($d.line)" }
            }
            if ($name -eq 'transition' -and $rv -match '(^|,|\s)all\b') {
                Add-Finding $rel $d.line 'transition-all' 'info' "transition: all interpolates every changed property, layout included (width/height/padding/margins force relayout each frame). Name the properties: opacity, transform, background-color." $t
            }
            if (($name -eq 'animation' -or $name -eq 'animation-iteration-count') -and $rv -match '\binfinite\b') {
                Add-Finding $rel $d.line 'perpetual-animation' 'info' "Infinite animation. Pulsing dots, shimmering borders and marquees simulate liveness. Keep infinite motion only for genuinely live state (recording, objective under attack) and give players a reduced-motion option (a root class from a game setting)." $t
            }
            if ($name -match '^backdrop-filter' -and $rv -match 'blur') {
                Add-Finding $rel $d.line 'backdrop-blur' 'info' "backdrop-filter blur needs a frame grab of what is behind the panel (see ui_batch_stats FrameGrabs) and is the 'glassmorphism' default. Use it where frosted glass is the point (a pause menu over gameplay), not on every card." $t
            }
            if ($name -eq 'line-height' -and $rv -match '^([0-9.]+)$' -and [double]$Matches[1] -lt 1.15 -and [double]$Matches[1] -gt 0) {
                Add-Finding $rel $d.line 'tight-leading' 'info' "line-height $rv. Below ~1.2 multi-line text collides (fine for a single-line number or title). Body/description text wants 1.3-1.5." $t
            }
            if ($name -eq 'font-size' -and $rv -match '^([0-9.]+)px$') {
                $px = [double]$Matches[1]
                if ($px -lt 12) {
                    Add-Finding $rel $d.line 'tiny-text' 'warn' "font-size ${px}px. ScreenPanel lays out on a 1080px-tall canvas, so at 720p this draws at $([Math]::Round($px*0.667,1)) physical px. Floor: 14px for any text, 16-18px for anything read during play, larger for Steam Deck/TV distance." $t
                }
                elseif ($px -lt 14) {
                    Add-Finding $rel $d.line 'undersized-text' 'info' "font-size ${px}px (= $([Math]::Round($px*0.667,1))px at 720p). OK for a short non-essential tag; too small for anything the player must read mid-game." $t
                }
            }
            if ($name -eq 'letter-spacing') {
                if ($rv -match '^(-[0-9.]+)em$' -and [double]$Matches[1] -lt -0.04) {
                    Add-Finding $rel $d.line 'extreme-negative-tracking' 'warn' "letter-spacing $rv crushes glyphs. Floor is about -0.04em, only on large display type." $t
                }
            }
            if ($name -eq 'border-radius' -and $rv -match '^([0-9.]+)px$' -and [double]$Matches[1] -ge 9999) { }
        }

        # ---- block-level rules
        $sides = @('border-left', 'border-right', 'border-top', 'border-bottom')
        $oneSide = @()
        foreach ($sd in $sides) {
            $w = $null
            if ($props.ContainsKey("$sd-width")) { $w = Get-Px ($props["$sd-width"].resolved -split '\s+')[0] }
            elseif ($props.ContainsKey($sd)) { $first = ($props[$sd].resolved -split '\s+')[0]; $w = Get-Px $first }
            if ($w -and $w -ge 2) { $oneSide += $sd }
        }
        $hasFull = $props.ContainsKey('border') -or $props.ContainsKey('border-width')
        if ($oneSide.Count -eq 1 -and -not $hasFull -and ($oneSide[0] -eq 'border-left' -or $oneSide[0] -eq 'border-right')) {
            $sd = $oneSide[0]; $ln = if ($props.ContainsKey($sd)) { $props[$sd].line } else { $props["$sd-width"].line }
            $rounded = $props.ContainsKey('border-radius') -and $props['border-radius'].resolved -notmatch '^0(px)?$'
            $sev = if ($rounded) { 'warn' } else { 'info' }
            Add-Finding $rel $ln 'side-tab' $sev "Accent bar down one side ($sd)$(if ($rounded) {' of a rounded box'}). The universal generated 'callout/active row' look. Use a full border, a background tint, or a leading icon/label." $sel
        }
        if ($props.ContainsKey('box-shadow') -and ($props.ContainsKey('border') -or $props.ContainsKey('border-width'))) {
            $bw = if ($props.ContainsKey('border')) { $props['border'].resolved } else { $props['border-width'].resolved }
            $shNums = @(([regex]::Replace($props['box-shadow'].resolved, $ColorRx, '')).Trim() -split '\s+' | ForEach-Object { Get-Px $_ } | Where-Object { $_ -ne $null })
            if ($bw -match '^1px' -and $shNums.Count -ge 3 -and $shNums[2] -ge 24) {
                Add-Finding $rel $props['box-shadow'].line 'thin-border-wide-shadow' 'info' "Hairline border plus wide diffuse shadow. On one floating panel it earns both; on every card it is a default nobody chose. Commit to a defined edge or a soft elevation." $sel
            }
        }
        $kicker = $false
        if ($props.ContainsKey('letter-spacing') -and $props.ContainsKey('text-transform') -and $props['text-transform'].resolved -eq 'uppercase') {
            $ls = $props['letter-spacing'].resolved; $fs = if ($props.ContainsKey('font-size')) { Get-Px $props['font-size'].resolved } else { $null }
            $wide = ($ls -match '^([0-9.]+)em$' -and [double]$Matches[1] -ge 0.1) -or ($ls -match '^([0-9.]+)px$' -and [double]$Matches[1] -ge 2)
            if ($wide -and $fs -and $fs -le 15) {
                $kicker = $true
                Add-Finding $rel $props['letter-spacing'].line 'kicker-label' 'warn' "Tiny tracked uppercase label ('$sel'). If it sits directly above a heading it is the eyebrow/kicker tell, banned outright: delete it and let the heading carry the weight. Legit as a HUD stat caption next to its value." $sel
            }
        }
        if (-not $kicker -and $sel -match '\.(eyebrow|kicker|overline|pretitle|pre-title)\b') {
            Add-Finding $rel $b.line 'kicker-label' 'warn' "Selector named like an eyebrow/kicker. A label above a heading is the eyebrow tell: delete it and let the heading speak." $sel
        }
        if ($props.ContainsKey('letter-spacing') -and -not ($props.ContainsKey('text-transform') -and $props['text-transform'].resolved -eq 'uppercase')) {
            $ls = $props['letter-spacing'].resolved
            if (($ls -match '^([0-9.]+)em$' -and [double]$Matches[1] -gt 0.05)) {
                Add-Finding $rel $props['letter-spacing'].line 'wide-tracking' 'info' "letter-spacing $ls on mixed-case text slows reading. Reserve wide tracking for short uppercase labels." $sel
            }
        }
        # nested-card heuristic: ".card .card" in one selector, or a card-ish block nested in a card-ish block
        $cardRx = '\.(card|tile)s?\b'
        $nestedInCard = $false
        if ($sel -match $cardRx) { $anc = $b.parent; while ($anc) { if ($anc.selector -match $cardRx) { $nestedInCard = $true; break }; $anc = $anc.parent } }
        if ($nestedInCard -or $sel -match '\.(card|tile)\b[^,{]*\s+[>]?\s*\.(card|tile)\b') {
            Add-Finding $rel $b.line 'nested-cards' 'info' "Card inside card ('$sel'). Nested containers stack visual noise; flatten with spacing, type and dividers." $sel
        }
        $b | Add-Member -NotePropertyName p -NotePropertyValue $props -Force
    }

    # ---- pointer-events / scrollbar-width rules, recorded project-wide for the Razor and scroll passes
    foreach ($b in $parsed.blocks) {
        if (-not ($b.PSObject.Properties.Name -contains 'p')) { continue }
        $hasPe = $b.p.ContainsKey('pointer-events'); $hasSb = $b.p.ContainsKey('scrollbar-width')
        if (-not ($hasPe -or $hasSb)) { continue }
        foreach ($full in (Get-FullSelectors $b)) {
            $cmp = Get-LastCompound $full
            if (-not $cmp) { continue }
            if ($hasPe) {
                $v = $b.p['pointer-events'].resolved.Trim().ToLowerInvariant()
                $state = @($cmp.pseudo | Where-Object { $_ -match '^(hover|active|focus|focus-within|checked|intro|outro)$' }).Count -gt 0
                $Proj.peRules.Add([pscustomobject]@{ value = $v; cmp = $cmp; state = $state; file = $rel; line = $b.p['pointer-events'].line; selector = $full })
            }
            if ($hasSb) {
                $v = $b.p['scrollbar-width'].resolved.Trim().ToLowerInvariant()
                $Proj.sbRules.Add([pscustomobject]@{ on = ($v -ne 'none' -and $v -notmatch '^0(px)?$'); cmp = $cmp; file = $rel })
            }
        }
    }

    # ---- scroll containers: collected now, judged after every stylesheet is read
    $fileHasNoShrink = $text -match 'flex-shrink\s*:\s*0\b|flex\s*:\s*(none|0\s+0)\b'
    foreach ($b in $parsed.blocks) {
        if (-not ($b.PSObject.Properties.Name -contains 'p')) { continue }
        $p = $b.p
        $ov = if ($p.ContainsKey('overflow')) { $p['overflow'].resolved } else { '' }
        $ox = if ($p.ContainsKey('overflow-x')) { $p['overflow-x'].resolved } else { $ov }
        $oy = if ($p.ContainsKey('overflow-y')) { $p['overflow-y'].resolved } else { $ov }
        $sx = $ox -match '^(scroll|auto)$'; $sy = $oy -match '^(scroll|auto)$'
        if (-not ($sx -or $sy)) { continue }
        $line = if ($p.ContainsKey('overflow-y') -and $sy) { $p['overflow-y'].line } elseif ($p.ContainsKey('overflow-x') -and $sx) { $p['overflow-x'].line } else { $p['overflow'].line }

        $chain = @(); $a = $b; while ($a -and $a.selector -ne '<top>') { $chain += $a; $a = $a.parent }
        $desc = @($parsed.blocks | Where-Object { $x = $_.parent; $hit = $false; while ($x) { if ([object]::ReferenceEquals($x, $b)) { $hit = $true; break }; $x = $x.parent }; $hit })
        $hasP = { param($blk, $name, $rx) ($blk.PSObject.Properties.Name -contains 'p') -and $blk.p.ContainsKey($name) -and $blk.p[$name].resolved -match $rx }

        $peChain = @($chain | Where-Object { & $hasP $_ 'pointer-events' '^\s*all' }).Count -gt 0
        if (-not $peChain) {
            # class-toggled variants of the container or an ancestor (Scoreboard.visible, Menu.open .list)
            $peFulls = @($parsed.blocks | Where-Object { & $hasP $_ 'pointer-events' '^\s*all' } | ForEach-Object { Get-FullSelectors $_ })
            $chainFulls = @($chain | ForEach-Object { Get-FullSelectors $_ })
            foreach ($rf in $peFulls) { foreach ($cf in $chainFulls) { if (Test-SelectorVariant $rf $cf) { $peChain = $true; break } }; if ($peChain) { break } }
        }
        $peDesc = @($desc | Where-Object { & $hasP $_ 'pointer-events' '^\s*all' }).Count -gt 0
        $sbChain = @($chain | Where-Object { & $hasP $_ 'scrollbar-width' '^(?!\s*(none|0(px)?)\s*$)' }).Count -gt 0
        $shrinkDesc = @($desc | Where-Object { (& $hasP $_ 'flex-shrink' '^\s*0\s*$') -or (& $hasP $_ 'flex' '^\s*(none|0\s+0)') }).Count -gt 0

        $dir = if ($p.ContainsKey('flex-direction')) { $p['flex-direction'].resolved } else { 'row' }
        $wrap = ($p.ContainsKey('flex-wrap') -and $p['flex-wrap'].resolved -match '^wrap') -or ($p.ContainsKey('flex-flow') -and $p['flex-flow'].resolved -match '\bwrap\b')
        $grid = $p.ContainsKey('display') -and $p['display'].resolved -match 'grid'
        $mainAxis = (($dir -match '^column') -and $sy) -or (($dir -match '^row') -and $sx)

        $Proj.scrollCandidates.Add([pscustomobject]@{
                rel = $rel; full = $file; line = $line; selector = $b.selector; fulls = (Get-FullSelectors $b)
                peLocal = ($peChain -or $peDesc); sbLocal = $sbChain
                shrinkRisk = ($mainAxis -and -not $wrap -and -not $grid -and -not $shrinkDesc); fileHasNoShrink = $fileHasNoShrink
                axis = $(if ($sy -and $sx) { 'both' } elseif ($sy) { 'y' } else { 'x' }); dir = $dir
            })
    }
}

# ---------------------------------------------------------------- C# helpers
function Get-MethodBody([string] $text, [string] $pattern) {
    $bodies = @()
    foreach ($m in [regex]::Matches($text, $pattern)) {
        # Block bodies only: the next non-whitespace character must be '{' (expression bodies are handled separately).
        $i = $m.Index + $m.Length
        while ($i -lt $text.Length -and [char]::IsWhiteSpace($text[$i])) { $i++ }
        if ($i -ge $text.Length -or $text[$i] -ne '{') { continue }
        $depth = 0; $j = $i
        for (; $j -lt $text.Length; $j++) {
            if ($text[$j] -eq '{') { $depth++ } elseif ($text[$j] -eq '}') { $depth--; if ($depth -eq 0) { break } }
        }
        $bodies += [pscustomobject]@{ body = $text.Substring($i, [Math]::Max(0, $j - $i + 1)); index = $m.Index }
    }
    return , $bodies
}
function Get-LineAt([string] $text, [int] $idx) { return ($text.Substring(0, [Math]::Min($idx, $text.Length)) -split "`n").Count }

function Get-PerFrameToken([string] $expr) {
    # Unquantised clocks / randomness. (int)Time.Now, Time.Now.FloorToInt() / CeilToInt() tick at most once a second: fine.
    $e = [regex]::Replace($expr, '\(\s*int\s*\)\s*\(?\s*(Real)?Time\.Now|(Real)?Time\.Now\s*\.\s*(Ceil|Floor|Round)ToInt\s*\(\s*\)|Math\w*\.(Floor|Ceiling|Round)\s*\(\s*(Real)?Time\.Now[^)]*\)', 'Q')
    $m = [regex]::Match($e, '\b(RealTime\.Now|Time\.Now|Time\.Delta|RealTime\.Delta|DateTime\.Now|Random\.|Game\.Random|Guid\.NewGuid)')
    if ($m.Success) { return $m.Groups[1].Value } else { return $null }
}

function Test-CSharp([string] $text, [string] $rel, [int] $lineOffset = 0, [string] $mouseSev = $null) {
    $text = [regex]::Replace($text, '/\*[\s\S]*?\*/', { param($m) ($m.Value -replace '[^\n]', '') })
    $text = [regex]::Replace($text, '(?m)//.*$', '')
    $text = [regex]::Replace($text, '@\*[\s\S]*?\*@', { param($m) ($m.Value -replace '[^\n]', '') })
    foreach ($mb in (Get-MethodBody $text 'override\s+int\s+BuildHash\s*\(\s*\)')) {
        $tok = Get-PerFrameToken $mb.body
        if ($tok) {
            Add-Finding $rel ((Get-LineAt $text $mb.index) + $lineOffset) 'buildhash-every-frame' 'warn' "BuildHash includes $tok, which changes every frame, so the Razor tree rebuilds every frame. Hash what is displayed, or a quantised clock ((int)Time.Now / Time.Now.FloorToInt() for once a second)." 'BuildHash'
        }
    }
    foreach ($m in [regex]::Matches($text, 'override\s+int\s+BuildHash\s*\(\s*\)\s*=>([^;]+);')) {
        $tok = Get-PerFrameToken $m.Groups[1].Value
        if ($tok) {
            Add-Finding $rel ((Get-LineAt $text $m.Index) + $lineOffset) 'buildhash-every-frame' 'warn' "BuildHash includes $tok, which changes every frame, so the Razor tree rebuilds every frame. Hash what is displayed, or a quantised clock ((int)Time.Now / Time.Now.FloorToInt())." $m.Value
        }
    }
    # Mouse-bound actions polled from UI code. With the cursor visible, InputContext.OnMouseButton only
    # forwards a mouse PRESS to the game when the hovered panel lacks pointer-events: all (or has
    # ButtonInput = Game); releases always go through. So over this panel, Pressed/Down never fire.
    if ($mouseSev) { foreach ($m in [regex]::Matches($text, '(?i)Input\.(Pressed|Down|Released)\s*\(\s*"(attack1|attack2)"|Input\.Keyboard\.(Pressed|Down|Released)\s*\(\s*"(mouse1|mouse2|mouse3|mouse4|mouse5)"')) {
        Add-Finding $rel ((Get-LineAt $text $m.Index) + $lineOffset) 'mouse-action-in-ui' $mouseSev "UI code polls a mouse-bound action ($($m.Value)). While the cursor is visible, a mouse PRESS reaches the game only if the panel under the cursor lacks pointer-events: all (or sets ButtonInput = PanelInputType.Game). Over this panel, Pressed/Down never fire, but Released still does (a release with no press). Keyboard binds are unaffected. Use panel events (onclick, onmousedown, OnMouseDown(MousePanelEvent e)) for clicks on UI.$(if ($mouseSev -eq 'info') { ' (This component''s stylesheet does not set pointer-events: all, so it is fine while the cursor stays hidden; it breaks if the panel ever shows the cursor.)' })" $m.Value
    } }
    foreach ($mb in (Get-MethodBody $text 'override\s+void\s+(OnUpdate|Tick|OnFixedUpdate|OnPreRender)\s*\(\s*\)')) {
        if ($mb.body -match '\bStateHasChanged\s*\(') {
            Add-Finding $rel ((Get-LineAt $text $mb.index) + $lineOffset) 'statehaschanged-every-frame' 'warn' "StateHasChanged() called from a per-frame method: the Razor tree rebuilds every frame. Put the displayed values in BuildHash, or call StateHasChanged only when the value actually changes." 'StateHasChanged'
        }
        if ($mb.body -match '\bnew\s+List<|\.ToList\(\)|\.ToArray\(\)|string\.Format\(|\$"') {
            Add-Finding $rel ((Get-LineAt $text $mb.index) + $lineOffset) 'per-frame-allocation' 'info' "Allocation in a per-frame UI method ($($Matches[0].Trim())). Garbage every frame shows up as GC hitches; cache, or only rebuild strings when the value changes." 'per-frame'
        }
    }
}

# ---------------------------------------------------------------- Razor
function Test-RazorFile([string] $file, [string] $rel, $allScssText) {
    $text = [IO.File]::ReadAllText($file)
    $codeIdx = [regex]::Match($text, '(?m)^\s*@code\s*\{')
    $markup = if ($codeIdx.Success) { $text.Substring(0, $codeIdx.Index) } else { $text }
    $code = if ($codeIdx.Success) { $text.Substring($codeIdx.Index) } else { '' }

    $partial = "$file.cs"
    $partialText = if (Test-Path -LiteralPath $partial) { [IO.File]::ReadAllText($partial) } else { '' }
    $allCode = $code + "`n" + $partialText
    $codeLine = if ($codeIdx.Success) { (Get-LineAt $text $codeIdx.Index) - 1 } else { 0 }
    $side = "$file.scss"; $sideAll = (Test-Path -LiteralPath $side) -and ([IO.File]::ReadAllText($side) -match 'pointer-events\s*:\s*all')
    $mouseSev = if ($sideAll) { 'warn' } else { 'info' }
    Test-CSharp $code $rel $codeLine $mouseSev
    if ($partialText) { Test-CSharp $partialText "$rel.cs" 0 $mouseSev }

    $isPanelComponent = ($text -match '@inherits\s+PanelComponent') -or ($partialText -match ':\s*PanelComponent\b')
    $dynamic = [regex]::Matches($markup, '@(?!using\b|inherits\b|namespace\b|attribute\b|implements\b|page\b|inject\b|code\b|ref\b|key\b|on\w+|bind)[A-Za-z_(]').Count
    if ($isPanelComponent -and $dynamic -gt 0 -and $allCode -notmatch '\bBuildHash\b' -and $allCode -notmatch '\bStateHasChanged\b') {
        Add-Finding $rel 1 'stale-razor-tree' 'warn' "PanelComponent renders $dynamic dynamic expression(s) but has no BuildHash override and never calls StateHasChanged. A PanelComponent's tree only rebuilds when BuildHash changes (or StateHasChanged / a bind fires), so health, ammo, timers and lists can freeze on their first value. Override BuildHash => HashCode.Combine(the values shown)." ''
    }

    $lines = $markup -split "`n"
    $emojiRx = '\uD83C[\uDF00-\uDFFF]|\uD83D[\uDC00-\uDEFF]|\uD83E[\uDD00-\uDEFF]|[\u2600-\u27BF]'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]; $ln = $i + 1
        if ($l -match $emojiRx) {
            Add-Finding $rel $ln 'emoji-icon' 'warn' "Emoji in markup. A proud s&box tradition (early tutorials were full of them, and Garry has never met a UI that couldn't use one more), but they render in Twemoji's style, not your game's, and read as placeholder. Use authored icons in one consistent style, or an icon font if nothing better exists yet." $l
        }
        if ($l -match '\bstyle\s*=\s*"([^"]*)"' -and $Matches[1] -notmatch '@' -and $Matches[1] -match ':') {
            Add-Finding $rel $ln 'inline-style' 'info' "Static inline style attribute. Bypasses the stylesheet and its variables; move to the .razor.scss. (Dynamic inline styles like style=""width: @(Health)%"" are fine.)" $l
        }
        if ($l -match '<(img|image)\b[^>]*\bsrc\s*=\s*"\s*"') {
            Add-Finding $rel $ln 'broken-image' 'error' "Image with empty src ships as an empty box." $l
        }
        foreach ($m in [regex]::Matches($l, '>([^<>@{}]{3,})<')) {
            $t = $m.Groups[1].Value
            if ($t -match "(?i)\b($Buzzwords)\b") { Add-Finding $rel $ln 'marketing-buzzword' 'warn' "Buzzword '$($Matches[1])' in UI copy. Say what the button or mode literally does, in the game's own language." $t }
            if ($t -match '(?i)\btheat(er|re)\b') { Add-Finding $rel $ln 'theater-slop-phrase' 'warn' "'theater' framing is a generated-copy tic. Say plainly what it does." $t }
            if ($t -match '(?i)lorem ipsum|placeholder|todo|tbd|sample text') { Add-Finding $rel $ln 'placeholder-copy' 'warn' "Placeholder copy shipped in UI." $t }
            if ($t -match '^\s*0[1-9]\s*$|^\s*0[1-9]\s*[./\u2014-]') { Add-Finding $rel $ln 'numbered-section-labels' 'info' "'01 / 02' numbering. Only keep it if the order is information the player needs (steps of a tutorial)." $t }
        }
    }
    $emCount = ([regex]::Matches($markup, '\u2014|&mdash;')).Count
    if ($emCount -ge 6) { Add-Finding $rel 1 'em-dash-overuse' 'info' "$emCount em-dashes in UI copy: an AI cadence tell. Prefer commas, colons, periods." '' }

    # ---- interactive elements without pointer-events: all on themselves or an ancestor.
    # pointer-events defaults to none and inherits; the Button control's built-in sheet only sets
    # cursor: pointer. Hit testing (PanelInput) skips panels whose pointer-events is none.
    $compName = [IO.Path]::GetFileNameWithoutExtension($file).ToLowerInvariant()
    $els = Read-RazorElements ([regex]::Replace($markup, '@\*[\s\S]*?\*@', { param($m) ($m.Value -replace '[^\n]', ' ') }))
    $mouseEvt = '(?i)(?<![\w-])@?on(click|mousedown|mouseup|mouseover|mouseout|mouseenter|mouseleave|mousemove|doubleclick|rightclick|middleclick|mousewheel)\s*='
    $usable = @($Proj.peRules | Where-Object { $_.value -eq 'all' -and -not $_.state })
    $stateOnly = @($Proj.peRules | Where-Object { $_.value -eq 'all' -and $_.state })
    $blockers = @($Proj.peRules | Where-Object { $_.value -eq 'none' -and -not $_.state })
    foreach ($el in $els) {
        $cls = Get-StaticClasses $el.attrs
        $hasEvt = $el.attrs -match $mouseEvt
        $isButton = $el.name -eq 'button' -or ($cls -contains 'button') -or ($cls -contains 'btn')
        if (-not ($hasEvt -or $isButton)) { continue }
        if ($el.attrs -match 'pointer-events\s*:\s*all') { continue }

        $covered = $false; $stateHit = $null; $node = $el; $self = $true
        while ($node) {
            $ncls = Get-StaticClasses $node.attrs
            $nid = if ($node.attrs -match '\bid\s*=\s*"([\w-]+)"') { $Matches[1].ToLowerInvariant() } else { $null }
            $names = @($node.name); if ($node.name -eq 'root') { $names += $compName }
            $dyn = ($node.name -eq 'root') -or ($node.attrs -match '\bclass\s*=\s*"[^"]*@')
            if ($node.attrs -match 'pointer-events\s*:\s*all') { $covered = $true; break }
            # an explicit 'none' on the element itself beats an inherited 'all'
            if ($self -and @($blockers | Where-Object { Test-CompoundMatch $_.cmp $names $ncls $nid $self $false }).Count -gt 0 -and -not @($usable | Where-Object { Test-CompoundMatch $_.cmp $names $ncls $nid $self $dyn }).Count) { break }
            if (@($usable | Where-Object { Test-CompoundMatch $_.cmp $names $ncls $nid $self $dyn }).Count -gt 0) { $covered = $true; break }
            if (-not $stateHit) { $stateHit = @($stateOnly | Where-Object { Test-CompoundMatch $_.cmp $names $ncls $nid $self $false }) | Select-Object -First 1 }
            $node = $node.parent; $self = $false
        }
        # Events bubble (Panel.DispatchEventImmediate -> Parent), so a handler also fires when a child that
        # takes pointer events is clicked.
        if (-not $covered) {
            foreach ($d in $els) {
                $x = $d.parent; $under = $false
                while ($x) { if ([object]::ReferenceEquals($x, $el)) { $under = $true; break }; $x = $x.parent }
                if (-not $under) { continue }
                if ($d.attrs -match 'pointer-events\s*:\s*all') { $covered = $true; break }
                $dcls = Get-StaticClasses $d.attrs
                $did = if ($d.attrs -match '\bid\s*=\s*"([\w-]+)"') { $Matches[1].ToLowerInvariant() } else { $null }
                $ddyn = $d.attrs -match '\bclass\s*=\s*"[^"]*@'
                if (@($usable | Where-Object { -not $_.cmp.global -and (Test-CompoundMatch $_.cmp @($d.name) $dcls $did $true $ddyn) }).Count -gt 0) { $covered = $true; break }
            }
        }
        if ($covered) { continue }

        $what = if ($hasEvt) { "has $([regex]::Match($el.attrs, $mouseEvt).Value.TrimEnd('=').Trim()) handler" } else { "is a button" }
        $snip = ($el.attrs -replace '\s+', ' '); if ($snip.Length -gt 120) { $snip = $snip.Substring(0, 117) + '...' }
        if ($stateHit) {
            Add-Finding $rel $el.line 'pointer-events-state-only' 'error' "<$($el.name)> $what, but pointer-events: all is only set under a state selector ($($stateHit.selector) in $($stateHit.file):$($stateHit.line)). :hover/:active can never apply to a panel that does not already take pointer events, so it stays dead. Set pointer-events: all on the base rule." $snip
        }
        elseif ($usable.Count -eq 0) {
            Add-Finding $rel $el.line 'no-pointer-events' 'error' "<$($el.name)> $what, but no stylesheet in the project sets pointer-events: all. It defaults to none (and the Button control's built-in style only sets cursor: pointer), so clicks, hover and the wheel never reach it, and the cursor never frees. Add pointer-events: all to the interactive root (menus) or to the controls (HUD)." $snip
        }
        elseif ($isPanelComponent) {
            Add-Finding $rel $el.line 'no-pointer-events' 'warn' "<$($el.name)> $what, but no rule gives it or any ancestor in this PanelComponent pointer-events: all (default none, inherited). A PanelComponent's only parents are other PanelComponents up the GameObject tree and the screen root, so unless one of those sets it, it gets no clicks or hover. Verify with ui_hit_test on its centre." $snip
        }
        else {
            Add-Finding $rel $el.line 'no-pointer-events' 'info' "<$($el.name)> $what, and nothing in this component gives it pointer-events: all. As a child panel it inherits from wherever it is placed, so it works only if every place that renders it sets pointer-events: all above it. Verify with ui_hit_test, or set it on the control itself so it doesn't depend on the parent." $snip
        }
    }
}

# ---------------------------------------------------------------- run
$files = @()
foreach ($p in $Path) {
    if (-not (Test-Path -LiteralPath $p)) { Write-Error "Path not found: $p"; exit 1 }
    $item = Get-Item -LiteralPath $p
    if ($item.PSIsContainer) {
        $files += Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Include *.scss, *.razor, *.cs |
            Where-Object { $_.FullName -notmatch '[\\/](obj|bin|\.git|\.vs|node_modules|\.sbox)[\\/]' }
    }
    else { $files += $item }
}
$root = (Resolve-Path -LiteralPath $Path[0]).Path
if (-not (Test-Path -LiteralPath $root -PathType Container)) { $root = Split-Path $root -Parent }
function Get-Rel($f) { $r = $f; if ($f.StartsWith($root)) { $r = $f.Substring($root.Length).TrimStart('\', '/') }; return $r }

# SCSS first so project tallies (pointer-events, fonts) exist for the Razor pass.
$scss = @($files | Where-Object { $_.Extension -eq '.scss' })
$razor = @($files | Where-Object { $_.Extension -eq '.razor' })
$cs = @($files | Where-Object { $_.Extension -eq '.cs' -and $_.Name -notmatch '\.razor\.cs$' })

foreach ($f in $scss) { $Proj.scssFiles++; Test-ScssFile $f.FullName (Get-Rel $f.FullName) }

# ---- scroll containers (needs every stylesheet's pointer-events / scrollbar-width rules)
$globalSb = @($Proj.sbRules | Where-Object { $_.on -and ($_.cmp.tag -in @('rootpanel', 'root', '*')) }).Count -gt 0
foreach ($sc in $Proj.scrollCandidates) {
    $cmps = @($sc.fulls | ForEach-Object { Get-LastCompound $_ } | Where-Object { $_ })
    # Another component's sidecar only styles that component's subtree, so only shared sheets count here.
    $shared = { param($r) $r.file -eq $sc.rel -or $r.file -notmatch '\.(razor|cs)\.scss$' }
    $sameAs = { param($rules) @($rules | Where-Object { $r = $_; (& $shared $r) -and @($cmps | Where-Object { $_.text -eq $r.cmp.text }).Count -gt 0 }).Count -gt 0 }
    $peElsewhere = & $sameAs @($Proj.peRules | Where-Object { $_.value -eq 'all' -and -not $_.state })
    $sbElsewhere = & $sameAs @($Proj.sbRules | Where-Object { $_.on })

    if (-not $sc.peLocal -and -not $peElsewhere) {
        # Only a top-level PanelComponent's own sheet sees the whole ancestor chain; anything else can inherit from elsewhere.
        $razorPath = $sc.full -replace '\.scss$', ''
        $topLevel = ($razorPath -match '\.razor$') -and (Test-Path -LiteralPath $razorPath) -and ([IO.File]::ReadAllText($razorPath) -match '@inherits\s+PanelComponent')
        $sev = if ($topLevel) { 'warn' } else { 'info' }
        $tail = if ($topLevel) { 'Unless a PanelComponent further up the GameObject tree sets it, the list cannot be scrolled.' } else { 'This sheet can inherit pointer-events from wherever its panels are placed; verify by hovering the list in play (ui_hit_test: the hit under the cursor must show PointerEvents All).' }
        Add-Finding $sc.rel $sc.line 'scroll-no-pointer-events' $sev "Scroll container '$($sc.selector)' (overflow-$($sc.axis)) with no pointer-events: all on it, its ancestors or its children in this file. The wheel is only routed to UI when the panel under the cursor takes pointer events; otherwise it goes to the game (weapon switch), and the scrollbar can't be grabbed. $tail" $sc.selector
    }
    if (-not $sc.sbLocal -and -not $sbElsewhere -and -not $globalSb) {
        Add-Finding $sc.rel $sc.line 'scroll-no-scrollbar' 'info' "Scroll container '$($sc.selector)' never sets scrollbar-width. It defaults to 0 in s&box, so no scrollbar is drawn: nothing tells the player there is more below, and there is nothing to drag. Add scrollbar-width: thin / auto / 6px (it inherits, so once on a menu root covers its lists), and scrollbar-color. Skip for feeds that are meant to look endless (chat, kill feed)." $sc.selector
    }
    if ($sc.shrinkRisk) {
        $sev = if ($sc.fileHasNoShrink) { 'info' } else { 'warn' }
        $extra = if ($sc.fileHasNoShrink) { ' This file sets flex-shrink: 0 somewhere, but not on a rule nested under this container; check it reaches the items.' } else { '' }
        Add-Finding $sc.rel $sc.line 'scroll-children-shrink' $sev "Scroll container '$($sc.selector)' scrolls along its main axis ($($sc.dir), overflow-$($sc.axis)), but nothing gives its children flex-shrink: 0. s&box defaults flex-shrink to 1 and min-width/min-height to 0 (the web uses min-size auto), so the items squash to fit and nothing ever overflows: the scroll does nothing. Give the items flex-shrink: 0 (or a min-height).$extra" $sc.selector
    }
}
foreach ($f in $razor) { $Proj.razorFiles++; Test-RazorFile $f.FullName (Get-Rel $f.FullName) $null }
foreach ($f in $cs) {
    $t = [IO.File]::ReadAllText($f.FullName)
    if ($t -match ':\s*(Panel|PanelComponent|RootPanel|WorldPanel|Label|Button)\b|Sandbox\.UI') {
        $Proj.csFiles++
        # mouse-action-in-ui only applies to actual panels; severity depends on whether the panel takes the mouse
        $isPanel = $t -match 'class\s+\w+\s*:\s*(Panel|PanelComponent|RootPanel|WorldPanel)\b'
        $sideScss = [IO.Path]::ChangeExtension($f.FullName, '.scss')
        if (-not (Test-Path -LiteralPath $sideScss)) { $sideScss = "$($f.FullName).scss" }
        $sev = $null
        if ($isPanel) {
            $sev = 'info'
            if ((Test-Path -LiteralPath $sideScss) -and ([IO.File]::ReadAllText($sideScss) -match 'pointer-events\s*:\s*all')) { $sev = 'warn' }
        }
        Test-CSharp $t (Get-Rel $f.FullName) 0 $sev
    }
}

# ---------------------------------------------------------------- project-level
$fontFiles = @()
$projRoot = $root
foreach ($probe in @($root, (Split-Path $root -Parent), (Split-Path (Split-Path $root -Parent) -Parent))) {
    if ($probe -and (Get-ChildItem -LiteralPath $probe -Filter *.sbproj -File -ErrorAction SilentlyContinue)) { $projRoot = $probe; break }
}
$fontFiles = @(Get-ChildItem -LiteralPath $projRoot -Recurse -File -Include *.ttf, *.otf -ErrorAction SilentlyContinue | ForEach-Object { ($_.BaseName -replace '[-_ ]', '').ToLowerInvariant() })

if ($Proj.scssFiles -gt 0) {
    $used = @($Proj.fonts.Keys)
    if ($used.Count -eq 0) {
        Add-Finding '(project)' 0 'overused-font' 'warn' "No font-family anywhere: every label falls back to the engine default (Roboto, from core rootpanel.scss) at the default 13px. This is the unmistakable 'stock s&box UI' look. Choose display and text faces that fit the game and ship them in the project." ''
    }
    else {
        $custom = @($used | Where-Object { $DefaultTrio -notcontains $_ -and $_ -notmatch '^material ' -and $_ -ne 'twemoji mozilla' -and $_ -notmatch '^roboto (mono|condensed)$' })
        $trioUsed = @($used | Where-Object { $DefaultTrio -contains $_ })
        if ($custom.Count -eq 0 -and $trioUsed.Count -gt 0) {
            Add-Finding '(project)' 0 'overused-font' 'warn' "Only engine-bundled faces ($($trioUsed -join ', ')). Roboto, Poppins and Inter ship with s&box and are on nearly every s&box game and editor tool, so the UI reads as a template. Pick faces with character from the game's world; keep Roboto Mono only for numbers/data if wanted." ($trioUsed -join ', ')
        }
        if ($used -contains 'poppins') {
            $n = @($Proj.fonts['poppins']).Count
            Add-Finding '(project)' 0 'poppins' 'warn' "Poppins ($n declaration(s)). The unofficial font of early s&box: every 2021 tutorial, half the dev streams, and a good share of the game menus that copied them. The community will clock it from across the room. If the game's world really is round geometric friendliness, keep it on purpose; otherwise pick a face that sounds like your game." (($Proj.fonts['poppins'] | Select-Object -First 3) -join ', ')
        }
        foreach ($fnt in $used) {
            if ($OtherOverused -contains $fnt) { Add-Finding '(project)' 0 'overused-font' 'info' "'$fnt' is one of the faces generated UIs converge on. Fine if chosen; check it was." $fnt }
            if ($EngineFonts -contains $fnt -or $fnt -match '^\$') { continue }
            $key = ($fnt -replace '[-_ ]', '')
            $where = ($Proj.fonts[$fnt] | Select-Object -First 1)
            if (@('monospace', 'sans-serif', 'serif', 'system-ui', 'cursive', 'fantasy', 'ui-monospace', 'ui-sans-serif', 'arial', 'helvetica', 'consolas', 'courier new', 'segoe ui', 'times new roman', 'verdana', 'tahoma') -contains $fnt) {
                Add-Finding $where.Split(':')[0] ([int]($where.Split(':')[-1])) 'system-font' 'info' "font-family '$fnt' is a web generic or OS font. It works: s&box maps generics to Windows fonts (sans-serif->Arial, monospace->Consolas, serif->Times New Roman, fantasy->Impact) and uses installed system fonts. But it depends on each player's machine (Linux/Steam Deck may not have it; the engine logs `FontManager: Font '...' not found` and substitutes), and the face is an OS default rather than a choice. Ship the face in the project, or use Roboto Mono for monospace." $fnt
                continue
            }
            if (-not ($fontFiles | Where-Object { $_ -like "$key*" })) {
                Add-Finding $where.Split(':')[0] ([int]($where.Split(':')[-1])) 'font-missing' 'warn' "font-family '$fnt' is neither engine-bundled nor a .ttf/.otf in the project. If it is an installed system font it renders on this machine only; otherwise the engine logs `FontManager: Font '$fnt' not found` and substitutes a default face, so the screen differs from the stylesheet. Ship the font file in the project (e.g. Assets/fonts/) or fix the name." $fnt
            }
        }
    }
    if ($Proj.literalColorDecls -ge 25 -and $Proj.varColorDecls -lt ($Proj.literalColorDecls / 4)) {
        Add-Finding '(project)' 0 'hardcoded-colors' 'warn' "$($Proj.literalColorDecls) colour declarations use literal values vs $($Proj.varColorDecls) using `$variables; $($Proj.colors.Count) distinct hex colours. No token system: put the palette in a shared _theme.scss and @import it." ''
    }
    elseif ($Proj.colors.Count -ge 30) {
        Add-Finding '(project)' 0 'color-drift' 'info' "$($Proj.colors.Count) distinct hex colours across the stylesheets. Check for near-duplicates that should be one token." ''
    }
    if ($Proj.spacingCount -ge 15) {
        $top = $Proj.spacing.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 2
        $share = (($top | Measure-Object Value -Sum).Sum) / $Proj.spacingCount
        if ($share -ge 0.8) {
            Add-Finding '(project)' 0 'monotonous-spacing' 'info' "$([Math]::Round($share*100))% of $($Proj.spacingCount) spacing values are $((($top | ForEach-Object { $_.Key }) -join ' / ')). Same gap everywhere = no grouping. Tight inside groups, generous between them." ''
        }
    }
    if ($Proj.weakEase -gt 0) {
        $sizes = @($Proj.fontSizes.Keys | Sort-Object)
        $maxStep = 0; for ($i = 1; $i -lt $sizes.Count; $i++) { $r = $sizes[$i] / $sizes[$i - 1]; if ($r -gt $maxStep) { $maxStep = $r } }
        if (($sizes[-1] / $sizes[0]) -lt 1.6) {
            Add-Finding '(project)' 0 'flat-type-hierarchy' 'info' "Font sizes span only $($sizes[0])px-$($sizes[-1])px. Headings, values and captions need visibly different steps (>=1.25x between roles)." ($sizes -join ', ')
        }
    }
}

# ---------------------------------------------------------------- output
$sorted = $Findings | Sort-Object @{ e = { - $SevRank[$_.severity] } }, file, line
if ($Json) {
    [pscustomobject]@{
        scanned  = @{ scss = $Proj.scssFiles; razor = $Proj.razorFiles; csharp = $Proj.csFiles; root = $root }
        counts   = @{ error = @($sorted | Where-Object severity -eq 'error').Count; warn = @($sorted | Where-Object severity -eq 'warn').Count; info = @($sorted | Where-Object severity -eq 'info').Count }
        findings = @($sorted)
        note     = 'Static scan only. It cannot see layout, contrast, overflow or scale; verify on the live UI with sbox-cli ui_* tools.'
    } | ConvertTo-Json -Depth 5
}
else {
    "Scanned $($Proj.scssFiles) scss, $($Proj.razorFiles) razor, $($Proj.csFiles) UI C# file(s) under $root"
    if ($sorted.Count -eq 0) { "No findings. (Static scan only: layout, contrast, overflow and scaling still need the live check.)" }
    foreach ($g in ($sorted | Group-Object rule)) {
        ""
        "[$($g.Group[0].severity.ToUpper())] $($g.Name)  x$($g.Count)"
        "  $($g.Group[0].message)"
        foreach ($f in ($g.Group | Select-Object -First 12)) {
            $loc = if ($f.line -gt 0) { "$($f.file):$($f.line)" } else { $f.file }
            "    $loc  $($f.snippet)"
        }
        if ($g.Count -gt 12) { "    ... $($g.Count - 12) more" }
    }
}
if ($Findings.Count -gt 0) { exit 2 } else { exit 0 }
