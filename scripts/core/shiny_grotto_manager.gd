class_name ShinyGrottoManager
extends Node

## Implements SHINIES_HIDDEN_GRASS_EXPORT.md for Godot 4:
##  1. Curated 4-color Shiny Palette Repainting (preserving dark #181820 outlines)
##  2. 1/128 wild shiny rolls, 1/32 primal odds, 5% Hidden Ability rolls
##  3. Strict Mutually Exclusive Hidden Grotto rule (EITHER Rare Shiny XOR Hidden Ability)
##  4. Let's Go Overworld Shiny Sparkle/Audio cue (11.5 tile radius, 4.6s ambient re-ping, 18.0 tile reset)
##  5. B2W2 Shaking Grass timer (8.0–14.0s) & classic tall-grass step pacing / grace steps

signal shiny_seen(spawn_data: Dictionary)
signal shiny_ambient_ping(world_pos: Vector3)
signal shaking_grass_spawned(tile_pos: Vector2i)

var cfg: Dictionary = {}
var _shake_cd: float = 10.0
var _grass_steps: int = 0
var _grass_grace: int = 0

func _ready() -> void:
	if FileAccess.file_exists("res://data/shiny.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/shiny.json"))
		if parsed is Dictionary:
			cfg = parsed

func roll_wild_traits(is_primal_or_legendary: bool = false, has_hidden_trait: bool = true) -> Dictionary:
	var odds: int = int(cfg.get("primal_shiny_odds", 4096)) if is_primal_or_legendary else int(cfg.get("shiny_odds", 4096))
	var is_shiny: bool = GameState.roll_shiny_odds(0, true, maxi(1, odds)) if GameState != null else ((randi() % max(1, odds)) == 0)
	var hidden_odds: float = float(cfg.get("hidden_odds", 0.05))
	var is_hidden: bool = is_primal_or_legendary or (has_hidden_trait and randf() < hidden_odds)
	var scheme_names: Array = cfg.get("schemes", {}).keys()
	var scheme: String = str(scheme_names[randi() % scheme_names.size()]) if not scheme_names.is_empty() else "aurora"
	return {"shiny": is_shiny, "hidden": is_hidden, "shiny_scheme": scheme}

## Strict Mutually Exclusive Hidden Grotto Rule:
## Returns EITHER Rare Shiny (shiny=true, hidden=false) OR Hidden Ability Rare (hidden=true, shiny=false) OR rare item.
func roll_hidden_grotto_outcome() -> Dictionary:
	var r := randf()
	if r < 0.70:
		var rolled_sh := GameState.roll_is_shiny() if GameState != null else ((randi() % 4096) == 0)
		return {"kind": "battle", "shiny": rolled_sh, "hidden": not rolled_sh, "label": "Hidden Grotto Encounter!"}
	else:
		var items := ["amber_splicer", "prime_splicer", "helix_reverser", "epoch_orb"]
		return {"kind": "item", "item_id": items[randi() % items.size()], "label": "Hidden Grotto Treasure!"}

## Curated 4-Color Palette Repainting (preserves dark outlines #181820 and near-white highlights).
func repaint_shiny_image(src_img: Image, scheme_name: String) -> Image:
	var schemes: Dictionary = cfg.get("schemes", {})
	if not schemes.has(scheme_name):
		return src_img
	var sc: Dictionary = schemes[scheme_name]
	var c_dark := Color(str(sc["dark"]))
	var c_mid := Color(str(sc["mid"]))
	var c_light := Color(str(sc["light"]))
	var c_accent := Color(str(sc["accent"]))

	var out: Image = src_img.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	for y in range(out.get_height()):
		for x in range(out.get_width()):
			var px: Color = out.get_pixel(x, y)
			if px.a < 0.1:
				continue
			var lum: float = px.get_luminance()
			# Preserve crisp dark outlines and neutral whites/eyes
			if lum < 0.14 or px.s < 0.12:
				continue
			var repainted: Color
			if px.s > 0.72 and lum > 0.55:
				repainted = c_accent.lerp(Color.WHITE, clampf((lum - 0.55) * 0.6, 0.0, 0.45))
			elif lum < 0.38:
				repainted = c_dark.lerp(c_mid, (lum - 0.14) / 0.24)
			else:
				repainted = c_mid.lerp(c_light, clampf((lum - 0.38) / 0.52, 0.0, 1.0))
			repainted.a = px.a
			out.set_pixel(x, y, repainted)
	return out

## Let's Go Overworld Shiny Cue check (11.5 tile detect, 4.6s ambient re-ping, 18.0 tile reset).
func update_shiny_cue(delta: float, player_pos: Vector3, wild: Dictionary) -> void:
	if not wild.get("shiny", false):
		return
	var dist := player_pos.distance_to(wild["pos"])
	var cue: Dictionary = cfg.get("overworld_cue", {})
	var detect_r := float(cue.get("detect_radius_tiles", 11.5))
	var reset_r := float(cue.get("reset_radius_tiles", 18.0))
	var ping_iv := float(cue.get("ping_interval", 4.6))

	if dist > reset_r:
		wild["shiny_heard"] = false
		wild["shiny_ping_t"] = 0.0
		return
	if dist <= detect_r:
		if not wild.get("shiny_heard", false):
			wild["shiny_heard"] = true
			wild["shiny_burst_t"] = float(cue.get("burst_duration", 0.90))
			wild["shiny_ping_t"] = ping_iv
			shiny_seen.emit(wild)
		else:
			wild["shiny_ping_t"] = float(wild.get("shiny_ping_t", ping_iv)) - delta
			if wild["shiny_ping_t"] <= 0.0:
				wild["shiny_ping_t"] = ping_iv
				wild["shiny_glint_t"] = float(cue.get("ping_glint_duration", 0.85))
				shiny_ambient_ping.emit(wild["pos"])

## B2W2 Shaking Tall Grass Phenomenon (every 8.0–14.0s).
func step_shaking_grass(delta: float, grass_tiles: Array[Vector2i]) -> void:
	if grass_tiles.is_empty():
		return
	_shake_cd -= delta
	if _shake_cd <= 0.0:
		_shake_cd = randf_range(8.0, 14.0)
		var pick: Vector2i = grass_tiles[randi() % grass_tiles.size()]
		shaking_grass_spawned.emit(pick)

## Classic Tall Grass Step Pacing with post-battle grace steps.
func on_player_grass_step() -> bool:
	if _grass_grace > 0:
		_grass_grace -= 1
		return false
	_grass_steps += 1
	var prob := minf(0.45, 0.08 + float(_grass_steps) * 0.04)
	if randf() < prob:
		_grass_steps = 0
		_grass_grace = int(cfg.get("shaking_grass", {}).get("grace_steps_after_battle", 3))
		return true
	return false
