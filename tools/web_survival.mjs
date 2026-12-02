// Phase A browser test (Web (test) build): gather, backpack, hunt a pig, carry, build + light a fire, butcher, cook,
// eat, sit, survive a hyena pack at night, save + reload. Real key/mouse input; screenshots per step; fps.
//   node tools/web_survival.mjs http://127.0.0.1:8061/index.html screenshots/a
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

await send("Runtime.enable"); await send("Page.enable");
await send("Page.navigate", { url: base + "?area=forest&fresh=1&phase=1" });
check("forest loaded", await waitEv(/ready forest/, 90000));
for (let i = 0; i < 200 && (await status()).busy !== false; i++) await sleep(200);
check("intro done, playing", (await status()).busy === false);
await click(); await sleep(400);
// ---- 1. gather
const s0 = await status();
for (let i = 0; i < 5; i++) {
  await clearEv(); await cmd("surv toforage"); await sleep(250);
  await key("E"); await sleep(280);
  if (i === 0) await shot("gather_crouch");
  const ok = await waitEv(/picked/, 3000);
  if (i === 0) { await sleep(150); await shot("gather_popup"); check("E picks up forage", ok); }
  await sleep(500);
}
const s1 = await status(); check("items in the backpack", s1.inv !== s0.inv, s1.inv);
fpsLog.gather_day = await fps(); console.log("fps gather", JSON.stringify(fpsLog.gather_day));
await cmd("surv give branch 2");   // make sure there is wood for a campfire
// ---- 2. backpack
await key("Tab"); await sleep(600);
let iv = await inv(); check("Tab opens the backpack", !!iv);
if (iv) { await click(iv.slots[1][0], iv.slots[1][1]); await sleep(400); }
await shot("backpack");
await key("Tab"); await sleep(400);
check("Tab closes it", !(await status()).inv_open);

// ---- 3. hunt
await cmd("surv herd 12"); await cmd("surv face pig"); await sleep(1200);
await shot("pigs_grazing");
await down("Ctrl"); await sleep(400);
await cmd("surv behind pig"); await sleep(700);
await clearEv();
await click(); await sleep(260); await shot("knife_slash");
check("pig killed with the knife", await waitEv(/killed pig/, 3000));
await up("Ctrl"); await sleep(900);
await shot("pig_down_herd_flees");
// ---- 4. carry
await cmd("surv tobody"); await sleep(300); await clearEv();
await key("E"); check("E carries the body", await waitEv(/carrying pig/, 3000));
await down("W"); await sleep(1600); await up("W"); await sleep(300);
const sc = await status(); check("carrying", sc.carrying === "pig");
await shot("carrying_pig");
// ---- 5. build the campfire from the backpack
await key("Tab"); await sleep(600); iv = await inv();
let built = false;
for (let i = 1; iv && i < iv.slots.length && !built; i++) {
  await click(iv.slots[i][0], iv.slots[i][1]); await sleep(300); iv = await inv();
  const b = iv && Object.keys(iv.buttons).find(k => k.startsWith("Build campfire"));
  if (b) { await shot("backpack_build_fire"); await clearEv(); await click(iv.buttons[b][0], iv.buttons[b][1]); built = await waitEv(/campfire built/, 2000); }
}
check("campfire built from the backpack", built);
await sleep(800);
await cmd("surv tofire"); await sleep(400);
await shot("campfire_built");
// ---- 6. butcher at camp (still carrying)
await clearEv(); await key("E"); await sleep(1000); await shot("butchering");
check("butchered into raw meat", await waitEv(/butchered/, 5000));
await sleep(500); const sb = await status(); check("raw meat in the backpack", /raw_meat:3/.test(sb.inv), sb.inv);
// ---- 7. twilight: light the fire
await key("T"); await sleep(300); await key("T"); await sleep(1500);
await cmd("surv tofire"); await sleep(300);
await clearEv(); await key("E"); await sleep(1500); await shot("lighting_sparks");
check("fire lit", await waitEv(/fire lit/, 5000));
await sleep(2500); await shot("fire_burning");
fpsLog.fire_twilight = await fps(); console.log("fps fire", JSON.stringify(fpsLog.fire_twilight));
// ---- 8. cook
await clearEv(); await key("E"); check("cooking", await waitEv(/cooking/, 2000));
await sleep(3500); await shot("cooking_steam");
check("meat cooked", await waitEv(/^cooked$/, 9000));
await sleep(300); await clearEv(); await key("E"); check("took cooked meat", await waitEv(/took cooked meat/, 2000));
await sleep(200); await shot("cooked_meat");
// ---- 9. eat from the backpack
await cmd("surv stats 55 30"); await sleep(300);
await key("Tab"); await sleep(600); iv = await inv(); let ate = false;
for (let i = 0; iv && i < iv.slots.length && !ate; i++) {
  await click(iv.slots[i][0], iv.slots[i][1]); await sleep(250); iv = await inv();
  if (iv && iv.buttons["Eat"]) { await shot("backpack_eat"); await clearEv(); await click(iv.buttons["Eat"][0], iv.buttons["Eat"][1]); ate = await waitEv(/ate cooked_meat/, 2000); }
}
await key("Tab"); await sleep(600);
const se = await status(); check("ate cooked meat: health + hunger up", ate && se.health >= 74 && se.hunger >= 69, `health=${se.health} hunger=${se.hunger}`);
// ---- 10. sit by the fire
await cmd("surv tofire"); await sleep(200);
await clearEv(); await key("X"); await sleep(1800);
const ss = await status(); check("sitting by the fire", ss.sitting);
await shot("sitting_by_fire");
fpsLog.sit_fire = await fps(4000); console.log("fps sit", JSON.stringify(fpsLog.sit_fire));
const ss2 = await status(); check("heals while resting", ss2.health > ss.health, `${ss.health} -> ${ss2.health}`);
await key("X"); await sleep(1200); check("stands up", !(await status()).sitting);
// ---- 11. night: a hyena pack, away from the fire
await key("T"); await sleep(1500);
await cmd("surv away 32"); await sleep(500);
await cmd("surv stats 100 90");
await clearEv(); await cmd("surv pack 14"); await cmd("surv face hyena"); await sleep(4000);
await cmd("surv face hyena"); await shot("hyenas_circling");
let killed = false, bitten = false, fpsFight = null, shotFight = false; const t0 = Date.now();
while (Date.now() - t0 < 45000 && !killed) {
  const st = await status();
  if (st.health <= 0 || st.busy) break;
  const hy = (st.animals || []).map(a => a.split(":")).filter(a => a[0] === "hyena" && a[1] !== "6").map(a => +a[2]).sort((a, b) => a - b);
  if (hy.length && hy[0] < 2.6) { await cmd("surv face hyena"); await click(); await sleep(150); if (!shotFight) { shotFight = true; await shot("fighting_hyena"); } }
  if (!fpsFight && Date.now() - t0 > 3000) fpsFight = await fps(3000);
  await sleep(100);
  const evs = await events(); bitten = bitten || evs.some(x => /bitten/.test(x)); killed = evs.some(x => /pack breaks/.test(x));
}
fpsLog.hyena_night = fpsFight; console.log("fps hyenas", JSON.stringify(fpsFight));
const sh = await status();
check("hyenas attacked", bitten, `health=${sh.health}`);
check("survived the pack (it breaks and runs)", killed && sh.health > 0, `health=${sh.health}`);
await sleep(800); await shot("pack_breaks");
// ---- 12. save + reload
const before = await status();
await cmd("save"); await sleep(3000);
await send("Page.navigate", { url: base + "?autostart=1" });
check("reload loads the save", await waitEv(/ready forest/, 90000));
await sleep(2500);
const after = await status();
check("inventory restored", after.inv === before.inv, `${before.inv} | ${after.inv}`);
check("campfire restored", after.fires === 1);
check("health restored", Math.abs(after.health - before.health) < 3, `${before.health} -> ${after.health}`);
await cmd("surv tofire"); await sleep(600);
await shot("reloaded");
console.log("FPS " + JSON.stringify(fpsLog));
console.log(JSON.stringify({ pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length }));
ws.close(); proc.kill(); process.exit(0);
