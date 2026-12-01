# Live visual check through sbox-cli

<!-- Adapted from Impeccable (https://github.com/pbakaus/impeccable, Apache-2.0, Copyright 2025 Paul Bakaus); modified for s&box. See NOTICE.md. -->

The s&box counterpart of Impeccable's browser overlay and screenshot pass. The editor exposes a
`ui` toolset over `sbox-cli` (a local named pipe, no network). Use it to see what actually rendered,
not what the SCSS says.

## Attach

`sbox-cli` is `<engine>/bin/managed/sbox-cli.exe`. `<engine>`: the `FACEPUNCH_ENGINE` env var (on
Windows check the **User** scope: `[Environment]::GetEnvironmentVariable('FACEPUNCH_ENGINE','User')`),
else `C:\Program Files (x86)\Steam\steamapps\common\sbox`. Run it **from the project folder** so it
talks to that project's editor. If the engine ships its own instructions, `sbox-cli --skill sbox-cli`
prints them; follow those over this page when they disagree.

```bash
sbox-cli --call editor_status                       # project, scene, play state, compile state
sbox-cli --call describe_toolset '{"name":"ui"}'    # confirm tool names + schemas on this build
```

Windows PowerShell 5.1 strips double quotes from native args: use pwsh, bash, or escape (`'{\"a\":1}'`).
Batch related calls with `call_tools` (one connection, stops at first failure). Images come back as
file paths; open them with your image viewer/Read tool.

If nothing connects: no editor open, or Project Settings > AI > Enable MCP Communication is off. Say
so in the report and continue from source. Never launch a second editor on a project the user has open.

## Pass 1: did the stylesheets load? (before play)

```json
{"name":"read_console","arguments":{"minimumLevel":"Warn","limit":200,"filter":"rule"}}
```

Also filter for `Unknown Property`, `Unhandled`, `Missing import`, `FontManager: Font` (a family
found neither in the project nor on the system), `Error when building render tree`,
`Error calculating hash`, and `compile_status` for C# errors. Every `Skipping malformed rule` line is a
P1 (a whole block of styling silently gone); map it back to file:line and the scanner's
`unsupported-*` findings. Saving a `.scss` hotloads it, so a fresh warning appears on each save.

## Pass 2: render it

UI exists only while the scene runs:

```json
{"name":"call_tools","arguments":{"calls":[
  {"name":"play_start"},
  {"name":"ui_panel_dump","arguments":{"depth":4}},
  {"name":"ui_batch_stats"}
]}}
```

`ui_panel_dump` returns every panel with a `Path` (`0/3/1`), selector signature, type, screen rect,
label text and child count. Read it for:

- **Zero-size or off-screen panels** (rect width/height 0, or x/y beyond the root): content that never
  shows. `ui_screenshot` refuses panels with no size.
- **Overflow:** a child rect extending past its parent's rect while the parent clips, or past the root.
- **Scroll lists that can't scroll:** seed enough rows to overflow, then dump the list. If the rows'
  heights sum to the container's height (each squashed smaller than its content), the items are
  shrinking (`flex-shrink` defaults to 1). Hover the list and `ui_hit_test` the cursor point: the top hit
  must show `PointerEvents: All`, or the wheel goes to the game. A scrollbar shows up as an extra
  `ScrollBar` child at the end of the list's children; none means `scrollbar-width` was never set.
- **Root size and scale:** the root rect is the layout canvas (1080 tall under ConsistentHeight).

Then look at each surface:

```json
{"name":"ui_screenshot","arguments":{"panel":".hud","padding":16}}
{"name":"camera_screenshot"}   // full frame in play mode, for world panels and HUD-over-scene contrast
```

Address panels by path or selector (`.mainmenu button`). Screenshot every distinct surface: HUD,
pause/main menu, scoreboard, any modal, world panels at gameplay distance.

## Pass 3: states

```json
{"name":"ui_set_pseudo","arguments":{"panel":".menu .button","pseudo":"Hover"}}
{"name":"ui_screenshot","arguments":{"panel":".menu .button","padding":8}}
{"name":"ui_set_pseudo","arguments":{"panel":".menu .button","pseudo":"Hover","on":false}}
```

Check Hover, Active, Focus, Disabled for every control type, plus empty states (no players, no items,
zero ammo) and extreme content (long player names, 99999 values, many rows). Seed content with
`run_csharp` or by editing component properties via `set_component`. Undo what you change: these
tools mutate live state with no undo.

## Pass 4: measure

**Contrast.** Read the text colour and the background behind it:

```json
{"name":"ui_pixels","arguments":{"panel":".hud .ammo","points":"4,10 40,10"}}
```

Pick one point on a glyph stroke and one on the background beside it (zoom the screenshot to choose),
then `pwsh -File <skill-dir>/scripts/contrast.ps1 -Fg "r,g,b" -Bg "r,g,b"`. Body text >= 4.5:1, large
or bold >= 3:1. For HUD text over the 3D scene, measure against the **brightest and busiest** scene
background the player will see (sky, explosions, snow map), not the editor's default view: that is
where unbacked white text with no shadow fails.

**Text fit.** `text_measure` with the panel's real font/size/weight and its width as `wrapWidth`
answers "does the German / longest name fit": `Lines` > 1 where one line is expected = truncation or
overflow risk.

**Hit targets.** `ui_hit_test` at each control's centre (screen px from the dump's rect). The first hit
with `PointerEvents` != `None` takes the click; if it is a decorative overlay, clicks are eaten. Also
hit-test a gameplay area of the screen during play: if a HUD panel answers with `All`, the HUD is
stealing input. With a menu open, hit-test the **gaps** between its panels too: if nothing answers with
`All`, a click there is sent to the game as `attack1` (mouse presses only reach the game when the
hovered panel isn't taking pointer events; see razor.md 3b). Target size: >= 32x32 layout px for mouse, >= 48x48 if the game targets Steam Deck or
controller cursor.

**Cost.** `ui_batch_stats`: `PanelsRendered`, `DrawCalls`, `InstancesPerDrawCall` (higher is better;
blend-mode changes split batches), `FrameGrabs` (each backdrop-filter costs one), `LayoutMs`. Use the
`perf` toolset (`perf_ui`, `perf_overview`) rather than opening the dev tools.

## Pass 5: other aspect ratios and scale

Layout height is fixed at 1080; width varies: 1440 (4:3), 1728 (16:10, Steam Deck), 1920 (16:9),
2520 (21:9). To see the narrow case, constrain the outermost container and look:

```json
{"name":"ui_set_style","arguments":{"panel":".hud","css":"max-width: 1440px"}}
```

Screenshot, then restore (inline styles stay until the panel rebuilds; `revert` resets to the initial
value, not the stylesheet's). Better, if the user can: resize the game view to 4:3 and 21:9 and re-run
Pass 2. Physical text size at 720p is layout px x 0.667: compute it for the smallest text found.

## Pass 6: try a fix without editing files

`ui_probe` renders a scratch panel with given CSS and returns measurements + an image, then deletes it.
`ui_probe_batch` does many cases as one contact sheet. Use them to check a recommendation renders as
claimed in s&box (e.g. that a proposed shadow or gradient parses) before writing it into the report.

## Leave it as found

`play_stop` when done. Clear forced pseudo classes and inline styles you set. Do not `save_scene`
during an audit.

## Reporting provenance

State in the report what produced the evidence: editor build (from `instance_status`), resolution /
aspect of the game view, which surfaces were screenshotted, which states were forced, and what was not
checked (e.g. "controller navigation untested", "world panels not viewed in play").
