# Antigravity Agent Prompt — Step 0: PC Hardware Benchmark & Phase 1 Greybox Prototype

Copy and paste the prompt below directly into your Antigravity agent after placing `Game_Design_Document_v2.md` in your project folder.

---

```text
You are building a stylized 3D Action-RPG ("Revived City Hub + Level 1–5 Monster Expeditions") based on `Game_Design_Document_v2.md` in this workspace.

Follow a strict **TWO-STEP EXECUTION**:

### STEP 0: PC Hardware Capacity Check (Run First)
Before generating the game world, inspect this PC's hardware (CPU cores, total RAM, GPU model/VRAM) and create a `performance_profile.json` in the project root with recommended safe limits for:
- `tier`: `"LOW"`, `"MEDIUM"`, or `"HIGH"`
- `max_active_zone_size_meters`: (e.g., 500x500 for LOW, 1000x1000 for MEDIUM, 2000x2000 for HIGH)
- `max_simultaneous_enemies`: (e.g., 8–20)
- `target_fps`: 60
- `use_zone_chunk_streaming`: true
Report the hardware findings and chosen profile to me briefly, then immediately proceed to Step 1.

### STEP 1: Build the Cohesive Phase 1 Greybox Prototype (Placeholders Only)
Do NOT wait for final 3D models or textures. Every entity MUST separate its logic/controller on the parent node from a swappable `VisualMesh` child node (using the primitive shapes, colors, and floating 3D labels defined in Section 6 of `Game_Design_Document_v2.md`).

Build and connect these 5 core systems into ONE playable vertical slice:

1. **Connected Greybox Map (City Hub + Level 1 Forest & Shallow River Arena):**
   - **Revived City Hub:** Bright daylight, flat dirt paths, 4–6 placeholder houses, a central campfire, a `CITY CAPTAIN` NPC (Quest Giver), and a **Day/Night Toggle Shrine** at the city gate.
   - **Level 1 Expedition Zone (Outside the Gate):** A forest trail leading to a **shallow walkable river crossing** with wooden docks and ruins, plus a clearing for the Level 1 Boss (`ALPHA PACK BEAST`).
   - **River Combat:** Ensure the player and enemies can walk and fight freely inside the shallow river with a simple water-splash particle effect on movement/swings and a slight movement slowdown in deeper water.

2. **Player-Selectable Day vs. Night Mode:**
   - Interacting (`[E]`) with the **Day/Night Shrine** at the city gate (or pressing `T` in prototype testing) switches the entire world between **Day Mode** (bright sky, directional sunlight, standard monsters) and **Night Mode** (dark eerie sky, moonlight, glowing monster eyes, higher aggression, and `2x` loot drops).

3. **Responsive Sword Combat & Ground Telegraphs:**
   - **Player Controls:** WASD movement, Mouse-look/dynamic third-person camera (closer in City Hub, pulled back slightly in combat), `LMB` 3-hit light sword combo with glowing cyan slash arcs, `RMB` heavy cleave, `Q` spin/dash slash (cooldown), `Space` dodge roll (uses Stamina + i-frames), and `R` heal potion.
   - **Perfect Dodge:** Dodging out of an active enemy ground telegraph at the last moment triggers a `0.3s` slow-motion flash and empowers the next sword hit.
   - **Enemy Telegraphs:** Spawn placeholder **Wild Beasts**, **Zombies**, and the **Alpha Pack Beast** boss. Every heavy/special attack MUST project a visible ground-aligned telegraph (`Yellow Cone` for lunges, `Orange Circle` for slams) before dealing damage.
   - **Combat Feedback:** Floating damage numbers on hit, hit-flash on enemies, and glowing vertical **Loot Beams** (coins/potions) dropped on kill.

4. **Level 1 Quest Loop & Wagon Rescue:**
   - Talking to the `CITY CAPTAIN` starts **Level 1**:
     - Objective 1: `Slay Monsters: 0/12` (Wild Beasts & Zombies across the forest trail and river).
     - Objective 2: `Save the Supply Wagon` (clear 2 beasts attacking a placeholder wagon, then press `[E]` to ride/escort it).
     - Objective 3: `Defeat Alpha Pack Beast` (triggers top-center Boss Health Bar).
   - Completing all objectives marks Level 1 complete and unlocks a visual upgrade at the City Gate (e.g., spawning 2 new green `CITY GUARD` placeholders).

5. **Clean Action-RPG HUD:**
   - **Top-Left:** Current Level, Day/Night Mode indicator, and live quest checklist.
   - **Top-Center:** Boss Health Bar (visible only during boss fight).
   - **Top-Right:** Simple Minimap showing Player, City Gate, River, and Red Enemy dots.
   - **Bottom-Center:** Red HP bar, Blue Stamina bar, Skill cooldown icons, and Potion count.

After building, run a verification check to confirm there are zero runtime errors and give me clear instructions on how to launch and playtest the prototype.
```