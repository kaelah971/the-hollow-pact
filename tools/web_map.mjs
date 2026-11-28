// Step 2 browser check: M opens the parchment map, clicking the Ruins travels there (dotted path + fade),
// the area is saved and restored on reload. Real key/mouse input via CDP.
// Usage: node tools/web_map.mjs http://127.0.0.1:8061/index.html screenshots/s2
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9600 + Math.floor(Math.random() * 300);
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
const key = async (code, vk, k) => { await send("Input.dispatchKeyEvent", { type: "keyDown", code, key: k, windowsVirtualKeyCode: vk, text: k }); await sleep(80); await send("Input.dispatchKeyEvent", { type: "keyUp", code, key: k, windowsVirtualKeyCode: vk }); };
const click = async (x, y) => { await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y }); await sleep(60);
  for (const type of ["mousePressed", "mouseReleased"]) { await send("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 }); await sleep(40); } };
const fps = async (ms = 4000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); };
const waitLog = async (re, ms = 40000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { const l = logs.find(x => re.test(x)); if (l) return l; await sleep(100); } return null; };
const res = []; const check = (n, ok, info = "") => { res.push({ n, ok }); console.log(`${ok ? "PASS" : "FAIL"} ${n} ${info}`); };
await send("Runtime.enable"); await send("Page.enable");

await send("Page.navigate", { url: base + "?area=forest&fresh=1&phase=1" });
check("forest loaded", !!(await waitLog(/\[game\] forest lanterns/)));
await sleep(1500);
await click(640, 400); await sleep(300);
await key("KeyM", 77, "m");
const open = await waitLog(/\[map\] open/, 5000);
check("M opens the map", !!open);
await sleep(600); await shot("1_map");
const dpr = await ev("window.devicePixelRatio");
const m = /ruins=(\d+),(\d+)/.exec(open || "");
const rx = +m[1] / dpr, ry = +m[2] / dpr;
await click(rx, ry);
check("click on the Ruins starts travel", !!(await waitLog(/\[map\] travel forest -> ruins/, 4000)));
await sleep(1300); await shot("2_travelling");
const arrived = await waitLog(/\[game\] ruins lanterns/, 30000);
check("Ruins loaded after travel", !!arrived);
await sleep(700); await shot("3_arrival_card");
await sleep(3500); await shot("4_ruins");
const f = await fps(); check("fps in the ruins after travel", f.avg >= 55, JSON.stringify(f));
// reload with no params: the save must bring her back to the Ruins
logs = [];
await send("Page.navigate", { url: base + "?autostart=1" });
const loaded = await waitLog(/\[save\] loaded: area=ruins/, 30000);
check("reload restores the Ruins from the save", !!loaded, loaded || "");
check("ruins scene after reload", !!(await waitLog(/\[game\] ruins lanterns/, 30000)));
console.log(JSON.stringify({ pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length }));
ws.close(); proc.kill(); process.exit(0);
