# Game Design & Prototype Specification Document (v2.0)
**Genre:** Stylized 3D Action-RPG / City-Defense Expedition Game  
**Core Vibe:** Vibrant, Revived City Hub + Scary, High-Stakes Monster Expeditions  
**Current Phase:** Phase 1 — Cohesive Greybox Prototype (Decoupled Placeholder Assets)  
**Next Phase:** Phase 2 — Stylized 3D Asset, Animation & Texture Replacement  

---

## 1. Executive Summary & Competition Hook

### High Concept
The world has been **revived and restored**—a bright, lush, living city-state where townspeople farm, trade, and live in peace. However, the wildlands beyond the city gates remain dangerous and untamed. **Zombies, wild animals, werewolves, vampires, and dragons** still lurk in the surrounding forests, rivers, swamps, and mountain ridges.

You play as a sword-wielding **City Protector**. Living in the healthy city hub, your job is to defend the citizens by going on increasingly difficult **Level 1 to Level 5 Expeditions** into scary, dangerous territories—fighting anywhere (roads, dense woods, ruins, and **inside shallow rivers**), completing hard monster-slaying quotas, rescuing stranded travelers, and defeating apex bosses to keep the city safe.

### Reverse-Engineered Gameplay Pillars (From Reference Videos)
1. **Vibrant Safe Hub vs. Scary Wilds (Ref 1):** Bright, sunlit stylized city with dirt paths, half-timbered houses, campfires, and friendly NPCs—giving players a strong emotional contrast before they step outside the gates.
2. **Readable, Telegraphed Action Combat (Ref 2 & 4):** Crisp sword combos with glowing weapon arcs, floating damage numbers, **ground-projected enemy attack telegraphs** (orange slam circles, yellow lunge cones, cyan tail-swipe arcs, purple shockwaves), and **glowing vertical loot beams** on monster kills.
3. **Interactive Expedition Quests & Mounts/Wagons (Ref 3):** Live top-left kill counters (`Kill Beasts: 0/12`), pack combat, and interactive world rescues (such as saving a stranded supply wagon and riding/escorting it back).
4. **Tactical Multi-Enemy & River Combat (Ref 4):** Distinct enemy roles (fast flankers + heavy brutes) fighting together across shallow rivers, wooden docks, and ruined stone walls.

### 5 Judge-Hooking Upgrades (Better Than Standard Action-RPGs)
1. **Player-Selectable Day vs. Night Mode:** Before leaving the city gate (or at any campfire/shrine), the player chooses **Day** or **Night**.
   * **Day Mode:** Clear visibility, standard monster aggression, steady pacing.
   * **Night Mode:** Scary lighting, glowing monster eyes, heightened ambushes (vampires/werewolves/night zombies), and **2x Loot + Bonus City Defense XP**—giving judges immediate replay incentive.
2. **Perfect Dodge (Slow-Mo Counter):** Dodging out of a ground telegraph at the last split-second triggers a brief `0.3s` slow-motion flash and empowers the next sword strike for massive critical damage.
3. **True "Fight Anywhere" River Combat:** Shallow rivers and crossings are fully combat-enabled—water splashes on sword swings/dodges, deeper currents slightly slow movement for tactical footing, and elemental/dragon attacks visibly react with water.
4. **Living City Protection Progression:** Completing each level's quota visibly upgrades the city hub (new gate guards, upgraded blacksmith sword tiers, expanded safe borders on the minimap).
5. **PC-Capacity Auto-Scaling:** Built with **Zone Chunk Streaming** and a Step-0 hardware benchmark (`performance_profile.json`) so the world scales smoothly to the host PC's GPU/RAM without lag.

---

## 2. Prototype-First Architecture Mandate (For Antigravity)

> **CRITICAL RULE:** Build **100% of the core gameplay loop as one cohesive, playable greybox game using primitive placeholders first.** Do **not** wait for final 3D character models, animations, or textures.

* **Decoupled Visual Layer:** Every entity (protagonist, NPCs, monsters, houses, trees, rocks, wagons, loot) must separate logic from visuals:
  * **Parent Object:** Colliders, movement/AI scripts, combat/hitbox logic, `IInteractable` scripts.
  * **Child Object (`VisualMesh`):** Primitive shape + solid color + floating 3D label.
* **Phase 2 Readiness:** Once the prototype feels fun, responsive, and bug-free, stylized 3D assets and textures will replace `VisualMesh` nodes with zero rewrites to combat, quests, or AI.

---

## 3. Core Combat & Movement Specification

### 3.1 Player Sword Combat Kit
* **3-Hit Light Sword Combo (`LMB`):** Fast, fluid slashes with glowing cyan/white weapon-trail arcs and multi-enemy cleave.
* **Heavy Guard-Break Slash (`RMB` / Skill 1):** Slower, high-damage overhead/wide cleave that staggers heavy brutes.
* **Whirlwind / Dash Slash (`Q` / Skill 2):** High-mobility gap-closer or 360-degree spin for clearing packs (cooldown-based).
* **Battle Focus / Empower (`E` / Skill 3):** Brief damage & attack-speed boost (cooldown-based).
* **Dodge Roll (`Space` / `Shift`):** Consumes Stamina, grants brief invulnerability frames (i-frames), and triggers **Perfect Dodge** if timed inside an enemy telegraph.
* **Heal Potion (`R` / `1`):** Restores HP from inventory; replenished via monster loot drops or City Hub shop.

### 3.2 Enemy Telegraph System (Must Be Built in Phase 1)
Every dangerous enemy attack projects a clear, ground-aligned shape before dealing damage:
* **Yellow Cone:** Fast forward lunge / spear / claw dash (e.g., Drowned Ferryman, Werewolf).
* **Orange Circle:** Heavy AoE ground slam / leap attack (e.g., Brute, Alpha Beast).
* **Cyan Wide Arc:** Boss tail-swipe or sweeping cleave (e.g., Elder Dragon).
* **Purple Expanding Ring:** Shockwave or dark magic pulse (e.g., Vampire Sovereign).

### 3.3 Dynamic Camera & Clean HUD
* **Camera:** Third-person over-the-shoulder in the **City Hub** (immersive exploration); automatically pulls slightly higher and wider during **Combat** so ground telegraphs and flanking enemies are always visible.
* **Top-Left HUD:** Current Level (`LEVEL 1`), **Day/Night Indicator**, and live quest checklist (`Slay Monsters: 5/12`, `Save Supply Wagon`).
* **Top-Center HUD:** Boss Health Bar (appears only during boss encounters).
* **Top-Right HUD:** Clean Minimap showing City Gate, roads, river crossings, and red expedition danger zones.
* **Bottom-Center HUD:** Compact **HP Bar (Red)**, **Stamina Bar (Blue)**, **3 Sword Skill Icons with Cooldowns**, and **Heal Potion Counter**.

---

## 4. Level 1 – Level 5 Expedition Progression

Each level begins in the **Revived City Hub** (talk to City Captain / Quest Board, upgrade sword, stock potions, select **Day or Night**) and expands the playable world outward into scarier territories.

| Level | Expedition Zone | Hard Kill Quota (Sword) | Expedition Side Quest | Apex Boss |
| :--- | :--- | :--- | :--- | :--- |
| **Level 1** | **Outer Farmlands, Forest Trail & Shallow River** | Slay **12 Wild Beasts & Stray Zombies** | **Wagon Rescue:** Save a stranded supply wagon from a pack ambush and ride/escort it to the city gate. | **Alpha Pack Beast** *(Orange leap-slam telegraph)* |
| **Level 2** | **Dusk River Crossings & Sunken Ruins** | Slay **18 River Zombies & Drowned Brutes** *(fight across rivers & docks)* | **Light the 3 River Braziers:** Reclaim watch-posts so city fishermen can safely return. | **Drowned Warden** *(Yellow cone lunge + heavy smash)* |
| **Level 3** | **Deep Shadow Woods** | Slay **25 Werewolves, Wild Beasts & Night Stalkers** | **Lost Scout Rescue:** Track footprints in the woods and escort an injured ranger out alive. | **Bloodfang Lycan** *(High-speed dash + pack howl)* |
| **Level 4** | **Sunken Swamp & Vampire Ruins** | Slay **30 Zombies, Vampires & Swamp Brutes** | **Shatter 3 Blood Altars:** Destroy the dark relics fueling monster surges toward the city. | **Swamp Sovereign** *(Purple AoE rings + lifesteal)* |
| **Level 5** | **Scorched Ridge & Dragon's Basin** | Slay **35 Elite Monsters** guarding the mountain ascent | **Defend the City Gate:** Survive a multi-wave siege before marching to the Dragon's basin. | **The Elder Dragon** *(Orange fire rings, cyan tail-swipe arcs, aerial dives + massive loot explosion)* |

---

## 5. PC Capacity & World Streaming Strategy

To guarantee smooth **60 FPS** on the development PC while still feeling like a big, expansive world:
1. **Step-0 Hardware Check:** Antigravity inspects CPU cores, RAM, and GPU VRAM and writes `performance_profile.json` (`LOW`, `MEDIUM`, or `HIGH`).
2. **Zone Chunk Streaming:** Only the active zone (e.g., City Hub or Level 1 Forest/River) is loaded at full detail; distant zones use lightweight LODs or load cleanly when crossing zone gates.
3. **Stylized Efficiency:** Low-poly stylized geometry with vibrant lighting (matching all 4 reference videos) delivers high visual polish at a fraction of the GPU cost of photorealistic assets.

---

## 6. Greybox Placeholder Visual Key (Phase 1)

| Entity | Primitive Shape | Color Code | Floating 3D Label |
| :--- | :--- | :--- | :--- |
| **Protagonist** | Capsule + Sword Box | Blue (`#2563EB`) | None |
| **City NPCs / Captain** | Capsule | Green (`#16A34A`) | `CAPTAIN` / `BLACKSMITH` |
| **Stranded Wagon / Driver** | Box + 4 Cylinders | Tan / Yellow | `[E] RIDE / ESCORT` |
| **Wild Animals / Hounds** | Low Horizontal Box | Orange (`#EA580C`) | `WILD BEAST` |
| **Zombies** | Cylinder | Dark Olive (`#365314`) | `ZOMBIE` |
| **Drowned Brutes / Heavies** | Wide Tall Box | Slate Grey (`#475569`) | `BRUTE` |
| **Werewolves / Vampires** | Slim Tall Capsule | Dark Brown / Purple | `WEREWOLF` / `VAMPIRE` |
| **Level Bosses / Dragon** | Scaled Pyramid / Giant Box | Crimson Red (`#DC2626`) | `BOSS: <NAME>` |
| **Loot Drops** | Glowing Small Sphere + Vertical Beam | Gold / Green Beam | `[E] PICKUP` |
| **River / Water Zone** | Translucent Blue Plane | Cyan (`#06B6D4`) | Splash VFX on entry |