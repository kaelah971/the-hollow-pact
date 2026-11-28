// Step 5 browser check: at night without the relic the altar says it needs what was taken; with the relic,
// walking in plays the ending (beam, fade, card). Real key input via CDP.
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9800 + Math.floor(Math.random() * 150);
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
const hold = async (ms) => { await send("Input.dispatchKeyEvent", { type: "keyDown", code: "KeyW", key: "w", windowsVirtualKeyCode: 87, text: "w" }); await sleep(ms); await send("Input.dispatchKeyEvent", { type: "keyUp", code: "KeyW", key: "w", windowsVirtualKeyCode: 87 }); };
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); };
const waitLog = async (re, ms = 30000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { if (logs.some(x => re.test(x))) return true; await sleep(100); } return false; };
const fps = async (ms = 3000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const res = []; const check = (n, ok, info = "") => { res.push({ n, ok }); console.log(`${ok ? "PASS" : "FAIL"} ${n} ${info}`); };
const click = async () => { for (const type of ["mousePressed", "mouseReleased"]) await send("Input.dispatchMouseEvent", { type, x: 640, y: 400, button: "left", clickCount: 1 }); };
await send("Runtime.enable"); await send("Page.enable");
// without the relic
await send("Page.navigate", { url: base + "?area=forest&fresh=1&phase=4&altar=5" });
await waitLog(/\[game\] forest lanterns/); await sleep(1500); await click(); await sleep(300);
await hold(1500); await sleep(800); await shot("1_needs_relic");
check("no ending without the relic", !logs.some(l => /altar remembers/.test(l)));
// with the relic
logs = [];
await send("Page.navigate", { url: base + "?area=forest&fresh=1&phase=4&altar=5&held=1" });
await waitLog(/\[game\] forest lanterns/); await sleep(1500); await click(); await sleep(300);
await hold(1500);
check("walking in with the relic starts the ending", await waitLog(/altar remembers you/, 5000));
await sleep(2600); await shot("2_beam");
const f = await fps(2000); check("fps during the beam", f.avg >= 55, JSON.stringify(f));
await sleep(6000); await shot("3_card");
console.log(JSON.stringify({ pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length }));
ws.close(); proc.kill(); process.exit(0);
