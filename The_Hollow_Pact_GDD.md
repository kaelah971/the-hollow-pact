# Game Design & Prototype Specification Document
**Working Title:** *The Hollow Pact*  
**Genre:** Survival-Horror Life-Simulation (Open-World / MMO-Style Living Hub)  
**Target:** Competition-Ready Playable Simulation  
**Current Phase:** Phase 1 — Cohesive Greybox Prototype (Placeholder Assets Only)  
**Next Phase:** Phase 2 — 3D Asset, Animation & Texture Replacement  

---

## 1. Executive Summary & Competition Hook

### High Concept
*The Hollow Pact* is a **survival-horror life-simulation game** structured around **GTA-style living chapters** rather than a linear start-to-finish level. A curse broke out over an isolated valley and its city-state, leaving the land blighted and overrun by monsters—**zombies, werewolves, vampires, wild animals, and a dragon**—that roam **both day and night**.

Unlike typical survival-horror games set in empty wastelands, **survivors never left**. They adapted to living alongside the curse: fishing from boats in the swamp, hunting in the woods, running a village tavern, trading meat and drinks on a swamp island, and locking their doors after dark.

The protagonist—a woman who wakes up disarmed with **no money, an empty stomach, and a mysterious mark on her wrist**—is given the sole responsibility of locating stolen **Relic Ornaments** and placing them at **The Tower** to break the curse. To succeed, she cannot simply rush the ending in two days; she must **live a full life inside the cursed village**—working jobs, managing hunger/stamina/sleep/money, interacting with every NPC, rescuing townspeople from night raids, and unraveling hidden agendas and betrayals. Once the final Relic is placed, the dead, cursed city-state transforms in real time into a **vibrant, restored, living world**.

### Why This Wins Competition Judges
* **New Simulation Flow:** The world never sits static waiting for the player. Day/night cycles, NPC daily routines, economic pressure, monster raids, and Tower progression dynamically interact.
* **Long-Term Engagement ("You Can't Finish Living Life in 2 Days"):** Every Major Quest is gated behind rich Side-Quest Webs, jobs, survival management, and social detective work.
* **Suspense & Adrenaline:** Casual daily errands (buying a drink, selling fish, sleeping in a house) unexpectedly collide with monster ambushes, rescues, hidden factions, and narrative U-turns.
* **Dramatic Visual Payoff:** Each Relic placed at the Tower visibly pushes back the curse, culminating in a full-map environmental transformation at the finale.

---

## 2. Prototype-First Development Mandate (Agent Instructions)

> **CRITICAL ARCHITECTURE RULE FOR THE DEVELOPMENT AGENT (ANTIGRAVITY):**  
> Build **100% of the game as one cohesive, playable simulation using primitive placeholders first.** Do **not** wait for final 3D models, character rigs, animations, or building textures.

### Core Prototype Goals
1. **Verify Mechanical Feasibility:** Every character, house, boat, monster, object, and quest must exist as a functional placeholder in the prototype so the team can verify what actions work, what does not work, and how all systems merge into one cohesive loop.
2. **Solve the Hardest Part First:** Ensure movement, world interaction, economy, survival stats, day/night transitions, AI routines, rescues, and quest gating all play together cleanly with zero soft-locks.
3. **Decoupled Logic & Visuals (Easy Phase 2 Swapping):** Every entity (protagonist, NPCs, monsters, houses, boats, relics, props) **must** separate gameplay logic from visual representation:
   * Parent Node/Object: Holds colliders, AI/movement scripts, `IInteractable` scripts, and state flags.
   * Child Node (`VisualMesh`): Holds the primitive placeholder shape and floating text label.
   * In Phase 2, final 3D meshes, animations, and upgraded building textures will replace `VisualMesh` without modifying core game logic.

---

## 3. World Architecture & Connected Greybox Zones

All six zones must exist within **one connected, seamless playable world** (or cleanly streamed regions) so the player can walk bush tracks, enter houses, paddle boats, and backtrack freely.

| Zone | Role in Simulation | Key Structures & Landmarks (Placeholders) | Daily Life Activity | Active Threats |
| :--- | :--- | :--- | :--- | :--- |
| **1. The Deserted Village** | Central living hub for rest, socializing, rumors, and shelter. | Enterable houses (with interiors, beds, and inspectable props), Village Tavern/Bar, Village Square. | Residents walk the square, gather at the tavern for drinks, and retreat indoors at night. | Zombies (night raids on outer houses; occasional day stragglers). |
| **2. The Trader's Post** | Economic anchor, job leads, gear shop, directional guidance. | Trader's stall/cabin, supply crates, directional signposts leading into bush tracks. | Trader buys fish/meat/loot, sells gear, gives directions and main quest guidance. | Safe perimeter (low threat). |
| **3. The Swamp & Waterways** | Fishing economy, boat traversal, hidden lore/clues. | Wooden docks, drivable/rideable boats, sunken debris, foggy waterways. | Villagers fish from docks and inside boats during the day. | Vampires (dusk/night), Wild Animals near banks. |
| **4. The Swamp Island House** | Secondary trade hub (cooked meat & rare drinks) and mid-game twist hub. | Elevated house/shack on an island inside the swamp, shop counter, locked back room. | Island Merchant sells cooked meat and drinks to restore hunger/stamina. | Vampires & Werewolves (night). |
| **5. The Deep Woods & Bush Tracks** | Hunting, scavenging, tracking, ambushes, and route navigation. | Narrow bush tracks, timberline paths, hunter camps, beast dens, clearings. | Woods Hunters patrol and hunt wild game during the day. | Wild Animals (day/night), Werewolves (night), Zombies. |
| **6. The Tower & Cursed Hills** | Endgame landmark, Relic placement pedestals, curse progression meter. | Tall central Tower with 3 Relic Ornament pedestals, rocky ridge path, Dragon's roost. | Abandoned and feared by villagers; shifts visually as each Relic is placed. | Dragon (patrolling skies/ridge), high-tier monsters during finale siege. |

---

## 4. Core Gameplay Systems Specification

### 4.1 Survival & Economy Stats ("Everything Counts")
Every survival and financial metric must actively impact gameplay so daily life cannot be skipped.

| Stat | Range | Decay / Consumption | Consequence at Critical Level | Restoration / Gain |
| :--- | :--- | :--- | :--- | :--- |
| **Health (HP)** | `0 – 100` | Monster attacks, traps, starvation (`Hunger == 0`). | At `0`: Player is downed/respawns at last slept bed with money/item penalty. | Bandages, medicine, sleeping in a bed. |
| **Hunger (Appetite)** | `0 – 100` | Decays continuously over in-game time; faster during sprinting/combat. | Below `25`: Max Stamina reduced by 50%. At `0`: Gradual HP drain. | Eat cooked meat, caught fish, or tavern/island meals. |
| **Stamina** | `0 – 100` | Sprinting, dodging, melee/weapon attacks, rowing boats, carrying rescued NPCs. | At `0`: Cannot sprint, dodge, or attack until recovered. | Resting briefly, drinking beverages, staying well-fed. |
| **Fatigue (Sleep)** | `0 – 100` | Rises steadily while awake (faster at night). | Above `80`: Screen blur/vignette effect and slower reaction/movement speed. | Enter any unlocked or rented house and lie down on a bed to sleep. |
| **Currency (Money)** | `0+` | Spent on food, drinks, gear upgrades, house rent/access, and bribes for intel. | Cannot afford supplies, weapons, healing items, or quest information. | Working jobs, selling caught fish/hunted meat/pelts, completing rescues and shifts. |

### 4.2 Universal World Interaction System (`IInteractable`)
The player must be able to interact with **virtually any meaningful object, structure, vehicle, or person** in the world via a unified context prompt (`[E] <Action Name>`).

* **Enterable Houses & Interiors:** Doors swing open/closed (or cleanly transition into interior spaces) so the player can walk inside houses, see NPCs living indoors, inspect rooms, and use furniture.
* **Beds & Rest:** Lying down on a bed restores Fatigue/HP and advances in-game time (e.g., skipping dangerous late-night hours or resting until morning).
* **Objects & Props:** Pick up supplies, rocks, tools, clues, and Relic Ornaments; read journals, ledgers, and notes; unlock doors/chests using keys or quest flags; sit at tavern tables/bars.
* **Item Distribution & Trading:** Hand quest items, deliveries, or food directly to NPCs; buy/sell goods at counters and stalls.
* **Boats & Fishing:** Board boats at swamp docks, steer across waterways, and initiate fishing directly from the boat or dock.
* **NPC Pickup / Carry / Escort:** During monster attacks, interact with downed or cornered NPCs to **pick them up or escort them** to a safe house or perimeter.

### 4.3 Jobs, Multitasking & Daily Life Loop
The protagonist holds jobs and performs side tasks to earn money, maintain stats, and unlock access to guarded NPCs and secrets:
1. **Swamp Fishing:** Fish from docks or boats (simple timing bar or progress mechanic in prototype). Keep fish for food or sell to the Trader / Island Merchant.
2. **Woods Hunting:** Track and defeat wild animals along bush tracks and clearings. Collect meat and pelts to cook or sell.
3. **Village & Tavern Shifts:** Run deliveries between village houses, assist the Tavern Keeper with drinks/chores, and gather local gossip.
4. **Night Patrol & Civilian Rescues:** Respond to night distress events to save villagers from zombies or hunters from werewolves—earning money, shop discounts, and crucial story clues.

### 4.4 Day/Night Cycle & Threat Simulation
Monsters exist **both day and night**, but time of day shifts their behavior, density, and tactics:
* **Day Phase:**
  * Villagers execute daily routines (fishing in the swamp, hunting in the woods, tending stalls and tavern).
  * Wild animals roam the woods; stray zombies linger in ruins; the Dragon circles high ridges/open spaces; vampires are weaker or stay in shadowed ruins.
* **Night Phase:**
  * Most villagers retreat indoors (some get caught outside).
  * **Zombies** raid the outer edges of the village and surround houses.
  * **Werewolves** actively stalk the woods and bush tracks.
  * **Vampires** hunt across the swamp waterways and around the Swamp Island House.
  * **Dynamic Rescue Events:** Distress markers (`[!] HELP - RESCUE`) spawn when an NPC is cornered. Saving them permanently sets their `npc_saved = true` flag, unlocking future dialogue, discounts, keys, or finale reinforcements.

---

## 5. Storyline, Suspense Hooks & Narrative U-Turns

### Opening Scene (Cold-Open Movie Narration)
The game opens with a cinematic voiceover narration introducing the fall of the city-state/village: how the curse broke out, how the land withered, how monsters began prowling both day and night, and how the remaining survivors stubbornly kept living. The protagonist wakes up disarmed in a quiet house at the edge of the village. She meets the **Trader**, who explains the local legend of her wrist mark and guides her toward the bush tracks, the village economy, and **The Tower**.

### The Core Suspense & Plot U-Turns
What begins as a straightforward *"gather the relics and save the town"* mission twists repeatedly as the player lives among the townspeople:
1. **U-Turn 1 — Not Everyone Wants the Curse Broken:** Some survivors secretly profit from the chaos, monopolizing scarce meat/drinks or maintaining dark truces with the monsters.
2. **U-Turn 2 — The Relics Weren't Lost; They Were Hidden by Villagers:** The first Relic was pulled out of the swamp years ago by a quiet fisherman who hid it after vampires started hunting him.
3. **U-Turn 3 — The Friendly Shopkeeper's Smuggling Ring:** Ledgers hidden inside houses expose the Swamp Island Merchant as a collaborator supplying monsters under cover of night.
4. **U-Turn 4 — The Hunter's Blood Pact:** A veteran Woods Hunter who mentors you is forced into conflict with you because he made a desperate truce to keep his family safe from the werewolf pack.
5. **U-Turn 5 — The Trader's Hidden Agenda:** Your mentor and economic anchor has been subtly steering you *away* from the final truth because breaking the curse will cost him something deeply personal.

---

## 6. Gated Quest Architecture (Major Quests + Side-Quest Webs)

### Progression Rule
To create a living, multi-day experience, **Major Quests cannot be chained back-to-back**. After completing a Major Quest, the next Major Quest remains locked until the player completes a dense **Side-Quest Web** involving jobs, survival milestones, house exploration, rescues, and NPC interactions.

| Chapter / Major Quest | Core Objective | Required Side-Quest Web (Prerequisites to Unlock Next Chapter) | Narrative Twist & World Impact |
| :--- | :--- | :--- | :--- |
| **MQ1: The Mark & The First Whisper** | Wake up disarmed, listen to the opening lore, meet the Trader, travel the outer bush track to inspect the Tower's empty Relic pedestals. | 1. **Earn a Living:** Complete an initial Swamp Fishing or Village Delivery job.<br>2. **Survive the Day:** Buy food/drink, eat to restore hunger, and sleep in a village house bed.<br>3. **Meet the Cast:** Interact with the Boat Fisherman, Island Merchant, and Tavern Keeper.<br>4. **First Night Crisis:** Rescue a villager trapped by zombies during a night raid. | **Twist:** The rescued villager secretly hands you a torn journal page proving someone in the swamp already found **Relic 1**. |
| **MQ2: Blood in the Water** | Track down and confront the Boat Fisherman, recover **Relic 1**, survive a **Vampire ambush** on the swamp water, and place Relic 1 at the Tower. | 1. **Curse Escalation Prep:** Prices rise and beasts turn aggressive; earn money and upgrade gear via Trader/jobs.<br>2. **Woods Work:** Complete 2 Deep Woods hunting tasks.<br>3. **Werewolf Rescue:** Save a Woods Hunter cornered by werewolves at night.<br>4. **House Investigation:** Enter village/swamp houses and inspect hidden ledgers. | **World Shift:** Placing Relic 1 clears a small patch of fog near the Tower—but angers the curse.<br>**Twist:** House ledgers link the Swamp Island Merchant to a vampire/werewolf smuggling ring. |
| **MQ3: The Traitor's Feast** | Infiltrate the **Swamp Island House** after dark, unlock the back room, expose the smuggling ring, fight off **Vampires & Werewolves**, and claim **Relic 2** (place at Tower). | 1. **Town Fallout:** Village splits—some NPCs turn hostile or refuse trade. Rebuild alliances via side tasks.<br>2. **High-Risk Jobs:** Complete deep-woods patrols and night defense jobs while the **Dragon** begins circling the hills.<br>3. **The Trader's Secret:** Follow a personal side-quest chain via an overlooked elderly villager to unlock a hidden room in an old village house. | **Big U-Turn:** You uncover proof that the **Trader** has been stalling you because breaking the curse comes at a personal cost to him. |
| **MQ4: Ashes to Bloom** | Confront the Trader (alliance or standoff) to gain access to the Dragon's ridge, rally the NPCs you saved across the game, claim **Relic 3**, survive the **Tower Siege** (Zombies, Werewolves, Vampires, Dragon), and place the final Relic. | *None — Endgame Finale* | **World Transformation:** The curse shatters in real time. Grey skies, fog, rotting water, and dead hills transform into bright sunlight, clear water, lush greenery, and a thriving city-state inhabited by every NPC you saved. |

---

## 7. "Every NPC Matters" Roster & State Matrix

Every character in the world has a daily routine, a functional role, and a story flag. Players do not know in advance which mission will require a specific NPC, ensuring the entire cast becomes essential over time.

| NPC ID | Name / Role | Primary Location | Daily Routine (Prototype AI) | Functional Interactions | Story Flag / Hidden Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `npc_trader` | The Trader (Guide & Shopkeeper) | Trader's Post | Day: Stall / Night: Inside Cabin | Buy/Sell loot, Job Board, Directions, Main Quest Hub | Stalling protagonist due to personal tie to curse (`trader_secret_found`). |
| `npc_fisherman` | Boat Fisherman | Swamp & Boats | Day: Fishing in Boat / Night: Village House | Fishing tips, Bait trade, Swamp rumors | Pulled **Relic 1** from swamp & hid it (`relic_1_clue`, `relic_1_recovered`). |
| `npc_island_merch` | Swamp Island Merchant | Swamp Island House | Day: Shop Counter / Night: Locked Back Room | Sells cooked meat & rare drinks | Runs secret vampire/werewolf supply ring (`smuggling_exposed`). |
| `npc_tavern` | Tavern Keeper | Village Tavern/Bar | Day & Night: Inside Tavern | Sells drinks, Shift jobs, Tracks town gossip | Holds debt records & clues to missing villagers (`ledger_unlocked`). |
| `npc_hunter` | Veteran Woods Hunter | Deep Woods / Camp | Day: Hunting Woods / Night: Campfire | Hunting quests, Survival gear/tips | Made a blood truce with werewolves to protect family (`hunter_rescued`). |
| `npc_elder` | Overlooked Elderly Villager | Outer Village House | Day: Porch / Night: Indoors | Quiet lore dialogue (easy to miss early) | Holds the key/truth to the Trader's past (`trader_house_key`). |
| `npc_villagers_01..06` | Village Residents (4–6 NPCs) | Village Houses & Square | Day: Walk Square / Night: Indoors | Casual dialogue, Delivery targets, Rescue targets | Rescuing them (`npc_X_saved`) grants clues, discounts, keys, and finale aid. |

---

## 8. Monster & Threat Design Matrix

| Threat Type | Primary Zones | Active Window | Prototype AI Behavior | Counterplay / Player Options |
| :--- | :--- | :--- | :--- | :--- |
| **Zombies** | Deserted Village, Outer Woods | Day (rare stragglers) & Night (raids) | Slow patrol -> chase on sight/sound -> surround houses/NPCs. | Fight, lure away, rescue trapped NPCs, barricade/retreat indoors. |
| **Werewolves** | Deep Woods, Bush Tracks, Swamp Island | Night (high threat) | Fast stalk -> lunge attack -> ambush along bush tracks. | Sprint/dodge (requires Stamina), upgraded weapons, save cornered hunters. |
| **Vampires** | Swamp, Swamp Island House, Ruins | Dusk & Night (weaker/erratic in harsh day) | High-speed ambush -> retreat to shadows -> guard Relic sites. | Environmental awareness, Trader countermeasures, combat. |
| **Wild Animals** | Deep Woods, Swamp Banks | Day & Night | Roam/graze -> flee or charge when provoked (more aggressive after MQ2). | Hunt for meat/pelts to sell or cook. |
| **The Dragon** | Tower Hills, Open Clearings | Day & Night (escalates after MQ2) | Aerial patrol -> area-denial breath/hazard over open ground -> Finale boss/siege. | Use canopy/bush cover, timing, rally allies at Tower. |
| **Hostile Humans** | Island House, Woods, Split Village | Quest-triggered (MQ2–MQ4) | Guard locked areas, ambush, or refuse trade. | Fight, negotiate, bribe, or outsmart. |

---

## 9. Greybox Placeholder Visual Key (Phase 1 Prototype)

Every entity in the Phase 1 prototype must use a clear primitive shape, distinct color code, and a floating 3D world-space label so judges and developers can test every mechanic immediately without art assets.

| Entity Category | Primitive Shape | Color Code | Floating 3D Label / Visual Cue |
| :--- | :--- | :--- | :--- |
| **Protagonist** | Capsule | Blue (`#2563EB`) | None (Camera focus) |
| **Friendly NPCs** | Capsule | Green (`#16A34A`) | `<NAME> - <ROLE>` (e.g., `TRADER`) |
| **NPC Needing Rescue** | Capsule (Pulsing) | Yellow/Red Flash | `[!] HELP - RESCUE` |
| **Zombies** | Box / Cylinder | Dark Olive (`#365314`) | `ZOMBIE` |
| **Werewolves** | Tall Capsule | Dark Brown (`#78350F`) | `WEREWOLF` |
| **Vampires** | Slim Capsule | Purple (`#7E22CE`) | `VAMPIRE` |
| **Wild Animals** | Low Horizontal Box | Orange (`#EA580C`) | `WILD BEAST` |
| **The Dragon** | Large Pyramid / Cone | Crimson Red (`#DC2626`) | `DRAGON` |
| **Relic Ornaments** | Glowing Sphere | Gold (`#EAB308`) | `RELIC ORNAMENT` |
| **Interactable Objects** | Box with Highlight | Bright Yellow Outline | `[E] <Action>` (e.g., `[E] Sleep`, `[E] Board Boat`) |
| **Enterable Houses** | Hollow Box + Door Plane | Light Grey / Tan | Zone/House Sign (e.g., `TAVERN`, `ISLAND SHOP`) |
| **World Transformation** | Terrain + Skybox Material | Grey/Foggy -> Lush Green/Blue Sky | Triggered partially per Relic, fully on `MQ4_Complete` |

---

## 10. Technical Data Schemas (Starter Reference for Agent)

### 10.1 Quest State Machine (JSON Structure)
```json
{
  "quest_id": "MQ2_BLOOD_IN_THE_WATER",
  "type": "MAJOR",
  "title": "Blood in the Water",
  "prerequisites": {
    "completed_quests": ["MQ1_THE_MARK", "SQ_FIRST_FISH", "SQ_SLEEP_HOUSE", "SQ_MEET_CAST"],
    "required_flags": ["villager_01_saved", "relic_1_clue"]
  },
  "objectives": [
    { "id": "talk_fisherman", "target": "npc_fisherman", "action": "CONFRONT" },
    { "id": "claim_relic_1", "target": "item_relic_1", "action": "PICKUP" },
    { "id": "survive_ambush", "target": "vampire_swamp_squad", "action": "SURVIVE_OR_DEFEAT" },
    { "id": "place_relic_1", "target": "tower_pedestal_1", "action": "PLACE_ITEM" }
  ],
  "on_complete_flags": ["relic_1_placed", "curse_stage_2_active"]
}
```

### 10.2 Global World State Flags
* `time_of_day` (`float`: 0.0 to 24.0) & `is_night` (`bool`)
* `relics_placed` (`int`: 0 to 3) — drives Tower visuals, fog density, and curse escalation
* `world_transformed` (`bool`) — switches materials, lighting, fog, and NPC celebration routines
* `npc_saved_flags` (`dict<string, bool>`) — tracks every rescued NPC for clues, discounts, and finale support

---

## 11. Agent Build Roadmap (5 Milestones)

Instruct the development agent to build, run, and verify **one milestone at a time** to keep the simulation cohesive:

### Milestone 1 — World Blockout & Universal Interaction
* Build all 6 connected greybox zones (Village, Trader's Post, Swamp + Boats, Swamp Island House, Deep Woods/Bush Tracks, Tower & Hills).
* Implement Player Controller (walk, sprint, interact, basic combat) and unified `IInteractable` system.
* **Verification:** Player can walk seamlessly across zones, open doors, enter houses, inspect/pick up objects, board and steer a swamp boat, and lie down in a bed to sleep.

### Milestone 2 — Survival Stats, Jobs & Economy
* Implement HUD and logic for HP, Hunger, Stamina, Fatigue, and Money.
* Implement Swamp Fishing, Woods Hunting, Village/Tavern Shifts, and Buying/Selling with Trader & Island Merchant.
* **Verification:** Ignoring hunger/sleep measurably penalizes the player; working jobs earns money to buy food, drinks, and gear.

### Milestone 3 — NPC Routines, Dialogue & Gated Quest Manager
* Spawn full NPC roster with Day/Night waypoint routines and dialogue/trade menus.
* Implement the JSON-driven Quest Manager enforcing `Major Quest -> Side-Quest Web -> Major Quest` gating and story flags.
* **Verification:** `MQ2` remains locked until all `MQ1` side quests and flags are completed; talking to NPCs updates quest states cleanly.

### Milestone 4 — Day/Night Cycle, Monsters & Dynamic Rescues
* Implement Day/Night clock, lighting transitions, and monster spawners (Zombies, Werewolves, Vampires, Wild Animals, Dragon) with patrol/chase/attack AI.
* Implement Night Rescue events where players save, pick up/escort cornered NPCs to safety, permanently flipping `npc_saved` flags.
* **Verification:** Night raids trigger reliably, monsters behave differently by zone/time, and rescuing an NPC unlocks their reward/clue.

### Milestone 5 — Tower Rituals, Finale & World Transformation
* Implement Relic 1, 2, and 3 placement at Tower pedestals with partial curse shifts.
* Implement the MQ4 Tower Siege and real-time **World Transformation** (cursed fog/grey terrain/dark sky -> bright sunlight/lush greenery/clear water + surviving NPCs celebrating).
* **Verification:** Complete end-to-end playtest from disarmed awakening to World Transformation with zero soft-locks.

---

## 12. Phase 1 Prototype Feasibility Checklist (Gate to Phase 2)

Do **not** begin Phase 2 (importing final 3D character models, animations, and building textures) until every item below is verified working in the greybox prototype:

- [ ] **Seamless Living World:** Player can explore all 6 zones, enter houses, see NPCs inside, and use beds/objects.
- [ ] **Cohesive Life-Sim Loop:** Money, Hunger, Stamina, and Fatigue meaningfully affect jobs, exploration, and combat.
- [ ] **Jobs & Traversal:** Swamp boat fishing, woods hunting, tavern shifts, and Trader/Island Merchant commerce all function smoothly.
- [ ] **Universal Interaction:** Picking up items, reading ledgers, opening doors, and carrying/escorting rescued NPCs all work via `IInteractable`.
- [ ] **Day/Night Horror Simulation:** Zombies, Werewolves, Vampires, Wild Animals, and the Dragon operate as designed, and Night Rescues update permanent NPC flags.
- [ ] **Gated Narrative Progression:** Major Quests 1–4 are cleanly gated by Side-Quest Webs, hidden agendas, and U-turn clues.
- [ ] **World Transformation:** Placing the final Relic at the Tower visibly transforms the cursed environment into the restored city-state.
- [ ] **Asset-Swap Ready:** All placeholder shapes are isolated in `VisualMesh` child nodes, ready for drop-in replacement in Phase 2.
