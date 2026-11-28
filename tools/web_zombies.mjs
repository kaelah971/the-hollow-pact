// Step 3 browser check: sneak behind a zombie crouched (unnoticed), sprint (heard -> chase), get hit twice
// (knocked down -> respawn), fps with all zombies awake at the plaza. Real key input via CDP.
// Usage: node tools/web_zombies.mjs http://127.0.0.1:8061/index.html screenshots/s3
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9700 + Math.floor(Math.random() * 200);
const proc = spawn("C:/Program Files/Google/Chrome/Application/chrome.exe", [`--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tfchrome-"))}`,
  "--no-first-run", "--window-size=1296,800", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {}; let logs = [];
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; }
  if (m.method === "Runtime.consoleAPICalled") logs.push(m.params.args.map(a => a.value ?? a.description).join(" ")); };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
const K = { d: ["KeyD", 68, "d"], c: ["KeyC", 67, "c"], shift: ["ShiftLeft", 16, "Shift"] };
const down = k => send("Input.dispatchKeyEvent", { type: "keyDown", code: K[k][0], key: K[k][2], windowsVirtualKeyCode: K[k][1], text: k === "shift" ? undefined : K[k][2] });
const up = k => send("Input.dispatchKeyEvent", { type: "keyUp", code: K[k][0], key: K[k][2], windowsVirtualKeyCode: K[k][1] });
const fps = async (ms = 4000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); };
const trace = () => { const l = logs.filter(x => x.startsWith("[trace]")).pop(); if (!l) return null; const o = {}; for (const kv of l.slice(8).split(" ")) { const [k, v] = kv.split("="); o[k] = isNaN(+v) ? v : +v; } return o; };
const waitLog = async (re, ms = 30000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { if (logs.some(x => re.test(x))) return true; await sleep(100); } return false; };
const load = async q => { logs = []; await send("Page.navigate", { url: base + "?" + q }); for (let i = 0; i < 400 && !trace(); i++) await sleep(100); await sleep(1000);
  for (const type of ["mousePressed", "mouseReleased"]) await send("Input.dispatchMouseEvent", { type, x: 640, y: 400, button: "left", clickCount: 1 }); await sleep(300); };
const res = []; const check = (n, ok, info = "") => { res.push({ n, ok }); console.log(`${ok ? "PASS" : "FAIL"} ${n} ${info}`); };
await send("Runtime.enable"); await send("Page.enable");

await load("area=ruins&fresh=1&phase=2&zscene=sneak&trace=1");
await down("c"); await down("d"); await sleep(2800); let t = trace(); await shot("1_sneak");
check("crouch-walking behind it: unnoticed", t.z_state === 0 && t.crouch === "true", `z_state=${t.z_state} dist=${t.z_dist}`);
await up("d"); await up("c"); await sleep(300);
await down("shift"); await down("d"); await sleep(1200); t = trace(); await up("d"); await up("shift");
check("sprinting: it hears her and chases", t.z_state === 1, `z_state=${t.z_state} dist=${t.z_dist}`);
await sleep(1500); await shot("2_chase");
const hit = await waitLog(/zombie hit \(1\/2\)/, 15000);
await sleep(200); await shot("3_hit");
const down2 = await waitLog(/they dragged you down/, 15000);
check("two hits knock her down", hit && down2);
await sleep(1600); await shot("4_knocked_down");
await sleep(5000); t = trace();
check("respawned, controls back", t.busy === "false", `hits=${t.hits}`);
await load("area=ruins&fresh=1&phase=2&pos=0,-30&trace=1");
await sleep(2000); await shot("5_plaza");
const f = await fps(); check("fps at the plaza with all zombies awake", f.avg >= 55, JSON.stringify(f));
console.log(JSON.stringify({ fps_plaza: f, pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length }));
ws.close(); proc.kill(); process.exit(0);
