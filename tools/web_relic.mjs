// Step 4 browser check: E at the pedestal takes the relic (burst + banner), it rides on her back, saved.
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9750 + Math.floor(Math.random() * 200);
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
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); };
const waitLog = async (re, ms = 30000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { if (logs.some(x => re.test(x))) return true; await sleep(100); } return false; };
const fps = async (ms = 4000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const res = []; const check = (n, ok, info = "") => { res.push({ n, ok }); console.log(`${ok ? "PASS" : "FAIL"} ${n} ${info}`); };
await send("Runtime.enable"); await send("Page.enable");
await send("Page.navigate", { url: base + "?area=ruins&fresh=1&phase=4&relic=1" });
check("ruins loaded", await waitLog(/\[game\] ruins lanterns/));
await sleep(2500);
for (const type of ["mousePressed", "mouseReleased"]) await send("Input.dispatchMouseEvent", { type, x: 640, y: 400, button: "left", clickCount: 1 });
await sleep(300); await shot("1_pedestal");
await key("KeyE", 69, "e");
check("E takes the relic", await waitLog(/\[game\] relic taken/, 5000));
await sleep(950); await shot("2_burst");
await sleep(900); await shot("3_banner");
await sleep(6000); await shot("4_on_her_back");
const f = await fps(); check("fps in the tower at night", f.avg >= 55, JSON.stringify(f));
logs = []; await send("Page.navigate", { url: base + "?autostart=1" });
check("reload keeps the relic (saved)", await waitLog(/\[save\] loaded: area=ruins .* relic=true/, 30000));
console.log(JSON.stringify({ pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length }));
ws.close(); proc.kill(); process.exit(0);
