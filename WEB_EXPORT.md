# Web export, serve and test

Godot: `C:\tools\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`
Renderer: Compatibility (WebGL 2). Thread support OFF (single-threaded, no SharedArrayBuffer needed).

Two export presets:

| preset | output | test hooks |
|---|---|---|
| `Web` (release, ship this) | `build/web/` | none: no T phase skip, no URL parameters, no autopilot |
| `Web (test)` | `build/web_test/` | `test_hooks` feature: T skip, URL params, `window.__cmd` autopilot, `window.__status` / `__events` |

Debug builds (the editor, `-s` tool scripts) also have the hooks; release builds without the `test_hooks` feature do not.

```sh
# from C:\dev\games\the-forgotten-godot (Git Bash)
G="/c/tools/godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
"$G" --headless --path . --import
"$G" --headless --path . --export-release "Web" build/web/index.html             # release
"$G" --headless --path . --export-release "Web (test)" build/web_test/index.html # test build

python tools/serve.py 8060           # release -> http://127.0.0.1:8060/index.html
python tools/serve.py 8061 web_test  # test    -> http://127.0.0.1:8061/index.html
```

## Tests

Headless (Godot, no window):

```sh
for t in test_step0 test_gameplay test_save test_ruins test_travel test_zombies test_relic test_intro test_pilot; do
  "$G" --headless --path . -s tools/$t.gd
done
```

| script | covers |
|---|---|
| test_step0 | trunk collision, sliding, no jitter, logs block/jumped, no tree jumping, hiding behind trunks, stalker pathing, collider pooling |
| test_gameplay | stalker day/night, watched/unwatched speeds, catch + respawn, lantern safe zones, altar (day hint, needs the relic, ending) |
| test_save | save v2 round trip (area, time, relic, per-area lanterns, deaths), v1 migration, restore into the Ruins |
| test_ruins | entrance spawn, lanterns, nav path, entering the tower, tower walls solid |
| test_travel | map opens/pauses, sealed places refuse, travel animation, area load + saved, travel back |
| test_zombies | wander, sight cone, noise, chase speed, outrun, lure + return, two hits knock down, respawn, reset |
| test_relic | prompt, E pickup, banner, carried, zombies stir, saved, objective + marker to the altar |
| test_intro | new game intro sequence, first objective, not replayed |
| test_pilot | test autopilot: forest trail to the altar, sneaking to the relic |

Browser (Chrome over CDP, real key/mouse input, Web (test) build on 8061):

```sh
node tools/web_step0.mjs      http://127.0.0.1:8061/index.html screenshots/s0   # trees, slide, log jump, hiding, fps
node tools/web_map.mjs        http://127.0.0.1:8061/index.html screenshots/s2   # M map, click travel, save restore
node tools/web_zombies.mjs    http://127.0.0.1:8061/index.html screenshots/s3   # sneak, sprint noise, hits, fps
node tools/web_relic.mjs      http://127.0.0.1:8061/index.html screenshots/s4   # E pickup, saved
node tools/web_ending.mjs     http://127.0.0.1:8061/index.html screenshots/s5_web
node tools/web_intro.mjs      http://127.0.0.1:8061/index.html screenshots/s6
node tools/web_playthrough.mjs http://127.0.0.1:8061/index.html screenshots/s7  # the whole chapter
node tools/browser_check.mjs  "http://127.0.0.1:8061/index.html?area=ruins&fresh=1&phase=4" out.png 16   # quick fps
```

Harness note: with Chrome DevTools console events enabled (`Runtime.enable`) a page that prints a lot stops advancing
until input arrives. Players are unaffected; the scripts that need long input-free waits read `window.__events` instead.

URL parameters (test builds): `area=forest|ruins`, `fresh=1`, `autostart=1`, `phase=0..5`, `trail=0..1`, `altar=<m>`,
`held=1`, `relic=1`, `stalker=<m>`, `zscene=sneak`, `scene=trunk|log|hide`, `trace=1`, `map=1`, `travel=<area>`.

## Controls

WASD move, mouse look (click to capture), Shift sprint, Ctrl/C crouch, Space jump, E use, M map, R restart after the
ending, Esc release the mouse. (T skips a day phase in test builds only.)
