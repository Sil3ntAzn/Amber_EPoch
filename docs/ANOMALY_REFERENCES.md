# Amber Epoch — Official Anomaly Variant Reference Sheet

Verified reference notes from official *Pokémon* spin-offs, movies, and anime sources (Bulbapedia, Serebii, *Pokémon XD: Gale of Darkness*, *Pokémon Mystery Dungeon: Explorers of Time/Darkness/Sky*, *Pokkén Tournament*, *Pokémon GO*, and the *Pokémon* anime), mapped cleanly onto *Amber Epoch*'s **Rare & Exclusive Anomaly Variant System**.

---

## 1. `ECLIPSE` — Shadow Lugia (`XD001`) & Shadow Mewtwo Archetype

### Official Source Mechanics & Presentation
- **Shadow Lugia (XD001 — *Pokémon XD: Gale of Darkness*)**:
  - Engineered by Cipher on Citadark Isle as the "ultimate, unpurifiable Shadow Pokémon" whose heart door was completely sealed shut.
  - **Aura Reader Alert**: Targeting XD001 with the Aura Reader produces the iconic line: *"The Aura Reader is responding! It is a Shadow Pokémon!"* (adapted in *Amber Epoch* to `"The Aura Reader is responding! It is an Eclipse Anomaly!"` with a visor scanner-lock overlay & chime).
  - **Official Exclusive Shadow Moveset** (exact Bulbapedia values):
    - **Shadow Blast**: Physical, Power `80`, Accuracy `100%`, increased critical-hit ratio (modeled on Aeroblast; transforms into a signature light/psychic burst upon purification).
    - **Shadow Storm**: Special, Power `95`, Accuracy `100%`, Spread AoE hitting all opposing Pokémon simultaneously.
    - **Shadow Down**: Status, Accuracy `100%`, sharply lowers opposing Defense by `-2` stages (spread debuff).
    - **Shadow Shed**: Status, Accuracy `100%`, shatters opposing protective screens (*Reflect*, *Light Screen*, *Safeguard*) across the arena.
  - **Visual Palette**: Inverted deep obsidian/indigo-violet body, jagged silver-white eye crests, crimson eyes, and a dark swirling violet-black shadow flame aura.
  - **Purification Mechanics**: Standard steps fail to open XD001's heart; it requires maximum resonance/tempo in the **Purification Chamber** at Pokémon HQ Lab to shatter the heart lock, restoring it with a radiant golden-light cleansing sequence.
- **Shadow Mewtwo (*Pokkén Tournament*)**:
  - Dark obsidian-charcoal body with glowing purple-magenta crystalline energy shards erupting from its shoulder and high-risk/high-reward **Synergy Burst** offense (low base HP `540`, amplified Attack/Defense burst aura).
- **Audio Traits**: Deep, hollow, pitched-down vocalization (`-3` semitones) layered with dark chorus, cavernous reverb, and subtle shadow distortion; radiant golden harmonic chime upon Purification.

### *Amber Epoch* Mapping
- **Variant ID**: `"ECLIPSE"`
- **Unlockable Eclipse Moves**: `shadow_blast`, `shadow_storm`, `shadow_down`, `shadow_shed`.
- **Purify vs. Keep Eclipse**: At the **Bogstilt Resonance Lab** (Purification Chamber equivalent), players may choose to **Keep Eclipse** (retaining the inverted obsidian/crimson-violet look, dark aura, and Shadow moves) OR **Purify** (playing a golden cleansing light & harmonic chime, clearing `ECLIPSE` -> setting `purified_eclipse = true` ribbon/badge, boosting Friendship/Harmony, and unlocking `psycho_boost` / radiant resonance bonus!).

---

## 2. `PRIMAL_RIFT` — Primal Dialga Archetype

### Official Source Mechanics & Presentation
- **Primal Dialga (*Pokémon Mystery Dungeon: Explorers of Time / Darkness / Sky*, "Dark Dialga" in JP)**:
  - Final main-story boss encountered atop **Temporal Tower** after the collapse of time drives Dialga into a savage, self-preserving berserk state.
  - **Visual Palette**: Standard steel-blue hide shifts to deep **dark obsidian / navy-black**, while its body trim/streamers ignite in blazing **amber-orange** and its chest crystal burns **cherry-red / molten amber**.
  - **Signature Move & Presentation**: *Roar of Time* (catastrophic temporal shockwave) accompanied by dramatic time-dilation/clock-chime audio cues and an urgent high-energy boss motif (*"Dialga's Fight to the Finish!"*).
- **Audio Traits**: Heavy **sub-bass tectonic rumble** paired with a **temporal echo delay** and resonant clock-chime freeze-frame stinger on boss roar.

### *Amber Epoch* Mapping
- **Variant ID**: `"PRIMAL_RIFT"`
- **Stat Shift**: Aggressive offensive/speed skew (`Atk ×1.12`, `Sp.Atk ×1.12`, `Spd ×1.10`, `Def ×0.92`, `Sp.Def ×0.92`).
- **Signature Move**: `temporal_rift` (*Temporal Rift* — Special Dragon/Rift burst, Power `115`, with glowing amber floor-fracture scar & shockwave VFX in `HD2DBattleStage`).
- **Battle Intro**: Brief temporal screen-ripple + clock-chime freeze-frame (`~0.55s`) on boss entry.

---

## 3. `ARMORED` — Armored Mewtwo Archetype

### Official Source Mechanics & Presentation
- **Armored Mewtwo (*Mewtwo Strikes Back* / *Pokémon GO*)**:
  - Cybernetic **Restraint / Suppressor Armor** engineered by Team Rocket to channel and suppress Mewtwo's overwhelming psychic output.
  - **Official Stat Shift (*Pokémon GO*)**: Trades raw Attack (`182` vs. standard `300`) for massive **Defense (`278` vs. standard `182`)**, turning a glass cannon into an armored fortress.
  - **Visual & Audio Traits**: Brushed steel/titanium armor plating over the body with mechanical energy vents, heavy metallic clamping/clanking SFX on entry and block, and resonant bandpass metallic cry processing.

### *Amber Epoch* Mapping
- **Variant ID**: `"ARMORED"`
- **Reversible Relic Mechanic**: Equipped via the **Team Talon Suppressor Plate** (`suppressor_plate`) Held Relic — equipping automatically shifts the creature into `ARMORED` (and unequipping reverts cleanly to its normal state!).
- **Gameplay Effects**: Boosts Defense (`×1.25`) & Sp. Def (`×1.22`) while slightly tempering raw Attack/Sp.Atk (`×0.90`), overrides active ability to **`battle_armor`** (immunity to critical hits!), renders a brushed steel-plated shader overlay, and displays a crisp **Steel Shield icon** directly beside its HP bar.
- **Audio & Battle Intro**: Metallic Suppressor lock-in sparks + heavy steel clank on entry and Guard blocks; bandpass/ring-mod metallic DSP cry chain.

---

## 4. `CRYSTAL` & `UNIQUE_MORPH` — Crystal Onix & Rare Overworld Mythic Archetypes

### Official Source Mechanics & Presentation
- **Crystal Onix (*Pokémon* Anime — *"The Crystal Onix"*, Sunburst Island)**:
  - A legendary, translucent crystalline Onix dwelling in a flooded sea cavern on Sunburst Island.
  - **Type-Effectiveness Twist**: Unlike regular Rock/Ground Onix (4× weak to Water), Crystal Onix **resists Water-type attacks** (living and swimming unharmed in water) and suffers an unusual **weakness to Fire-type attacks** (weakened by Charmeleon's *Fire Spin*).
  - **Visual & Audio Traits**: Translucent pale-aquamarine crystalline facets catching prismatic rainbow glints, accompanied by delicate glass/crystal chime harmonics on movement and impact.
- **Spiky-eared / Notched-ear Pichu & Rare Companion Morphs (*HeartGold/SoulSilver* & Anime)**:
  - One-of-a-kind companion morph (three distinct notches on the ear/crest from temporal exposure) with unique sprite marking and special companion traits that distinguish it from standard members of its species.

### *Amber Epoch* Mapping
- **Variant IDs**: `"CRYSTAL"` and `"UNIQUE_MORPH"` (both supported independently of `is_shiny`!).
- **`CRYSTAL` Mechanics**:
  - **Type-Effectiveness Twist** (wired directly inside `ArenaBattler.get_type_effectiveness()`): Incoming **Water** moves are clamped/reduced to **Resist (`0.5×`)** (triggering a visible **"RESISTED!"** glass-shimmer ripple + crystalline clink SFX!), while incoming **Fire** moves gain a **Weakness (`2.0×`)** multiplier!
  - **Signature Move**: `crystal_prism_beam` (*Prism Refract* — Special Rock/Crystal beam with prismatic shimmer).
  - **Battle Intro**: Distinct diamond-faceted prismatic sparkle burst (visually distinct from 4-point gold Shiny stars).
- **`UNIQUE_MORPH` Mechanics**:
  - One-of-a-kind **Notched-Crest / Relic-Marked** companion morph rewarded via the Med-Bay Quest Board secret chain, featuring golden relic crest accents, `relic_bond` (+10% EXP & +10% crit/focus composure), and unique Paleodex/Summary crest badge.

---

## 5. Audio Drop-In Directory Convention (`AnomalyAudioManager`)

Drop authentic/custom `.ogg` or `.wav` files into these directories to override the real-time Godot `AudioEffect` DSP fallback chains automatically:

- `res://assets/audio/anomalies/cries/<species_id>_<variant>.ogg` (or `.wav`)
- `res://assets/audio/anomalies/bgm/<variant>_boss.ogg` (or `.wav`)
- `res://assets/audio/anomalies/sfx/<sfx_name>.ogg` (or `.wav`)
  - Supported cue names: `aura_reader_lock`, `eclipse_aura`, `purify_chime`, `temporal_ripple`, `rift_fracture`, `armor_clank`, `armor_guard`, `crystal_chime`, `crystal_resist`, `morph_sparkle`.
