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
for t in test_step0 test_gameplay test_save test_ruins test_travel test_zombies test_relic test_intro test_pilot test_survival; do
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
| test_survival | backpack + stacking, forage pickup, pigs/hyenas spawn, sneak kill, carry, campfire build/butcher/light/cook/eat, add wood, sit + heal + faster time, hunger, hyena pack at night + pack breaks, save/reload (inventory, health, fire) |
| test_keep | The Keep: its own scene, the gate and the walls, the garrison and the thief lord, the howling relic on the dais, the map unsealing it, and carrying it to the altar ending the chapter (10 checks) |
| test_curse | Phase C: the full moon on every second night, the midnight summoning, the wolves hunting her, light holding them off, two rounds to put one down, dawn turning them back, the thief who takes the relic and drops it when he dies, the ward and mending (34 checks) |
| test_phase_b | Phase B in one suite: coins from chests/bodies + hides, tents (build, sleep, move), the trader and his shop, weapons (aim, arrow flight, rifle kill, gunshot noise, knife vs the dead, 1-4 keys), the swamp (depth, wading, no tent in water), fishing (cast, bite, tension fight, cooking the catch), the map and the legend, save/reload of all of it |

Browser (Chrome over CDP, real key/mouse input, Web (test) build on 8061):

```sh
node tools/web_step0.mjs      http://127.0.0.1:8061/index.html screenshots/s0   # trees, slide, log jump, hiding, fps
node tools/web_map.mjs        http://127.0.0.1:8061/index.html screenshots/s2   # M map, click travel, save restore
node tools/web_zombies.mjs    http://127.0.0.1:8061/index.html screenshots/s3   # sneak, sprint noise, hits, fps
node tools/web_relic.mjs      http://127.0.0.1:8061/index.html screenshots/s4   # E pickup, saved
node tools/web_ending.mjs     http://127.0.0.1:8061/index.html screenshots/s5_web
node tools/web_intro.mjs      http://127.0.0.1:8061/index.html screenshots/s6
node tools/web_playthrough.mjs http://127.0.0.1:8061/index.html screenshots/s7  # the whole chapter
node tools/web_survival.mjs   http://127.0.0.1:8061/index.html screenshots/a/a  # Phase A: gather, hunt, carry, fire, cook, eat, sit, hyenas, save
node tools/web_phase_b.mjs    http://127.0.0.1:8061/index.html screenshots/b    # Phase B: shop, bow, tent, swamp, fishing, rifle, save/reload (41 checks)
node tools/browser_check.mjs  "http://127.0.0.1:8061/index.html?area=ruins&fresh=1&phase=4" out.png 16   # quick fps
```

Harness note: with Chrome DevTools console events enabled (`Runtime.enable`) a page that prints a lot stops advancing
until input arrives. Players are unaffected; the scripts that need long input-free waits read `window.__events` instead.

URL parameters (test builds): `area=forest|ruins`, `fresh=1`, `autostart=1`, `phase=0..5`, `trail=0..1`, `altar=<m>`,
`held=1`, `relic=1`, `stalker=<m>`, `zscene=sneak`, `scene=trunk|log|hide`, `trace=1`, `map=1`, `travel=<area>`.

## Controls

WASD move, mouse look (click to capture), Shift sprint, Ctrl/C crouch, Space jump, E use/interact, LMB attack or shoot,
RMB aim (bow) / hold to reel (fishing), 1-4 weapons (knife, bow, rifle, rod), V first person / over the shoulder, Q ward and F mending (once a relic
comes home), Tab/I backpack, X sit, M map, R restart
after the ending, Esc release the mouse. (T skips a day phase in test builds only.)

## Survival assets and test switches

- Animals: Meshy text-to-3D (meshy-6-lite preview + refine), sources in `assets/animals/src/` (ignored by Godot,
  not exported). `tools/bake_animals.gd` bakes them to `assets/animals/*_mesh.res` + 512 px albedo PNGs.
  They are not rigged (Meshy auto-rigging is humanoid-only): legs swing in a vertex shader (`animal.gd`).
- Extra player clips (slash, sit_enter/idle/exit, kneel) come from the Quaternius pack via `tools/extract_clips.gd`.
- URL params (test build): `give=stick:3,raw_meat:1`, `herd=12`, `pack=14`, `carry=1`, `hand=bow|gun|rod`, `aim=1`,
  `fishfight=1`, `front=<deg>` (look at her from the front), `wolves=<m>` (two werewolves in front), `thief=<m>` (a thief in front), `freeze=1` (the Keep garrison back at its posts),
  `first=1` (first person), `inreeds=1` (stand in the reeds), `heal=<n>` (n relics
  home), `ward=1` (cast the ward); `perf=nosurv|noanimals|noforage` for fps A/B.
  `window.__cmd("surv <cmd>")`: give, herd, pack, behind, tobody, tofire, toforage, away, stats, face, carrynow,
  coins, pos, trail, hand, fire, zombie, fishfight, facepond.

## phase B assets

- The trader: Meshy preview + refine + rig (`assets/trader/src/`, ignored, not exported). `tools/bake_rigged.gd`
  loads the rigged GLB with GLTFDocument, renames the Mixamo bones to the Godot humanoid profile through
  `anim/mixamo_bonemap.tres`, strips every material and saves a 0.55 MB skinned `assets/trader/trader.scn` plus one
  512 px albedo, so he plays her idle/interact clips. The raw GLB is 9.2 MB and never ships.
- Cart, bow and rifle: `tools/bake_props.gd` -> `*_mesh.res` + albedo (`assets/props/cart_*`, `assets/weapons/*`).
- The swamp and the campfires are built from primitives and MultiMeshes at load time: no image files, one draw call
  for the water, one for the reeds.
- `window.__shop` (shop button rectangles + coins + pack), `window.__map` (place positions on the parchment) and
  `window.__inv` (backpack slots) are published by the test build so the harness can click them for real.
