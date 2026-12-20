Superboss Official Encounter & Battle Themes (1-to-1 Drop-In Directory)
=======================================================================
Drop looping .ogg tracks into this folder to automatically override the
built-in AudioManager fallback cues for all 7 Superboss Trainers:

  - red_battle.ogg             (PKMN Trainer Red — Champion Battle; interact uses amb_mountain_wind)
  - cynthia_encounter.ogg      (Champion Cynthia — Undella/Tideglass Villa Piano Ambush)
  - cynthia_battle.ogg         (Champion Cynthia — Champion Battle Theme)
  - ash_encounter.ogg          (World Monarch Ash — Encounter Theme)
  - ash_battle.ogg             (World Monarch Ash — Champion Battle Theme)
  - steven_encounter.ogg       (Champion Steven Stone — Encounter Theme)
  - steven_battle.ogg          (Champion Steven Stone — Champion Battle Theme)
  - n_encounter.ogg            (Natural Harmonia N — Encounter Theme)
  - n_battle.ogg               (Natural Harmonia N — Champion Battle Theme)
  - blue_encounter.ogg         (Champion Blue — Encounter Theme)
  - blue_battle.ogg            (Champion Blue — Champion Battle Theme)
  - lance_encounter.ogg        (Dragon Master Lance — Encounter Theme)
  - lance_battle.ogg           (Dragon Master Lance — Champion Battle Theme)

If any .ogg file is absent, AudioManager.play_bgm_file() automatically falls
back to the matching built-in BGM track (e.g., bgm_trainer_eyes_meet /
battle_champion) with zero errors.
