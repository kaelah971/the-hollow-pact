// Load-time probe: title -> click Begin -> timing events (no console subscription).
import { spawn } from "node:child_process";
import { mkdtempSync, writeFileSync } from "node:fs"; import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9300 + Math.floor(Math.random() * 90);
const proc = spawn("C:/Program Files/Google/Chrome/Application/chrome.exe", [`--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tfchrome-"))}`, "--no-first-run", "--window-size=1296,800", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; } };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, returnByValue: true })).result?.result?.value;
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); };
const clickBegin = async () => {
  let b = null; for (let i = 0; i < 600 && !b; i++) { b = JSON.parse((await ev("JSON.stringify(window.__begin || null)")) || "null"); if (!b) await sleep(250); }
  const dpr = await ev("window.devicePixelRatio");
  const x = b[0] / dpr, y = b[1] / dpr;
  await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
  for (const type of ["mousePressed", "mouseReleased"]) { await send("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 }); await sleep(50); }
};
await send("Page.enable");
const tNav = Date.now();
await send("Page.navigate", { url: base + "?fresh=1" });
let k = 0;
while (Date.now() - tNav < 120000) {
  const r = await ev("window.__title_ready || 0");
  if (r) { console.log(`title ready (preload + warm-up behind the title): ${((Date.now() - tNav) / 1000).toFixed(1)}s after navigation (warm-up ${r} ms)`); break; }
  if (out && k < 6 && Date.now() - tNav > 4000 + k * 2500) await shot("title" + k++);
  await sleep(250);
}
await sleep(500);
const t0 = Date.now();
await clickBegin();
let shots = 0, seen = 0, lastShot = 0;
while (Date.now() - t0 < 90000) {
  const e = JSON.parse((await ev("JSON.stringify(window.__events || [])")) || "[]");
  for (; seen < e.length; seen++) console.log(`${((Date.now() - t0) / 1000).toFixed(1)}s  ${e[seen]}`);
  if (out && Date.now() - lastShot > 2500 && shots < 6) { lastShot = Date.now(); await shot("load" + shots++); }
  if (e.some(x => x.startsWith("timing first_frames"))) break;
  await sleep(200);
}
console.log(`total to first frames (wall): ${((Date.now() - t0) / 1000).toFixed(1)}s`);
ws.close(); proc.kill(); process.exit(0);
