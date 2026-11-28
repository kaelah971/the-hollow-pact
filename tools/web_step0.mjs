// Step 0 browser checks: tree stop + slide, log jump, hiding from the stalker, fps. Real key input via CDP.
// Usage: node tools/web_step0.mjs http://127.0.0.1:8060/index.html screenshots/s0
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9500 + Math.floor(Math.random() * 300);
const proc = spawn("C:/Program Files/Google/Chrome/Application/chrome.exe", [`--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tfs0-"))}`,
  "--no-first-run", "--window-size=1296,800", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {}; let logs = [];
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; }
  if (m.method === "Runtime.consoleAPICalled") logs.push(m.params.args.map(a => a.value ?? a.description).join(" ")); };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
const K = { w: ["KeyW", 87, "w"], d: ["KeyD", 68, "d"], c: ["KeyC", 67, "c"], space: ["Space", 32, " "] };
const down = k => send("Input.dispatchKeyEvent", { type: "keyDown", code: K[k][0], key: K[k][2], windowsVirtualKeyCode: K[k][1], text: K[k][2] });
const up = k => send("Input.dispatchKeyEvent", { type: "keyUp", code: K[k][0], key: K[k][2], windowsVirtualKeyCode: K[k][1] });
const fps = async (ms = 4000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); };
const trace = () => {
  const l = logs.filter(x => x.startsWith("[trace]")).pop(); if (!l) return null;
  const o = {}; for (const kv of l.slice(8).split(" ")) { const [k, v] = kv.split("="); o[k] = isNaN(+v) ? v : +v; } return o;
};
const load = async q => {
  logs = []; await send("Page.navigate", { url: base + "?" + q });
  for (let i = 0; i < 300 && !trace(); i++) await sleep(100);
  await sleep(800);
  for (const type of ["mousePressed", "mouseReleased"]) await send("Input.dispatchMouseEvent", { type, x: 640, y: 400, button: "left", clickCount: 1 });
  await sleep(300);
};
const res = [];
const check = (n, ok, info) => { res.push({ n, ok, info }); console.log(`${ok ? "PASS" : "FAIL"} ${n} ${info}`); };
await send("Runtime.enable"); await send("Page.enable");

// 1) walk into a tree, then slide along it
await load("phase=1&scene=trunk&trace=1");
await down("w"); await sleep(2200); let t = trace(); await shot("1_tree_stop");
check("stops at trunk", t.trunk_d > t.trunk_r + 0.25, `dist=${t.trunk_d} r=${t.trunk_r}`);
await down("d"); await sleep(1500); t = trace(); await up("d"); await up("w"); await shot("2_tree_slide");
check("slides along trunk, never inside", t.trunk_d > t.trunk_r + 0.25, `dist=${t.trunk_d}`);
let f = await fps(); check("fps forest day", f.avg >= 50 && f.min >= 25, JSON.stringify(f)); const fDay = f;

// 2) jump a log across the trail
await load("phase=1&scene=log&trace=1");
await down("w"); let jumped = false; let maxY = 0;
for (let i = 0; i < 80; i++) {
  await sleep(0);
  await sleep(50); t = trace(); if (!t) continue; maxY = Math.max(maxY, t.y);
  if (!jumped && t.log_prog > -1.6) { await down("space"); jumped = true; await sleep(120); await shot("3_log_jump"); await up("space"); }
}
await up("w"); t = trace(); await shot("4_after_log");
check("jumped over the log", t.log_prog > 0.8 && t.peak > 0.5 && t.jumps >= 1, `progress=${t.log_prog} peak=${t.peak} jumps=${t.jumps}`);

// 3) hide: crouch behind a trunk at night while the stalker hunts
await load("phase=4&scene=hide&trace=1");
await down("c"); await sleep(2500); t = trace(); await shot("5_hidden");
check("crouched behind trunk: hidden, stalker searching", t.crouch === "true" && t.hidden === "true" && t.st_state === 1, `hidden=${t.hidden} state=${t.st_state} detects=${t.st_detects}`);
f = await fps(); check("fps night with stalker", f.avg >= 50 && f.min >= 25, JSON.stringify(f)); const fNight = f;
await up("c"); await sleep(1500); t = trace(); await shot("6_stood_up");
check("standing up: stalker hunts again", t.st_state === 0, `state=${t.st_state} detects=${t.st_detects}`);
console.log(JSON.stringify({ fDay, fNight, pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length }));
ws.close(); proc.kill(); process.exit(0);
