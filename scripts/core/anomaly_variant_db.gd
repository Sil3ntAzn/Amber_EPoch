class_name AnomalyVariantDB
extends RefCounted

## Master Registry, Gameplay Rules, Shader/Aura Builder & Paleodex/Trophy Catalog
## for Amber Epoch's Rare & Exclusive Anomaly Variant System.
##
## Supports 4 exclusive spin-off/anime Anomaly classes (+ Unique Morph companion subtype),
## completely independent of `is_shiny`:
##  1. ECLIPSE      (Shadow Lugia XD001 / Shadow Mewtwo archetype)
##  2. PRIMAL_RIFT  (Primal Dialga Temporal Tower archetype)
##  3. ARMORED      (Armored Mewtwo reversible Suppressor Plate archetype)
##  4. CRYSTAL      (Crystal Onix Water-resist / Fire-weakness archetype)
##  5. UNIQUE_MORPH (Notched-Crest / Relic-Marked companion archetype)

const VARIANT_NONE: String = ""
const VARIANT_ECLIPSE: String = "ECLIPSE"
const VARIANT_PRIMAL_RIFT: String = "PRIMAL_RIFT"
const VARIANT_ARMORED: String = "ARMORED"
const VARIANT_CRYSTAL: String = "CRYSTAL"
const VARIANT_UNIQUE_MORPH: String = "UNIQUE_MORPH"

const ALL_VARIANTS: Array[String] = [
	VARIANT_ECLIPSE,
	VARIANT_PRIMAL_RIFT,
	VARIANT_ARMORED,
	VARIANT_CRYSTAL,
	VARIANT_UNIQUE_MORPH,
]

const SUPPRESSOR_PLATE_ITEM_ID: String = "suppressor_plate"
const SHADER_3D_PATH: String = "res://shaders/AnomalyVariant3D.gdshader"
const SHADER_2D_PATH: String = "res://shaders/anomaly_variant_2d.gdshader"

const VARIANTS: Dictionary = {
	"ECLIPSE": {
		"id": "ECLIPSE",
		"display_name": "Eclipse Anomaly",
		"short_tag": "ECLIPSE",
		"badge_icon": "☾",
		"shader_mode": 1,
		"color": Color(0.76, 0.24, 0.96, 1.0),
		"accent_color": Color(0.98, 0.22, 0.34, 1.0),
		"archetype": "Shadow Lugia (XD001) / Shadow Mewtwo",
		"aura_reader_alert": "The Aura Reader is responding! It is an Eclipse Anomaly!",
		"signature_moves": ["shadow_blast", "shadow_storm", "shadow_down", "shadow_shed"],
		"purified_move": "psycho_boost",
		"stat_multipliers": { "atk": 1.08, "sp_atk": 1.08, "def": 0.96, "sp_def": 0.96, "spd": 1.04 },
		"ability_override": "",
		"lore": "Heart sealed by Team Talon's Dark-Resonance Chamber. Radiates an inverted obsidian-and-crimson shadow aura; can be kept in Eclipse form or purified in golden light at Bogstilt Resonance Lab.",
	},
	"PRIMAL_RIFT": {
		"id": "PRIMAL_RIFT",
		"display_name": "Primal Rift Anomaly",
		"short_tag": "RIFT",
		"badge_icon": "◈",
		"shader_mode": 2,
		"color": Color(1.0, 0.56, 0.14, 1.0),
		"accent_color": Color(1.0, 0.84, 0.30, 1.0),
		"archetype": "Primal Dialga (Temporal Tower)",
		"aura_reader_alert": "Temporal distortion detected! A Primal Rift Anomaly tears open the arena!",
		"signature_moves": ["temporal_rift"],
		"stat_multipliers": { "atk": 1.12, "sp_atk": 1.12, "def": 0.92, "sp_def": 0.92, "spd": 1.10 },
		"ability_override": "",
		"lore": "Consumed by temporal collapse along Worldhearth Ridge. Dark obsidian hide split by molten amber fracture veins; trades bulk for overwhelming offensive speed and Temporal Rift shockwaves.",
	},
	"ARMORED": {
		"id": "ARMORED",
		"display_name": "Armored Anomaly",
		"short_tag": "ARMORED",
		"badge_icon": "🛡",
		"shader_mode": 3,
		"color": Color(0.70, 0.82, 0.96, 1.0),
		"accent_color": Color(0.32, 0.90, 1.0, 1.0),
		"archetype": "Armored Mewtwo (Suppressor Plate)",
		"aura_reader_alert": "Team Talon Suppressor Plate locked in! Heavy Steel armor engaged!",
		"signature_moves": ["suppressor_bash"],
		"stat_multipliers": { "atk": 0.90, "sp_atk": 0.90, "def": 1.25, "sp_def": 1.22, "spd": 0.94 },
		"ability_override": "battle_armor",
		"held_relic_id": "suppressor_plate",
		"lore": "Fitted with a reversible Team Talon Suppressor Plate. Channels raw output into heavy steel plating, boosting Defense/Sp. Def and granting Battle Armor critical-hit immunity.",
	},
	"CRYSTAL": {
		"id": "CRYSTAL",
		"display_name": "Crystal Anomaly",
		"short_tag": "CRYSTAL",
		"badge_icon": "❖",
		"shader_mode": 4,
		"color": Color(0.46, 0.94, 1.0, 1.0),
		"accent_color": Color(0.92, 0.99, 1.0, 1.0),
		"archetype": "Crystal Onix (Sunburst Sea Cavern)",
		"aura_reader_alert": "Prismatic resonance detected! A rare Crystal Anomaly shimmers before you!",
		"signature_moves": ["crystal_prism_beam"],
		"stat_multipliers": { "atk": 1.02, "sp_atk": 1.08, "def": 1.06, "sp_def": 1.06, "spd": 1.00 },
		"ability_override": "",
		"lore": "Born in mineral-saturated tidal caverns. Its translucent crystalline body refracts incoming Water attacks (0.5x Resist) but fractures sharply under intense Fire heat (2.0x Weakness).",
	},
	"UNIQUE_MORPH": {
		"id": "UNIQUE_MORPH",
		"display_name": "Notched-Crest Morph",
		"short_tag": "MORPH",
		"badge_icon": "✦",
		"shader_mode": 5,
		"color": Color(1.0, 0.84, 0.36, 1.0),
		"accent_color": Color(0.98, 0.68, 0.24, 1.0),
		"archetype": "Spiky-Eared / Notched-Crest Rare Morph",
		"aura_reader_alert": "A one-of-a-kind Notched-Crest Morph answers your call!",
		"signature_moves": [],
		"stat_multipliers": { "atk": 1.04, "sp_atk": 1.04, "def": 1.04, "sp_def": 1.04, "spd": 1.06 },
		"ability_override": "",
		"lore": "A one-of-a-kind Relic-Marked companion carrying three ancient temporal notches along its crest. Bonds effortlessly with its trainer and stands out in any party or Paleodex entry.",
	},
}

# Curated Paleodex "Anomalies" Tab & Trophy Room Statue Catalog
const ANOMALY_CATALOG: Array[Dictionary] = [
	{
		"catalog_id": "eclipse_kindlony",
		"species_id": "kindlony",
		"variant": "ECLIPSE",
		"title": "Eclipse Kindlony (Specimen X-01)",
		"location": "Act II — Team Talon Hidden Base (Under Sparkcrag)",
		"act": 2,
		"is_boss": true,
		"trophy_plaque": "ECLIPSE SPECIMEN X-01 PLAQUE",
		"blurb": "First Shadow-Resonance subject discovered beneath Sparkcrag. Wields Shadow Blast & Shadow Down until purified at Bogstilt Resonance Lab.",
	},
	{
		"catalog_id": "eclipse_ignisaur",
		"species_id": "ignition_fossil",
		"variant": "ECLIPSE",
		"title": "Eclipse Ignisaur Prime (XD-Apex)",
		"location": "Act III / Post-Game — Caldera Ascent Secret Vault",
		"act": 3,
		"is_boss": true,
		"trophy_plaque": "ECLIPSE APEX IGNISAUR STATUE",
		"blurb": "An Apex Fossil Titan whose heart door was sealed by Talon's deepest Resonance Core. Commands Shadow Blast, Shadow Storm, Shadow Down, and Shadow Shed.",
	},
	{
		"catalog_id": "primal_rift_extinction",
		"species_id": "extinction_fossil",
		"variant": "PRIMAL_RIFT",
		"title": "Primal Rift K-Pg Apex",
		"location": "Act III / Post-Game — Worldhearth Ridge Temporal Vault",
		"act": 3,
		"is_boss": true,
		"trophy_plaque": "PRIMAL RIFT TEMPORAL STATUE",
		"blurb": "Caught in a Mesozoic time fracture atop Worldhearth Ridge. Its obsidian hide blazes with amber fault lines as Temporal Rift shatters the arena floor.",
	},
	{
		"catalog_id": "primal_rift_pyrodon",
		"species_id": "pyrodon",
		"variant": "PRIMAL_RIFT",
		"title": "Primal Rift Pyrodon",
		"location": "Act III — Caldera Ascent Rift Chamber",
		"act": 3,
		"is_boss": true,
		"trophy_plaque": "PRIMAL RIFT PYRODON PLAQUE",
		"blurb": "An ancient apex predator surged by temporal amber distortion, trading defensive poise for blinding strike velocity.",
	},
	{
		"catalog_id": "armored_conduit",
		"species_id": "conduit_fossil",
		"variant": "ARMORED",
		"title": "Armored Voltrax Prime",
		"location": "Act II — Team Talon Hidden Base (Suppressor Chamber)",
		"act": 2,
		"is_boss": true,
		"trophy_plaque": "SUPPRESSOR VOLTRAX STATUE",
		"blurb": "Clad in Team Talon's prototype Suppressor Plate. Channels lethal storm voltage into impenetrable steel bulk and Battle Armor crit immunity.",
	},
	{
		"catalog_id": "armored_tricerock",
		"species_id": "tricerock",
		"variant": "ARMORED",
		"title": "Armored Tricerock",
		"location": "Reversible — Equip Team Talon Suppressor Plate",
		"act": 2,
		"is_boss": false,
		"trophy_plaque": "IRONCLAD TRICEROCK PLAQUE",
		"blurb": "Any creature fitted with the Team Talon Suppressor Plate assumes Armored form—and cleanly reverts whenever the plate is removed.",
	},
	{
		"catalog_id": "crystal_tricerock",
		"species_id": "tricerock",
		"variant": "CRYSTAL",
		"title": "Crystal Tricerock",
		"location": "Med-Bay Quest Chain — Sunburst Sea Cavern Shrine",
		"act": 2,
		"is_boss": true,
		"trophy_plaque": "CRYSTAL SHRINE STATUE",
		"blurb": "A shimmering mineral guardian awakened in the flooded sea cavern. Refracts Water attacks harmlessly (0.5x) while remaining vulnerable to intense Fire heat (2.0x).",
	},
	{
		"catalog_id": "unique_morph_microrapt",
		"species_id": "microrapt",
		"variant": "UNIQUE_MORPH",
		"title": "Notched-Crest Microrapt",
		"location": "Med-Bay Quest Chain — Relic-Marked Companion Reward",
		"act": 2,
		"is_boss": false,
		"trophy_plaque": "NOTCHED-CREST COMPANION PLAQUE",
		"blurb": "A one-of-a-kind feathered companion bearing three golden temporal notches along its crest. Awarded upon completing the Med-Bay Relic Trackers quest chain.",
	},
]

static var _shader_3d_cache: Shader = null
static var _shader_2d_cache: Shader = null
static var _diamond_tex_cache: ImageTexture = null


static func sanitize_variant(raw: String) -> String:
	var k := raw.strip_edges().to_upper()
	if k == "SHADOW":
		return VARIANT_ECLIPSE
	if k == "RIFT" or k == "PRIMAL":
		return VARIANT_PRIMAL_RIFT
	if k == "ARMOR" or k == "SUPPRESSOR":
		return VARIANT_ARMORED
	if k == "MORPH" or k == "NOTCHED_CREST":
		return VARIANT_UNIQUE_MORPH
	if VARIANTS.has(k):
		return k
	return VARIANT_NONE


static func is_valid_variant(raw: String) -> bool:
	return not sanitize_variant(raw).is_empty()


static func get_variant_data(variant_id: String) -> Dictionary:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return {}
	return (VARIANTS[k] as Dictionary).duplicate(true)


static func get_shader_mode(variant_id: String) -> int:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return 0
	return int((VARIANTS[k] as Dictionary).get("shader_mode", 0))


static func get_badge_text(variant_id: String) -> String:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return ""
	var d: Dictionary = VARIANTS[k] as Dictionary
	return "%s %s" % [str(d.get("badge_icon", "")), str(d.get("short_tag", k))]


static func get_variant_color(variant_id: String) -> Color:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return Color.WHITE
	return (VARIANTS[k] as Dictionary).get("color", Color.WHITE) as Color


static func get_variant_accent_color(variant_id: String) -> Color:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return Color.WHITE
	return (VARIANTS[k] as Dictionary).get("accent_color", Color.WHITE) as Color


static func get_aura_reader_alert(variant_id: String) -> String:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return ""
	return str((VARIANTS[k] as Dictionary).get("aura_reader_alert", ""))


static func get_signature_moves(variant_id: String) -> Array[String]:
	var out: Array[String] = []
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return out
	for mv in (VARIANTS[k] as Dictionary).get("signature_moves", []):
		out.append(str(mv))
	return out


static func get_stat_multipliers(variant_id: String) -> Dictionary:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return {}
	return ((VARIANTS[k] as Dictionary).get("stat_multipliers", {}) as Dictionary).duplicate()


static func get_ability_override(variant_id: String) -> String:
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return ""
	return str((VARIANTS[k] as Dictionary).get("ability_override", ""))


static func resolve_effective_variant(mon: Dictionary) -> String:
	## Resolves active Anomaly Variant on a creature dictionary.
	## Reversible Suppressor Plate relic automatically activates ARMORED when equipped!
	if mon.is_empty():
		return VARIANT_NONE
	var held := str(mon.get("held_item", mon.get("held_item_id", ""))).strip_edges().to_lower()
	if held == SUPPRESSOR_PLATE_ITEM_ID:
		return VARIANT_ARMORED
	return sanitize_variant(str(mon.get("anomaly_variant", "")))


static func modify_type_effectiveness(variant_id: String, attack_type: String, base_mult: float) -> float:
	## Crystal Onix official anime twist:
	##  - CRYSTAL resists Water (0.5x max) even on Rock/Ground/Fire species!
	##  - CRYSTAL is unusually weak to Fire (at least 2.0x, up to 4.0x)!
	var k := sanitize_variant(variant_id)
	if k != VARIANT_CRYSTAL:
		return base_mult
	var atk_l := attack_type.strip_edges().to_lower()
	if atk_l == "water":
		return minf(base_mult, 0.5) if base_mult > 0.0 else 0.0
	if atk_l == "fire":
		return clampf(maxf(2.0, base_mult * 2.0), 2.0, 4.0)
	return base_mult


static func resolve_fusion_variant(head_mon: Dictionary, body_mon: Dictionary) -> String:
	## Preserves Anomaly Variant cleanly across Infinite Fusion splicing (head takes priority, then body).
	var hv := resolve_effective_variant(head_mon)
	if not hv.is_empty():
		return hv
	var bv := resolve_effective_variant(body_mon)
	if not bv.is_empty():
		return bv
	return VARIANT_NONE


static func apply_variant_to_creature_dict(mon: Dictionary, variant_id: String, grant_moves: bool = true) -> Dictionary:
	var k := sanitize_variant(variant_id)
	mon["anomaly_variant"] = k
	if k.is_empty():
		return mon
	var d: Dictionary = VARIANTS[k] as Dictionary
	var ab_ov := str(d.get("ability_override", ""))
	if not ab_ov.is_empty():
		if not mon.has("pre_armor_ability") or str(mon.get("pre_armor_ability", "")).is_empty():
			mon["pre_armor_ability"] = str(mon.get("ability", ""))
		mon["ability"] = ab_ov
	if k == VARIANT_ARMORED and str(mon.get("held_item", "")).is_empty():
		mon["held_item"] = SUPPRESSOR_PLATE_ITEM_ID
	if grant_moves:
		var sig_moves := get_signature_moves(k)
		if not sig_moves.is_empty():
			var cur_moves: Array = []
			if mon.get("moves") is Array:
				cur_moves = (mon["moves"] as Array).duplicate()
			if k == VARIANT_ECLIPSE and sig_moves.size() >= 4:
				# Authentic XD001 Shadow Lugia style: equips up to 4 Eclipse moves cleanly
				mon["moves"] = sig_moves.duplicate()
			else:
				for sm in sig_moves:
					if not cur_moves.has(sm):
						if cur_moves.size() < 4:
							cur_moves.append(sm)
						else:
							cur_moves[cur_moves.size() - 1] = sm
				mon["moves"] = cur_moves
			# Also record in learned_moves so SummaryScreen move-swapping keeps them!
			var learned: Array = []
			if mon.get("learned_moves") is Array:
				learned = (mon["learned_moves"] as Array).duplicate()
			for sm in sig_moves:
				if not learned.has(sm):
					learned.append(sm)
			mon["learned_moves"] = learned
	return mon


static func get_catalog_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in ANOMALY_CATALOG:
		out.append((item as Dictionary).duplicate(true))
	return out


static func find_catalog_id(species_id: String, variant_id: String) -> String:
	var sp := species_id.strip_edges().to_lower()
	var vk := sanitize_variant(variant_id)
	if vk.is_empty():
		return ""
	for item in ANOMALY_CATALOG:
		if str(item.get("species_id", "")) == sp and str(item.get("variant", "")) == vk:
			return str(item.get("catalog_id", ""))
	return "%s_%s" % [vk.to_lower(), sp]


static func _get_shader_3d() -> Shader:
	if _shader_3d_cache == null and ResourceLoader.exists(SHADER_3D_PATH):
		_shader_3d_cache = ResourceLoader.load(SHADER_3D_PATH) as Shader
	return _shader_3d_cache


static func _get_shader_2d() -> Shader:
	if _shader_2d_cache == null and ResourceLoader.exists(SHADER_2D_PATH):
		_shader_2d_cache = ResourceLoader.load(SHADER_2D_PATH) as Shader
	return _shader_2d_cache


static func apply_to_sprite_3d(sp: Sprite3D, variant_id: String, is_shiny: bool = false, flip_h: bool = false) -> bool:
	if not is_instance_valid(sp) or sp.texture == null:
		return false
	var mode := get_shader_mode(variant_id)
	if mode <= 0:
		return false
	var sh := _get_shader_3d()
	if sh == null:
		return false
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("albedo_tex", sp.texture)
	mat.set_shader_parameter("variant_mode", mode)
	mat.set_shader_parameter("flip_x", 1.0 if flip_h else 0.0)
	mat.set_shader_parameter("is_shiny_boost", 1.0 if is_shiny else 0.0)
	mat.set_shader_parameter("modulate_color", Color.WHITE)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.material_override = mat
	return true


static func apply_to_canvas_item(node: CanvasItem, variant_id: String, is_shiny: bool = false) -> bool:
	if not is_instance_valid(node):
		return false
	var mode := get_shader_mode(variant_id)
	if mode <= 0:
		return false
	var sh := _get_shader_2d()
	if sh == null:
		return false
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("variant_mode", mode)
	mat.set_shader_parameter("is_shiny_boost", 1.0 if is_shiny else 0.0)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.material = mat
	node.modulate = Color.WHITE
	return true


static func get_diamond_particle_texture() -> ImageTexture:
	## Crisp 12x12 diamond-faceted pixel crystal sparkle (distinct from 4-point Shiny stars!).
	if _diamond_tex_cache != null:
		return _diamond_tex_cache
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(12):
		for x in range(12):
			var d := absi(x - 6) + absi(y - 6)
			if d <= 4:
				if d == 4:
					img.set_pixel(x, y, Color(0.28, 0.86, 1.0, 0.92))
				elif d <= 1:
					img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0))
				else:
					img.set_pixel(x, y, Color(0.68, 0.96, 1.0, 0.96))
	_diamond_tex_cache = ImageTexture.create_from_image(img)
	return _diamond_tex_cache


static func make_anomaly_aura_particles_3d(variant_id: String, radius_m: float = 0.78) -> GPUParticles3D:
	## Builds a distinct HD-2D pixel-art GPUParticles3D aura for each Anomaly Variant!
	var k := sanitize_variant(variant_id)
	if k.is_empty():
		return null
	var gpu := GPUParticles3D.new()
	gpu.name = "AnomalyAura_%s" % k
	gpu.amount = 40 if k == VARIANT_ECLIPSE else 24
	gpu.lifetime = 1.15 if k == VARIANT_ECLIPSE else 0.95
	gpu.one_shot = false
	gpu.local_coords = false
	gpu.emitting = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	proc.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	proc.emission_ring_height = 0.65
	proc.emission_ring_radius = radius_m
	proc.emission_ring_inner_radius = radius_m * 0.38
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 28.0
	proc.gravity = Vector3(0.0, 1.35 if k != VARIANT_ARMORED else 0.65, 0.0)
	proc.initial_velocity_min = 0.55
	proc.initial_velocity_max = 1.45
	proc.orbit_velocity_min = 0.55 if k == VARIANT_ECLIPSE else 0.28
	proc.orbit_velocity_max = 1.15 if k == VARIANT_ECLIPSE else 0.58
	proc.scale_min = 0.80
	proc.scale_max = 1.45

	var grad := Gradient.new()
	var tex_p: Texture2D = ShinyVisuals.get_star_particle_texture()
	var emit_c := get_variant_color(k)
	var emit_e := 1.65
	match k:
		VARIANT_ECLIPSE:
			# Swirling dark obsidian-violet & crimson shadow flames!
			grad.colors = PackedColorArray([
				Color(0.98, 0.18, 0.36, 0.96),
				Color(0.42, 0.10, 0.68, 0.92),
				Color(0.08, 0.04, 0.14, 0.0),
			])
			emit_c = Color(0.68, 0.14, 0.88)
			emit_e = 1.85
		VARIANT_PRIMAL_RIFT:
			# Molten amber-orange temporal fracture sparks!
			grad.colors = PackedColorArray([
				Color(1.0, 0.90, 0.38, 1.0),
				Color(1.0, 0.48, 0.10, 0.94),
				Color(0.32, 0.10, 0.08, 0.0),
			])
			emit_c = Color(1.0, 0.54, 0.12)
			emit_e = 1.95
		VARIANT_ARMORED:
			# Crisp metallic cyan-steel suppressor sparks!
			grad.colors = PackedColorArray([
				Color(0.92, 0.98, 1.0, 0.95),
				Color(0.34, 0.88, 1.0, 0.85),
				Color(0.24, 0.34, 0.48, 0.0),
			])
			emit_c = Color(0.36, 0.88, 1.0)
			emit_e = 1.55
		VARIANT_CRYSTAL:
			# Prismatic diamond crystal glints (visually distinct from 4-point Shiny stars!)
			tex_p = get_diamond_particle_texture()
			grad.colors = PackedColorArray([
				Color(1.0, 1.0, 1.0, 1.0),
				Color(0.44, 0.94, 1.0, 0.92),
				Color(0.76, 0.62, 1.0, 0.0),
			])
			emit_c = Color(0.56, 0.96, 1.0)
			emit_e = 1.75
		_:
			# UNIQUE_MORPH golden ancient crest motes
			grad.colors = PackedColorArray([
				Color(1.0, 0.96, 0.72, 1.0),
				Color(1.0, 0.78, 0.24, 0.90),
				Color(0.76, 0.48, 0.12, 0.0),
			])
			emit_c = Color(1.0, 0.82, 0.30)
			emit_e = 1.45

	grad.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	proc.color_ramp = gtex
	gpu.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.48) if k == VARIANT_ECLIPSE else Vector2(0.30, 0.30)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex_p
	mat.emission_enabled = true
	mat.emission = emit_c
	mat.emission_energy_multiplier = emit_e
	qm.material = mat
	gpu.draw_pass_1 = qm
	return gpu
