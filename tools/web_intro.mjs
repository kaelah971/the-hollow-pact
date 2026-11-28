// Step 6 browser check: title screen -> click Begin -> the wake-up intro plays -> first objective.
// No DevTools console subscription here (with it, Chrome stalls a printing page without input: a harness artifact).
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9850 + Math.floor(Math.random() * 100);
const proc = spawn("C:/Program Files/Google/Chrome/Application/chrome.exe", [`--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tfchrome-"))}`,
  "--no-first-run", "--window-size=1296,800", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; } };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, returnByValue: true, awaitPromise: true })).result?.result?.value;
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); };
await send("Page.enable");
await send("Page.navigate", { url: base + "?fresh=1" });
await sleep(9000); await shot("0_title");
// the Begin button sits at the centre, ~0.11 of the height below it (title layout)
const vw = await ev("window.innerWidth"), vh = await ev("window.innerHeight");
const bx = vw / 2, by = vh / 2 + vh * 0.111;
if (process.argv[4] === "enter") {
  await send("Input.dispatchKeyEvent", { type: "keyDown", code: "Enter", key: "Enter", windowsVirtualKeyCode: 13 });
  await send("Input.dispatchKeyEvent", { type: "keyUp", code: "Enter", key: "Enter", windowsVirtualKeyCode: 13 });
} else {
  await send("Input.dispatchMouseEvent", { type: "mouseMoved", x: bx, y: by });
  for (const type of ["mousePressed", "mouseReleased"]) { await send("Input.dispatchMouseEvent", { type, x: bx, y: by, button: "left", clickCount: 1 }); await sleep(60); }
}
const t0 = Date.now(); const at = async (ms, n) => { const w = ms - (Date.now() - t0); if (w > 0) await sleep(w); await shot(n); };
let done = false; let k = 0;
while (Date.now() - t0 < 50000 && !done) {
  await sleep(1000); k++;
  if (k % 3 === 0) await shot("t" + String(k).padStart(2, "0"));
  done = !!(await ev("window.__intro_done === true"));
}
console.log((done ? "PASS" : "FAIL") + ` intro played through after Begin (done after ${((Date.now() - t0) / 1000).toFixed(1)} s)`);
ws.close(); proc.kill(); process.exit(0);
