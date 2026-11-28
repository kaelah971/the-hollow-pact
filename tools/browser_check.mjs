// Usage: node tools/browser_check.mjs <url> <out.png> [waitSeconds] [jsToRunBeforeShot]
// Launches a headed Chrome (GPU on, temp profile), loads url, waits, measures rAF fps, screenshots via CDP.
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [url, out, waitS = "12", preJs = ""] = process.argv.slice(2);
const chrome = "C:/Program Files/Google/Chrome/Application/chrome.exe";
const port = 9333 + Math.floor(Math.random() * 500);
const prof = mkdtempSync(join(tmpdir(), "tfchrome-"));
const p = spawn(chrome, [`--remote-debugging-port=${port}`, `--user-data-dir=${prof}`, "--no-first-run",
  "--window-size=1296,800", "--autoplay-policy=no-user-gesture-required", "--disable-background-timer-throttling",
  "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const tab = tabs.find(t => t.type === "page");
const ws = new WebSocket(tab.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {}; const logs = [];
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; }
  if (m.method === "Runtime.consoleAPICalled") logs.push(m.params.args.map(a => a.value ?? a.description).join(" "));
  if (m.method === "Runtime.exceptionThrown") logs.push("EXC " + m.params.exceptionDetails.text); };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
await send("Runtime.enable"); await send("Page.enable");
await send("Page.navigate", { url });
await sleep(+waitS * 1000);
if (preJs) { await ev(preJs); await sleep(3000); }
const fps = await ev(`new Promise(r=>{let n=0;const t0=performance.now();function f(){n++;if(performance.now()-t0<5000)requestAnimationFrame(f);else r(Math.round(n*1000/(performance.now()-t0)))}requestAnimationFrame(f)})`);
const gl = await ev(`(()=>{const c=document.createElement('canvas').getContext('webgl2');const d=c&&c.getExtension('WEBGL_debug_renderer_info');return d?c.getParameter(d.UNMASKED_RENDERER_WEBGL):'?'})()`);
const shot = await send("Page.captureScreenshot", { format: "png" });
writeFileSync(out, Buffer.from(shot.result.data, "base64"));
console.log(JSON.stringify({ fps_raf: fps, gpu: gl, logs: logs.slice(-25) }, null, 1));
ws.close(); p.kill(); process.exit(0);
