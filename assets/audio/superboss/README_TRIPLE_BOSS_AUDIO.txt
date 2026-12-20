Triple Fusion 3-Head Boss BGM & Apex Overdrive Stems (Drop-In Registry)
=======================================================================
Drop looping .ogg tracks into res://assets/audio/superboss/ to override
the shared default or built-in legendary battle BGM for each 3-Head Boss:

  Shared Fallback:
  - bgm_superboss_triple_default.ogg

  Dedicated Boss Loops (Optional *_overdrive.ogg for seamless 1-head crossfade):
  - bgm_boss_zekyushiram.ogg          / bgm_boss_zekyushiram_overdrive.ogg
  - bgm_boss_zapmolcuno.ogg           / bgm_boss_zapmolcuno_overdrive.ogg
  - bgm_boss_paldiatina.ogg           / bgm_boss_paldiatina_overdrive.ogg
  - bgm_boss_kyodonquaza.ogg          / bgm_boss_kyodonquaza_overdrive.ogg
  - bgm_boss_enraicune.ogg            / bgm_boss_enraicune_overdrive.ogg
  - bgm_boss_regiregi.ogg             / bgm_boss_regiregi_overdrive.ogg
  - bgm_boss_mewdeosect.ogg           / bgm_boss_mewdeosect_overdrive.ogg
  - bgm_boss_mewlebichi.ogg           / bgm_boss_mewlebichi_overdrive.ogg
  - bgm_boss_kindle_tri_starter.ogg   / bgm_boss_kindle_tri_starter_overdrive.ogg
  - bgm_boss_fossil_triple_apex.ogg   / bgm_boss_fossil_triple_apex_overdrive.ogg

If a bespoke track is absent, AudioManager automatically routes to
bgm_superboss_triple_default.ogg and then cleanly falls back to the boss's
built-in legendary battle theme with zero missing-file errors.
If an *_overdrive.ogg stem is absent on 1-head Apex Overdrive, AudioManager
automatically applies a 1.06x pitch_scale shift, low-pass-to-open BGM filter
sweep, and a bronze war-horn sting.
