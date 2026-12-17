AMBER EPOCH — EXTERNAL AUDIO AUTO-DISCOVERY SLOTS (AudioManager)
=================================================================
Drop any .ogg, .wav, or .mp3 files into the subfolders below with matching
filenames (no code changes needed). AudioManager enables seamless looping on
all BGM tracks, smooth 0.4s crossfades, -6 dB ducking during cries/jingles,
and BW2 dynamic final-creature / low-HP battle energy.

1. BGM Tracks (res://assets/audio/bgm/) — 23 Slots (all loop=true)
   - title_theme.ogg
   - bgm_opening_cinematic.ogg
   - basalt_haven.ogg
   - route_1.ogg
   - valencius_lab.ogg
   - sparkcrag_city.ogg
   - caldera_flats.ogg
   - fernwood_canopy.ogg
   - storm_glass_lattice.ogg
   - amber_preserve.ogg
   - hidden_grotto.ogg
   - epoch_citadel.ogg
   - bgm_amber_arcade.ogg
   - battle_wild.ogg
   - battle_trainer.ogg
   - battle_apex_warden.ogg            (+ optional battle_apex_warden_final_layer.ogg)
   - battle_syndicate.ogg              (+ optional battle_syndicate_final_layer.ogg)
   - battle_legendary.ogg
   - battle_champion.ogg               (+ optional battle_champion_final_layer.ogg)
   - bgm_champion_vex.ogg              (+ optional bgm_champion_vex_final_layer.ogg)
   - bgm_warden_final.ogg
   - battle_final_creature.ogg
   - bgm_low_hp.ogg

2. SFX Cues (res://assets/audio/sfx/) — 36 Slots
   UI & Overworld:
   - ui_confirm, ui_cancel, ui_cursor, ui_select, dialogue_blip
   - wall_bump, door_slide, ledge_hop, grass_rustle, exclamation_alert, pc_boot
   Battle & Capture:
   - hit_normal, hit_super_effective, hit_not_very_effective, hit_crit
   - faint_drop, stat_up, stat_down
   - orb_throw, orb_bounce, orb_shake, orb_click, low_hp_beep
   Paleo-Tech, PB Ranked & Conduit:
   - hit, parry, guard_block, dodge_dash, sonic_ring, heal, orb_pop, glitch
   - conduit_recall, conduit_arrive, blackout_alarm
   - intensity_stinger, low_hp_pulse

3. Jingles (res://assets/audio/jingles/) — 10 Slots (duck/pause BGM by -6 dB)
   - heal_jingle / heal_party (pauses BGM — classic 5-note heal chime)
   - badge_get                (pauses BGM)
   - level_up                 (ducks BGM -6 dB)
   - item_get                 (ducks BGM -6 dB — also Epoch Medal toasts)
   - catch_success            (ducks BGM -6 dB)
   - evolution_complete       (ducks BGM -6 dB — also Fossil Nursery Egg hatching)
   - victory_wild / victory_trainer / victory_boss (ducks BGM -6 dB)

4. Species Cries (res://assets/audio/cries/) — 565 Real Gen 1-9 Cries
   - Named by species_id: e.g., pikachu.ogg, charizard.ogg, magnezone.ogg, etc.
