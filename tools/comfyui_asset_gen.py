#!/usr/bin/env python3
"""
Amber Epoch — Local ComfyUI + Civitai Pokémon & Pixel-Art LoRA Pipeline
(tools/comfyui_asset_gen.py)

Targets a local ComfyUI server (default: http://127.0.0.1:8188):
  1. Queries /object_info/LoraLoader and /object_info/CheckpointLoaderSimple to
     auto-detect installed checkpoints and Civitai LoRAs per asset category:
       - Creatures (kindlony, finnyx, cycylo, ignition_fossil, conduit_fossil,
         extinction_fossil): prefers "Pokemon Sprite XL PixelArt" / "Pokemon Sprites XL"
         (strength_model=0.85, strength_clip=0.85), prompts with
         "gen5, pokemon sprite, white background", generates at 768x768, strips
         background cleanly, and downscales with PIL.Image.NEAREST to exact 96x96.
       - Trainers & Portraits (intro_professor_portrait, Rival Vex, Mom, Player):
         prefers "Pokemon Trainer Sprites PixelArt" / Nintendo DS Trainer Style LoRA.
       - HD-2D Props, Buildings & Backdrops (Mesozoic ferns, amber crystals,
         fossil arches, Player's House, Lab, Title art): prefers "Pixel Art Style"
         (PIXART / Pixel-ART Style IL/SDXL / Pixel Art XL) or "Krea 2 Pixel Art" LoRA.
  2. Reports exact Civitai model names, URLs, and local ComfyUI/models/loras/ paths
     for any missing recommended LoRAs, and supports automatic downloading via
     --download-loras (optionally honoring CIVITAI_API_KEY env var for gated downloads).
  3. Post-processes every cutout sprite with clean white/chroma background removal,
     1px halo de-fringing, tight transparent trim, and strict PIL.Image.NEAREST scaling.

Quick usage:
  python tools/comfyui_asset_gen.py --check-loras
  python tools/comfyui_asset_gen.py --download-loras
  python tools/comfyui_asset_gen.py --only vertical_slice
  python tools/comfyui_asset_gen.py --only creatures
  python tools/comfyui_asset_gen.py --only props
"""

from __future__ import annotations

import argparse
from collections import deque
import copy
import io
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from typing import Any, Dict, List, Optional, Tuple

from PIL import Image

COMFY_URL = "http://127.0.0.1:8188"
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
WORKFLOW_TEMPLATE_PATH = os.path.join(os.path.dirname(__file__), "comfyui_workflow_template.json")

DEFAULT_COMFY_LORA_DIRS = [
    r"D:\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\models\loras",
    r"D:\Comfy-Desktop\ComfyUI-Shared\models\loras",
    r"C:\ComfyUI\models\loras",
    r"D:\ComfyUI\models\loras",
]

NEGATIVE_PROMPT_SPRITE = (
    "blurry, anti-aliased, 3d render, photorealistic, painterly, soft gradients, "
    "text, watermark, signature, frame, border, multiple views, sprite sheet, grid, "
    "back view, rear view, front and back, turnaround, two creatures, 2creatures, multiple creatures, "
    "duplicate, twin, split screen, side by side, dark background, black background, blue background, "
    "gradient background, humans, trainer, cropped, out of frame, messy pixels, jpeg artifacts"
)

NEGATIVE_PROMPT_PROP = (
    "blurry, anti-aliased, 3d render, photorealistic, painterly, soft gradients, "
    "text, watermark, signature, frame, border, sprite sheet, tileset, grid, ui, hud, interface, "
    "icons, menu, multiple objects, multiple views, character, human, chibi, girl, boy, face, eyes, "
    "monster, creature, animal, dark background, black background, jpeg artifacts"
)

NEGATIVE_PROMPT_SCENE = (
    "blurry, anti-aliased, 3d render, photorealistic, painterly, soft gradients, "
    "text, watermark, frame, border, multiple views, messy pixels, jpeg artifacts"
)

# Recommended Civitai LoRA Registry (ordered by priority within each category)
RECOMMENDED_CIVITAI_LORAS: Dict[str, List[Dict[str, Any]]] = {
    "creature": [
        {
            "name": "Pokemon Sprite XL PixelArt (NoobAI)",
            "civitai_model_id": 378602,
            "civitai_version_id": 1271733,
            "filename": "pkspif_nb_v1-2.safetensors",
            "url": "https://civitai.com/models/378602",
            "download_url": "https://civitai.com/api/download/models/1271733",
            "match_keywords": ["pkspif", "pokemon_sprite_xl", "pokemon sprite xl", "pksp"],
            "trigger_prefix": "gen5, pokemon sprite, white background",
            "strength_model": 0.85,
            "strength_clip": 0.85,
            "requires_api_key": True,
        },
        {
            "name": "Pokemon Sprites XL",
            "civitai_model_id": 255424,
            "civitai_version_id": 295504,
            "filename": "pokesprite.safetensors",
            "url": "https://civitai.com/models/255424",
            "download_url": "https://civitai.com/api/download/models/295504",
            "match_keywords": ["pokesprite", "pokemon_sprites_xl", "pokemon sprites xl", "pokemon_sprite"],
            "trigger_prefix": "solo, single creature, front view, full body, gen5, pokemon sprite, simple background, white background",
            "strength_model": 0.85,
            "strength_clip": 0.85,
            "requires_api_key": False,
        },
    ],
    "trainer": [
        {
            "name": "Pokemon Trainer Sprite PixelArt - XL",
            "civitai_model_id": 159333,
            "civitai_version_id": 443092,
            "filename": "pk_trainer_xl_v1.safetensors",
            "url": "https://civitai.com/models/159333",
            "download_url": "https://civitai.com/api/download/models/443092",
            "match_keywords": ["pk_trainer", "pokemon_trainer_sprite_pixelart", "trainer_sprites_for_illus"],
            "trigger_prefix": "gen5, pokemon trainer sprite, pixel art, white background",
            "strength_model": 0.85,
            "strength_clip": 0.85,
            "requires_api_key": True,
        },
        {
            "name": "Pokémon Trainer Sprites (Nintendo DS) - Style",
            "civitai_model_id": 1418201,
            "civitai_version_id": 1602981,
            "filename": "pokemon_trainer_sprites_nds_style.safetensors",
            "url": "https://civitai.com/models/1418201",
            "download_url": "https://civitai.com/api/download/models/1602981",
            "match_keywords": ["trainer_sprites_nds", "nintendo_ds", "trainer_sprites", "pktrainer", "trainer"],
            "trigger_prefix": "Pokémon Trainer, Nintendo DS Game Sprite, Battle Sprite, pixel art, white background",
            "strength_model": 0.55,
            "strength_clip": 0.55,
            "requires_api_key": False,
        },
    ],
    "pixel_style": [
        {
            "name": "Pixel Art XL v1.1",
            "civitai_model_id": 120096,
            "civitai_version_id": 135931,
            "filename": "pixel-art-xl-v1.1.safetensors",
            "url": "https://civitai.com/models/120096",
            "download_url": "https://civitai.com/api/download/models/135931",
            "match_keywords": ["pixel-art-xl", "pixel_art_xl", "pixel_art_v0"],
            "trigger_prefix": "pixel art",
            "strength_model": 0.85,
            "strength_clip": 0.85,
            "requires_api_key": False,
        },
        {
            "name": "Pixel-ART Style | IL | SDXL (PIXART)",
            "civitai_model_id": 574324,
            "civitai_version_id": 1857722,
            "filename": "pixel_art_style_il_sdxl.safetensors",
            "url": "https://civitai.com/models/574324",
            "download_url": "https://civitai.com/api/download/models/1857722",
            "match_keywords": ["pixelart-ultimatebase", "pixel_art_style", "pixart", "pixelart"],
            "trigger_prefix": "pixel art",
            "strength_model": 0.80,
            "strength_clip": 0.80,
            "requires_api_key": False,
        },
        {
            "name": "Krea 2 Pixel Art",
            "civitai_model_id": 2942217,
            "civitai_version_id": 3331221,
            "filename": "k2-pixel32.safetensors",
            "url": "https://civitai.com/models/2942217",
            "download_url": "https://civitai.com/api/download/models/3331221",
            "match_keywords": ["k2-pixel", "krea2", "krea_2_pixel"],
            "trigger_prefix": "16-bit pixel art, sprite",
            "strength_model": 0.85,
            "strength_clip": 0.85,
            "requires_api_key": True,
        },
    ],
}

# Map asset spec category -> LoRA selection bucket
CATEGORY_TO_LORA_BUCKET: Dict[str, str] = {
    "sprite": "creature",
    "trainer": "trainer",
    "prop": "pixel_style",
    "building": "pixel_style",
    "battle_bg": "pixel_style",
    "frontend": "pixel_style",
    "tiles": "pixel_style",
}

ASSET_SPECS: List[Dict[str, Any]] = [
    # --- 6 Standalone 96x96 Starter & Legendary Battle Sprites (768x768 -> 96x96 NEAREST) ---
    {
        "id": "kindlony",
        "category": "sprite",
        "output": "assets/sprites/cutouts/kindlony.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 51101,
        "prompt": (
            "solo, 1creature, single pokemon, front view, full body, gen5, pokemon sprite, simple background, white background, "
            "cute small orange and charcoal baby fire velociraptor dinosaur starter pokemon, glowing amber flame on tail tip, "
            "bright yellow belly, crisp dark pixel outline, vibrant Gen 5 shading, facing slightly left, centered"
        ),
    },
    {
        "id": "finnyx",
        "category": "sprite",
        "output": "assets/sprites/cutouts/finnyx.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 51102,
        "prompt": (
            "solo, 1creature, single pokemon, front view, full body, gen5, pokemon sprite, simple background, white background, "
            "cute small bright blue aquatic baby plesiosaur water dinosaur starter pokemon, cream belly, glowing cyan neck fin frill, "
            "big cute eyes, crisp dark pixel outline, vibrant Gen 5 shading, facing slightly left, centered"
        ),
    },
    {
        "id": "cycylo",
        "category": "sprite",
        "output": "assets/sprites/cutouts/cycylo.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 51103,
        "prompt": (
            "solo, 1creature, single pokemon, front view, full body, gen5, pokemon sprite, simple background, white background, "
            "cute small emerald green leafy baby triceratops grass dinosaur starter pokemon, fern leaf head frill, "
            "tiny golden amber nose horn, crisp dark pixel outline, vibrant Gen 5 shading, facing slightly left, centered"
        ),
    },
    {
        "id": "ignition_fossil",
        "category": "sprite",
        "output": "assets/sprites/cutouts/ignition_fossil.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 51201,
        "prompt": (
            "solo, 1creature, single pokemon, front view, full body, gen5, pokemon sprite, simple background, white background, "
            "epic legendary fire rock tyrannosaur rex dinosaur pokemon, dark charcoal obsidian armor plates, blazing molten amber "
            "lava spines and fiery tail, fierce glowing gold eyes, crisp dark pixel outline, vibrant Gen 5 shading, centered"
        ),
    },
    {
        "id": "conduit_fossil",
        "category": "sprite",
        "output": "assets/sprites/cutouts/conduit_fossil.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 51202,
        "prompt": (
            "solo, 1creature, single pokemon, front view, full body, gen5, pokemon sprite, simple background, white background, "
            "epic legendary electric flying storm pterosaur dragon pokemon, sleek silver-slate fossil armor, wide glowing cyan "
            "lightning wings, golden amber head crest, crisp dark pixel outline, vibrant Gen 5 shading, centered"
        ),
    },
    {
        "id": "extinction_fossil",
        "category": "sprite",
        "output": "assets/sprites/cutouts/extinction_fossil.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 51203,
        "prompt": (
            "solo, 1creature, single pokemon, front view, full body, gen5, pokemon sprite, simple background, white background, "
            "epic legendary dragon cosmic sauropod dinosaur pokemon, sleek obsidian scales with glowing violet and molten gold "
            "meteor energy rings floating around its long neck, crisp dark pixel outline, vibrant Gen 5 shading, centered"
        ),
    },
    # --- Key Mesozoic HD-2D Props (Civitai Pixel Art XL LoRA -> Crisp NEAREST) ---
    {
        "id": "prop_mesozoic_fern",
        "category": "prop",
        "output": "assets/props/mesozoic_fern.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 62101,
        "prompt": (
            "pixel art, no humans, solo, single plant, isolated on white background, simple background, "
            "one lush tropical green prehistoric fern bush growing from dark volcanic soil, curved emerald leaves, "
            "clean dark pixel outline, isometric RPG prop, centered with white margin"
        ),
    },
    {
        "id": "prop_amber_crystal",
        "category": "prop",
        "output": "assets/props/amber_crystal.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 61102,
        "prompt": (
            "pixel art, no humans, solo, single object, simple background, white background, "
            "a single glowing golden amber crystal cluster emerging from dark grey hexagonal volcanic rock, "
            "bright honey orange crystal facets, crisp dark pixel outline, vibrant retro pixel art, centered"
        ),
    },
    {
        "id": "prop_fossil_arch",
        "category": "prop",
        "output": "assets/props/fossil_arch.png",
        "gen_size": (768, 768),
        "target_size": (128, 96),
        "cutout": True,
        "seed": 62103,
        "prompt": (
            "pixel art, no humans, solo, single monument, isolated on white background, simple background, "
            "ancient stone arch shaped like giant white dinosaur rib bones, mossy dark grey rock base, "
            "small glowing golden amber crystals, clean dark pixel outline, centered with white margin"
        ),
    },
    {
        "id": "prop_cycad_palm",
        "category": "prop",
        "output": "assets/props/cycad_palm.png",
        "gen_size": (768, 768),
        "target_size": (96, 128),
        "cutout": True,
        "seed": 62104,
        "prompt": (
            "pixel art, no humans, solo, single tree, isolated on white background, simple background, "
            "one prehistoric tropical palm tree with stout brown trunk and spreading lush green fern leaves on top, "
            "clean dark pixel outline, isometric RPG tree, centered with white margin"
        ),
    },
    # --- Trainers & Portraits (Pokemon Trainer Sprites PixelArt LoRA) ---
    {
        "id": "intro_professor_portrait",
        "category": "trainer",
        "output": "assets/ui/intro_professor_portrait.png",
        "gen_size": (768, 768),
        "target_size": (128, 128),
        "cutout": True,
        "seed": 40103,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, charismatic paleontologist professor "
            "with glasses, neat brown beard, white lab coat over emerald vest, holding a glowing golden amber "
            "pokeball orb, confident friendly smile, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "trainer_vex_portrait",
        "category": "trainer",
        "output": "assets/characters/portraits/rival_vex.png",
        "gen_size": (768, 768),
        "target_size": (128, 128),
        "cutout": True,
        "seed": 40201,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, cool teen rival pokemon trainer boy "
            "with spiky dark hair, obsidian paleo-tech jacket with glowing cyan and amber trim, confident smirk, "
            "holding an amber orb, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "trainer_mom_portrait",
        "category": "trainer",
        "output": "assets/characters/portraits/mom.png",
        "gen_size": (768, 768),
        "target_size": (128, 128),
        "cutout": True,
        "seed": 40202,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, warm smiling pokemon protagonist mother, "
            "cozy amber cardigan over cream blouse, gentle eyes, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "trainer_player_portrait",
        "category": "trainer",
        "output": "assets/characters/portraits/player.png",
        "gen_size": (768, 768),
        "target_size": (128, 128),
        "cutout": True,
        "seed": 40203,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, energetic young pokemon protagonist "
            "trainer wearing a stylish obsidian and crimson cap, amber expedition vest, cyan wrist device, "
            "determined pose, crisp dark pixel outline, centered"
        ),
    },
    # --- 7 Main Storyline Cast Portraits (Gen 5 BW2 Tone — 96x96 NEAREST) ---
    {
        "id": "story_valencius_portrait",
        "category": "trainer",
        "output": "assets/characters/bw2/portraits/valencius_portrait.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 40301,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, chest-up portrait of weathered older professor "
            "in Paleo-Tech white lab coat with dark collar, silver-streaked hair, short trimmed beard, glowing golden amber "
            "monocle over one eye, tired warm compassionate expression, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "story_vex_portrait",
        "category": "trainer",
        "output": "assets/characters/bw2/portraits/vex_portrait.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 40302,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, chest-up portrait of guarded intense rival teen "
            "with messy silver-white hair, sharp amber eyes, dark obsidian explorer jacket, frayed burnt-amber scarf, "
            "stoic expression, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "story_vespera_portrait",
        "category": "trainer",
        "output": "assets/characters/bw2/portraits/vespera_portrait.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 40303,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, chest-up portrait of composed refined woman "
            "with dark violet-black swept-back hair, calm golden eyes, obsidian and gold-amber filigree high-collar coat, "
            "hexagonal amber brooch, coldly empathetic serene smile, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "story_korr_portrait",
        "category": "trainer",
        "output": "assets/characters/bw2/portraits/korr_portrait.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 40304,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, chest-up portrait of scarred rugged volcanic-armor "
            "enforcer with cropped dark crimson-brown hair, diagonal cheek scar, charcoal basalt armor plates with glowing "
            "magma-orange conduit trim, stern expression, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "story_sera_portrait",
        "category": "trainer",
        "output": "assets/characters/bw2/portraits/sera_portrait.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 40305,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, chest-up portrait of clinical detached geneticist "
            "woman with asymmetrical teal-black bob haircut, glowing translucent cyan tactical visor, dark navy and silver "
            "lab coat with cyan circuit seams, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "story_taro_portrait",
        "category": "trainer",
        "output": "assets/characters/bw2/portraits/taro_portrait.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 40306,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, chest-up portrait of seasoned Triassic fossil-smith "
            "man with dark headband, spiky brown hair, warm resolute grin, soot-dusted leather apron over burnt-orange tunic, "
            "glowing amber pendant, crisp dark pixel outline, centered"
        ),
    },
    {
        "id": "story_aurelius_portrait",
        "category": "trainer",
        "output": "assets/characters/bw2/portraits/aurelius_portrait.png",
        "gen_size": (768, 768),
        "target_size": (96, 96),
        "cutout": True,
        "seed": 40307,
        "prompt": (
            "gen5, pokemon trainer sprite, pixel art, white background, chest-up portrait of stoic elder man in his 60s "
            "with swept-back silver hair and trimmed silver beard, ivory and charcoal ceremonial cloak clasped with a glowing "
            "gold and cyan Tri-Era crest, crisp dark pixel outline, centered"
        ),
    },
    # --- Modernized BW2 Buildings ---
    {
        "id": "bw2_player_house",
        "category": "building",
        "output": "assets/buildings/bw2_player_house.png",
        "gen_size": (1024, 1024),
        "target_size": (160, 128),
        "cutout": True,
        "seed": 20101,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 RPG building exterior, cozy two-story "
            "frontier player house, angled 2.5D top-down perspective, warm crimson-amber tiled roof, "
            "carved basalt foundation, glowing yellow windows, wooden porch, fern flower boxes, "
            "crisp dark pixel outline, white background"
        ),
    },
    {
        "id": "bw2_paleo_lab",
        "category": "building",
        "output": "assets/buildings/bw2_paleo_lab.png",
        "gen_size": (1024, 1024),
        "target_size": (192, 136),
        "cutout": True,
        "seed": 20102,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 RPG building exterior, paleo-tech research lab, "
            "angled 2.5D top-down perspective, storm-glass skylight dome, solar panels, cyan conduit trim, "
            "warm lit windows, crisp dark pixel outline, white background"
        ),
    },
    {
        "id": "bw2_med_bay",
        "category": "building",
        "output": "assets/buildings/bw2_pokecenter.png",
        "gen_size": (1024, 1024),
        "target_size": (176, 128),
        "cutout": True,
        "seed": 20103,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 RPG building exterior, pokemon center med-bay "
            "healing center, angled 2.5D top-down perspective, curved bright crimson-amber roof with glowing "
            "pokeball emblem, cyan sliding glass doors, crisp dark pixel outline, white background"
        ),
    },
    {
        "id": "bw2_tech_mart",
        "category": "building",
        "output": "assets/buildings/bw2_tech_mart.png",
        "gen_size": (1024, 1024),
        "target_size": (160, 120),
        "cutout": True,
        "seed": 20104,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 RPG building exterior, vibrant blue-cyan pokemart "
            "paleo-tech supply shop, angled 2.5D top-down perspective, cobalt sloped roof, illuminated display "
            "windows, sliding glass entrance, crisp dark pixel outline, white background"
        ),
    },
    {
        "id": "bw2_trial_arena",
        "category": "building",
        "output": "assets/buildings/bw2_caldera_gym.png",
        "gen_size": (1024, 1024),
        "target_size": (192, 144),
        "cutout": True,
        "seed": 20105,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 RPG building exterior, volcanic basalt apex trial "
            "pokemon gym stadium, angled 2.5D top-down perspective, glowing amber magma conduits, carved stone "
            "archway entrance, crisp dark pixel outline, white background"
        ),
    },
    # --- Unique Scene-Specific Framed Interior Wall Posters (TEXTURE_FILTER_NEAREST) ---
    {
        "id": "poster_bedroom_league",
        "category": "poster",
        "output": "assets/interiors/posters/poster_bedroom_league.png",
        "gen_size": (1024, 1024),
        "target_size": (128, 128),
        "cutout": False,
        "seed": 30101,
        "prompt": (
            "16-bit pixel art poster illustration, classic pokemon league epoch citadel skyline, "
            "distant golden stone observatory spire rising over volcanic basalt peaks at sunset, "
            "warm amber clouds, teal twilight sky, octopath hd-2d palette, no text, no frame"
        ),
    },
    {
        "id": "poster_lab_fossils",
        "category": "poster",
        "output": "assets/interiors/posters/poster_lab_fossils.png",
        "gen_size": (1024, 768),
        "target_size": (128, 96),
        "cutout": False,
        "seed": 30102,
        "prompt": (
            "16-bit pixel art vintage museum schematic on warm cream parchment grid, "
            "spiral ammonite fossil, anatomical dinosaur skull sketch, faceted honey amber crystal "
            "diagram with brass ink lines, warm sepia outlines, no text, no frame"
        ),
    },
    {
        "id": "poster_medbay_care",
        "category": "poster",
        "output": "assets/interiors/posters/poster_medbay_care.png",
        "gen_size": (1024, 768),
        "target_size": (128, 96),
        "cutout": False,
        "seed": 30103,
        "prompt": (
            "16-bit pixel art pokemon center recovery infographic on warm cream background, "
            "central red and white pokeball with amber healing cross surrounded by 6 elemental "
            "badges fire water electric rock leaf dragon with gold arrows, no text, no frame"
        ),
    },
    {
        "id": "poster_triassic_volcano",
        "category": "poster",
        "output": "assets/interiors/posters/poster_triassic_volcano.png",
        "gen_size": (1024, 768),
        "target_size": (128, 96),
        "cutout": False,
        "seed": 30104,
        "prompt": (
            "16-bit pixel art geological relief print of volcanic caldera flats, hexagonal basalt "
            "cliffs, glowing orange magma river, prehistoric ferns, misty tyrannosaur titan "
            "silhouette on volcano rim, warm ochre sky, vintage travel print, no text, no frame"
        ),
    },
    {
        "id": "poster_jurassic_canopy",
        "category": "poster",
        "output": "assets/interiors/posters/poster_jurassic_canopy.png",
        "gen_size": (1024, 768),
        "target_size": (128, 96),
        "cutout": False,
        "seed": 30105,
        "prompt": (
            "16-bit pixel art botanical print of sunlit jurassic fernwood canopy, towering cycad "
            "palms, emerald ferns, golden mist rays, warm sandstone and brass glass skybridge "
            "spanning mossy cliffs, warm earthy tones, no text, no frame"
        ),
    },
    {
        "id": "poster_cretaceous_citadel",
        "category": "poster",
        "output": "assets/interiors/posters/poster_cretaceous_citadel.png",
        "gen_size": (1024, 768),
        "target_size": (128, 96),
        "cutout": False,
        "seed": 30106,
        "prompt": (
            "16-bit pixel art embroidered historical tapestry in deep slate crimson and antique gold, "
            "three golden amber fossil medallions in a triangle above a dramatic crescent volcanic "
            "crater under starry sky with filigree border, no text, no frame"
        ),
    },
    # --- Gen 5 480x270 Battle Backgrounds ---
    {
        "id": "battle_bg_basalt_haven",
        "category": "battle_bg",
        "output": "assets/battle_bg/basalt_haven.png",
        "gen_size": (1152, 648),
        "target_size": (480, 270),
        "cutout": False,
        "seed": 30101,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 battle background, sunlit prehistoric frontier town "
            "clearing at golden hour, vibrant emerald giant ferns, distant volcanic ridge and storm-glass lab dome, "
            "two distinct oval carved stone and grassy battle platforms, crisp 32-bit pixel art, no characters, no UI"
        ),
    },
    {
        "id": "battle_bg_route_1",
        "category": "battle_bg",
        "output": "assets/battle_bg/route_1.png",
        "gen_size": (1152, 648),
        "target_size": (480, 270),
        "cutout": False,
        "seed": 30102,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 battle background, vibrant prehistoric cycad "
            "forest trail in bright daylight, lush emerald tall grass, giant ferns, glowing amber crystals "
            "on basalt rocks, two oval grassy battle platforms, crisp 32-bit pixel art, no characters, no UI"
        ),
    },
    {
        "id": "battle_bg_caldera",
        "category": "battle_bg",
        "output": "assets/battle_bg/caldera.png",
        "gen_size": (1152, 648),
        "target_size": (480, 270),
        "cutout": False,
        "seed": 30103,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 battle background, volcanic basalt caldera ridge "
            "with glowing molten amber lava rivers, rising embers, dark hexagonal cliffs, two oval cracked "
            "obsidian battle platforms, crisp 32-bit pixel art, no characters, no UI"
        ),
    },
    {
        "id": "battle_bg_epoch_citadel",
        "category": "battle_bg",
        "output": "assets/battle_bg/epoch_citadel.png",
        "gen_size": (1152, 648),
        "target_size": (480, 270),
        "cutout": False,
        "seed": 30104,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 battle background, grand paleo-tech obsidian and "
            "storm-glass apex observatory hall, glowing cyan and amber energy conduits, starry sky through "
            "glass ceiling, two oval holographic battle platforms, crisp 32-bit pixel art, no characters, no UI"
        ),
    },
    # --- Front-End Key Illustrations ---
    {
        "id": "title_backdrop",
        "category": "frontend",
        "output": "assets/ui/title_backdrop.png",
        "gen_size": (1152, 648),
        "target_size": (480, 270),
        "cutout": False,
        "seed": 40101,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 title screen scenic backdrop, dramatic "
            "volcanic-amber and cyan-storm Mesozoic skyline at dusk, prehistoric fern valley, towering "
            "storm-glass monolith spires with glowing cyan conduits, embers, crisp 32-bit pixel art, no text"
        ),
    },
    {
        "id": "title_legendary_art",
        "category": "frontend",
        "output": "assets/ui/title_legendary_art.png",
        "gen_size": (1024, 1024),
        "target_size": (192, 192),
        "cutout": True,
        "seed": 40102,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 title centerpiece illustration, majestic "
            "obsidian-armored legendary dinosaur titan roaring in three-quarter view, molten amber cracks "
            "and electric cyan lightning aura, glowing golden eyes, crisp dark pixel outline, white background, no text"
        ),
    },
    {
        "id": "logo_amber_epoch",
        "category": "frontend",
        "output": "assets/ui/logo_amber_epoch.png",
        "gen_size": (1152, 512),
        "target_size": (320, 96),
        "cutout": True,
        "seed": 40104,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 game title logo reading AMBER EPOCH in bold "
            "beveled obsidian and glowing molten amber metallic letters with electric cyan crystal accents, "
            "crisp dark pixel outline, centered horizontal emblem, white background"
        ),
    },
    # --- Cohesive BW2 Overworld Tileset Reference ---
    {
        "id": "bw2_overworld_tileset",
        "category": "tiles",
        "output": "assets/tiles/bw2/bw2_overworld_tileset.png",
        "gen_size": (1024, 1024),
        "target_size": (256, 256),
        "cutout": False,
        "seed": 50101,
        "prompt": (
            "pixel art, gen 5 pokemon black and white 2 top-down 16x16 RPG tileset sprite sheet, "
            "lush vibrant emerald grass, dark basalt stone paths, hexagonal cliff walls, sparkling cyan water, "
            "prehistoric fern tall grass, wooden fences, wildflowers, glowing amber crystals, crisp 32-bit pixel art"
        ),
    },
]


def http_get_json(url: str, timeout: float = 8.0) -> Dict[str, Any]:
    req = urllib.request.Request(url, method="GET", headers={"User-Agent": "AmberEpochAssetGen/2.0"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def http_post_json(url: str, payload: Dict[str, Any], timeout: float = 15.0) -> Dict[str, Any]:
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        headers={"Content-Type": "application/json", "User-Agent": "AmberEpochAssetGen/2.0"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def resolve_local_loras_dir(override_dir: Optional[str] = None) -> str:
    if override_dir:
        return override_dir
    for candidate in DEFAULT_COMFY_LORA_DIRS:
        if os.path.isdir(candidate):
            return candidate
    return DEFAULT_COMFY_LORA_DIRS[0]


def match_category_loras(installed_loras: List[str]) -> Dict[str, Any]:
    """Match installed ComfyUI LoRAs against the Civitai recommendation registry per bucket."""
    selected: Dict[str, Optional[Dict[str, Any]]] = {}
    missing_primary: Dict[str, List[Dict[str, Any]]] = {}

    for bucket, recs in RECOMMENDED_CIVITAI_LORAS.items():
        chosen: Optional[Dict[str, Any]] = None
        missing_for_bucket: List[Dict[str, Any]] = []

        for rec in recs:
            matched_file: Optional[str] = None
            target_fn_lower = rec["filename"].lower()
            for installed in installed_loras:
                il = installed.lower().replace("\\", "/")
                base_il = os.path.basename(il)
                if base_il == target_fn_lower or any(kw in il for kw in rec["match_keywords"]):
                    matched_file = installed
                    break
            if matched_file is not None and chosen is None:
                chosen = {
                    "lora_name": matched_file,
                    "rec": rec,
                }
            elif matched_file is None:
                missing_for_bucket.append(rec)

        # Fallback: any installed pixel/pokemon LoRA if bucket had no specific match
        if chosen is None:
            for installed in installed_loras:
                il = installed.lower()
                if any(k in il for k in ("pixel", "pokemon", "poke", "sprite", "pixart")) and "wan" not in il:
                    chosen = {
                        "lora_name": installed,
                        "rec": recs[0],
                    }
                    break

        selected[bucket] = chosen
        missing_primary[bucket] = missing_for_bucket

    return {
        "selected_by_bucket": selected,
        "missing_by_bucket": missing_primary,
    }


def detect_comfy_models(base_url: str) -> Dict[str, Any]:
    """Query /object_info/CheckpointLoaderSimple and /object_info/LoraLoader on ComfyUI."""
    ckpts: List[str] = []
    loras: List[str] = []

    ckpt_info = http_get_json(f"{base_url}/object_info/CheckpointLoaderSimple", timeout=8.0)
    if "CheckpointLoaderSimple" in ckpt_info:
        raw = ckpt_info["CheckpointLoaderSimple"].get("input", {}).get("required", {}).get("ckpt_name", [[]])
        if raw and isinstance(raw[0], list):
            ckpts = [str(x) for x in raw[0]]

    lora_info = http_get_json(f"{base_url}/object_info/LoraLoader", timeout=8.0)
    if "LoraLoader" in lora_info:
        raw_l = lora_info["LoraLoader"].get("input", {}).get("required", {}).get("lora_name", [[]])
        if raw_l and isinstance(raw_l[0], list):
            loras = [str(x) for x in raw_l[0]]

    def pick_best_ckpt(items: List[str]) -> Optional[str]:
        keywords = ["noobai", "illustrious", "solstice", "pixel", "pokemon", "sdxl", "pony", "animagine"]
        for kw in keywords:
            for item in items:
                if kw in item.lower() and "hunyuan" not in item.lower():
                    return item
        for item in items:
            if "hunyuan" not in item.lower():
                return item
        return items[0] if items else None

    lora_match = match_category_loras(loras)
    return {
        "checkpoints": ckpts,
        "loras": loras,
        "selected_checkpoint": pick_best_ckpt(ckpts),
        "selected_by_bucket": lora_match["selected_by_bucket"],
        "missing_by_bucket": lora_match["missing_by_bucket"],
    }


def print_lora_report(detected: Dict[str, Any], loras_dir: str) -> None:
    print("\n=== Civitai Pokémon & Pixel-Art LoRA Report ===")
    print(f"ComfyUI Checkpoint : {detected.get('selected_checkpoint') or 'NONE'}")
    print(f"ComfyUI LoRAs Dir  : {loras_dir}")
    print(f"Installed LoRAs    : {len(detected.get('loras', []))} total")

    selected_by_bucket = detected.get("selected_by_bucket", {})
    missing_by_bucket = detected.get("missing_by_bucket", {})

    bucket_labels = {
        "creature": "Creatures (96x96 sprites)",
        "trainer": "Trainers & Portraits",
        "pixel_style": "HD-2D Props, Buildings & Backdrops",
    }

    any_missing_primary = False
    for bucket, label in bucket_labels.items():
        sel = selected_by_bucket.get(bucket)
        if sel:
            print(f"  [ACTIVE]  {label:36s} -> {sel['lora_name']} ({sel['rec']['name']}, str={sel['rec']['strength_model']:.2f})")
        else:
            print(f"  [MISSING] {label:36s} -> No matching LoRA installed!")

        # Check if the #1 recommended Civitai LoRA for this bucket is missing
        recs = RECOMMENDED_CIVITAI_LORAS[bucket]
        top_rec = recs[0]
        top_missing = any(m["filename"] == top_rec["filename"] for m in missing_by_bucket.get(bucket, []))
        if top_missing:
            any_missing_primary = True
            auth_note = " (requires CIVITAI_API_KEY)" if top_rec.get("requires_api_key") else " (public download)"
            print(f"    -> Recommended Civitai Model : {top_rec['name']}{auth_note}")
            print(f"       Civitai URL               : {top_rec['url']}")
            print(f"       Drop into folder          : {os.path.join(loras_dir, top_rec['filename'])}")

    if any_missing_primary:
        print("\nTip: To auto-download public Civitai LoRAs (and gated LoRAs if CIVITAI_API_KEY is set), run:")
        print("  set CIVITAI_API_KEY=<your_token>   (optional, for gated Civitai models)")
        print("  python tools/comfyui_asset_gen.py --download-loras")
    print("=" * 47 + "\n")


def download_recommended_loras(loras_dir: str, include_optional_fallbacks: bool = True) -> int:
    """Download recommended Civitai LoRAs into ComfyUI/models/loras/.
    Uses CIVITAI_API_KEY env var (?token=...) when provided for auth-gated models.
    """
    os.makedirs(loras_dir, exist_ok=True)
    api_key = os.environ.get("CIVITAI_API_KEY", "").strip()
    downloaded = 0

    for bucket, recs in RECOMMENDED_CIVITAI_LORAS.items():
        # Check if any LoRA for this bucket is already on disk
        existing = [f.lower() for f in os.listdir(loras_dir) if f.lower().endswith(".safetensors")]
        for rec in recs:
            dest_path = os.path.join(loras_dir, rec["filename"])
            if os.path.isfile(dest_path) or rec["filename"].lower() in existing:
                print(f"[SKIP] Already installed ({bucket}): {dest_path}")
                if not include_optional_fallbacks:
                    break
                continue

            if rec.get("requires_api_key") and not api_key:
                print(f"[NEEDS KEY] {rec['name']} requires CIVITAI_API_KEY.")
                print(f"            Download manually from: {rec['url']}")
                print(f"            Place file at:          {dest_path}")
                continue

            dl_url = rec["download_url"]
            if api_key:
                sep = "&" if "?" in dl_url else "?"
                dl_url = f"{dl_url}{sep}token={urllib.parse.quote(api_key)}"

            print(f"[DOWNLOADING] {rec['name']} -> {dest_path} ...")
            tmp_path = dest_path + ".part"
            try:
                req = urllib.request.Request(dl_url, headers={"User-Agent": "AmberEpochAssetGen/2.0"})
                with urllib.request.urlopen(req, timeout=120.0) as resp:
                    total = int(resp.headers.get("Content-Length", "0") or "0")
                    read_bytes = 0
                    with open(tmp_path, "wb") as out_f:
                        while True:
                            chunk = resp.read(1024 * 512)
                            if not chunk:
                                break
                            out_f.write(chunk)
                            read_bytes += len(chunk)
                    if read_bytes < 1024 * 100:
                        raise RuntimeError(f"Downloaded payload too small ({read_bytes} bytes); check Civitai token or URL.")
                os.replace(tmp_path, dest_path)
                mb = read_bytes / (1024.0 * 1024.0)
                print(f"  [OK] Saved {rec['filename']} ({mb:.1f} MB)")
                downloaded += 1
                # Once we have one working LoRA for this bucket, no need to pull lower-priority fallbacks unless requested
                if not include_optional_fallbacks:
                    break
            except urllib.error.HTTPError as he:
                if os.path.isfile(tmp_path):
                    os.remove(tmp_path)
                print(f"  [HTTP {he.code}] Could not auto-download {rec['name']}. Download from {rec['url']} -> {dest_path}")
            except Exception as exc:
                if os.path.isfile(tmp_path):
                    os.remove(tmp_path)
                print(f"  [ERR] Failed to download {rec['name']}: {exc}")

    return downloaded


def build_workflow(
    template: Dict[str, Any],
    spec: Dict[str, Any],
    checkpoint: str,
    lora_entry: Optional[Dict[str, Any]],
    steps: int,
    cfg: float,
) -> Dict[str, Any]:
    wf = copy.deepcopy(template)
    w, h = spec["gen_size"]
    wf["1"]["inputs"]["ckpt_name"] = checkpoint

    model_src = ["1", 0]
    clip_src = ["1", 1]
    prompt_text = spec["prompt"]

    if lora_entry is not None:
        rec = lora_entry["rec"]
        wf["2"]["inputs"]["lora_name"] = lora_entry["lora_name"]
        wf["2"]["inputs"]["strength_model"] = float(rec.get("strength_model", 0.85))
        wf["2"]["inputs"]["strength_clip"] = float(rec.get("strength_clip", 0.85))
        model_src = ["2", 0]
        clip_src = ["2", 1]

        trigger_prefix = str(rec.get("trigger_prefix", "")).strip()
        if trigger_prefix:
            # Prepend any trigger words not already in the prompt
            missing_tokens = [
                tok.strip()
                for tok in trigger_prefix.split(",")
                if tok.strip() and tok.strip().lower() not in prompt_text.lower()
            ]
            if missing_tokens:
                prompt_text = ", ".join(missing_tokens) + ", " + prompt_text
    else:
        wf.pop("2", None)

    neg_prompt = NEGATIVE_PROMPT_SCENE
    if spec["category"] in ("sprite", "trainer"):
        neg_prompt = NEGATIVE_PROMPT_SPRITE
    elif spec["category"] == "prop":
        neg_prompt = NEGATIVE_PROMPT_PROP
    wf["3"]["inputs"]["clip"] = clip_src
    wf["3"]["inputs"]["text"] = prompt_text
    wf["4"]["inputs"]["clip"] = clip_src
    wf["4"]["inputs"]["text"] = neg_prompt
    wf["5"]["inputs"]["width"] = w
    wf["5"]["inputs"]["height"] = h
    wf["6"]["inputs"]["model"] = model_src
    wf["6"]["inputs"]["seed"] = int(spec.get("seed", 12345))
    wf["6"]["inputs"]["steps"] = steps
    wf["6"]["inputs"]["cfg"] = cfg
    wf["8"]["inputs"]["filename_prefix"] = f"amber_epoch_{spec['id']}"
    return wf


def remove_chroma_or_solid_bg(img: Image.Image) -> Image.Image:
    """Cleanly strip white, solid #00FF00 chroma-key, or uniform border background
    while preserving crisp Gen 5 dark pixel outlines (zero white halo fringe)."""
    # Optional rembg support when installed in Python environment
    try:
        import rembg  # type: ignore
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        out_bytes = rembg.remove(buf.getvalue())
        return Image.open(io.BytesIO(out_bytes)).convert("RGBA")
    except Exception:
        pass

    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    # Sample dense outer border (every 8px along all 4 edges) & pick dominant color bucket
    buckets: Dict[Tuple[int, int, int], List[Tuple[int, int, int]]] = {}
    for x in range(0, w, 8):
        for y in (1, 3, h - 2, h - 4):
            rgb = px[x, y][:3]
            key = (rgb[0] // 16, rgb[1] // 16, rgb[2] // 16)
            buckets.setdefault(key, []).append(rgb)
    for y in range(0, h, 8):
        for x in (1, 3, w - 2, w - 4):
            rgb = px[x, y][:3]
            key = (rgb[0] // 16, rgb[1] // 16, rgb[2] // 16)
            buckets.setdefault(key, []).append(rgb)

    dom_samples = max(buckets.values(), key=len)
    avg_r = sum(c[0] for c in dom_samples) / float(len(dom_samples))
    avg_g = sum(c[1] for c in dom_samples) / float(len(dom_samples))
    avg_b = sum(c[2] for c in dom_samples) / float(len(dom_samples))

    is_green_key = (avg_g > 150 and avg_g > avg_r + 50 and avg_g > avg_b + 50)
    is_white_bg = (avg_r > 210 and avg_g > 210 and avg_b > 210)

    def matches_bg(r: int, g: int, b: int) -> bool:
        if is_green_key:
            return g > 110 and g > r + 32 and g > b + 32
        if is_white_bg:
            mn = min(r, g, b)
            mx = max(r, g, b)
            return mn >= 205 and (mx - mn) <= 32
        dist = abs(r - avg_r) + abs(g - avg_g) + abs(b - avg_b)
        return dist <= 58

    visited = bytearray(w * h)
    is_bg = bytearray(w * h)
    q: deque[Tuple[int, int]] = deque()

    def seed(x: int, y: int) -> None:
        idx = y * w + x
        if not visited[idx]:
            r, g, b, a = px[x, y]
            if a < 16 or matches_bg(r, g, b):
                visited[idx] = 1
                is_bg[idx] = 1
                q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)

    while q:
        cx, cy = q.popleft()
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx]:
                    visited[idx] = 1
                    r, g, b, a = px[nx, ny]
                    if a < 16 or matches_bg(r, g, b):
                        is_bg[idx] = 1
                        q.append((nx, ny))

    out = rgba.copy()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if is_bg[idx]:
                opx[x, y] = (0, 0, 0, 0)
            elif is_green_key:
                r, g, b, a = opx[x, y]
                if g > max(r, b) + 28:
                    opx[x, y] = (r, max(r, b), b, a)

    # Second pass: shave 1px bright anti-aliased white halo pixels directly touching transparent BG
    if is_white_bg:
        to_clear: List[Tuple[int, int]] = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if is_bg[y * w + x]:
                    continue
                if is_bg[(y - 1) * w + x] or is_bg[(y + 1) * w + x] or is_bg[y * w + (x - 1)] or is_bg[y * w + (x + 1)]:
                    r, g, b, a = opx[x, y]
                    if min(r, g, b) >= 188 and (max(r, g, b) - min(r, g, b)) <= 32:
                        to_clear.append((x, y))
        for x, y in to_clear:
            opx[x, y] = (0, 0, 0, 0)

    return out


def keep_primary_subject(rgba: Image.Image) -> Image.Image:
    """If a sprite LoRA outputs a front+back pair or stray detached silhouette,
    isolate the single primary foreground creature/prop (largest connected cluster,
    retaining tiny nearby particles/flames within a small radius)."""
    w, h = rgba.size
    # Work on a 1/4 scale mask for instant connected-component analysis
    sw, sh = max(1, w // 4), max(1, h // 4)
    small = rgba.resize((sw, sh), Image.Resampling.NEAREST)
    spx = small.load()
    visited = bytearray(sw * sh)
    comps: List[Dict[str, Any]] = []

    for y in range(sh):
        for x in range(sw):
            idx = y * sw + x
            if visited[idx] or spx[x, y][3] < 24:
                continue
            q: deque[Tuple[int, int]] = deque([(x, y)])
            visited[idx] = 1
            pts: List[Tuple[int, int]] = []
            minx = maxx = x
            miny = maxy = y
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                if cx < minx: minx = cx
                if cx > maxx: maxx = cx
                if cy < miny: miny = cy
                if cy > maxy: maxy = cy
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < sw and 0 <= ny < sh:
                        nidx = ny * sw + nx
                        if not visited[nidx] and spx[nx, ny][3] >= 24:
                            visited[nidx] = 1
                            q.append((nx, ny))
            comps.append({
                "area": len(pts),
                "pts": pts,
                "bbox": (minx, miny, maxx, maxy),
                "cx": (minx + maxx) * 0.5,
            })

    if len(comps) <= 1:
        return rgba

    # Sort descending by area; if a second major component (>25% of primary) sits separately, keep primary only!
    comps.sort(key=lambda c: c["area"], reverse=True)
    primary = comps[0]
    p_area = primary["area"]
    # Check if there is a competing second big sprite (like a front/back pair)
    has_duplicate = any(c["area"] >= p_area * 0.22 for c in comps[1:])
    if not has_duplicate:
        return rgba

    # Prefer left-half primary if top 2 components are nearly equal size (front view is usually on left!)
    if len(comps) >= 2 and comps[1]["area"] >= p_area * 0.65 and comps[1]["cx"] < primary["cx"]:
        primary = comps[1]

    pminx, pminy, pmaxx, pmaxy = primary["bbox"]
    keep_mask = bytearray(sw * sh)
    for x, y in primary["pts"]:
        keep_mask[y * sw + x] = 1
    # Also keep tiny detached embers/sparks strictly overlapping primary's padded bbox
    for c in comps:
        if c is primary or c["area"] >= p_area * 0.12:
            continue
        bx0, by0, bx1, by1 = c["bbox"]
        if bx0 >= pminx - 6 and bx1 <= pmaxx + 6 and by0 >= pminy - 6 and by1 <= pmaxy + 6:
            for x, y in c["pts"]:
                keep_mask[y * sw + x] = 1

    out = rgba.copy()
    opx = out.load()
    for y in range(h):
        sy = min(sh - 1, y // 4)
        for x in range(w):
            sx = min(sw - 1, x // 4)
            if not keep_mask[sy * sw + sx]:
                opx[x, y] = (0, 0, 0, 0)
    return out


def postprocess_pixel_art(
    img: Image.Image,
    target_size: Tuple[int, int],
    cutout: bool,
    bottom_align: bool = True,
) -> Image.Image:
    """Strict Gen 5 pixel-art post-processing: cutout, single-subject isolation, trim, NEAREST scale."""
    tw, th = target_size
    if not cutout:
        return img.convert("RGBA").resize((tw, th), Image.Resampling.NEAREST)

    cut = keep_primary_subject(remove_chroma_or_solid_bg(img))
    bbox = cut.getbbox()
    if bbox is None:
        return Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    trimmed = cut.crop(bbox)
    cw, ch = trimmed.size
    pad = 4 if tw >= 96 else 2
    max_w = max(1, tw - pad * 2)
    max_h = max(1, th - pad * 2)
    scale = min(max_w / float(cw), max_h / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))

    # Strict PIL.Image.NEAREST downscale (zero bilinear blur!)
    resized = trimmed.resize((nw, nh), Image.Resampling.NEAREST)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    ox = (tw - nw) // 2
    oy = (th - pad - nh) if bottom_align else (th - nh) // 2
    canvas.paste(resized, (ox, max(0, oy)), resized)
    return canvas


def queue_and_fetch_image(base_url: str, workflow: Dict[str, Any], timeout_s: float = 240.0) -> Image.Image:
    client_id = str(uuid.uuid4())
    resp = http_post_json(f"{base_url}/prompt", {"prompt": workflow, "client_id": client_id})
    prompt_id = resp["prompt_id"]
    deadline = time.time() + timeout_s

    while time.time() < deadline:
        hist = http_get_json(f"{base_url}/history/{prompt_id}")
        if prompt_id in hist:
            outputs = hist[prompt_id].get("outputs", {})
            for node_out in outputs.values():
                images = node_out.get("images", [])
                if images:
                    meta = images[0]
                    qs = urllib.parse.urlencode({
                        "filename": meta["filename"],
                        "subfolder": meta.get("subfolder", ""),
                        "type": meta.get("type", "output"),
                    })
                    with urllib.request.urlopen(f"{base_url}/view?{qs}", timeout=20.0) as img_resp:
                        return Image.open(io.BytesIO(img_resp.read())).convert("RGBA")
        time.sleep(0.8)
    raise TimeoutError(f"ComfyUI prompt {prompt_id} timed out after {timeout_s}s")


def print_offline_launch_help() -> None:
    print("\n[ComfyUI OFFLINE] Local ComfyUI server is not listening on http://127.0.0.1:8188.")
    print("Launch ComfyUI and run this pipeline with:")
    print(
        '  & "D:\\Comfy-Desktop\\ComfyUI-Installs\\ComfyUI\\ComfyUI\\.venv\\Scripts\\python.exe" '
        '"D:\\Comfy-Desktop\\ComfyUI-Installs\\ComfyUI\\ComfyUI\\main.py" --listen 127.0.0.1 --port 8188'
    )
    print("Then in another terminal:")
    print('  python "D:\\Amber Epoch\\amber_epoch_bw2_godot\\tools\\comfyui_asset_gen.py" --only vertical_slice')


def main() -> int:
    parser = argparse.ArgumentParser(description="Amber Epoch ComfyUI + Civitai LoRA Pixel-Art Pipeline")
    parser.add_argument("--url", default=COMFY_URL, help="ComfyUI server URL")
    parser.add_argument(
        "--only",
        choices=["all", "missing", "creatures", "sprites", "props", "trainers", "buildings", "battle_bg", "frontend", "tiles", "vertical_slice"],
        default="missing",
    )
    parser.add_argument("--ids", default="", help="Comma-separated specific asset IDs to generate")
    parser.add_argument("--steps", type=int, default=26)
    parser.add_argument("--cfg", type=float, default=6.5)
    parser.add_argument("--loras-dir", default="", help="Override ComfyUI models/loras folder path")
    parser.add_argument("--download-loras", action="store_true", help="Download recommended Civitai LoRAs into models/loras (honors CIVITAI_API_KEY)")
    parser.add_argument("--check-loras", action="store_true", help="Print Civitai LoRA detection & missing-model report and exit")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    loras_dir = resolve_local_loras_dir(args.loras_dir or None)

    if args.download_loras:
        dl_count = download_recommended_loras(loras_dir, include_optional_fallbacks=False)
        print(f"Downloaded {dl_count} LoRA file(s) into {loras_dir}.")
        if args.check_loras:
            return 0

    if not os.path.isfile(WORKFLOW_TEMPLATE_PATH):
        print(f"ERROR: Workflow template missing at {WORKFLOW_TEMPLATE_PATH}")
        return 1

    with open(WORKFLOW_TEMPLATE_PATH, "r", encoding="utf-8") as f:
        template = json.load(f)

    try:
        detected = detect_comfy_models(args.url)
    except Exception as exc:
        print(f"Could not reach ComfyUI at {args.url}: {exc}")
        # Even offline, scan local models/loras folder and print exact Civitai recommendations!
        local_loras: List[str] = []
        if os.path.isdir(loras_dir):
            local_loras = [f for f in os.listdir(loras_dir) if f.lower().endswith(".safetensors")]
        offline_match = match_category_loras(local_loras)
        print_lora_report({
            "selected_checkpoint": "(ComfyUI offline — local disk scan)",
            "loras": local_loras,
            "selected_by_bucket": offline_match["selected_by_bucket"],
            "missing_by_bucket": offline_match["missing_by_bucket"],
        }, loras_dir)
        print_offline_launch_help()
        return 2

    print_lora_report(detected, loras_dir)
    if args.check_loras:
        return 0

    ckpt = detected["selected_checkpoint"]
    if not ckpt:
        print("ERROR: No checkpoints installed in ComfyUI models/checkpoints/.")
        return 3

    selected_by_bucket: Dict[str, Optional[Dict[str, Any]]] = detected["selected_by_bucket"]
    filter_ids = {s.strip() for s in args.ids.split(",") if s.strip()}

    targets: List[Dict[str, Any]] = []
    for spec in ASSET_SPECS:
        if filter_ids:
            if spec["id"] not in filter_ids:
                continue
        else:
            out_abs = os.path.join(PROJECT_ROOT, spec["output"].replace("/", os.sep))
            if args.only == "missing" and os.path.isfile(out_abs):
                continue
            elif args.only in ("creatures", "sprites"):
                if spec["category"] != "sprite":
                    continue
            elif args.only == "props":
                if spec["category"] != "prop":
                    continue
            elif args.only == "trainers":
                if spec["category"] != "trainer":
                    continue
            elif args.only == "vertical_slice":
                if spec["category"] not in ("sprite", "prop"):
                    continue
            elif args.only in ("buildings", "battle_bg", "frontend", "tiles"):
                cat_map = {"buildings": "building", "battle_bg": "battle_bg", "frontend": "frontend", "tiles": "tiles"}
                if spec["category"] != cat_map[args.only]:
                    continue
        targets.append(spec)

    print(f"Queued {len(targets)} asset(s) (mode={args.only})")
    if args.dry_run:
        for s in targets:
            bucket = CATEGORY_TO_LORA_BUCKET.get(s["category"], "pixel_style")
            le = selected_by_bucket.get(bucket)
            lname = le["lora_name"] if le else "NONE"
            print(f"  [DRY-RUN] {s['id']:26s} | {s['gen_size'][0]}x{s['gen_size'][1]} -> {s['target_size'][0]}x{s['target_size'][1]} | LoRA={lname} -> {s['output']}")
        return 0

    for idx, spec in enumerate(targets, 1):
        out_abs = os.path.join(PROJECT_ROOT, spec["output"].replace("/", os.sep))
        os.makedirs(os.path.dirname(out_abs), exist_ok=True)
        bucket = CATEGORY_TO_LORA_BUCKET.get(spec["category"], "pixel_style")
        lora_entry = selected_by_bucket.get(bucket)
        lname = lora_entry["lora_name"] if lora_entry else "NONE"
        print(
            f"[{idx}/{len(targets)}] Generating {spec['id']} ({spec['gen_size'][0]}x{spec['gen_size'][1]} -> "
            f"{spec['target_size'][0]}x{spec['target_size'][1]}, LoRA={lname}) -> {spec['output']} ..."
        )
        wf = build_workflow(template, spec, ckpt, lora_entry, args.steps, args.cfg)
        raw_img = queue_and_fetch_image(args.url, wf)
        final_img = postprocess_pixel_art(
            raw_img,
            spec["target_size"],
            bool(spec["cutout"]),
            bottom_align=(spec["category"] in ("sprite", "building", "prop", "trainer")),
        )
        final_img.save(out_abs, "PNG")
        print(f"  Saved {out_abs} ({final_img.width}x{final_img.height})")

    print("ComfyUI Civitai LoRA pixel-art generation complete.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
