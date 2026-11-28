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
