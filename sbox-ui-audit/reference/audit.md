# Audit procedure and report

<!-- Adapted from Impeccable (https://github.com/pbakaus/impeccable, Apache-2.0, Copyright 2025 Paul Bakaus); modified for s&box. See NOTICE.md. -->

A technical, measurable audit of s&box game UI. Don't fix; document for fix passes. Five dimensions,
0-4 each, total /20. Adapted from Impeccable's web audit: browser-only checks (ARIA, semantic HTML,
media queries, touch gestures, bundle size) are replaced by what matters in an s&box game.

## 1. Legibility & Access

Games have no screen reader or browser zoom, so access is legibility, input and settings.

Check for:
- **Contrast**: text >= 4.5:1 (large/bold >= 3:1) against its *actual* background, measured with
  `ui_pixels`. HUD text over the 3D scene: measure over the brightest map area; unbacked white text
  with no `text-shadow`/backing plate fails somewhere.
- **Size at real resolutions**: smallest functional text in layout px x 0.667 = physical px at 720p.
  < 14 layout px (9.3px at 720p) is a failure for anything read during play. Steam Deck / TV distance
  wants 18-24px+. Unstyled text = 13px.
- **Colour-only meaning**: team/rarity/health states told apart by red vs green alone (8% of men).
  Needs a second channel: icon, shape, label, pattern.
- **Motion**: no reduced-motion option for screen shake on UI, perpetual pulses, flashing hit
  indicators (> 3 flashes/second is a seizure risk). s&box has no `prefers-reduced-motion`: look for
  a settings toggle that sets a root class.
- **Input**: every interactive control reachable (pointer-events, `ui_hit_test`), hover not the only
  way to reveal essential info, a controller/keyboard path for menus if the game targets Deck or
  gamepad, Esc/back closes modals, focus/active state visible.
- **Cursor-visible input routing** (see razor.md 3b): over a `pointer-events: all` panel, mouse
  presses (`attack1`/`attack2`) never reach the game, but releases and keyboard binds do; over gaps,
  clicks fall through and fire in the game. Flag UI logic that polls mouse actions, and menus whose
  gaps let clicks shoot (P1).
- **Readable copy**: subtitles/captions for voice if the game has voice; tooltips don't vanish
  before they can be read.

Score: 0 = unreadable or unusable controls (dead buttons, tiny unbacked text), 1 = major gaps,
2 = partial (readable at 1080p, fails at 720p or on bright maps), 3 = good (minor gaps), 4 = excellent
(contrast everywhere, scales to 720p/Deck, colour-independent, motion option, full input coverage).

## 2. Performance

Check for:
- **Rebuild churn**: `BuildHash` with unquantised time, `StateHasChanged()` in `OnUpdate`/`Tick`,
  Razor rebuilt to move things that should be `Style.Left`/`Style.Width` in `Tick`.
- **Batching**: `ui_batch_stats` `InstancesPerDrawCall` low, many `DrawCalls`; `mix-blend-mode`
  and blend-changing filters splitting batches.
- **Frame grabs**: `backdrop-filter` count (`FrameGrabs`), large blurs, stacked shadows on many
  panels.
- **Layout animation**: `transition: all`, width/height/padding/margin transitions on frequently
  updated panels.
- **Hidden-but-laid-out**: big trees kept at `opacity: 0` instead of `display: none` or deleted.
- **Per-frame allocation** in UI `Tick`/`OnUpdate` (LINQ, string formatting every frame).
- **Panel count**: `PanelsRendered` for a HUD in the hundreds; long lists without virtualisation
  (`BaseVirtualPanel` / virtual grid/list exist for this).

Score: 0 = UI visibly costs frame time, 1 = major churn (rebuild every frame on large trees),
2 = partial, 3 = good (minor), 4 = lean (`perf_ui` negligible, batches well, no churn).

## 3. Theming & System

Check for:
- **Tokens**: a shared `_theme.scss` / `$variables` imported by components vs literal hex in every
  file (`hardcoded-colors`, `color-drift`).
- **Type ramp**: a small set of sizes and weights used consistently (`flat-type-hierarchy`).
- **Spacing scale**: rhythm vs one gap everywhere (`monotonous-spacing`).
- **Fonts**: shipped in the project, used by first-family name, no generic/OS fonts (`font-missing`).
- **States designed once**: hover/active/disabled defined in the system, not re-invented per panel.
- **Art-direction fit**: palette and shapes derived from the game's world, not default dark-glass.

Score: 0 = everything literal, 1 = minimal tokens, 2 = tokens exist but bypassed, 3 = consistent with
minor drift, 4 = full system (tokens, ramps, states) that is plainly this game's.

## 4. Resolution & Layout

The s&box replacement for "responsive design".

Check for:
- **Aspect ratios**: layout width 1440 (4:3), 1728 (16:10 / Deck), 1920, 2520 (21:9). Fixed-px rows
  that overflow at 1440; HUD corners drifting to the far edges at 2520; text measure unbounded on
  ultrawide.
- **Scale**: `ScreenPanel` `AutoScreenScale` off or odd `Scale` values; `px` sizes that assume 1080p
  but ScaleStrategy `FollowDesktopScaling` in use (then layout px are desktop px, not 1080p px).
- **Overflow and clipping**: content past its parent in `ui_panel_dump`, `overflow: hidden` cutting
  tooltips/dropdowns, long names and localised strings (`text_measure`).
- **Safe placement**: HUD clear of the crosshair, objective text and killfeed not overlapping,
  edge padding so nothing sits flush to the screen edge.
- **Stacking**: `flex-direction` row default left unset where content should stack; `position:
  absolute` everywhere instead of flex/grid.
- **World panels**: legible at the distance/angle players actually view them (`camera_screenshot`),
  `PanelSize`/`RenderScale` sensible, not mirrored or z-fighting.

Score: 0 = breaks at anything but the author's monitor, 1 = major (overflow at 4:3 or 21:9),
2 = partial, 3 = good (minor clipping on edge cases), 4 = holds at every aspect, scale and string length.

## 5. Implementation Integrity (CRITICAL)

Run `scan.ps1`, verify each finding in context, and look at every screenshot against
[slop-catalogue.md](slop-catalogue.md). Two halves, both counted here:

- **Engine correctness**: `error` findings (dropped rules, unsupported at-rules/units, dead
  pointer-events, missing fonts, stale trees). Each one means the UI on screen is not the UI in the
  source. Confirm with the console's `Skipping malformed rule` lines.
- **Specificity**: repeated generated-UI shortcuts, template HUD layout, default fonts, decorative
  glow/gradients/glass, emoji icons, SaaS copy. Could this ship in another game unchanged?

Keep deterministic findings separate from visual judgment, and call out false positives.

Score: 0 = systemic (many dropped rules, or a pure template), 1 = major repeated failures,
2 = several verified issues, 3 = minor isolated issues, 4 = coherent, intentional, unmistakably this game.

## Report

### Audit Health Score

| # | Dimension | Score | Key Finding |
|---|-----------|-------|-------------|
| 1 | Legibility & Access | ? | |
| 2 | Performance | ? | |
| 3 | Theming & System | ? | |
| 4 | Resolution & Layout | ? | |
| 5 | Implementation Integrity | ? | |
| **Total** | | **??/20** | **[band]** |

Bands: 18-20 Excellent, 14-17 Good, 10-13 Acceptable, 6-9 Poor, 0-5 Critical.

First line under the title: provenance, e.g. `Method: static scan + live editor (1920x1080 game view,
HUD + pause menu + scoreboard captured)` or `Method: static scan only (no editor reachable)`.

### Implementation Integrity Verdict
**Start here.** Pass/fail: does the UI on screen match the source (no dropped rules), and does it
read as this game's UI rather than a template? Cite scanner counts by rule, console lines, and the
screenshots that decided it.

### Executive Summary
- Score and band; issue counts by P0/P1/P2/P3; top 3-5 issues; next steps.

### Findings by Severity
- **P0 Blocking**: UI non-functional or missing (dead buttons, dropped rules un-styling a core
  screen, stale health/ammo, unreadable core HUD).
- **P1 Major**: contrast/size failures on gameplay-critical text, overflow at common aspects,
  rebuild-every-frame on large trees, colour-only state.
- **P2 Minor**: drift, slop patterns, minor clipping, per-frame allocations.
- **P3 Polish**: nice-to-fix. Keep these few.

Per finding: **[P?] Name**, Location (`file:line` or panel path + selector), Dimension, Impact on the
player, Evidence (scanner rule / screenshot / pixel readout / console line), Fix (concrete s&box
SCSS/Razor change, checked with `ui_probe` where it matters).

### Patterns & Systemic Issues
E.g. "18 files use literal hex, no theme file", "every popup bounces in", "no component sets a
font-family".

### Positive Findings
What works and should be kept.

### Recommended Fix Passes
Ordered P0 first. Name the pass and its scope in plain terms: "engine fixes (remove `visibility`
from 3 rules, replace `@media` with a `compact` class)", "legibility (raise HUD text to 18px, add
backing plate)", "de-slop (drop gradient text and glows, choose a display face)", "Razor perf
(quantise BuildHash in Voices/Nameplate)", then a final polish pass. If the Impeccable skill is
installed, its commands (`typeset`, `colorize`, `quieter`, `layout`, `animate`, `polish`) map onto
these passes; their web-specific instructions must be translated through
[sbox-scss.md](sbox-scss.md).

**Avoid**: unverified scanner output reported as fact, findings without player impact, generic advice
("improve contrast") without the value and the fix, everything at P0, skipping positives.
