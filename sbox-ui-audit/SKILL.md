---
name: sbox-ui-audit
description: "Audit and slop-check s&box game UI built with Razor panels and SCSS: engine-compatibility errors that silently drop styles, AI-generated/template tells, legibility at game resolutions, Razor rebuild performance, theming, and a live visual check through the s&box editor (sbox-cli ui_* tools). Use when asked to audit, review, critique, polish or 'de-slop' an s&box HUD, menu, scoreboard, world panel, .razor or .razor.scss file, or when the folder has a .sbproj and the request is about UI quality."
argument-hint: "[audit|slop|scan] [target folder, .razor or .razor.scss]"
user-invocable: true
license: Apache-2.0 (derived from Impeccable by Paul Bakaus; see NOTICE.md)
---

# s&box UI audit and slop check

The s&box version of Impeccable's `audit` and detector. Web tooling does not apply: s&box UI is not a
browser. Razor builds a `Sandbox.UI.Panel` tree, a custom SCSS-like parser styles it, and a Yoga-style
flex/grid layout draws it through the game's renderer. The detector here is `scripts/scan.ps1`
(static) plus the editor's live `ui_*` MCP tools (visual). Both are required for a full audit.

Report, don't fix. An audit documents findings for later fix passes, unless the user asks you to fix.

## Ground truths (read before judging anything)

These are verified against the engine source and decide whether a finding is real:

1. **An unknown property drops the whole rule.** `StyleParser` throws `Unknown Property`, the sheet
   loader logs `Skipping malformed rule in <file>` and discards *every* declaration in that block.
   One `visibility: hidden` or `--token: x` silently un-styles a component. Highest-value check.
2. **No `@media`, `@supports`, `@font-face`, `@use`, `var()`, `!important`, `ch` units, `text-wrap`,
   `visibility`, `box-sizing`.** Responsive = a class set from C#. Tokens = SCSS `$variables`.
3. **`pointer-events` defaults to `none`.** Nothing gets hover, clicks or the wheel until a panel (or an
   ancestor; it inherits) sets `pointer-events: all`. Not even `<button>`: its built-in style is only
   `cursor: pointer`. Any visible screen root that wants mouse input frees the cursor from gameplay.
   Scroll containers also need `flex-shrink: 0` items and an explicit `scrollbar-width` (default 0).
4. **Defaults:** `display: flex`, `flex-direction: row` (not column like the web's block flow),
   `font-size: 13px`, font Roboto (engine `rootpanel.scss`), white text.
5. **ScreenPanel scales to a 1080px-tall canvas** (`AutoScreenScale`, `ConsistentHeight`). Layout px
   are 1080p px. At 720p they draw at 0.667x; layout width = 1080 x aspect (1440 at 4:3, 1728 at 16:10
   Steam Deck, 1920 at 16:9, 2520 at 21:9). Width is what changes between players, not height.
6. **Roboto, Poppins, Inter ship with the engine** and are on nearly every s&box game and tool. They are
   the s&box "default look", the equivalent of the web's Inter-everywhere. Poppins and emoji icons are
   community in-jokes from early s&box (see the catalogue's heritage note); Material Symbols is
   unoriginal but not slop, so it is never a deduction on its own.
7. **PanelComponent Razor trees rebuild only when `BuildHash()` changes**, `StateHasChanged()` is called,
   or a bind updates. Stale HUD values and rebuild-every-frame are the two Razor failure modes.

Full dialect reference: [reference/sbox-scss.md](reference/sbox-scss.md). Razor specifics:
[reference/razor.md](reference/razor.md).

## Workflow

1. **Resolve the target**: a folder (usually `code/UI` or `Code/UI`), or one `.razor` with its
   sidecar `.razor.scss`. Find the `.sbproj` to confirm it's an s&box project.
2. **Static scan.** Run the detector (Windows PowerShell 5.1 or pwsh 7 both work):
   ```
   pwsh -NoProfile -File <skill-dir>/scripts/scan.ps1 -Path <target> [-Json] [-MinSeverity warn]
   ```
   Exit 0 = nothing found, 2 = findings. `error` = engine will drop or break it; `warn` = slop or a real
   defect to verify; `info` = review prompt. **Open every finding in context before reporting it**;
   call out false positives. An empty result means "nothing static", never "clean": the scan can't
   see layout, contrast, overflow or scale.
3. **Live visual check** (required when an editor is available). Follow
   [reference/live-inspection.md](reference/live-inspection.md): attach with `sbox-cli`, check the
   console for dropped rules, `play_start`, dump the panel tree, screenshot each surface, force hover
   states, read text/background pixels for contrast, hit-test interactive controls, and read
   `ui_batch_stats`. If no editor is reachable, say so in the report and score from source only.
4. **Judge by eye.** Look at every screenshot against the slop catalogue
   ([reference/slop-catalogue.md](reference/slop-catalogue.md)) and the game's own art direction.
   Ask: could this HUD be pasted into an unrelated s&box game unchanged? If yes, that is the headline.
5. **Score and report** using [reference/audit.md](reference/audit.md): five dimensions, 0-4 each,
   P0-P3 findings with file:line, systemic patterns, positives, and recommended fix passes.

For a quick "is this sloppy?" request, steps 2 and 4 (scan + screenshot + catalogue) are enough;
say what was skipped.

## Scope notes

- **ScreenPanel** (HUD, menus) and **WorldPanel** (in-world screens, nameplates) are audited
  differently: world panels are judged at the distance and angle the player sees them, through
  `camera_screenshot` in play mode, not `ui_screenshot` alone.
- **The brief wins.** A deliberate art direction (pixel art, neobrutalist, diegetic sci-fi with real
  glow sources) can earn any slop pattern except the eyebrow label. Note it as intentional instead
  of flagging it, and say why.
- Editor tools (`Editor` namespace, Qt widgets) are not Razor UI; this skill does not cover them.
  Editor-only Razor (e.g. tool overlays) can use smaller type than in-game UI.
