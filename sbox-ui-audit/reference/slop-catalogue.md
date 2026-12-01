# Slop catalogue for s&box UI

<!-- Adapted from Impeccable (https://github.com/pbakaus/impeccable, Apache-2.0, Copyright 2025 Paul Bakaus); modified for s&box. See NOTICE.md. -->

Impeccable's detector rules, translated to what they look like in s&box SCSS and Razor, plus tells
that only exist in s&box games. `scan.ps1 rule` = the scanner flags it statically; `look` = only a
screenshot can tell. Every pattern is a default, not a crime: an art direction the brief actually
chose can earn it (except the eyebrow label). What makes it slop is reaching for it because nothing
was decided.

The single question behind all of them: **could this UI be dropped into an unrelated s&box game
unchanged?** A HUD that belongs to its game takes its shapes, colours, type and motion from the
game's world: its materials, its faction colours, its diegesis.

## s&box-specific tells

| Tell | What it looks like | Detect |
|---|---|---|
| Stock engine type | No `font-family` at all (Roboto 13px everywhere), or only Poppins / Inter / Roboto, the faces the engine ships and its own menus use | `overused-font` |
| Poppins | See below. Gets its own rule because the community will notice before you do | `poppins` |
| Unstyled defaults | 13px white Roboto labels, row-direction panels that should stack, text with no backing over the 3D scene | look + `ui_panel_dump styles` |
| Template HUD | Glass pill health bar bottom-left, neon ammo bottom-right, kill feed top-right, identical in any game | look |
| Icon tiles | Icon font glyphs in coloured rounded-square tiles above every label (the tile is the tell, not the icon set) | look |
| Emoji icons | 🚀 ⚡ 🎯 in markup, rendered by Twemoji in a style unrelated to the game. See below | `emoji-icon` |

### Poppins and emoji: a note on heritage

Two tells are funnier in s&box than anywhere else, because the community has history with them.

**Poppins.** Early s&box ran on it: the first wave of tutorials, sample UIs and dev-stream menus all
set `font-family: Poppins`, and a generation of games copied the sheet along with it. It still ships
with the engine and still shows up in its own menus. It is a perfectly good geometric sans; the
problem is that seasoned s&box players read it as "built from the 2021 tutorial and never revisited".
Flag it at `warn`. Keep it only when round, friendly geometry is genuinely the game's voice, and say
so in the report.

**Emoji.** Garry likes emoji in UIs, early tutorials used them liberally, and Twemoji ships with the
engine, so 🔫 💀 🏆 as icons are practically a house style. Affection aside, they render in Twemoji's
flat cartoon style regardless of your art direction, at whatever size the label is, and they read as
placeholder in anything that is not a jokey sandbox mode. Flag at `warn`. A deliberately silly game
can earn them; a tactical shooter cannot.

Tone for the report: a light line of acknowledgement is fine ("the Poppins-and-🔫 starter kit"), but
the finding still needs the concrete fix.
| Engine-menu imitation | Copying the s&box main menu's blue-glass, gradient-text achievement look into a game that is not that | look |
| Bounce toasts | `transition: all 0.4s bounce-out` on popups (the engine's own overlay does it; don't inherit it) | `bounce-easing` |
| Liveness theatre | Pulsing dots, shimmer sweeps, breathing glows on static info | `perpetual-animation` |
| Glass everywhere | `backdrop-filter: blur` on every card, not just the pause overlay | `backdrop-blur` |

## Impeccable rules mapped

### Surface habits (slop)

| Rule | In s&box | Detect |
|---|---|---|
| side-tab | `border-left: 4px solid $accent` on a rounded panel (active row, callout, notification) | `side-tab` |
| border-accent-on-rounded | thick one-colour border fighting a big radius | `side-tab` / look |
| gradient-text | `color: linear-gradient(...)` (s&box's way to gradient text) on titles, scores, currency | `gradient-text` |
| ai-color-palette | violet/purple gradients, cyan-on-dark neon. Hue spectra in colour pickers are excluded | `ai-color-palette` |
| dark-glow | `box-shadow: 0 0 24px $accent`, `text-shadow: 0 0 8px cyan`. Legit only with a diegetic light source (a hologram, a neon sign in-world) | `dark-glow` |
| radial-halo / radial-spotlight-glow | `radial-gradient( rgba(accent, .6), transparent )` blob behind a title or nameplate | `radial-halo` |
| repeating-stripes-gradient | `repeating-linear-gradient` hazard stripes as filler | `repeating-stripes-gradient` |
| codex-grid-background | hairline grid drawn with stacked linear-gradients behind a menu | look |
| hard-offset-shadow | `box-shadow: 6px 6px 0 #000` outside a comic / print / brutalist world | `hard-offset-shadow` (info) |
| gpt-thin-border-wide-shadow | every card: `border: 1px solid rgba(white,.1)` + `box-shadow: 0 20px 60px` | `thin-border-wide-shadow` |
| nested-cards | `.card .card`, panels in panels in panels | `nested-cards` + look |
| icon-tile-stack | rounded-square icon tile above every heading in a grid of same-size cards | look |
| monotonous-spacing | the same 16px gap/padding on everything | `monotonous-spacing` |
| shape-assembled-illustration | a "logo" or hero built from stacked divs with radii | look |
| organic-clip-path | n/a (no clip-path); the s&box version is `mask-image` with a radial blob | look |
| buried-raster | `background-image: url(...)` under an opaque overlay or at `opacity: 0.05` | look |

### Type (slop + quality)

| Rule | In s&box | Detect |
|---|---|---|
| overused-font | Roboto / Poppins / Inter (engine-bundled), or Montserrat, Space Grotesk | `overused-font` |
| flat-type-hierarchy | sizes 13-18px only; title and body the same weight | `flat-type-hierarchy` + look |
| italic-serif-display | oversized italic serif title on a main menu | look |
| extreme-negative-tracking | `letter-spacing` below -0.04em | `extreme-negative-tracking` |
| wide-tracking | > 0.05em on mixed case | `wide-tracking` |
| all-caps-body | `text-transform: uppercase` on descriptions/tooltips | look |
| tight-leading | `line-height` < 1.2 on wrapped text | `tight-leading` |
| tiny-text / undersized-ui-text | < 14px layout (< 9.3px physical at 720p) | `tiny-text`, `undersized-text` |
| line-length | description text running full width on 21:9 (2520 layout px) | look at wide aspect |
| justified-text | `text-align: justify` in a narrow tooltip | look |
| oversized-h1 | full sentence at 96px on the main menu | look |

### Scaffolds (slop)

| Rule | In s&box | Detect |
|---|---|---|
| kicker-above-heading / hero-eyebrow-chip | tiny tracked uppercase label over a menu title ("SEASON 1" above "PLAY"). **Banned**, no brief earns it | `kicker-label` + look |
| numbered-section-labels | "01 / 02 / 03" on settings tabs | `numbered-section-labels` |
| hero-metric template | big number + small label + three stat tiles on an end-of-round screen nobody designed | look |
| marquee | auto-scrolling news ticker on the main menu | `perpetual-animation` + look |
| pulsing-dot | green breathing "online" dot | `perpetual-animation` |
| blinking-cursor | fake typing caret on a title | look |

### Copy (slop)

| Rule | In s&box | Detect |
|---|---|---|
| marketing-buzzword | "Supercharge", "Seamless", "Next-generation", "Unleash" on menu buttons | `marketing-buzzword` |
| theater-slop-phrase | "security theater" style framing | `theater-slop-phrase` |
| em-dash-overuse | em-dash cadence in tooltips and descriptions | `em-dash-overuse` |
| aphoristic-cadence | "Not a game. A world." taglines | look |
| placeholder copy | "Lorem", "TODO", "Sample text" | `placeholder-copy` |

### Quality (impeccable "quality" category)

| Rule | In s&box | Detect |
|---|---|---|
| low-contrast | white HUD text with no backing/shadow over bright maps; grey on coloured panels | `ui_pixels` + `contrast.ps1` |
| gray-on-color | `color: #999` on a blue panel; tint from the panel hue instead | look + pixels |
| cramped-padding | text touching panel edges (< 8px inset) | look + `ui_panel_dump` rects |
| text-overflow / clipped | long names spilling past a nameplate; `overflow: hidden` cutting tooltips | dump rects, `text_measure` |
| text-occlusion | HUD element over another, or over the crosshair | look |
| content-hidden-at-rest | panels stuck at `:intro` state (opacity 0) because the class never toggles | dump + screenshot |
| broken-image | `<img src="">`, missing texture boxes | `broken-image` + console |
| repeated-container-text | same label in three slots of one card | look |
| design-system drift | 40 literal hex colours, no `$tokens`; off-ramp font sizes | `hardcoded-colors`, `color-drift` |

### Engine correctness (s&box only, always P0-P1)

| Rule | Consequence | Detect |
|---|---|---|
| unsupported-property / css-custom-property / css-var | whole rule dropped at load | `scan.ps1` + console `Skipping malformed rule` |
| unsupported-at-rule (`@media`...) | block skipped | `unsupported-at-rule` |
| unsupported-unit (`ch`, `pt`...) | value parses to null | `unsupported-unit` |
| no-pointer-events | `<button>` / `.button` / `onclick` element with no `pointer-events: all` on itself, an ancestor or a child: dead, hover never fires | `no-pointer-events` + `ui_hit_test` |
| pointer-events-state-only | `pointer-events: all` only under `:hover`: can never apply | `pointer-events-state-only` |
| scroll-children-shrink | scroll list whose items squash (`flex-shrink` 1, `min-*` 0): never scrolls | `scroll-children-shrink` |
| scroll-no-pointer-events | wheel goes to the game, scrollbar can't be grabbed | `scroll-no-pointer-events` |
| scroll-no-scrollbar (info) | `scrollbar-width` defaults to 0: no visible bar, no hint there is more | `scroll-no-scrollbar` |
| mouse-action-in-ui | `Input.Pressed("attack1")` in UI never fires over a pointer-events panel; release arrives alone | `mouse-action-in-ui` |
| click-through | cursor shown, click on a gap fires the weapon | `ui_hit_test` on gaps |
| font-missing | not in the project or engine: renders only where installed, otherwise a substitute face + `FontManager: Font '...' not found` | `font-missing` |
| system-font (info) | generic / OS font: works, but depends on the player's machine | `system-font` |
| stale-razor-tree | HUD values frozen | `stale-razor-tree` + live check |
| buildhash-every-frame / statehaschanged-every-frame | full rebuild every frame | scanner + `perf_ui` |

## Unoriginal, but not slop: Material Icons / Symbols

The engine root sheet maps `<i>name</i>` to Material Symbols, so most s&box games use it. That
makes it unoriginal, not slop: it is a real, consistent, legible icon system, and it is far better than
emoji or mixed sets. Treat it like this:

- **Not a finding, not a score deduction** when used consistently (one family, one weight, sized to
  the text, aligned to the baseline or centre).
- **Mention it under Positive Findings or as an originality note** when the rest of the UI has a
  strong art direction: "icons are stock Material Symbols; authored icons would carry the world
  further." That is an opportunity, not a defect.
- **It becomes a finding** only when it breaks: Outlined mixed with Rounded or Filled, Material mixed
  with emoji or another set, icons at random sizes, or icons in coloured tiles (the icon-tile tell).

## Things that are fine (don't flag)

- Material Symbols icons used consistently at one weight, sized to the text (see above).
- Roboto Mono / tabular numerals for timers, ammo, scores (data, not costume).
- Glow on something that *is* a light in the fiction.
- Uppercase tracked micro-labels as captions next to the value they label in a HUD stat block
  (that is a legend, not an eyebrow over a heading).
- `backdrop-filter: blur` on one pause/settings overlay above live gameplay.
- Bounce or overshoot on a single, deliberate reward moment (level up, rare drop).
