# KALIYUGA: The Bleeding Crown — Unified Act I Story & Mechanics Bible

**Purpose:** Freeze our **exact original `v7` Story** (`engine/v7StoryEngine.ts`, `StoryCodexModal.tsx`, `NarrativeOverlay.tsx`) together with the **Research Paper's *Hades*-grade gameplay, readability, and production rules**—so nothing drifts mid-build.

---

## 1. Original Narrative Spine (Locked — Zero Rewrites)

### Backstory & Playable Opening
1. **Prologue (5 Scrolls):**
   - **Scroll I (*Samudra Manthan*):** Gods and Asuras churned the ocean around Mount Mandara using Vasuki; Rahu drank Amrita and his severed head swallows the sun.
   - **Scroll II (*The Child & The Mani*):** Suvarna willingly anchored the burning **Mani** inside newborn **Rudra's** brow with her soul (never telling Kaala-Chakra the cost). Kaala-Chakra raises Rudra as a weapon.
   - **Scroll III (*The Two Brothers*):** Older brother **Nachiketa** bandaged injured sparrows and wounded soldiers on both sides, teaching their mother's lullaby to field healers.
   - **Scroll IV (*The Lesson*):** At 15, Rudra asked his father over a captured child: *"Should I?"* Kaala-Chakra answered: *"A weapon does not ask. It strikes."* That was the last time Rudra asked.
   - **Scroll V (*The Sanjivani Bargain*):** Shukracharya offered Kaala-Chakra **Sanjivani** water to pull Suvarna back from Rudra's brow—at the price of feeding **40,000 souls** into the **Soul Furnace**.
2. **Playable Opening Hill (The Eighteenth Night):**
   - Rudra tears through the outer barricades, climbs the ridge above **Shishira**, and unleashes the **Brahmashira** on his father's command **without walking the 200 paces down to look**.
   - 40,000 die—including **Ila** (ferrywoman **Savitri's** daughter, nursing beside Nachiketa) and **Vrikodara's** wife and son.
   - **Vishnu (The Preserver)** holds time for one breath (*"Go and look"*), shatters the Mani into **6 Shards**, and casts Rudra into the river **Vaitarani**. Three thousand years later, Savitri pulls him out: *"Get up. You owe a lot of people."*

### Narrative Mechanics Integrated With Gameplay
- **Savitri's Lantern (`warm` -> `dim` -> `cool`):** Driven by `deaths * 2 + floor(rageUses / 2)`. **Strict `v7` rule:** This changes lantern color, lighting warmth, and Savitri's tone—**it never nerfs healing or punishes player stats**.
- **`[E]` `LOOK` (`Drishti` — 6 Clues in Act I):**
  1. `boat_folded_page` (Savitri's Lantern — `YIELD` ledger note)
  2. `tally_leaves` (Charnel Plains — spiral seal, `40,000`, dated 3 days before truce)
  3. `child_clay_lamp` (Kurukshetra Pyre — child's diya + crooked-wing brown sparrow)
  4. `vetala_drum_armor` (Mandapa of the War-Drum — Council spiral on Dundubhi's drum)
  5. `broken_gada_spiral` (Vaitarani Hub — Kaala-Chakra's maker's mark on Rudra's own mace)
  6. `healer_tent_stake` (`TENT III · EAST GATE — NACHIKETA & ILA`)
  - *Rule:* Room music drops to pure ambient room tone during `LOOK`. Finding 3+ clues visibly heals/bandages the sparrow's wing in the finale.
- **Sanjaya's 7 Strikethrough Corrections:** Each recovered Mani Shard + `LOOK` threads strikes through Sanjaya's heroic propaganda on-screen (*~~"fortress of killers"~~ -> "a camp"*, *~~"cursed by the god"~~ -> "stopped by the god"*, etc.).

---

## 2. Fitting All 6 Shards Into the Compact 3-Region Scope

Instead of an 8,200-hour 6-realm scope, all **6 Shards** named in `SANJAYA_CORRECTIONS` live across **3 handcrafted 12-room regions** (22–30 minute runs):

| Region | Mini-Boss (Shard) | Major / Sovereign Boss (Shard) | Key Story Beats |
|---|---|---|---|
| **Region 1 (Act I): Charnel Plains** *(Current Focus)* | **Surpanakha** (*Shard IV*) | **Dundubhi** (Mid-Boss at War-Drum Mandapa) -> **Vrikodara** (*Shard I: The Night of Ash*) | Tent III memory, `LOOK` clues 1–6, Sanjaya Correction #1, **Ferry I** crossing with Savitri |
| **Region 2: Drowned Kingdom / Patala** | **Shumbha & Nishumbha** (*Shard V*) | **Vritra** (*Shard II*, conductive water + Pillar counter) | Corrections #2 & #5 |
| **Region 3: Amaravati & Soul Furnace** | **King Mahabali** (*Shard III*) | **Kaala-Chakra & Soul Furnace** (*Shard VI*, Rahu Eclipse blackout) | Corrections #3 & #6 -> **Choice With No Timer (`The Vow` vs `The Sovereign`)** |

---

## 3. *Hades* Gameplay Rules Applied to Act I

### Movement & Combat Tuning (60 Hz)
- **Move Speed:** `7.2 m/s` (3-frame snappy accel/decel). **Zero stamina bar** (manage **Rudra Posture** + **Prana `0–100`**).
- **Input Buffering & Cancels:** `150 ms` FIFO input buffer; Dash and Parry cancel out of normal swing recovery.
- **Forgiving Hitboxes:** Rudra hurtbox **12% narrower** than visual rig; Parashu hit arcs **+8% wider**.
- **Dash (`Space`):** `4.4 m` across 11 frames (`10 frames` i-frames). **Perfect Dodge** triggers brief slow-mo + `+20 Prana` + guaranteed crit on next strike.
- **Parry (`Shift` / `RMB` hold or dedicated key):** `15 frames` guard; first **9 frames (`150 ms`) = Perfect Parry**, dealing heavy Posture damage and shifting tactical balance toward `Samyama`.

### Tactile Mastery: *Rajasic Surge* vs. *Samyama Restraint* (Adapted Cleanly)
- **Rajasic Surge (`rageUses`):** Hold Heavy (`0.4s`) to overcharge Astras, cleave staggering foes, or take Blood-Pacts -> higher burst AoE and crimson-gold flare, shifting Savitri's lantern cooler over repeated excesses (`v7` atmospheric toll).
- **Samyama Restraint (`Upasamhara` & `Narayanastra Restraint`):** Tap Astra again to **withdraw** blasts (`+Astra Energy` refund), land `150ms` Perfect Parries, inspect with `[E] LOOK`, and hold Sheathe (`0.6s`) against violet-halo wrath attacks to nullify & stun -> `2.4x` Execution crits and steady moon-gold clarity. Both styles target equal ~138 DPS.

### Weapons, Forms (*Vritti*) & Boons
- **Act I Starter + Unlock Path:** **Parashu / Broken Gada** (*Smash / Prahara*, *Pillar / Stambha* 0.4s 360° auto-parry + spire, *Thrust / Bheda* 5.5m gap-closer), expanding cleanly to *Khadga* and *Vajra-Shula* spear (`3 Weapons × 2 Variants × 3 Universal Forms`).
- **Patrons (`lib/game/boons.ts`):** Keep the original 6 Indian Mythic Patrons (**Raktabeeja/Agni**, **Shumbha-Nishumbha/Indra**, **Vritra/Varuna**, **Surpanakha/Vayu**, **Madhu-Kaitabha/Sustain**, **King Mahabali/Forge**) with the PDF's **3-Patron run cap**, **3 Aksha rerolls**, and **2 Astra Forges** per run.
- **Deterministic Healing:** `1 Prana Flask` (35% HP, upgradable to 2, refills post-boss) + `40% HP Sanctum Lotus` pre-boss + `5% HP` per Execution (`8%` on Samyama). Optional **Savitri's Grace** assist mode (`20%` -> up to `60%` DR).
- **Aggression Token Director:** Region 1 allows max **2 melee + 1 ranged** enemy attacks simultaneously (never unfair off-screen dogpiles).

### 2.5D Isometric Camera & Readability Standards
- **Camera:** **38°–42° downward pitch**, **35°–40° FOV**, smooth spring follow + aim lead.
- **3-Tier Luminance Separation:**
  - Region floors & ruins: **10–35%** muted value
  - Rudra, Enemies, Dundubhi, Vrikodara: **35–75%** cel-shaded (`2 crisp bands + hard rim + ~2px ink outline`)
  - Weapon ribbons & danger telegraphs: **75–100%** socket-bound 4-layer VFX
- **Telegraph Color Contract:** **White-Gold Diamond** = Parryable | **Crimson Double-Circle** = Unblockable (Dodge) | **Violet Lotus-Halo** = `Narayanastra Restraint`.
