// fps at the four Phase A spots (+ swamp / trader once they exist). node tools/web_fps.mjs <url> <shots-prefix> [extra url params]
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out, extra = ""] = process.argv.slice(2);
const port = 9750 + Math.floor(Math.random() * 200);
const proc = spawn("C:/Program Files/Google/Chrome/Application/chrome.exe", [`--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tfchrome-"))}`,
  "--no-first-run", "--window-size=1296,800", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; } };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
const KEYS = { E: ["KeyE", 69, "e"], Tab: ["Tab", 9, ""], X: ["KeyX", 88, "x"], T: ["KeyT", 84, "t"], W: ["KeyW", 87, "w"], Ctrl: ["ControlLeft", 17, ""] };
const down = async k => { const [code, vk, t] = KEYS[k]; const p = { type: t ? "keyDown" : "rawKeyDown", code, key: k === "Tab" ? "Tab" : (t || "Control"), windowsVirtualKeyCode: vk }; if (t) p.text = t; await send("Input.dispatchKeyEvent", p); };
const up = async k => { const [code, vk, t] = KEYS[k]; await send("Input.dispatchKeyEvent", { type: "keyUp", code, key: k === "Tab" ? "Tab" : (t || "Control"), windowsVirtualKeyCode: vk }); };
const key = async k => { await down(k); await sleep(90); await up(k); };
const click = async (x = 648, y = 400) => { for (const type of ["mousePressed", "mouseReleased"]) { await send("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 }); await sleep(60); } };
let n = 0; const shot = async name => { const s = await send("Page.captureScreenshot", { format: "png" }); const f = `${out}_${String(++n).padStart(2, "0")}_${name}.png`; writeFileSync(f, Buffer.from(s.result.data, "base64")); console.log("shot", f); };
const events = () => ev("JSON.stringify(window.__events || [])").then(s => JSON.parse(s || "[]"));
const waitEv = async (re, ms = 15000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { if ((await events()).some(x => re.test(x))) return true; await sleep(120); } return false; };
const clearEv = () => ev("window.__events = []");
const status = async () => JSON.parse(await ev("JSON.stringify(window.__status || {})") || "{}");
const cmd = c => ev(`window.__cmd(${JSON.stringify(c)})`);
const fps = async (ms = 5000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const res = []; const check = (nm, ok, info = "") => { res.push({ nm, ok, info }); console.log(`${ok ? "PASS" : "FAIL"} ${nm} ${info}`); };
const fpsLog = {};
const inv = async () => JSON.parse(await ev("JSON.stringify(window.__inv || null)") || "null");

const spots = (process.env.SPOTS || "gather,fire,sit,hyena").split(",");
await send("Runtime.enable"); await send("Page.enable");
await send("Page.navigate", { url: base + "?area=forest&fresh=1&phase=1" + (extra ? "&" + extra : "") });
check("forest loaded", await waitEv(/ready forest/, 120000));
for (let i = 0; i < 200 && (await status()).busy !== false; i++) await sleep(200);
await click(); await sleep(1500);
const measure = async (nm, ms = 6000) => { await sleep(1500); fpsLog[nm] = await fps(ms); console.log("fps", nm, JSON.stringify(fpsLog[nm])); await shot(nm); };
if (spots.includes("gather")) { await cmd("surv toforage"); await measure("gather_day"); }
if (spots.includes("fire") || spots.includes("sit")) {
  await key("T"); await sleep(300); await key("T"); await sleep(1500);
  await cmd("surv litfire"); await sleep(300); await cmd("surv tofire");
  await measure("fire_twilight");
  await key("X"); await sleep(1800); await measure("sit_fire"); await key("X"); await sleep(1200);
}
if (spots.includes("hyena")) {
  await key("T"); await sleep(1500); await cmd("surv away 32"); await cmd("surv stats 100 90");
  await cmd("surv pack 10"); await sleep(2500); await cmd("surv face hyena");
  await measure("hyena_night");
}
for (const s of spots.filter(s => s.startsWith("cmd:"))) { await cmd(s.slice(4).replace(/_/g, " ")); await measure(s.slice(4)); }
console.log("FPS " + JSON.stringify(fpsLog));
ws.close(); proc.kill(); process.exit(0);
