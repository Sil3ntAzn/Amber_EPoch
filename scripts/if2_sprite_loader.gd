class_name IF2SpriteLoader
extends Node

## Infinite Fusion 2 Sprite Loader for Amber Epoch (Godot 4)
## Reads both:
##   1. Classic / IF2 custom fusion sprites ({head_id}.{body_id}.png, plus alt variants a/b/c)
##   2. Classic base Pokémon sprites ({id}.png) sprinkled across Pangea Basin
##   3. Custom Amber Epoch Mesozoic Primal & 13 Legendary sprites (IDs 1001+)
##
## Run `tools/import_if2_and_amber_epoch.py` on Windows pointing to D:\InfiniteFusion2
## and F:\PokemonAmberEpoch to populate `assets/if2_sprites/` and `data/if2_sprite_index.json`.

const INDEX_PATH := "res://data/if2_sprite_index.json"
const LOCAL_IF2_ROOT := "res://assets/if2_sprites/"
const AMBER_SPRITE_ROOT := "res://assets/sprites/"

var _index: Dictionary = {}
var _texture_cache: Dictionary = {}

func _ready() -> void:
	_load_index()

func _load_index() -> void:
	if not FileAccess.file_exists(INDEX_PATH):
		return
	var text := FileAccess.get_file_as_string(INDEX_PATH)
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		_index = parsed

## Returns the best available Texture2D for a single or fused creature.
## Lookup priority:
##   1. Custom IF2 artist fusion sprite: `{head_id}.{body_id}.png` (or alt variant)
##   2. External path indexed from D:\InfiniteFusion2 (dev mode without duplicating GBs)
##   3. Base Amber Epoch sprite (`res://assets/sprites/{slug}.png`)
##   4. Procedural fallback: Head texture tinted with Body accent metadata
func get_battler_texture(head_id: Variant, body_id: Variant, alt_suffix: String = "") -> Texture2D:
	var key := "%s.%s%s" % [str(head_id), str(body_id), alt_suffix]
	if _texture_cache.has(key):
		return _texture_cache[key]

	# 1. Exact fusion sprite in res://assets/if2_sprites/CustomBattlers/
	var candidates: PackedStringArray = [
		"%sCustomBattlers/%s.%s%s.png" % [LOCAL_IF2_ROOT, str(head_id), str(body_id), alt_suffix],
		"%sBattlers/%s/%s.%s%s.png" % [LOCAL_IF2_ROOT, str(head_id), str(head_id), str(body_id), alt_suffix],
		"%sCustomBattlers/%s.%s.png" % [LOCAL_IF2_ROOT, str(head_id), str(body_id)],
		"%sFront/%s.png" % [LOCAL_IF2_ROOT, str(head_id)],
		"%s%s.png" % [AMBER_SPRITE_ROOT, str(head_id)],
	]

	for path in candidates:
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			_texture_cache[key] = tex
			return tex

	# 2. Check indexed external absolute path (lets you point directly at D:\InfiniteFusion2 without copying 200k+ PNGs!)
	var fusions: Dictionary = _index.get("fusions", {})
	var base_key := "%s.%s" % [str(head_id), str(body_id)]
	if fusions.has(base_key):
		var tex := _load_external_png(str(fusions[base_key]))
		if tex != null:
			_texture_cache[key] = tex
			return tex

	var bases: Dictionary = _index.get("base", {})
	if bases.has(str(head_id)):
		var tex := _load_external_png(str(bases[str(head_id)]))
		if tex != null:
			_texture_cache[key] = tex
			return tex

	return null

func _load_external_png(abs_path: String) -> Texture2D:
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.new()
	if img.load(abs_path) != OK:
		return null
	return ImageTexture.create_from_image(img)

func has_custom_fusion_sprite(head_id: Variant, body_id: Variant) -> bool:
	var base_key := "%s.%s" % [str(head_id), str(body_id)]
	var fusions: Dictionary = _index.get("fusions", {})
	return fusions.has(base_key) or ResourceLoader.exists("%sCustomBattlers/%s.png" % [LOCAL_IF2_ROOT, base_key])
