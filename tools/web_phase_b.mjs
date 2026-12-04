// Phase B browser test (Web (test) build): sell meat + hides to the trader, buy the bow and arrows, loose an arrow,
// build a tent, sleep in it, move it, walk to the swamp on the map, catch and cook a fish, sell it, buy the rifle,
// fire it and watch the noise draw the dead, save and reload with everything intact. Real key/mouse input,
// screenshots per step, fps in the swamp and by the trader.
//   node tools/web_phase_b.mjs http://127.0.0.1:8061/index.html screenshots/b
import { spawn } from "node:child_process";
import { writeFileSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os"; import { join } from "node:path";
const [base, out] = process.argv.slice(2);
const port = 9900 + Math.floor(Math.random() * 90);
const proc = spawn("C:/Program Files/Google/Chrome/Application/chrome.exe", [`--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), "tfb-"))}`,
  "--no-first-run", "--window-size=1296,800", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let tabs; for (let i = 0; i < 60; i++) { try { tabs = await (await fetch(`http://127.0.0.1:${port}/json`)).json(); break; } catch { await sleep(250); } }
const ws = new WebSocket(tabs.find(t => t.type === "page").webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id && pend[m.id]) { pend[m.id](m); delete pend[m.id]; } };
const send = (method, params = {}) => new Promise(r => { const i = ++id; pend[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async expr => (await send("Runtime.evaluate", { expression: expr, awaitPromise: true, returnByValue: true })).result?.result?.value;
const KEYS = { E: ["KeyE", 69, "e"], Tab: ["Tab", 9, ""], M: ["KeyM", 77, "m"], T: ["KeyT", 84, "t"],
  "1": ["Digit1", 49, "1"], "2": ["Digit2", 50, "2"], "3": ["Digit3", 51, "3"], "4": ["Digit4", 52, "4"] };
const down = async k => { const [code, vk, t] = KEYS[k]; const p = { type: t ? "keyDown" : "rawKeyDown", code, key: k === "Tab" ? "Tab" : (t || k), windowsVirtualKeyCode: vk }; if (t) p.text = t; await send("Input.dispatchKeyEvent", p); };
const up = async k => { const [code, vk, t] = KEYS[k]; await send("Input.dispatchKeyEvent", { type: "keyUp", code, key: k === "Tab" ? "Tab" : (t || k), windowsVirtualKeyCode: vk }); };
const key = async k => { await down(k); await sleep(90); await up(k); };
const mouse = async (button, pressed, x = 648, y = 400) => { await send("Input.dispatchMouseEvent", { type: pressed ? "mousePressed" : "mouseReleased", x, y, button, clickCount: 1 }); await sleep(50); };
const click = async (x = 648, y = 400) => { await mouse("left", true, x, y); await mouse("left", false, x, y); };
let n = 0; const shot = async name => { const s = await send("Page.captureScreenshot", { format: "png" }); const f = `${out}_${String(++n).padStart(2, "0")}_${name}.png`; writeFileSync(f, Buffer.from(s.result.data, "base64")); console.log("shot", f); };
const events = () => ev("JSON.stringify(window.__events || [])").then(s => JSON.parse(s || "[]"));
const waitEv = async (re, ms = 15000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { if ((await events()).some(x => re.test(x))) return true; await sleep(120); } return false; };
const clearEv = () => ev("window.__events = []");
const status = async () => JSON.parse(await ev("JSON.stringify(window.__status || {})") || "{}");
const cmd = c => ev(`window.__cmd(${JSON.stringify(c)})`);
const fps = async (ms = 4000) => ev(`new Promise(r=>{let n=0,mn=1e9,last=performance.now();const t0=last;function f(){const t=performance.now();n++;mn=Math.min(mn,1000/(t-last));last=t;if(t-t0<${ms})requestAnimationFrame(f);else r({avg:Math.round(n*1000/(t-t0)),min:Math.round(mn)})}requestAnimationFrame(f)})`);
const res = []; const check = (nm, ok, info = "") => { res.push({ nm, ok, info }); console.log(`${ok ? "PASS" : "FAIL"} ${nm} ${info}`); };
const fpsLog = {};
const shop = async () => JSON.parse(await ev("JSON.stringify(window.__shop || null)") || "null");
const inv = async () => JSON.parse(await ev("JSON.stringify(window.__inv || null)") || "null");
const mapPts = async () => JSON.parse(await ev("JSON.stringify(window.__map || null)") || "null");
const shotBtn = async (s, re) => { if (!s) return null; const k = Object.keys(s.buttons).find(k => re.test(k)); return k ? s.buttons[k] : null; };
const play = async () => { for (let i = 0; i < 300; i++) { const s = await status(); if (s.busy === false) return true; await sleep(200); } return false; };
// open the backpack, pick the slot holding `id`, press the button matching `re`
const backpack = async (id, re, waitRe, ms = 8000) => {
  await key("Tab"); await sleep(700); let iv = await inv(); if (!iv) return false;
  for (let i = 1; i < iv.slots.length; i++) {
    await click(iv.slots[i][0], iv.slots[i][1]); await sleep(300); iv = await inv(); if (!iv) break;
    const b = Object.keys(iv.buttons).find(k => re.test(k));
    if (b) { await clearEv(); await click(iv.buttons[b][0], iv.buttons[b][1]); await sleep(300); const ok = await waitEv(waitRe, ms); return ok; }
  }
  await key("Tab"); await sleep(400); return false;
};

await send("Runtime.enable"); await send("Page.enable");
await send("Page.navigate", { url: base + "?area=forest&fresh=1&phase=1" });
check("forest loaded", await waitEv(/ready forest/, 120000));
check("playing", await play());
await click(); await sleep(400);

// ---------------------------------------------------------------- 1. the trader: sell meat and hides
await cmd("surv trail 0.2");
await cmd("surv give raw_meat 6"); await cmd("surv give hide 3"); await cmd("surv give cooked_meat 2");
await cmd("surv coins 0"); await sleep(300);
await cmd("surv toshop"); await sleep(600);
await shot("trader_camp");
await clearEv(); await key("E"); await sleep(1000);
let sh = await shop();
check("E opens the trader's shop", !!sh);
await shot("shop_open");
for (const [re, times] of [[/^Hide/, 3], [/^Cooked meat/, 2], [/^Raw meat/, 6]]) {
  for (let i = 0; i < times; i++) {
    sh = await shop(); const b = await shotBtn(sh, re); if (!b) break;
    await click(b[0], b[1]); await sleep(450);
  }
}
await sleep(700);
const sh_sold = await shop();
check("selling pays coins", (sh_sold && sh_sold.coins || 0) >= 60, `coins=${sh_sold && sh_sold.coins}`);
check("the pack is emptied of goods", !/hide:|raw_meat:|cooked_meat:/.test((sh_sold && sh_sold.inv) || ""), sh_sold && sh_sold.inv);
// buy the bow and a bundle of arrows
sh = await shop(); let b = await shotBtn(sh, /^Hunting bow/);
await clearEv(); if (b) await click(b[0], b[1]); await sleep(800);
sh = await shop();
check("bought the bow", await waitEv(/bought bow/, 4000) && /bow:1/.test((sh && sh.inv) || ""), sh && sh.inv);
sh = await shop(); b = await shotBtn(sh, /^Arrows/);
await clearEv(); if (b) await click(b[0], b[1]); await sleep(800);
sh = await shop();
check("bought arrows", /arrow:10/.test((sh && sh.inv) || ""), sh && sh.inv);
await shot("shop_after_buying");
await key("E"); await sleep(700);
check("E closes the shop", !(await shop()));
fpsLog.trader = await fps(); console.log("fps trader", JSON.stringify(fpsLog.trader));

// ---------------------------------------------------------------- 2. hunt with the bow
await cmd("surv trail 0.55"); await sleep(400);
await cmd("surv herd 9"); await cmd("surv face pig"); await sleep(1200);
await key("2"); await sleep(300);
const s_hand = await status(); check("key 2 takes the bow", s_hand.hand === "bow", s_hand.hand);
await mouse("right", true); await sleep(700);
await shot("bow_aiming");
await clearEv(); await click(); await sleep(400);
check("an arrow is loosed", await waitEv(/arrow loosed/, 3000));
await shot("arrow_loosed");
await sleep(1800);
await mouse("right", false); await sleep(600);
const s_shot = await status();
check("one arrow spent, some stuck in the ground to pick up", s_shot.arrows <= 9, `arrows=${s_shot.arrows}`);
await shot("after_the_shot");

// ---------------------------------------------------------------- 3. build a tent, sleep, move it
await cmd("surv give branch 8"); await cmd("surv give leaves 10"); await sleep(300);
check("tent built from the backpack", await backpack("branch", /^Build tent/, /tent built/, 15000));
await sleep(1500); await shot("tent_standing");
await cmd("surv totent"); await sleep(500);
await clearEv(); await key("E"); await sleep(1200);
check("E inside sleeps until dawn", await waitEv(/slept until dawn|slept until dusk/, 15000));
await shot("slept");
await cmd("surv totent front"); await sleep(400);
await clearEv(); await key("E"); await sleep(1200);
check("E packs the tent up (Move tent)", await waitEv(/tent packed/, 8000));
await sleep(900);
const s_pack = await status();
check("the materials come back", s_pack.tent === -1 && /branch:(6|7|8)/.test(s_pack.inv || ""), `tent=${s_pack.tent} inv=${s_pack.inv}`);
// pitch it again and leave it standing for the save check
await cmd("surv give branch 6"); await cmd("surv give leaves 8"); await sleep(300);
await cmd("surv trail 0.45");
check("tent re-pitched", await backpack("branch", /^Build tent/, /tent built/, 15000));
await shot("tent_again");

// ---------------------------------------------------------------- 4. the map sends her to the swamp
await key("M"); await sleep(900);
const mp = await mapPts();
check("the map publishes the swamp", !!mp && !!mp.swamp, JSON.stringify(mp && mp.swamp));
await shot("map");
if (mp && mp.swamp) { await clearEv(); await click(mp.swamp[0], mp.swamp[1]); }
check("travelling to the swamp", await waitEv(/travel swamp/, 5000));
await sleep(5200);
const s_sw = await status();
check("she is standing in the swamp", s_sw.in_swamp === true, `x=${s_sw.x} z=${s_sw.z}`);
await sleep(700); await shot("swamp_arrival");
fpsLog.swamp = await fps(); console.log("fps swamp", JSON.stringify(fpsLog.swamp));

// ---------------------------------------------------------------- 5. fishing
await cmd("surv give rod 1"); await cmd("surv give bait 8"); await sleep(300);
await key("4"); await sleep(300);
check("key 4 takes the rod", (await status()).hand === "rod");
await cmd("surv facepond"); await sleep(600);
await shot("pond");
await clearEv(); await click(); await sleep(600);
check("the float lands on the water", await waitEv(/float on the water/, 8000));
check("a fish bites", await waitEv(/bite/, 12000));
await clearEv(); await click(); await sleep(400);
check("hooked: the fight begins", await waitEv(/hooked/, 4000));
// play the fish: hold while the tension is low, let go while it is high
let caught = false, shotFight = false; const tf = Date.now();
while (Date.now() - tf < 30000) {
  const st = await status();
  if (st.fishing === 5) { caught = true; break; }
  if (st.fishing === 0) break;
  if (!shotFight && st.fishing === 4) { shotFight = true; await shot("fishing_fight"); }
  if (st.tension < 0.45) await mouse("left", true); else if (st.tension > 0.55) await mouse("left", false);
  await sleep(120);
}
await mouse("left", false);
const evs_f = await events();
caught = caught || evs_f.some(x => /caught (perch|carp|catfish)/.test(x));
check("a fish is landed", caught, (await status()).inv);
await shot("fish_caught");
// cook it on a fire right there
await cmd("surv give branch 6"); await sleep(300);
check("campfire built at the pond", await backpack("branch", /^Build campfire/, /campfire built/, 10000));
await cmd("surv tofire"); await sleep(400);
await clearEv(); await key("E"); await sleep(1500);
check("the fire is lit", await waitEv(/fire lit/, 8000));
await sleep(1200); await shot("fire_at_the_pond");
await clearEv(); await key("E"); await sleep(600);
check("the fish goes on the spit", await waitEv(/cooking/, 4000));
await sleep(2000); await shot("fish_cooking");
await sleep(7000);
await clearEv(); await key("E"); await sleep(600);
await shot("cooked_fish");
const s_cook = await status();
check("a cooked fish is in her pack", /cooked_fish:/.test(s_cook.inv || ""), s_cook.inv);

// ---------------------------------------------------------------- 6. back to the trader: sell the fish, buy the rifle
await clearEv();
await key("M"); await sleep(900);
const mp2 = await mapPts();
if (mp2 && mp2.forest) await click(mp2.forest[0], mp2.forest[1]);
check("travelled back to the forest", await waitEv(/ready forest/, 60000));
await sleep(1500); await play();
await cmd("surv coins 200"); await cmd("surv toshop"); await sleep(600);
await clearEv(); await key("E"); await sleep(1200);
sh = await shop();
check("the shop opens again", !!sh);
const coins0 = sh ? sh.coins : 0;
b = await shotBtn(sh, /^Cooked fish/);
if (b) { await click(b[0], b[1]); await sleep(800); }
sh = await shop();
check("the trader buys the cooked fish", !!sh && sh.coins > coins0, `${coins0} -> ${sh && sh.coins}`);
b = await shotBtn(sh, /^Hunting rifle/);
if (b) { await click(b[0], b[1]); await sleep(800); }
sh = await shop(); b = await shotBtn(sh, /^Bullets/);
if (b) { await click(b[0], b[1]); await sleep(800); }
sh = await shop();
check("bought the rifle and bullets", /gun:1/.test((sh && sh.inv) || "") && /bullet:5/.test((sh && sh.inv) || ""), sh && sh.inv);
await shot("bought_the_rifle");
await key("E"); await sleep(600);

// ---------------------------------------------------------------- 7. fire the rifle at night: it kills and draws the dead
await key("T"); await sleep(200); await key("T"); await sleep(200); await key("T"); await sleep(1200);
await cmd("surv trail 0.5"); await sleep(400);
await cmd("surv zombie 7"); await sleep(700);
await cmd("surv hand 3"); await sleep(300);
check("key 3 takes the rifle", (await status()).hand === "gun");
await shot("rifle_in_hand");
await clearEv(); await click(); await sleep(900);
check("the rifle drops the zombie", await waitEv(/zombie down/, 6000));
check("the shot is heard across the forest", await waitEv(/noise drew/, 4000));
await sleep(400); await shot("rifle_shot");
const s_night = await status();
check("ammo went down", s_night.bullets <= 4, `bullets=${s_night.bullets}`);

// ---------------------------------------------------------------- 8. save + reload
const before = await status();
await cmd("save"); await sleep(2500);
await send("Page.navigate", { url: base + "?autostart=1" });
check("reload", await waitEv(/ready forest/, 120000));
await play(); await sleep(2500);
const after = await status();
check("inventory persisted", after.inv === before.inv, `${before.inv} | ${after.inv}`);
check("coins persisted", after.coins === before.coins, `${before.coins} -> ${after.coins}`);
check("the tent persisted", after.tent === 3, `tent=${after.tent}`);
check("the hand weapon persisted", after.hand === before.hand, `${before.hand} -> ${after.hand}`);
await cmd("surv totent"); await sleep(800); await shot("reloaded_at_the_tent");
console.log("FPS " + JSON.stringify(fpsLog));
console.log(JSON.stringify({ pass: res.filter(r => r.ok).length, fail: res.filter(r => !r.ok).length }));
ws.close(); proc.kill(); process.exit(0);
