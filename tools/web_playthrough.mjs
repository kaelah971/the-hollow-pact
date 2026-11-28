// Step 7: play the whole chapter in the browser (Web test build).
// Real input: title click, M + map clicks, E for the relic. Long walks use the test-build autopilot
// (real physics and collisions, A* around obstacles, careful sneaking, jumps when blocked) via window.__cmd.
// No DevTools console subscription (it stalls a printing page in this harness); state comes from window.__status/__events.
// Usage: node tools/web_playthrough.mjs http://127.0.0.1:8061/index.html screenshots/s7
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9400 + Math.floor(Math.random() * 300);
const proc = spawn("C:/Program Files/Google/Chrome/Application/chrome.exe", [`--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tfchrome-"))}`,
  "--no-first-run", "--window-size=1296,800", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 40; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; } };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, returnByValue: true, awaitPromise: true })).result?.result?.value;
const shot = async n => { const s = await send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}_${n}.png`, Buffer.from(s.result.data, "base64")); console.log(`   shot ${out}_${n}.png`); };
const events = async () => (await ev("JSON.stringify(window.__events || [])")) ? JSON.parse(await ev("JSON.stringify(window.__events || [])")) : [];
const status = async () => { const s = await ev("JSON.stringify(window.__status || null)"); return s ? JSON.parse(s) : null; };
const cmd = c => ev(`window.__cmd && window.__cmd(${JSON.stringify(c)})`);
const waitEvent = async (pred, ms) => { const t0 = Date.now(); let seen = 0; while (Date.now() - t0 < ms) { const e = await events(); for (; seen < e.length; seen++) if (pred(e[seen])) return e[seen]; await sleep(500); } return null; };
const fps = async (ms = 4000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const key = async (code, vk, k) => { await send("Input.dispatchKeyEvent", { type: "keyDown", code, key: k, windowsVirtualKeyCode: vk, text: k }); await sleep(90); await send("Input.dispatchKeyEvent", { type: "keyUp", code, key: k, windowsVirtualKeyCode: vk }); };
const click = async (x, y) => { await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y }); await sleep(60); for (const type of ["mousePressed", "mouseReleased"]) { await send("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 }); await sleep(50); } };
const res = []; const fpsLog = {};
const check = (n, ok, info = "") => { res.push({ n, ok, info }); console.log(`${ok ? "PASS" : "FAIL"} ${n} ${info}`); };
const t00 = Date.now(); const T = () => ((Date.now() - t00) / 1000).toFixed(0) + "s";

// pilot with retries: re-issue after knock-downs until "arrived"
async function pilot(target, flags, limitMs) {
  const t0 = Date.now(); let tries = 0;
  while (Date.now() - t0 < limitMs) {
    tries++;
    await cmd(`pilot ${target} ${flags}`);
    const e = await waitEvent(x => x === "arrived" || x.startsWith("knocked down"), limitMs - (Date.now() - t0));
    if (e === "arrived") return { ok: true, tries };
    if (e) { console.log(`   ${T()} ${e} -> retry`); await sleep(7000); continue; }
  }
  return { ok: false, tries };
}

const clickBegin = async () => {
  let b = null; for (let i = 0; i < 600 && !b; i++) { b = JSON.parse((await ev("JSON.stringify(window.__begin || null)")) || "null"); if (!b) await sleep(250); }
  const dpr = await ev("window.devicePixelRatio");
  const x = b[0] / dpr, y = b[1] / dpr;
  await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
  for (const type of ["mousePressed", "mouseReleased"]) { await send("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 }); await sleep(50); }
};
await send("Page.enable");
// 1) title -> Begin
await send("Page.navigate", { url: base + "?fresh=1" });
await sleep(5000); await shot("01_loading");
await clickBegin();
const vw = await ev("window.innerWidth"), vh = await ev("window.innerHeight");
console.log(`${T()} clicked Begin`);
// 2) intro
check("intro plays through", !!(await waitEvent(e => e === "intro done", 90000)), T());
await sleep(1500); await shot("02_after_intro");
fpsLog.forest_dawn = await fps();
// 3) travel to the Ruins with the map
await click(vw / 2, vh / 2);   // capture/focus, like a player would
await key("KeyM", 77, "m");
const mapEv = await waitEvent(e => e.startsWith("map "), 8000);
check("M opens the map", !!mapEv);
await sleep(700); await shot("03_map");
const dpr = await ev("window.devicePixelRatio");
const rm = /ruins=(\d+),(\d+)/.exec(mapEv || "");
await click(+rm[1] / dpr, +rm[2] / dpr);
check("travel to the Ruins", !!(await waitEvent(e => e === "ready ruins", 60000)), T());
await sleep(3000); await shot("04_ruins_arrival");
fpsLog.ruins_entrance = await fps();
// 4) sneak past the zombies to the relic (crouched, careful)
const sneakStart = (await status()).deaths;
const sn = await pilot("relic", "crouch careful", 400000);
const st1 = await status();
check("sneak past the zombies to the relic", sn.ok, `${T()} knock-downs on the way: ${st1.deaths - sneakStart}, tries ${sn.tries}`);
await shot("05_at_pedestal");
fpsLog.ruins_tower = await fps();
// 5) take the relic (real E key)
await key("KeyE", 69, "e");
check("E takes the relic", !!(await waitEvent(e => e === "relic taken", 6000)));
await sleep(1500); await shot("06_relic_taken");
// 6) run for it, then travel back to the forest
const esc = await pilot("entrance", "sprint", 240000);
check("escape the ruins with the relic", esc.ok && (await status()).relic, `${T()} tries ${esc.tries}`);
await key("KeyM", 77, "m");
const mapEv2 = await waitEvent(e => e.startsWith("map "), 8000);
const fm = /forest=(\d+),(\d+)/.exec(mapEv2 || "");
await sleep(600); await click(+fm[1] / dpr, +fm[2] / dpr);
check("travel back to the Forest", !!(await waitEvent(e => e === "ready forest", 60000)), T());
await sleep(3000); await shot("07_forest_return");
fpsLog.forest_day = await fps();
// 7) wait for night (time accelerated only while waiting)
let s = await status();
if (!["Twilight", "Night", "Midnight"].includes(s.phase)) {
  await cmd("tscale 12");
  const t0 = Date.now();
  while (Date.now() - t0 < 120000) { s = await status(); if (["Twilight", "Night"].includes(s.phase)) break; await sleep(500); }
  await cmd("tscale 1");
}
console.log(`${T()} phase now ${s.phase}`);
await sleep(1500); await shot("08_night_falls");
// 8) survive the night: make for the altar along the trail (the stalker hunts; lanterns are safe; retries after catches)
const night = await pilot("altar", "sprint", 420000);
const st2 = await status();
check("reach the altar at night with the relic", night.ok || st2.won, `${T()} caught ${st2.deaths} time(s) in total, tries ${night.tries}`);
fpsLog.forest_night = await fps(3000);
check("the altar remembers you", !!(await waitEvent(e => e === "won", 15000)) || st2.won);
await sleep(2600); await shot("09_ending_beam");
await sleep(8000); await shot("10_ending_card");
console.log(JSON.stringify({ fps: fpsLog, pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length, total_time: T() }, null, 1));
ws.close(); proc.kill(); process.exit(0);
