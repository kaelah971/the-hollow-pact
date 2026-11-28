# Web export & serve (verified)

Godot: `C:\tools\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`
Renderer: Compatibility (WebGL 2). Preset "Web", thread support OFF (single-threaded, no SharedArrayBuffer needed).

```sh
# from C:\dev\games\the-forgotten-godot (Git Bash)
G="/c/tools/godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
"$G" --headless --path . --import
"$G" --headless --path . --export-release "Web" build/web/index.html

# serve
python tools/serve.py 8060          # -> http://127.0.0.1:8060/index.html

# automated browser check (headed Chrome over CDP: rAF fps + screenshot + console)
node tools/browser_check.mjs http://127.0.0.1:8060/index.html screenshots/check.png 12
```

Step 0 result: test scene ran in Chrome 60 fps (ANGLE D3D11, Intel Iris Xe) — screenshots/step0_web.png

## Tests

```sh
"$G" --headless --path . -s tools/test_gameplay.gd   # stalker, lanterns, respawn, altar (16 checks)
"$G" --headless --path . -s tools/test_save.gd       # save/load round trip (7 checks)
node tools/web_loop.mjs http://127.0.0.1:8060/index.html screenshots/final   # full loop in Chrome
```

Web test hooks (URL params, reuse the screenshot hooks): `?phase=0..5`, `&trail=0..1`, `&altar=<m>`, `&stalker=<m>`.

## Step 8 result (final build, Chrome, Intel Iris Xe, ~1600x880 canvas)

| scene | avg fps | worst frame |
|---|---|---|
| day, spawn | 57 | 34 |
| night, stalker active, lanterns lit | 58 | 39 |
| altar clearing | 60 | 38 |

Full loop: load -> walk/sprint -> T to twilight/night -> reload restores save -> walk into altar at night -> win card -> R restarts. All PASS.

## Controls

WASD move, mouse look (click to capture), Shift sprint, Esc release mouse, R restart after the ending, T skip phase (test key).
