// Full-loop browser test of the web export via Chrome DevTools Protocol (headed Chrome, GPU on).
// Usage: node tools/web_loop.mjs http://127.0.0.1:8060/index.html screenshots/final
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, outPrefix] = process.argv.slice(2);
const chrome = "C:/Program Files/Google/Chrome/Application/chrome.exe";
const port = 9400 + Math.floor(Math.random() * 400);
const prof = mkdtempSync(join(tmpdir(), "tfloop-"));
const proc = spawn(chrome, [`--remote-debugging-port=${port}`, `--user-data-dir=${prof}`, "--no-first-run",
  "--window-size=1296,800", "--autoplay-policy=no-user-gesture-required", "--disable-background-timer-throttling",
  "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {}; const logs = [];
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; }
  if (m.method === "Runtime.consoleAPICalled") logs.push(m.params.args.map(a => a.value ?? a.description).join(" ")); };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
const results = [];
const step = (name, ok, info = "") => { results.push({ name, ok, info }); console.log(`${ok ? "PASS" : "FAIL"} ${name} ${info}`); };
const KEYS = { w: ["KeyW", 87, "w"], t: ["KeyT", 84, "t"], r: ["KeyR", 82, "r"], shift: ["ShiftLeft", 16, ""] };
const key = (k, type) => { const [code, vk, text] = KEYS[k];
  return send("Input.dispatchKeyEvent", { type, code, key: text || "Shift", windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk, text: type === "keyDown" ? text : undefined }); };
const tap = async k => { await key(k, "keyDown"); await sleep(80); await key(k, "keyUp"); await sleep(250); };
const hold = async (k, ms) => { await key(k, "keyDown"); const t0 = Date.now(); while (Date.now() - t0 < ms) { await sleep(100); await send("Input.dispatchKeyEvent", { type: "rawKeyDown", code: KEYS[k][0], key: KEYS[k][2], windowsVirtualKeyCode: KEYS[k][1], autoRepeat: true }); } await key(k, "keyUp"); };
const click = async () => { for (const type of ["mousePressed", "mouseReleased"]) await send("Input.dispatchMouseEvent", { type, x: 640, y: 400, button: "left", clickCount: 1 }); };
const fps = async (ms = 5000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const shot = async name => { const s = await send("Page.captureScreenshot", { format: "png" }); const p = `${outPrefix}_${name}.png`; writeFileSync(p, Buffer.from(s.result.data, "base64")); return p; };
const godotLog = re => logs.some(l => re.test(l));
const waitLog = async (re, ms = 30000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { if (godotLog(re)) return true; await sleep(100); } return false; };
await send("Runtime.enable"); await send("Page.enable");

// 1) fresh start, daytime
await send("Page.navigate", { url: base }); await sleep(14000);
step("loads and builds world", godotLog(/\[world\] trees/), "");
await click(); await sleep(500);
let f = await fps(); step("fps day (spawn)", f.avg >= 30, JSON.stringify(f)); const fDay = f;
await shot("1_day_start");
// 2) walk + sprint along the trail
await hold("w", 3000);
await key("shift", "keyDown"); await hold("w", 2500); await key("shift", "keyUp");
await shot("2_walked");
// 3) skip to twilight (Morning -> Afternoon -> Twilight): lanterns + stalker
await tap("t"); await tap("t"); await sleep(2500);
await shot("3_twilight");
await tap("t"); await sleep(1500);  // Night
f = await fps(6000); step("fps night (stalker active, lanterns lit)", f.avg >= 30, JSON.stringify(f)); const fNight = f;
await shot("4_night");
// 4) persistence: reload the page; phase should be restored (Night/after), not Morning
await sleep(1500);
await send("Page.reload", { ignoreCache: true }); logs.length = 0; await sleep(14000);
step("save restored after reload", godotLog(/\[save\] loaded/), logs.filter(l => /\[save\]/.test(l)).join(" | "));
await shot("5_after_reload");
// 5) the ending: start at night near the altar, walk into it, then R to restart
logs.length = 0;
await send("Page.navigate", { url: base + "?phase=4&altar=5" });
await waitLog(/\[game\] lanterns/); await sleep(1200);
await click(); await sleep(200);
await hold("w", 2500); await sleep(4000);
step("altar win at night", godotLog(/altar remembers you/), "");
await shot("6_win");
await tap("r"); await sleep(12000);
await shot("7_restarted");
step("R restarts after the win", godotLog(/\[game\] restart/), "");
// 6) altar in daylight: hint
await send("Page.navigate", { url: base + "?phase=2&altar=7" }); await sleep(14000);
await shot("8_altar_day");
f = await fps(4000); step("fps altar clearing", f.avg >= 30, JSON.stringify(f));
console.log("GODOT LOG:\n" + logs.filter(l => l.startsWith("[")).join("\n"));
console.log(JSON.stringify({ fpsDay: fDay, fpsNight: fNight, results }, null, 1));
ws.close(); proc.kill(); process.exit(0);
