# Razor panels: what to check

s&box Razor is ASP.NET Razor syntax compiled into a `RenderTreeBuilder` that creates and diffs
`Sandbox.UI.Panel` children. It is not Blazor and not HTML: every element is a panel, element names
are just selectors, and there is no DOM, no `<style>` scoping, no `<head>`.

## Shapes you will see

```razor
@using Sandbox;
@using Sandbox.UI;
@inherits PanelComponent          // a scene Component that owns a panel (HUDs, menus)
@namespace MyGame

<root class="@(IsDead ? "dead" : "")">   <!-- <root> = this component's own panel -->
    <div class="health">
        <label>@Health</label>            <!-- text in markup becomes a Label panel -->
        <i>favorite</i>                   <!-- Material Symbols icon via the engine root sheet -->
    </div>
    <MyChildPanel Value="@Ammo" />        <!-- another Panel subclass, parameters via [Parameter] -->
</root>

@code {
    [Property] public float Health { get; set; }
    protected override int BuildHash() => HashCode.Combine( Health, IsDead );
}
```

- `PanelComponent` lives on a GameObject next to a `ScreenPanel` (screen UI) or `WorldPanel`
  (world-space UI). A plain `Panel` subclass (`@inherits Panel`, or no `@inherits` in a child) is
  composed inside another panel.
- Its stylesheet is `Name.razor.scss` beside it (auto for `PanelComponent`; `[StyleSheet]` for `Panel`).

## Correctness checks

**1. The tree rebuilds when, and only when, it should.**

| Kind | Rebuilds when |
|---|---|
| `PanelComponent` | `BuildHash()` changes (checked every frame), `StateHasChanged()`, a `@bind` value changes |
| `Panel` with a Razor tree | same, plus parameters set by a parent rebuild |

- **Stale UI (P1):** markup shows changing game state (`@Health`, `@foreach (var p in Players)`,
  timers) but neither `BuildHash` covers it nor anything calls `StateHasChanged`. Values freeze at
  first render. Verify live: change the value (`run_csharp` or play) and re-dump the panel.
- **Rebuild every frame (P2, P1 on big trees):** `BuildHash` includes `Time.Now`, `RealTime.Now`,
  `Time.Delta`, random values, or `StateHasChanged()` sits in `OnUpdate`/`Tick`. Quantise
  (`(int)Time.Now`, `Time.Now.FloorToInt()`) or hash what is displayed. `perf_ui` and `ui_batch_stats`
  show the cost.
- Lists: `@foreach` over a collection must be in the hash in a way that changes when contents change
  (`HashCode.Combine( list.Count, list.LastOrDefault() )`, or a version counter), not just the list
  reference.

**2. Frequently changing values should not rebuild the tree.** Bars and positions that move every
frame belong in `Tick()` / `OnUpdate()` setting `Style.Width = Length.Percent( hp )` or
`Style.Left`, with the element captured via `@ref`. Rebuilding Razor to move a crosshair is a P2.

**3. Interaction reaches the panel.** `onclick=@(...)`, `onmousedown`, `:hover` styles all need
`pointer-events: all` on that panel or an ancestor (it inherits). Facts that decide it:
- The `Button` control's built-in sheet only sets `cursor: pointer`. A `<button>` is **not**
  clickable by default; a pointer cursor over a dead button is the classic symptom.
- Events bubble (`DispatchEventImmediate` -> `Parent`), so a handler on a `pointer-events: none`
  parent still fires when a child that takes pointer events is clicked.
- `pointer-events: all` set only under `:hover` / `:active` never applies: those states need the
  panel to take pointer events first. Under a class set from code (`.open`, `.visible`) is fine.
- A child `Panel` component inherits from wherever it is placed; a top-level `PanelComponent` only
  from PanelComponents up its GameObject tree and the screen root.

The scanner's `no-pointer-events` rule walks each `.razor` element tree: `<button>`, `.button` /
`.btn`, and anything with `onclick` / `onmouse*` / `ondoubleclick` / `onrightclick` handlers, and
checks every stylesheet for a rule that gives it, an ancestor, or a descendant `pointer-events: all`
(class-toggled variants count). `warn` for top-level PanelComponents, `info` for child components,
`error` when the project sets it nowhere; `pointer-events-state-only` when it is only set under a
state pseudo-class. Confirm with `ui_hit_test` at the
button's centre: the first hit whose `PointerEvents` is not `None` takes the click. Too broad is
also a bug: `pointer-events: all` on a full-screen HUD root frees the mouse cursor and steals
clicks from gameplay; scope it to menus or to the specific controls.

**3b. Game input while the cursor is visible.** Verified in `InputContext.OnMouseButton` and
`UISystem` (input state update). In a running game, as soon as any visible screen root wants mouse
input, the mouse switches to UI mode:

| Input | Cursor over a `pointer-events: all` panel | Cursor over empty space / a `none` panel |
|---|---|---|
| Mouse button **press** (`attack1`/`attack2` = mouse1/mouse2 by default, anything bound to a mouse button) | **not sent to the game**, goes to the panel as a click | **sent to the game** |
| Mouse button **release** | sent to the game *and* the panel | sent to the game |
| Keyboard binds (jump, reload, use...) | sent to the game, unless a panel has keyboard focus (a TextEntry) | same |
| Mouse look | stopped (unless the panel sets `MouseCapture`) | stopped |

What to flag:
- **UI that polls mouse actions** (`Input.Pressed("attack1")`, `Input.Down("attack2")`) to confirm,
  select or close something while the cursor is shown: it silently never fires over the panel, and
  `Input.Released` can arrive without a matching press. Use panel events (`onclick`, `onmousedown`,
  `OnMouseDown( MousePanelEvent e )`, `e.Button == "mouseleft"`). Scanner: `mouse-action-in-ui`.
- **Click-through to gameplay** (P1 when it fires weapons): a menu with the cursor shown but gaps
  between its panels. Clicking a gap fires `attack1` in the game. Modal menus need a full-screen
  backdrop with `pointer-events: all`; a non-modal overlay (inventory over live gameplay) should be
  deliberate about it. Live check: `ui_hit_test` on the gaps.
- **Deliberate pass-through:** `ButtonInput = PanelInputType.Game` on a panel forwards mouse presses
  to the game while hovering it (and keyboard while it has focus). Correct for e.g. a radial wheel that
  should still let you shoot; wrong anywhere a click is meant for the UI.
- **Keyboard binds stay live:** with a menu open, WASD and other binds still move and act in the game
  unless something takes keyboard focus. Check the game pauses or ignores input when it should.

**4. Text belongs in labels with real content.** Placeholder copy, `TODO`, lorem, or English text
where the project uses localisation tokens (`#menu.play`, resolved from the project's localization files) is a
finding. Mixed tokenised/raw strings in one project = i18n gap (P2).

**5. Refs and lifecycle.** `@ref` fields are null until the tree is built; code touching them in
`OnStart`/`OnAwake` rather than `OnTreeFirstBuilt()` / `OnAfterTreeRender(firstTime)` is a NullRef
waiting to happen. Panels created with `new Panel()` / `AddChild` in a Razor component and never
deleted leak across rebuilds.

**6. Images.** `<img src="">`, missing textures, or `background-image: url()` pointing at files not in
the project render as empty boxes. `asset_search` / the console's missing-texture warnings confirm.

**7. Inline styles.** Static `style="..."` in markup bypasses the stylesheet and its variables (P3).
Dynamic inline styles (`style="width: @(Hp)%"`) are the intended pattern for per-instance values.

## Slop tells specific to Razor UI

- Emoji in markup as icons (Twemoji renders them, off-style). Use `<i>icon_name</i>` (Material
  Symbols) or authored icons in one stroke/weight.
- A card component wrapping every block: `<div class="card">` x N, same size, icon + title + text.
- Copy written like a SaaS landing page: "Supercharge your gameplay", "Seamless", "Next-generation".
  Game UI copy is short, verb-first, in the game's own world ("Deploy", "Respawn in 3").
- Generic HUD furniture with no tie to the game: pill-shaped glass health bar top-left, neon ammo
  counter bottom-right, kill feed top-right, all in Poppins. Fine if chosen; slop when it is what
  every template ships.
- Tooltip/notification toasts that bounce in (`bounce-out`) and pulse forever.
