AMBER EPOCH — EXTERNAL AUDIO AUTO-DISCOVERY SLOTS (AudioManager)
=================================================================
Drop any .ogg, .wav, or .mp3 files into the subfolders below with matching
filenames (no code changes needed). Any missing slot seamlessly uses the
built-in procedural AudioStreamWAV synth fallback.

1. BGM Tracks (res://assets/audio/bgm/)
   - title_theme.ogg
   - basalt_haven.ogg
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

2. SFX Cues (res://assets/audio/sfx/)
   UI & Overworld:
   - ui_confirm.wav, ui_cancel.wav, ui_cursor.wav, ui_select.wav
   - wall_bump.wav, door_slide.wav, ledge_hop.wav, exclamation_alert.wav, pc_boot.wav
   Battle & Capture:
   - hit_normal.wav, hit_super_effective.wav, hit_not_very_effective.wav
   - faint_drop.wav, stat_up.wav, stat_down.wav
   - orb_throw.wav, orb_bounce.wav, orb_shake.wav, orb_click.wav, low_hp_beep.wav
   Paleo-Tech & Conduit:
   - hit.wav, parry.wav, sonic_ring.wav, heal.wav, orb_pop.wav, glitch.wav
   - conduit_recall.wav, conduit_arrive.wav, blackout_alarm.wav
   - intensity_stinger.wav, low_hp_pulse.wav

3. Jingles (res://assets/audio/jingles/) — automatically duck/pause BGM
   - heal_jingle.ogg       (pauses BGM)
   - badge_get.ogg         (pauses BGM)
   - level_up.ogg          (ducks BGM)
   - item_get.ogg          (ducks BGM — also plays for Epoch Medal toasts)
   - catch_success.ogg     (ducks BGM)
   - evolution_complete.ogg (ducks BGM — also plays for Fossil Nursery Egg hatching)

4. Species Cries (res://assets/audio/cries/)
   - Named by species_id: e.g., kindlony.wav, finnyx.wav, cycylo.wav, pyrodon.ogg,
     tidalyx.ogg, verdalo.ogg, ignisaur.ogg, voltyr.ogg, kpg_apex.ogg, charizard.wav, etc.
