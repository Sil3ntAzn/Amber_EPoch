# Sprite selection and playable fusions in v1.10.5

In a party or storage summary, press **S** or choose **Sprite**. Browse with the arrows, click a preview, or use the left and right directions. **Enter** applies a choice to the current creature. **D** also sets a default for that species or ordered recipe. **Esc** closes the picker without applying a change. The Paleodex sets the default. Save the game normally to keep your choices.

In the Fusion Crucible, focus the forward or reversed card with left or right. Click its picture or press **S** to choose its art. Click the ability or press **B** to choose the other parent's ability. Reversing the recipe changes the stat weights. HP, Special Attack and Special Defense favor the head. Attack, Defense and Speed favor the body. Both move histories remain available. Special anomaly rules still take precedence.

These choices follow the [Infinite Dex mechanics guide](https://infinitefusiondex.com/faq). Amber Epoch keeps its own triple recipes, progression locks and four active moves. An allied triple occupies a single slot with one health pool. Hostile encounters can still use their special boss mechanics.

## Artwork

The game creates tribute variants on demand from the existing sprites. The pixel patterns and palettes draw on twelve motifs including the Kirin, Phoenix, Leviathan and the Moon Hare. The runtime reuses motifs across the roster. It leaves imported files intact and adds ink to faint edges on locally generated Ambree evolutions. The historical tooling identifies some Gemini inputs but does not attribute every local cutout. The visual review therefore used the project's local and standalone art, while the coverage test included imports.

## Automated checks

Run these scenes under Godot 4.7.2 with a separate user directory for QA. The party scene generates its own temporary party, unlocks the test recipes and writes test saves. The roster scene renders choices and compares their pixels to the selected output.

- `res://tools/verify_sprite_coverage.tscn` checks all 821 species and 30 triple recipes, combines and separates each trio, and exercises 2,223 pair cases. The pairs include every species on both sides with selected local partners. Other pairings use the same renderer but were not exhaustively tested.
- `res://tools/verify_fusion_party.tscn` drives the actual menus with synthetic keyboard and mouse inputs. It checks selecting, canceling, reopening, defaults, storage, save and reload, both recipe orientations, ability inheritance and the 3D fighter in both battle styles. The Standard real-time checks run with both automatic actions disabled. The battle fixture uses a fixed opponent to make damage tests repeatable.

[Party picker](picker_party.png) · [PC picker](picker_box.png) · [Dual fusion](crucible_false.png) · [Triple fusion](crucible_triple.png) · [Real-time](triple_realtime.png) · [Turn-based](triple_turn_based.png) · [Local tributes](myth_roster.png) · [Triple pairs](myth_triples.png)
