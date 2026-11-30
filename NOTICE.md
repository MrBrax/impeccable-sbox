# Notice

impeccable-sbox is a derivative work of **Impeccable**, licensed under the Apache License 2.0
(see `LICENSE`).

**Original work:** Impeccable, https://github.com/pbakaus/impeccable
**Original license:** Apache License 2.0
**Copyright:** 2025 Paul Bakaus
**Based on:** Impeccable skill 4.12.0 (repository commit `89dd7ea16`)

## What was derived, and what changed

| File here | Derived from (Impeccable) | Changes |
|---|---|---|
| `sbox-ui-audit/reference/audit.md` | `skill/reference/audit.md`, `audit.native.md` | Dimensions rewritten for s&box game UI (Legibility & Access, Resolution & Layout replace web accessibility and responsive design); scoring bands, severity scale and report skeleton kept |
| `sbox-ui-audit/reference/slop-catalogue.md` | the detector's anti-pattern catalogue (`antipatterns.json`) and `craft-floor.md` | Each rule restated for s&box SCSS/Razor; s&box-specific tells added |
| `sbox-ui-audit/scripts/scan.ps1` | the rule set of `impeccable detect` | New implementation (PowerShell, static) of a subset of the rules, plus s&box engine-compatibility rules; no Impeccable code is included |
| `sbox-ui-audit/SKILL.md`, `reference/live-inspection.md` | `critique.md` (Assessment B), `SKILL.md` structure | Browser overlay replaced with the s&box editor's `ui_*` tools via sbox-cli |

`reference/sbox-scss.md`, `reference/razor.md` and `scripts/contrast.ps1` are original to this
project, written from the s&box engine source.

This project is not affiliated with or endorsed by Impeccable, Paul Bakaus, or Facepunch Studios.
"s&box" is a trademark of Facepunch Studios.
