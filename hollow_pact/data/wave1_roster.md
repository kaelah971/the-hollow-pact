# Wave 1 Monster Roster — Ability & Asset Contract

Status: WAVE 1 + WAVE 2 IMPLEMENTED — EVERY legacy monster kind has been removed and replaced by the new
Nano Banana → Meshy sculpt roster (18 kinds + the L5 dragon boss `apex_behemoth`):
  Wave 1: skullhorn_satyr, abyssal_lurker, dusksaw_assassin, void_reaper, blade_summoner, void_sorceress.
  Wave 2 (replaces all remaining legacy kinds):
    L1: jaw_stalker (← stray_zombie), forest_colossus (← forest_boar), infernal_ravager BOSS (← alpha_pack_beast)
    L2: tusked_behemoth (← drowned_brute), smoke_wraith (← swamp_zombie), gorgon BOSS (← drowned_warden)
    L3: blue_tail_ninja (← dire_wolf), storm_ape (← werewolf), dark_ring_angel BOSS (← bloodfang_lycan)
    L4: lantern_moth_fae (← vampire), obsidian_brute (← blood_brute)   [void_reaper, void_sorceress boss kept]
    L5: frost_yeti (← armored_brute)   [blade_summoner, apex_behemoth dragon boss kept]
  Spare concept (not in game yet): emerald_moth_fae.
Legacy `HollowMonster` world spawns (zombies/werewolves/vampires/smugglers) are re-skinned to the new sculpts
(Jaw Stalker / Storm Ape / Lantern Moth Fae / Obsidian Brute) and the legacy L1 ExpeditionEnemy boss now wears
the Infernal Ravager sculpt. All sculpts use SCULPT_MOTION (hover/bob/lean/lunge) since Meshy MCP outputs are
single-mesh static sculpts (no skeleton). Wave 2 VFX use the textured painterly sprite set vfx2_*.png generated
with Nano Banana text-to-image (rune circles, slash crescents, saw arc, starburst, void flame, slam ring).
Style: dark painterly high-fantasy (faithful to the reference concepts). VFX borrows the *language* of
LoL / MLBB (iconic read, saturated rim, bold telegraph rune, big impact frame) — never their assets.

Wave 1 = 5 signature monsters + 1 boss, one per rig family, spread across all 5 levels.
Waves 2–4 replace the remaining regulars once Wave 1 passes the look test.

## 1. Replacement map (kind ids)

| New kind id | Replaces | Level | Family / rig route | Poly budget | Runtime asset |
|---|---|---|---|---|---|
| `skullhorn_satyr` | `barkhound` (L1 pack + L1 wagon ambush + city raid raiders) | 1 — Default world / forest | C heavy beast · Meshy image→3D static + articulated quad rig, new species profile **`heavy_goat`** | ≤ 18k tris | `.res` + 512 albedo |
| `abyssal_lurker` | `drowned_ferryman` | 2 — Flooded River Fields | C aquatic · Meshy image→3D static + articulated quad rig, species profile **`abyssal`** (low crawl, tail pivot) | ≤ 20k tris | `.res` + 512 albedo |
| `dusksaw_assassin` | `night_stalker` | 3 — Moonlit Timberline | A biped · Meshy image→3D + auto-rig → Mixamo retarget (`ANIM_TREE_BIPED`) | ≤ 13k tris | skinned `.glb` + 512 albedo |
| `void_reaper` | `marsh_zombie` | 4 — Sunken Blood Marsh | B floater · Meshy image→3D static + hover rig + tatter sway shader (no legs) | ≤ 12k tris | `.res` + 512 albedo |
| `blade_summoner` | `elite_guard` | 5 — Rocky Boss Basin | A biped · Meshy image→3D + auto-rig → Mixamo retarget + 6 scripted floating dagger meshes | ≤ 14k tris | skinned `.glb` + 512 albedo + `dagger_mesh.res` |
| `void_sorceress` | `swamp_sovereign` (L4 **Boss**) | 4 — boss slot | B caster boss · Meshy image→3D static + hover rig + staff orb light-less VFX | ≤ 22k tris | `.res` + 512 albedo |

Dragon (`apex_behemoth`) stays the Level 5 boss. Untouched in Wave 1: `stray_zombie`, `forest_boar`,
`drowned_brute`, `swamp_zombie`, `dire_wolf`, `werewolf`, `vampire`, `blood_brute`, `armored_brute`,
and bosses `alpha_pack_beast`, `drowned_warden`, `bloodfang_lycan`.

## 2. Per-monster kit

### `skullhorn_satyr` — SKULLHORN SATYR (L1 flanker/pack)
- **Look:** hunched black-furred goat demon, bone-white skull face, long curved ridged horns, red eyes, red inner ears, heavy clawed forelimbs, whip tail.
- **Stats (base before level scale):** hp 60, spd 5.6, dmg 13, `quad: true`, `ranged: false`.
- **Moveset (cycles):**
  1. `charge_gore` — cone 7.0 m / 34° / wind-up 0.68 s — 3.4× lunge. Telegraph: ember-orange cone outline.
  2. `horn_rend` — cone 4.6 m / 52° / 0.52 s — ground-leaving pounce-scratch.
  3. `hoof_stomp` — circle r 3.4 m / 0.70 s — shock ring + dust burst.
- **VFX palette:** ember crimson `#FF4530`, bone ivory `#D9CDB8`, charcoal `#1B1614`, hot orange trail `#FF8A3D`.
- **VFX kit:** red eye flare on wind-up; hoof/ember dust while charging; ember burst on hit; cracked ring + ash puff on stomp; skull-horn crescent trail on rend.
- **SFX:** `beast_growl` pitched low; guttural bleat on charge; bone click/clatter on horn hit (new or reused `unarmed_hit` + growl).

### `abyssal_lurker` — ABYSSAL LURKER (L2 ranged/flanker)
- **Look:** pale eyeless deep-sea quadruped crawler, needle-toothed maw, long spined tail ending in a lamprey-like lure, spiny dorsal ridge, wet grey-white skin.
- **Stats:** hp 66, spd 6.0, dmg 16, `quad: true`, `ranged: true`.
- **Moveset:**
  1. `abyssal_spit` — ranged cone (projectile, 9 m) — brine bolt, aqua trail.
  2. `tail_whirl` — circle r 4.2 m / 0.72 s — full-body tail spin, ring shockwave (teal).
  3. `lunge_snap` — cone 5.0 m / 40° / 0.62 s — maw lunge.
- **VFX palette:** pale abyss `#C9D6D4`, membrane teal `#4FA9A6`, brine aqua `#7FE3E0`, maw coral `#C9605A`.
- **VFX kit:** teal water burst on strike; whirlpool ground ring; brine arc trail; foam spray on movement through shallow water; water-splash synergy in L2 river.
- **SFX:** wet gurgle/growl; splash on lunge/whirl (`water_splash` + `beast_growl` low).

### `dusksaw_assassin` — DUSKSAW ASSASSIN (L3 flanker)
- **Look:** orange tattered hooded cloak, dark segmented armor, silver skull-like mask, long blade-saw arm, giant serrated circular saw-ring hovering behind the back.
- **Stats:** hp 74, spd 6.6, dmg 20, biped.
- **Moveset:**
  1. `saw_crescent` — cone 5.2 m / 62° / 0.44 s — wide horizontal saw sweep, crimson-white arc ribbon.
  2. `saw_leap` — cone 4.8 m / 46° / 0.58 s — leaping overhead chop.
  3. `blink_strike` — short dash through target (cone 5.4 m / 36° / 0.50 s) — orange cloak afterimages.
- **VFX palette:** saffron `#F5A623`, ash steel `#6B7280`, crimson edge `#D9263A`, ember white `#FFE8C2`.
- **VFX kit:** huge spinning saw-ring slash ribbon (main identity); orange afterimage ghosts on blink; cloak ember motes; ground scrape sparks.
- **SFX:** cloth whip + metallic saw whirr; sharp blade ring on hit.

### `void_reaper` — VOID REAPER (L4 bruiser/flanker floater)
- **Look:** hooded black tattered robe, glowing purple void chest vortex and face, purple flame aura around shoulders, long translucent violet scythe-blades for arms/back.
- **Stats:** hp 80, spd 5.6, dmg 20, floats (hover, no gait).
- **Moveset:**
  1. `void_crescent` — cone 5.4 m / 60° / 0.50 s — twin purple crescent slash.
  2. `soul_drain` — cone 3.6 m / 44° / 0.66 s — drains extra player ENERGY (bite_grab-class drain ×1.5) and heals self 30% of damage.
  3. `void_nova` — circle r 3.6 m / 0.72 s — purple ring burst.
- **VFX palette:** void violet `#8B5CF6`, magenta glow `#E879F9`, obsidian `#100C18`, spirit cyan accent `#7DF9FF` (rare).
- **VFX kit:** violet flame columns rising from hem; twin purple crescent trails; soul tether beam (player→reaper) during drain; floating cloth embers; ground purple rune ring on nova.
- **SFX:** `vampire_shriek` pitched low + void whoosh; energy drain stinger (new synth or reused `sword_draw` reversed feel).

### `blade_summoner` — BLADE SUMMONER (L5 regular elite)
- **Look:** sleek crimson-and-steel armored knight, faceless silver visor, angular pauldrons, long silvered greatblade, 6 floating silver daggers arranged in a fan/wheel behind the shoulders.
- **Stats:** hp 170 (base `elite_guard` 135 × L5 scaling stays), spd 5.0, dmg 26, biped. **Boss-adjacent elite.**
- **Moveset:**
  1. `dagger_volley` — ranged cone 9 m / 30° / 0.55 s — fires 6 scripted dagger projectiles in a fan (cyan-white trails).
  2. `blade_ring` — circle r 4.4 m / 0.78 s — daggers orbit outward in a wheel, radial rune ring.
  3. `dash_slash` — cone 6.0 m / 40° / 0.48 s — cyan-lunge with greatblade crescent.
- **VFX palette:** crimson lacquer `#B3122E`, silver-blue steel `#A7C7E7`, arc-light cyan `#7DF9FF`, white core `#FFFFFF`.
- **VFX kit:** rotating orbit ring of mini dagger glints; rune-glyph circle under feet; cyan-white fan trails; blade clash spark on parry.
- **SFX:** metallic ring/shard chime + blade volley whoosh.

### `void_sorceress` — VOID SORCERESS (L4 BOSS, replaces Swamp Sovereign)
- **Look:** tall hooded figure in flowing black torn robes, glowing violet eyes, gnarled staff topped with a swirling purple orb, dark halo of arcane smoke.
- **Stats:** boss (base hp 760, spd 4.8, dmg 32) + LimboAI LimboHSM 3 phases at 60% / 30% hp.
- **Moveset:**
  1. `orb_barrage` — 5 homing-ish void orbs in a fan (projectile cones) — purple/magenta trail + impact nova.
  2. `rune_explosion` — large circle r 6.8 m / 0.95 s — arcane rune circle fills, purple shockwave ring, screen-edge violet pulse.
  3. `soul_nova` — purple ring + draining beam on the player (drains ENERGY, heals her 25%) / phase 3: summons 2 void wisps.
- **VFX palette:** deep violet `#6D28D9`, electric magenta `#F0ABFC`, abyss indigo `#1E1B4B`, bone white `#F5F3FF`.
- **VFX kit:** rotating rune circle (ground, additive); orb volley trails; beam pillar; violet soul-drain tether; robe/hem ember motes; phase-change flash + petal/ember storm; parry clash spark in violet-white.
- **SFX:** layered `vampire_shriek` + deep `dragon_roar` pitched down for phase transition; orb launch whoosh; impact boom.

## 3. Shared VFX kit primitives (to add to `hollow_vfx.gd`)

All GL Compatibility-safe, no new dynamic lights, additive billboards / ImmediateMesh ribbons / GPUParticles / Decal-free ground quads.

| Primitive | Purpose |
|---|---|
| `spawn_ribbon_arc(origin, yaw, radius, arc_deg, color, width, life, kind)` | True curved slash ribbons for saw crescent, void crescent, blade dash (replaces flat quad cards for these) |
| `spawn_ground_rune(origin, radius, color, life, style)` | Rotating procedural rune ring (arc marks + glyph ticks) for sorceress / blade summoner |
| `spawn_void_flames(world_pos, color, height, life)` | Rising violet flame columns + motes around reaper/sorceress |
| `spawn_afterimage(node_or_xform, color, life)` | Orange cloak / dash ghost for assassin |
| `spawn_soul_tether(from, to, color, duration)` | Beam drain visual between monster and player (Energy drain) |
| `spawn_screen_flash(color, alpha, duration, style)` | Brief full-screen additive pulse on boss impacts (uses existing HUD overlay or CanvasLayer) |
| `spawn_ember_dust(world_pos, dir, color)` | Hoof/skull charge dust for satyr |
| `spawn_aqua_burst(world_pos, radius, color)` | Brine splash / whirl ring for lurker |
| `spawn_orb_trail(origin, dir, color, speed)` | Glowing projectile head + ribbon trail (shared by lurker spit, sorceress orbs, summoner daggers) |
| `spawn_blade_fan(origin, yaw, count, color)` | Summoner's fan of blades glint + launch arcs |

Per-monster palette dict `MONSTER_VFX_PALETTES` keyed by monster kind in `hollow_tactical_ai.gd`.

## 4. Asset pipeline per monster

1. **Nano Banana via fal (`google/nano-banana-3/edit`)** → `reference/roster/<kind>/`:
   - `turnaround.png` — clean T/A-pose, front + side + back on flat neutral grey, design preserved from the source concept.
   - `pose_sheet.png` — idle / walk / wind-up / release / hit / death keyframes.
   - `vfx_sheet.png` — 3–4 VFX keyframes per signature ability in painterly high-fantasy LoL/MLBB style.
2. **Meshy via Blender MCP `generate_3d`** (image input = turnaround) → static textured mesh; `tools/meshy.py rig` for the two humanoids; balance check + credit floor on every submit.
3. **Bake** into `assets/hollow_pact/monsters/<kind>/` (sources behind `.gdignore`), 512 albedo, native `.res` / skinned `.glb`.
4. **Wire** into `HollowTacticalAI.PRESETS` + `KIND_SPECIES`, replace the `HollowBiomes.BIOME_DEFS` mob kinds and default-world pack, add VFX calls in `start_telegraphed_attack` / `_resolve_active_strike`.
5. **Verify** with `test_wave1_roster.gd` + live GPU captures of all 6.

## 5. Backlog waves (not in Wave 1)

- **Wave 2 (casters/floating + fae):** green moth fae, white lantern moth fae, dark ring-winged angel, smoke wraith.
- **Wave 3 (heavy beasts):** forest colossus, frost yeti, storm ape, tusked behemoth.
- **Wave 4 (abominations + bosses):** infernal ravager, obsidian grey brute, jaw stalker, gorgon, blue tail-blade ninja, void/void-adjacent boss swaps (`alpha_pack_beast` → Skullhorn Satyr alpha?, `drowned_warden` → Gorgon, `bloodfang_lycan` → Storm Ape, `swamp_sovereign` already Void Sorceress in Wave 1).
