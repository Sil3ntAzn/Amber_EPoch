class_name SpriteIdleAnimator
extends RefCounted

## Gen 5 BW2 Pixel-Stepped Idle Animation Controller (res://systems/sprite_idle_animator.gd).
## Drives `res://shaders/bw2_sprite_idle_2d.gdshader` (plus synchronized motion uniforms on
## `shiny_palette_swap_2d.gdshader`, `combat_juice_3d.gdshader`, and `ShinyPaletteSwap.gdshader`)
## so every static Infinite Fusion & Mesozoic sprite breathes, flaps wings, or levitates at a
## crisp texel-snapped Gen 5 cadence while strictly preserving `TEXTURE_FILTER_NEAREST`.

const SHADER_2D_PATH: String = "res://shaders/bw2_pixel_idle.gdshader"

enum MotionMode {
	GROUNDED_BREATHING = 0,
	WING_FLAP = 1,
	LEVITATE_HOVER = 2,
}

# Winged flyers & feathered/winged raptors/dragons -> MotionMode.WING_FLAP (1)
const WING_FLAP_SPECIES: Array[String] = [
	"charizard", "pidgeot", "aerodactyl", "dragonite", "articuno", "zapdos", "moltres",
	"lugia", "ho_oh", "ho-oh", "rayquaza", "rayquaza_mega", "salamence", "latias", "latios",
	"volcarona", "scyther", "scizor", "crobat", "golbat", "skarmory", "yanmega", "togekiss",
	"staraptor", "hydreigon", "noivern", "talonflame", "zapmolcuno", "kyodonquaza",
	"zephyrodon", "zephyrodon_primal", "aetherwing", "archaoplume", "amberglow",
	"cycadwing", "quetzalquaza", "pteravolt", "voltaeryx", "skyrex", "zephyrax",
]

# Psychic / Ghost / Cosmic / Levitating hoverers -> MotionMode.LEVITATE_HOVER (2)
const LEVITATE_HOVER_SPECIES: Array[String] = [
	"mew", "mewtwo", "mewtwo_mega_x", "mewtwo_mega_y", "deoxys", "deoxys_normal",
	"deoxys_attack", "deoxys_defense", "deoxys_speed", "jirachi", "celebi", "darkrai",
	"cresselia", "gengar", "haunter", "gastly", "spiritomb", "giratina", "giratina_origin",
	"palkia", "palkia_origin", "arceus", "necrozma", "necrozma_ultra", "alakazam",
	"gardevoir", "chandelure", "rotom", "porygon", "porygon_z", "magnemite", "magneton",
	"magnezone", "koffing", "weezing", "cryogonal", "mewdeosect", "mewlebichi", "paldiatina",
	"ochregeist", "ambrix", "chicxulux", "accordia", "accordia_primal",
]

# Heavyweight titans / giant 128x128 bosses -> slower, weightier 6 FPS breathing cadence
const HEAVY_SPECIES: Array[String] = [
	"groudon", "groudon_primal", "kyogre", "kyogre_primal", "dialga", "dialga_origin",
	"reshiram", "zekrom", "kyurem", "kyurem_black", "kyurem_white", "kyurem_original",
	"kyuzekram", "zekyushiram", "regigigas", "regirock", "regice", "registeel", "regiregi",
	"snorlax", "tyranitar", "aggron", "metagross", "rhyperior", "blastoise", "venusaur",
	"steelix", "bastiodon", "rampardos", "garchomp", "enraicune", "fossil_triple_apex",
	"fossil_tricore_sovereign", "pyrotitan", "pyrotitan_primal", "kretaclaw",
	"kretaclaw_primal", "bronzolith", "pyrodon", "tidalyx", "verdalo", "tricerock",
	"spinosurge", "ankylosteel", "calderex",
]

# Small agile creatures -> snappier breathing cadence
const AGILE_SPECIES: Array[String] = [
	"pikachu", "eevee", "bulbasaur", "charmander", "squirtle", "mudkip", "riolu",
	"ralts", "gible", "larvitar", "axew", "deino", "larvesta", "budew", "azurill",
	"kindlony", "finnyx", "cycylo", "microrapt", "velorix", "nectaraptor", "voltraptor",
]

static var _shader_2d_cache: Shader = null


static func get_shader_2d() -> Shader:
	if _shader_2d_cache == null and ResourceLoader.exists(SHADER_2D_PATH):
		_shader_2d_cache = ResourceLoader.load(SHADER_2D_PATH) as Shader
	return _shader_2d_cache


static func _extract_species_info(species_or_mon: Variant) -> Dictionary:
	var sp_id := ""
	var body_id := ""
	var ability := ""
	var types: Array = []
	var is_triple := false

	if species_or_mon is Dictionary:
		var d := species_or_mon as Dictionary
		is_triple = bool(d.get("is_triple_fused", false))
		if is_triple:
			var tc := TriCoreRegistry.resolve_triple_fusion_id(str(d.get("triple_trio_id", d.get("species_id", ""))))
			if tc.is_empty() and d.get("triple_species_ids") is Array:
				tc = TriCoreRegistry.resolve_triple_fusion_id(d["triple_species_ids"])
			sp_id = tc if not tc.is_empty() else str(d.get("species_id", "")).strip_edges().to_lower()
		elif bool(d.get("is_fused", false)):
			body_id = str(d.get("body_species_id", d.get("body_id", ""))).strip_edges().to_lower()
			var head_id := str(d.get("head_species_id", d.get("head_id", ""))).strip_edges().to_lower()
			sp_id = "%s.%s" % [head_id, body_id] if (not head_id.is_empty() and not body_id.is_empty()) else str(d.get("species_id", "")).strip_edges().to_lower()
		else:
			var fid := str(d.get("current_form_id", "")).strip_edges().to_lower()
			sp_id = fid if not fid.is_empty() else str(d.get("species_id", "")).strip_edges().to_lower()
		ability = str(d.get("ability", "")).strip_edges().to_lower()
		if d.get("types") is Array:
			types = (d["types"] as Array).duplicate()
	else:
		sp_id = str(species_or_mon).strip_edges().to_lower()
		if sp_id.contains("."):
			var parts := sp_id.split(".")
			if parts.size() == 2:
				body_id = parts[1].strip_edges().to_lower()

	# Pull fallback types from GameState if not provided directly
	if types.is_empty():
		var lookup_sp := body_id if not body_id.is_empty() else sp_id
		var ml := Engine.get_main_loop()
		if ml is SceneTree:
			var gs := (ml as SceneTree).root.get_node_or_null("GameState")
			if is_instance_valid(gs) and gs.has_method("get_species_data"):
				var sd: Variant = gs.call("get_species_data", lookup_sp)
				if sd is Dictionary and (sd as Dictionary).get("types") is Array:
					types = ((sd as Dictionary)["types"] as Array).duplicate()

	return {
		"species_id": sp_id,
		"body_id": body_id,
		"ability": ability,
		"types": types,
		"is_triple": is_triple,
	}


static func classify_motion_mode(species_or_mon: Variant) -> int:
	var info := _extract_species_info(species_or_mon)
	var sp_id: String = str(info["species_id"])
	var body_id: String = str(info["body_id"])
	var ab: String = str(info["ability"])
	var types: Array = info["types"] as Array

	# 1. Exact check on primary species or fusion body (body determines silhouette wings/feet!)
	var check_key := body_id if not body_id.is_empty() else sp_id
	if WING_FLAP_SPECIES.has(sp_id) or WING_FLAP_SPECIES.has(check_key):
		return MotionMode.WING_FLAP
	if LEVITATE_HOVER_SPECIES.has(sp_id) or LEVITATE_HOVER_SPECIES.has(check_key):
		return MotionMode.LEVITATE_HOVER
	if ab == "levitate":
		return MotionMode.LEVITATE_HOVER
	if ab == "wind_rider":
		return MotionMode.WING_FLAP

	# 2. Elemental type heuristics (Flying -> Wing-Flap; Ghost/Psychic without grounded body -> Hover)
	var has_flying := false
	var has_ghost := false
	for raw_t in types:
		var t := str(raw_t).strip_edges().to_lower()
		if t == "flying":
			has_flying = true
		elif t == "ghost":
			has_ghost = true
	if has_flying and not HEAVY_SPECIES.has(check_key):
		return MotionMode.WING_FLAP
	if has_ghost and not HEAVY_SPECIES.has(check_key):
		return MotionMode.LEVITATE_HOVER

	return MotionMode.GROUNDED_BREATHING


static func get_motion_params(species_or_mon: Variant, phase_override: float = -1.0) -> Dictionary:
	var info := _extract_species_info(species_or_mon)
	var sp_id: String = str(info["species_id"])
	var body_id: String = str(info["body_id"])
	var check_key := body_id if not body_id.is_empty() else sp_id
	var mode: int = classify_motion_mode(species_or_mon)

	var speed_v: float = 2.6
	var fps_v: float = 8.0
	var strength_v: float = 1.0

	match mode:
		MotionMode.WING_FLAP:
			speed_v = 3.0 if not HEAVY_SPECIES.has(check_key) else 2.4
			fps_v = 8.0
			strength_v = 1.0
		MotionMode.LEVITATE_HOVER:
			speed_v = 2.4
			fps_v = 8.0
			strength_v = 1.15
		_:
			if HEAVY_SPECIES.has(sp_id) or HEAVY_SPECIES.has(check_key) or bool(info["is_triple"]):
				speed_v = 2.0
				fps_v = 6.0
				strength_v = 1.0
			elif AGILE_SPECIES.has(sp_id) or AGILE_SPECIES.has(check_key):
				speed_v = 3.2
				fps_v = 8.0
				strength_v = 1.0
			else:
				speed_v = 2.6
				fps_v = 8.0
				strength_v = 1.0

	# Respect TrainerSettings.battle_animations_enabled (freeze cleanly when animations disabled)
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var ts := (ml as SceneTree).root.get_node_or_null("TrainerSettings")
		if is_instance_valid(ts) and ts.get("battle_animations_enabled") is bool and not bool(ts.get("battle_animations_enabled")):
			strength_v = 0.0

	var phase_v: float = phase_override
	if phase_v < 0.0:
		# Deterministic species-seeded phase so side-by-side sprites never bob in robotic unison
		phase_v = float(abs(sp_id.hash()) % 628) * 0.01

	return {
		"motion_mode": mode,
		"speed": speed_v,
		"fps_step": fps_v,
		"strength_px": strength_v,
		"phase_offset": phase_v,
	}


static func _write_motion_uniforms(mat: ShaderMaterial, params: Dictionary) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("motion_mode", int(params.get("motion_mode", 0)))
	mat.set_shader_parameter("speed", float(params.get("speed", 2.6)))
	mat.set_shader_parameter("fps_step", float(params.get("fps_step", 8.0)))
	mat.set_shader_parameter("strength_px", float(params.get("strength_px", 1.0)))
	mat.set_shader_parameter("phase_offset", float(params.get("phase_offset", 0.0)))


## Applies unified Gen 5 stepped idle + Shiny palette-shift shader (`bw2_pixel_idle.gdshader`)
## to a 2D TextureRect or Sprite2D. Automatically migrates existing `shiny_palette_swap_2d.gdshader`
## onto the unified shader (preserving exact deterministic Shiny hue/sat/val shifts + white-eye
## protection + diagonal golden sheen sweep), while leaving specialized shaders intact.
static func apply_to_canvas_item(target: CanvasItem, species_or_mon: Variant, phase_override: float = -1.0) -> ShaderMaterial:
	if not is_instance_valid(target):
		return null
	target.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var params := get_motion_params(species_or_mon, phase_override)
	var info := _extract_species_info(species_or_mon)
	var sp_key := str(info["species_id"])
	var is_sh := false
	if species_or_mon is Dictionary:
		var md := species_or_mon as Dictionary
		is_sh = bool(md.get("is_shiny", md.get("shiny", false)))

	var sh := get_shader_2d()
	if sh == null:
		return null

	var should_apply_shiny_shift := is_sh
	if target.material is ShaderMaterial:
		var cur_sm := target.material as ShaderMaterial
		if cur_sm.shader == ShinyVisuals._get_shader_2d():
			should_apply_shiny_shift = true
		elif cur_sm.shader == sh:
			_write_motion_uniforms(cur_sm, params)
			cur_sm.set_shader_parameter("hit_flash", 0.0)
			if should_apply_shiny_shift:
				_write_shiny_uniforms(cur_sm, sp_key, true)
			return cur_sm
		else:
			# Preserve specialized shaders (procedural fusion / Arceus plate / Anomaly) untouched
			return cur_sm

	var mat := ShaderMaterial.new()
	mat.shader = sh
	_write_motion_uniforms(mat, params)
	mat.set_shader_parameter("hit_flash", 0.0)
	var has_dedicated_shiny := (not sp_key.is_empty()) and (SpriteRegistry.has_dedicated_shiny_sprite(sp_key, 0) or not ShinyVisuals.get_shiny_sprite_path(sp_key).is_empty())
	var use_shift := should_apply_shiny_shift and not has_dedicated_shiny
	_write_shiny_uniforms(mat, sp_key, use_shift)
	target.material = mat
	if use_shift and target.is_inside_tree():
		play_shiny_sheen(mat, target, 0.58)
	return mat


static func _write_shiny_uniforms(mat: ShaderMaterial, species_id: String, active: bool) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("is_shiny", active)
	mat.set_shader_parameter("sheen_progress", -0.5)
	mat.set_shader_parameter("shiny_flash", 0.0)
	if not active:
		mat.set_shader_parameter("use_curated_palette", false)
		return
	if not ShinyVisuals.apply_curated_palette_to_material(mat, species_id):
		var sp_params := ShinyVisuals.get_palette_params(species_id if not species_id.is_empty() else "shiny")
		mat.set_shader_parameter("shiny_hue_shift", fposmod(float(sp_params.get("hue_shift", 0.35)), 1.0))
		mat.set_shader_parameter("shiny_sat_boost", clampf(maxf(0.18, float(sp_params.get("sat_mult", 1.18)) - 1.0), -0.5, 0.5))
		mat.set_shader_parameter("shiny_val_boost", clampf(float(sp_params.get("val_mult", 1.08)) - 1.0, -0.3, 0.3))


## Animates the pixel-snapped diagonal golden sheen sweep (-0.5 -> 1.5) on 2D or 3D shiny materials.
static func play_shiny_sheen(mat: ShaderMaterial, host_node: Node, duration: float = 0.55) -> Tween:
	if mat == null or not is_instance_valid(host_node):
		return null
	mat.set_shader_parameter("sheen_progress", -0.5)
	var tw := host_node.create_tween()
	tw.tween_method(
		func(v: float) -> void:
			if is_instance_valid(mat):
				mat.set_shader_parameter("sheen_progress", v),
		-0.5,
		1.5,
		maxf(0.15, duration)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw


## Configures Gen 5 stepped idle uniforms on a 3D HD-2D fighter ShaderMaterial
## (`combat_juice_3d.gdshader` or `ShinyPaletteSwap.gdshader`).
static func apply_to_3d_material(mat: ShaderMaterial, species_or_mon: Variant, phase_override: float = -1.0) -> void:
	if mat == null or mat.shader == null:
		return
	var p := mat.shader.resource_path
	if p.ends_with("combat_juice_3d.gdshader") or p.ends_with("ShinyPaletteSwap.gdshader"):
		var params := get_motion_params(species_or_mon, phase_override)
		_write_motion_uniforms(mat, params)


## Drives the shader's `hit_flash` uniform (`0.0..1.0`) cleanly for 2D/3D impact feedback.
static func set_hit_flash(target: CanvasItem, flash: float) -> void:
	if not is_instance_valid(target) or not (target.material is ShaderMaterial):
		return
	var sm := target.material as ShaderMaterial
	if sm.shader == get_shader_2d() or sm.shader == ShinyVisuals._get_shader_2d():
		sm.set_shader_parameter("hit_flash", clampf(flash, 0.0, 1.0))


## Scales stepped idle cadence to Overdrive intensity (PRML Awakening / 1-Head Apex Overdrive).
static func set_overdrive_intensity(mat: ShaderMaterial, active: bool, base_speed: float = 2.6, base_fps: float = 8.0) -> void:
	if mat == null or mat.shader == null:
		return
	var p := mat.shader.resource_path
	if (
		p.ends_with("bw2_pixel_idle.gdshader")
		or p.ends_with("bw2_sprite_idle_2d.gdshader")
		or p.ends_with("shiny_palette_swap_2d.gdshader")
		or p.ends_with("combat_juice_3d.gdshader")
		or p.ends_with("ShinyPaletteSwap.gdshader")
	):
		mat.set_shader_parameter("speed", 4.0 if active else base_speed)
		mat.set_shader_parameter("fps_step", 12.0 if active else base_fps)
