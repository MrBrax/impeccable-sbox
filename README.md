# impeccable-sbox

An s&box port of [Impeccable](https://github.com/pbakaus/impeccable)'s `audit` command and its
anti-pattern ("slop") detector, for UI built with s&box Razor panels and SCSS.

```
sbox-ui-audit/
  SKILL.md                      entry point: ground truths + workflow
  reference/
    audit.md                    5 dimensions, scoring, report format
    slop-catalogue.md           every Impeccable rule mapped to s&box, plus s&box-only tells
    sbox-scss.md                the s&box style dialect: properties, units, defaults, fonts, easings
    razor.md                    Razor panel correctness, rebuild rules, interaction
    live-inspection.md          visual check through sbox-cli's ui_* editor tools
  scripts/
    scan.ps1                    static detector (.scss / .razor / UI .cs), pwsh 7 or Windows PowerShell 5.1
    contrast.ps1                WCAG ratio for pixels read with ui_pixels
```

## Install

Copy `sbox-ui-audit/` into a skills folder:

- this machine, all projects: `~/.claude/skills/sbox-ui-audit/`
- one game: `<project>/.claude/skills/sbox-ui-audit/`

Then ask for an audit of a UI folder, or run `/sbox-ui-audit audit code/UI`.

## Detector

```
pwsh -NoProfile -File sbox-ui-audit/scripts/scan.ps1 -Path <project or UI folder> [-Json] [-MinSeverity warn] [-Ignore rule,rule]
```

Exit 0 = no findings, 2 = findings. Severities: `error` (the engine will drop or break it), `warn`
(slop or a defect to verify), `info` (review prompt).

## License and attribution

Apache License 2.0, as the original. Derived from [Impeccable](https://github.com/pbakaus/impeccable)
by Paul Bakaus (Copyright 2025, Apache-2.0); `NOTICE.md` lists which files derive from which and what
changed. Keep `LICENSE` and `NOTICE.md` with any copy you redistribute (the skill folder carries its
own copies of both so it can be copied on its own). Not affiliated with Impeccable or Facepunch Studios.

## Engine facts

Engine facts were verified against the s&box engine source (`Sandbox.Engine/Systems/UI`, `Length.cs`,
`Easing.cs`, `game/core/styles`, `game/addons/tools/Code/Mcp/Ui.cs`) as of 2026-11-30. If the
engine adds a property, extend `$KnownProperties` in `scan.ps1` and the list in `reference/sbox-scss.md`.
