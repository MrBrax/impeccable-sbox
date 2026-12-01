# The s&box SCSS dialect

Facts verified against `engine/Sandbox.Engine/Systems/UI` (StyleParser*, Styles.Set.cs,
BaseStyles*.cs, Length.cs, Easing.cs) and `game/core/styles/base/rootpanel.scss`. It is CSS-shaped,
SCSS-flavoured and **not a browser**. Audit against this file, not against MDN.

## How stylesheets load

- `MyHud.razor` (a `PanelComponent`) auto-loads the stylesheet beside its class file:
  `MyHud.razor.scss`. A plain `Panel` subclass needs `[StyleSheet]` (no argument = the sheet beside the
  source file) or `@attribute [StyleSheet("path.scss")]`, or `StyleSheet.Load(...)` in code.
- Sheets hotload on save. Check the console after a save; parse problems are logged, not thrown.
- **Error recovery is per rule.** A parse failure inside a rule (unknown property, bad value, unknown
  at-rule) throws, the loader logs `Skipping malformed rule in <file>: <message>` and discards that
  whole construct, then carries on. One bad line removes every declaration in its block, *including
  nested blocks*. This is the most common reason "my CSS does nothing".
- Some bad values only warn (`Unhandled display property: x`, `Unhandled overflow property: x`) and
  drop that one declaration.

## Supported syntax

| Feature | Status |
|---|---|
| Nesting, `&`, `&:hover`, `&.active`, `> child`, `+`, `~` | yes |
| `$variables`, `!default` | yes, the token system |
| `@import "file"` (`"file"` resolves `_file.scss`), relative `../` | yes |
| `@mixin` / `@include` with params, defaults, `$args...`, content blocks | yes |
| `@keyframes` + `animation` | yes |
| `@media`, `@supports`, `@container`, `@layer`, `@font-face`, `@use`, `@forward`, `@each`, `@if`, `@function`, `@extend` | **no** ("Unknown rule", block skipped) |
| CSS custom properties `--x` and `var(--x)` | **no** (Unknown Property, rule dropped) |
| `!important` | **no** (lengths ignore trailing junk; colours/keywords can fail) |
| `calc()`, `min()`, `max()`, `clamp()` in lengths | yes |
| `inherit` / `initial` / `unset` | yes |

**Pseudo-classes:** `:hover :active :focus :focus-within :root :disabled :enabled :checked :empty
:first-child :last-child :only-child :nth-child() :not() :has()`, plus s&box's own **`:intro`** (state
the panel animates in from when created) and **`:outro`** (state it animates to before deletion; the
panel is kept alive until the transition ends). Pseudo-elements `:before` / `:after` with `content`.
No `:focus-visible`, `:placeholder-shown`, `:nth-of-type`, `:is()`, `:where()`.

## Units

`px` (and bare numbers) `%` `em` `rem` `vw` `vh` `vmin` `vmax`; `dvh/svh/lvh/dvw/svw/lvw` map to
`vh/vw`. **No `ch`, `ex`, `pt`, `cm`, `mm`, `in`, `lh`, container units.** An unknown unit parses to
null. `deg` is read as a plain number (fine inside `rotate()` / gradients).

Reading measure: impeccable's 65-75ch becomes roughly `max-width: 34em` (or a px width checked with
`text_measure`).

## Defaults that differ from the web

| Property | s&box default | Consequence |
|---|---|---|
| `display` | `flex` | every panel is a flex container |
| `flex-direction` | `row` | stacked content needs `flex-direction: column` explicitly |
| `pointer-events` | `none`, **inherited** | no hover/click until something sets `all` |
| `font-size` | `13px` | unstyled text is small at 1080p and tiny at 720p |
| `font-family` | Roboto (engine root sheet) | the stock look |
| `color` | white (engine root sheet) | |
| `border-color` | white | a bare `border-width` draws white |
| `overflow: auto` | = `scroll` | no "scroll only when needed" mode |
| `justify-content` | `stretch` | |

`color` is an alias for `font-color`. Logical properties (`margin-inline-start`, `inset-block-end`...)
map to physical ones; there is no writing-mode or RTL.

## Property list

Anything not here throws `Unknown Property` and kills its rule.

Layout: `display` (flex, none, contents, block, flow-root, grid, inline), `position` (static,
relative, absolute, fixed), `top right bottom left inset inset-block inset-inline`, `width height
min-* max-*`, `aspect-ratio`, `flex flex-direction flex-wrap flex-flow flex-grow flex-shrink
flex-basis order`, `gap row-gap column-gap`, `align-content align-items align-self justify-content
justify-items justify-self place-items place-self`, `grid-template grid-template-columns
grid-template-rows grid-auto-columns grid-auto-rows grid-auto-flow grid-area grid-column grid-row
grid-column-start/end grid-row-start/end`, `margin* padding*` (+ block/inline forms), `overflow
overflow-x overflow-y` (visible, hidden, scroll, auto=scroll, clip, clip-whole), `overscroll-behavior*`,
`z-index`, `isolation`.

Paint: `opacity`, `background background-color background-image background-size background-position
background-repeat background-clip background-blend-mode background-tint background-angle
background-playback-state`, `border border-* border-radius border-*-radius border-shape border-image*`,
`outline outline-color outline-width outline-offset`, `box-shadow` (multiple, inset), `filter`
(blur, saturate, grayscale, sepia, brightness, contrast, hue-rotate, invert, tint, drop-shadow),
`backdrop-filter`, `mix-blend-mode`, `mask mask-image mask-mode mask-size mask-repeat mask-position
mask-scope`, `transform transform-origin perspective-origin`, `image-rendering`, `object-fit`,
`cursor`, `scrollbar-width scrollbar-color scrollbar-gutter scrollbar-thumb-color scrollbar-track-color`.

Text: `color/font-color` (also accepts `linear-gradient()` / `radial-gradient()` = gradient text),
`font font-family font-size font-weight font-style font-variant-numeric` (tabular-nums only)
`font-variation-settings font-optical-sizing font-smooth`, `line-height letter-spacing word-spacing`,
`text-align text-overflow` (ellipsis, clip) `text-transform white-space word-break`,
`text-decoration text-decoration-line/-style/-color/-thickness/-skip-ink text-underline-offset`,
`text-shadow`, `text-stroke text-stroke-color text-stroke-width`, `text-filter`, `caret-color`,
`content`.

Motion: `transition transition-property transition-duration transition-delay
transition-timing-function`, `animation animation-name animation-duration animation-delay
animation-iteration-count animation-direction animation-fill-mode animation-play-state
animation-timing-function`.

s&box-only: `sound-in` / `sound-out` (sound event played when the rule starts / stops matching, e.g.
`&:hover { sound-in: ui.button.over; }`; the audible half of interaction feedback), `text-filter`,
`background-tint`, `border-image-tint`, `filter-tint`, `font-smooth`, `border-shape`.

### Web properties people reach for that do not exist

`visibility` (use `display: none`, or `opacity: 0; pointer-events: none`), `text-wrap` (no balance or
pretty), `box-sizing` (already border-box), `user-select`, `will-change`, `vertical-align`,
`font-feature-settings`, `hyphens`, `text-indent`, `list-style`, `grid-gap`, `clip-path`,
`backface-visibility`, `appearance`, `accent-color`, `touch-action`, `perspective` (use
`perspective()` inside `transform`), `outline-style`, `-webkit-*` anything.

## Fonts

- `font-family` uses **only the first name** in a comma list; there is no fallback stack.
- Generics map to Windows fonts: `sans-serif`/`system-ui` -> Arial, `serif` -> Times New Roman,
  `monospace` -> Consolas, `cursive` -> Comic Sans MS, `fantasy` -> Impact, `ui-rounded` -> Poppins.
- Lookup order (`FontManager.TypefaceFromStyle`): fonts loaded from the project/engine first, then
  **installed system fonts**, which do work. If the family is not on the system either, the engine
  logs `FontManager: Font '<name>' not found` and draws a default face. So a system font renders on
  the developer's Windows machine and may silently differ on players' machines (Linux, Steam Deck).
- Ship fonts as `.ttf`/`.otf` files in the project (conventionally `Assets/fonts/`), referenced by
  family name.
- Engine-bundled: Roboto (+ Condensed, Mono), Poppins, Inter, Material Icons / Material Symbols
  (Outlined, Rounded, Sharp), Twemoji. The engine root sheet sets `IconPanel, i` to
  `Material Symbols Outlined`, so `<i>settings</i>` renders an icon.

## Easing names

`linear`, `ease` (QuadraticInOut), **`ease-out` (only QuadraticOut, soft)**, `ease-in` (QuadraticIn),
**`ease-in-out` (ExpoInOut)**, `bounce-in`, `bounce-out`, `bounce-in-out`, `sin-ease-in`,
`sin-ease-out`, `sin-ease-in-out`, `step-start`, `step-end`, plus `cubic-bezier(...)` and `steps(n, end)`.

House curves worth defining once as variables:

```scss
$ease-out-expo:  cubic-bezier( 0.16, 1, 0.3, 1 );
$ease-out-quart: cubic-bezier( 0.25, 1, 0.5, 1 );
```

## Scroll containers

`overflow: scroll` (or `auto`, which is the same) needs three more things before it works, all
verified in the engine:

1. **Children that don't shrink.** `flex-shrink` defaults to `1` and `min-width`/`min-height` to `0`
   (the web gives flex items `min-*: auto`). Along the container's main axis (a `column` list with
   `overflow-y`, a `row` strip with `overflow-x`), items squash to fit and nothing ever overflows, so
   the scroll does nothing. Give the items `flex-shrink: 0` (or a `min-height`). Wrapping containers
   and grids are not affected.
2. **Pointer events.** The wheel is only sent to UI when the panel under the cursor has
   `pointer-events: all` (`InputContext.IN_MouseWheel`); then it bubbles up (`OnMouseWheel` ->
   `Parent`) until something scrolls. Without it the wheel goes to the **game** (weapon switching),
   and the scrollbar can't be grabbed.
3. **A scrollbar, if you want one.** `scrollbar-width` defaults to `0`, so no scrollbar is created
   (`Panel.UpdateScrollbars`) unless CSS sets `scrollbar-width: auto | thin | <length>`. It inherits,
   so setting it once on a menu root covers its lists. Style it with `scrollbar-color` (or
   `scrollbar-thumb-color` / `scrollbar-track-color`); `scrollbar-gutter: stable` reserves the space.

```scss
.list
{
    flex-direction: column;
    overflow-y: scroll;
    pointer-events: all;
    scrollbar-width: thin;
    scrollbar-color: $muted transparent;

    > .row { flex-shrink: 0; }
}
```

Scanner rules: `scroll-children-shrink`, `scroll-no-pointer-events`, `scroll-no-scrollbar`.

## Responsive and accessibility hooks

There are no media queries, no `prefers-reduced-motion`, no `prefers-color-scheme`. Everything is a
class set from C#: `Panel.SetClass( "compact", Screen.Width / Screen.Height < 1.5f )`,
`SetClass( "reduce-motion", Settings.ReduceMotion )`, then style `.compact .sidebar { ... }`. Audit
for the existence of these hooks, not for media queries.

## Performance-relevant facts

- `ui_batch_stats`: a draw-call batch breaks whenever the blend mode changes between boxes
  (`mix-blend-mode`, some filters). Instances per draw call is the number to watch.
- `backdrop-filter` needs a frame grab (`FrameGrabs` in batch stats) of what is behind it.
- `transition: all` animates layout properties too; width/height/padding/margin transitions relayout
  every frame.
- Hidden panels: prefer `display: none` (skips layout and paint) over `opacity: 0` for panels that are
  off for long periods; use opacity only while animating.
