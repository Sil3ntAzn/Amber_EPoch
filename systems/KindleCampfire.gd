class_name KindleCampfire
extends CanvasLayer

## Cozy HD-2D Prehistoric Campsite — Kindle Campfire (res://systems/KindleCampfire.gd).
##
## 4-Layer Depth Scene Hierarchy:
##   1. FarBackground    : Dithered sky gradient, unshaded twinkling stars, layered volcanic
##                         caldera ridge, dusk/night magma veins & araucaria/cycad silhouettes.
##   2. MidgroundCampsite: Textured dirt clearing, Paleo-Research Field Tent, hanging amber
##                         lantern, wooden supply crates, berry/ingredient rack, stone firepit
##                         & wrought-iron tripod with bubbling cast-iron stew pot.
##   3. ActivePlayArea   : Y-sorted autonomous CampCreatureAI party actors (up to 6) with
##                         grounded elliptical shadows, 6-frame pixel flame AnimatedSprite2D,
##                         and physics-arcing Amber Toy.
##   4. ForegroundFraming: Silhouetted prehistoric fern fronds & mossy rocks in bottom corners.
##
## Lighting & VFX:
##   - CanvasModulate hooked into TimeOfDayManager / GameState.world_time_hours
##   - Dual PointLight2D (Firepit + Tent Lantern) with smooth radial GradientTexture2D &
##     FastNoiseLite flicker (enabled immediately on load to avoid shader-compile stutters)
##   - 3 lightweight GPUParticles2D emitters: Campfire Embers, Cauldron Steam, Ambient Fireflies.
##
## Interactive Loops & HUD (on separate CampHUDLayer so CanvasModulate never darkens UI):
##   - Autonomous party AI (IDLE_WARM, WANDER, NAP w/ Zzz, REACT_TOY, REACT_PET)
##   - Interactive 8-10s Paleo-Stew loop (Quick Ingredient Picker -> 3-tap Sweet-Spot Stirring
##     -> Named Paleo-Stew + 100% Heal + +20 Friendship + 15-min Overworld Buff in GameState)
##   - Dynamic synced header (<SPECIES> ♥ <FR>/255 ★LOYALTY) & sleek collapsible APEX RADAR pill.

signal camp_closed
signal bonding_action_performed(action_id: String, party_index: int, new_friendship: int)
signal friendship_evolution_triggered(party_index: int, from_species: String, to_species: String)
signal stew_cooked(stew_name: String, buff_id: String, quality: String)

enum StewPhase { NONE, PICK_INGREDIENTS, STIRRING, RESULT }

const MAX_FRIENDSHIP: int = 255
const HIGH_BOND_PERK_THRESHOLD: int = 200
const FRIENDSHIP_EVO_THRESHOLD: int = 220
const STEW_BUFF_DURATION_SEC: float = 900.0 # 15 real-time minutes
const ASSET_DIR: String = "res://assets/camp/"
const CUSTOM_ART_DIR: String = "res://assets/art/camp/"
const HD2D_BACKDROP_FILENAME: String = "campfire_hd2d_backdrop.png"
var _using_hd2d_backdrop: bool = false

const INDOOR_ZONE_KEYWORDS: PackedStringArray = [
	"interior", "house", "bedroom", "lab", "medbay", "med_bay", "dojo",
	"shop", "mart", "guild", "lounge", "hall", "tower_lobby", "citadel_hall",
]

const FRIENDSHIP_EVOLUTIONS: Dictionary = {
	"ambree": { "day": "primebreon", "night": "primebreon", "threshold": 220 },
	"riolu": { "day": "lucario", "night": "lucario", "threshold": 220 },
	"eevee": { "day": "espeon", "night": "umbreon", "threshold": 220 },
	"chansey": { "day": "blissey", "night": "blissey", "threshold": 220 },
	"togepi": { "day": "togetic", "night": "togetic", "threshold": 220 },
	"golbat": { "day": "crobat", "night": "crobat", "threshold": 220 },
	"budew": { "day": "roselia", "night": "roselia", "threshold": 220 },
}

const STEW_INGREDIENTS: Array[Dictionary] = [
	{ "id": "oran_sap_berry", "name": "Oran-Sap Berry", "short": "Oran-Sap", "buff": "exp_boost", "col": Color("#4CA8F0") },
	{ "id": "amber_sitrus_berry", "name": "Amber-Sitrus Berry", "short": "Amber-Sitrus", "buff": "exp_boost", "col": Color("#F2B838") },
	{ "id": "cinder_pecha_berry", "name": "Cinder-Pecha Berry", "short": "Cinder-Pecha", "buff": "rare_fossil_luck", "col": Color("#F06858") },
	{ "id": "frost_cheri_berry", "name": "Frost-Cheri Berry", "short": "Frost-Cheri", "buff": "apex_lure", "col": Color("#6CE6FF") },
	{ "id": "lum_amber_berry", "name": "Lum-Amber Berry", "short": "Lum-Amber", "buff": "apex_lure", "col": Color("#88F098") },
	{ "id": "swift_salac_berry", "name": "Swift-Salac Berry", "short": "Swift-Salac", "buff": "apex_lure", "col": Color("#D888FF") },
	{ "id": "sweet_amber_honey", "name": "Sweet Amber-Honey", "short": "Amber Honey", "buff": "exp_boost", "col": Color("#FFB840") },
	{ "id": "amber_nectar", "name": "Amber Nectar", "short": "Amber Nectar", "buff": "rare_fossil_luck", "col": Color("#FF9038") },
]

const STEW_BERRIES: PackedStringArray = [
	"oran_sap_berry", "amber_sitrus_berry", "cinder_pecha_berry",
	"frost_cheri_berry", "lum_amber_berry", "swift_salac_berry",
	"sweet_amber_honey", "amber_nectar", "oran_berry", "sitrus_berry", "lum_berry",
]

const STEW_RECIPES: Dictionary = {
	"exp_boost": {
		"stew_name": "Amber-Spiced Broth",
		"label": "EXP BOOST +25%",
		"multiplier": 1.25,
		"desc": "+25% Battle EXP for 15 min",
	},
	"rare_fossil_luck": {
		"stew_name": "Caldera Hearty Stew",
		"label": "FOSSIL LUCK +35%",
		"multiplier": 1.35,
		"desc": "+35% Rare Fossil & Relic Luck for 15 min",
	},
	"apex_lure": {
		"stew_name": "Cycad Apex Ragout",
		"label": "APEX LURE 2x",
		"multiplier": 2.0,
		"desc": "2x Rare & Apex Encounter Odds for 15 min",
	},
}

const CIRCLE_MASK_SHADER_CODE: String = """
shader_type canvas_item;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float dist = length(d);
	if (dist > 0.48) {
		discard;
	}
	vec4 tex = texture(TEXTURE, UV);
	COLOR = tex;
}
"""

@export var pixel_font: Font
var _title_font: Font = null

# --- World & Lighting Nodes (Layer 74) ---
var _tod_modulate: CanvasModulate = null
var _world_root: Node2D = null
var _far_bg: Node2D = null
var _sky_sprite: Sprite2D = null
var _stars_node: _TwinklingStarsNode = null
var _caldera_sprite: Sprite2D = null
var _magma_sprite: Sprite2D = null
var _trees_sprite: Sprite2D = null

var _midground: Node2D = null
var _clearing_sprite: Sprite2D = null
var _tent_sprite: Sprite2D = null
var _lantern_sprite: Sprite2D = null
var _crates_sprite: Sprite2D = null
var _berry_rack_sprite: Sprite2D = null
var _firepit_sprite: Sprite2D = null
var _tripod_sprite: Sprite2D = null

var _active_play_area: Node2D = null
var _flame_sprite: AnimatedSprite2D = null
var _party_actors: Array[CampCreatureAI] = []
var _tossed_toy_node: _TossedToyNode = null

var _lighting_vfx: Node2D = null
var _firepit_light: PointLight2D = null
var _lantern_light: PointLight2D = null
var _embers_fx: GPUParticles2D = null
var _steam_fx: GPUParticles2D = null
var _fireflies_fx: GPUParticles2D = null
var _hearts_fx_node: _CampHeartsFXNode = null

var _foreground: Node2D = null
var _fg_left_sprite: Sprite2D = null
var _fg_right_sprite: Sprite2D = null

# --- HUD Nodes (Separate CampHUDLayer on Layer 75, immune to CanvasModulate!) ---
var _hud_layer: CanvasLayer = null
var _hud_root: Control = null
var _tod_badge_lbl: Label = null
var _party_info_lbl: Label = null
var _bond_rank_lbl: Label = null
var _bond_meter_fill: ColorRect = null
var _status_lbl: Label = null
var _buff_pill: PanelContainer = null
var _buff_pill_lbl: Label = null

# Sleek Collapsible APEX RADAR Pill
var _radar_pill: PanelContainer = null
var _radar_expanded_box: HBoxContainer = null
var _radar_collapsed_btn: Button = null
var _radar_portrait: TextureRect = null
var _radar_sub_lbl: Label = null
var _radar_collapsed: bool = false
var _radar_was_collapsed_before_stir: bool = false
var _radar_auto_collapsed_for_stir: bool = false
var _showcase_apex_card: Dictionary = {}

# Interactive Paleo-Stew Overlay
var _stew_overlay: Control = null
var _stew_picker_panel: PanelContainer = null
var _stew_ing_grid: HBoxContainer = null
var _stew_preview_lbl: Label = null
var _stew_stir_panel: PanelContainer = null
var _stew_stir_bar: _StewStirBarCanvas = null
var _stew_stir_lbl: Label = null

# State & Noise
var _selected_party_idx: int = 0
var _tod_override: String = ""
var _noise: FastNoiseLite = FastNoiseLite.new()
var _unshaded_mat: CanvasItemMaterial = null
var _circle_mask_mat: ShaderMaterial = null
var _pixel_dot_tex: Texture2D = null
var _steam_puff_tex: Texture2D = null
var _amber_toy_tex: Texture2D = null
var _t: float = 0.0
var _fire_boost_t: float = 0.0
var _stew_steam_boost_t: float = 0.0

# Interactive Stew Mini-Loop State
var stew_phase: StewPhase = StewPhase.NONE
var _selected_ingredients: Array[String] = []
var _stir_count: int = 0
var _stir_sweet_hits: int = 0
var _stir_cursor: float = 0.5
var _stir_dir: float = 1.0
var _stir_feedback_t: float = 0.0
var _stir_feedback_text: String = ""


# ==============================================================================
# STATIC BOND & LOYALTY HELPERS (Preserved for ArenaBattler, EvolutionManager & QA)
# ==============================================================================

static func can_camp_in_zone(zone_id: String) -> bool:
	var z := zone_id.strip_edges().to_lower()
	if z.is_empty():
		return true
	for kw in INDOOR_ZONE_KEYWORDS:
		if z.find(kw) >= 0:
			return false
	return true


static func can_trigger_loyalty_endure(friendship_val: int, already_used: bool, is_battle_tower: bool) -> bool:
	if is_battle_tower or GameState.is_tower_run_active:
		return false
	if already_used:
		return false
	return friendship_val >= HIGH_BOND_PERK_THRESHOLD


static func get_loyalty_status_recovery_mult(friendship_val: int, is_battle_tower: bool) -> float:
	if is_battle_tower or GameState.is_tower_run_active:
		return 1.0
	if friendship_val >= HIGH_BOND_PERK_THRESHOLD:
		return 1.35
	return 1.0


static func check_party_friendship_evolution(party_index: int, auto_save: bool = false) -> Dictionary:
	if party_index < 0 or party_index >= GameState.party.size():
		return { "evolved": false, "reason": "invalid_index" }
	var mon: Dictionary = GameState.party[party_index]
	if bool(mon.get("is_egg", false)):
		return { "evolved": false, "reason": "is_egg" }
	if bool(mon.get("is_fused", false)) or bool(mon.get("is_triple_fused", false)):
		return { "evolved": false, "reason": "is_fused" }
	if GameState != null and GameState.has_everstone(party_index):
		return { "evolved": false, "reason": "everstone" }
	var sp_id: String = str(mon.get("species_id", "")).strip_edges().to_lower()
	if not FRIENDSHIP_EVOLUTIONS.has(sp_id):
		return { "evolved": false, "reason": "no_friendship_evo" }
	var rule: Dictionary = FRIENDSHIP_EVOLUTIONS[sp_id] as Dictionary
	var need: int = int(rule.get("threshold", FRIENDSHIP_EVO_THRESHOLD))
	var cur_fr: int = int(mon.get("friendship", 70))
	if cur_fr < need:
		return { "evolved": false, "reason": "friendship_too_low", "friendship": cur_fr, "need": need }

	var is_night: bool = (TimeOfDayManager != null and TimeOfDayManager.current_phase == "night")
	var target_sp: String = str(rule.get("night", rule.get("day", ""))) if is_night else str(rule.get("day", ""))
	if sp_id == AmbreeEvolutionDB.BASE_SPECIES_ID and AmbreeEvolutionDB.member_knows_move_of_type(mon, "fairy"):
		target_sp = "sylphbreon"
	if target_sp.is_empty():
		return { "evolved": false, "reason": "missing_target" }

	var old_meta: Dictionary = GameState.get_species_data(sp_id)
	var to_meta: Dictionary = GameState.get_species_data(target_sp)
	var old_name: String = str(mon.get("display_name", ""))
	var old_default: String = str(old_meta.get("display_name", sp_id)).strip_edges().to_lower()
	var is_default_name: bool = old_name.is_empty() or old_name.to_lower() == sp_id or old_name.to_lower() == old_default
	var kept_shiny: bool = bool(mon.get("is_shiny", false))
	mon["species_id"] = target_sp
	if not bool(mon.get("is_nicknamed", false)) and is_default_name:
		mon["display_name"] = str(to_meta.get("display_name", target_sp.capitalize()))
	if to_meta.get("types") is Array and not (to_meta["types"] as Array).is_empty():
		mon["types"] = (to_meta["types"] as Array).duplicate()
	if to_meta.get("base_stats") is Dictionary and not (to_meta["base_stats"] as Dictionary).is_empty():
		mon["base_stats"] = (to_meta["base_stats"] as Dictionary).duplicate(true)
	var resolved_ab: String = GameState.resolve_evolved_ability(mon, sp_id, target_sp)
	if not resolved_ab.is_empty():
		mon["ability"] = resolved_ab
		mon["ability_id"] = resolved_ab
	GameState._recalculate_member_stats(mon)
	mon["hp"] = int(mon.get("max_hp", mon.get("hp", 50)))
	GameState.mark_species_seen(target_sp, kept_shiny, false)
	GameState.mark_species_caught(target_sp, kept_shiny, false)
	var sig_m: String = str(EvolutionManager.EVOLUTION_SIGNATURE_MOVES.get(target_sp, ""))
	if sig_m.is_empty() and AmbreeEvolutionDB.is_ambree_evolution(target_sp):
		sig_m = AmbreeEvolutionDB.get_signature_move(target_sp)
	var new_moves_learned: Array[String] = []
	if not sig_m.is_empty():
		EvolutionManager._grant_evo_move(mon, sig_m, new_moves_learned)
	GameState.party_evolved.emit(party_index, sp_id, target_sp)
	GameState.party_changed.emit()
	if auto_save:
		GameState.save_game()
	return {
		"evolved": true,
		"party_index": party_index,
		"from_species": sp_id,
		"to_species": target_sp,
		"friendship": cur_fr,
		"new_moves": new_moves_learned,
	}


# ==============================================================================
# LIFECYCLE & SCENE ASSEMBLY
# ==============================================================================

func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 74
	process_mode = Node.PROCESS_MODE_ALWAYS
	if MesozoicUIStyle != null:
		MesozoicUIStyle.push_modal_overlay(self)
	if pixel_font == null:
		var base_f := HD2DMenuIcons.get_display_font()
		if base_f != null:
			var bf := FontVariation.new()
			bf.base_font = base_f
			bf.variation_embolden = 0.0
			bf.variation_opentype = { "wght": 520, "wdth": 100 }
			bf.spacing_glyph = 0
			bf.spacing_space = 1
			pixel_font = bf

			var tf := FontVariation.new()
			tf.base_font = base_f
			tf.variation_embolden = 0.0
			tf.variation_opentype = { "wght": 660, "wdth": 100 }
			tf.spacing_glyph = 0
			tf.spacing_space = 1
			_title_font = tf
		else:
			pixel_font = MesozoicUIStyle.get_pixel_font()
			_title_font = MesozoicUIStyle.get_title_font()
	else:
		_title_font = pixel_font

	_noise.seed = 4091
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 0.085

	_unshaded_mat = CanvasItemMaterial.new()
	_unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

	var csh := Shader.new()
	csh.code = CIRCLE_MASK_SHADER_CODE
	_circle_mask_mat = ShaderMaterial.new()
	_circle_mask_mat.shader = csh

	_build_particle_textures()
	_build_4layer_world()
	_build_lighting_and_particles()
	_spawn_party_actors()
	_build_hud_layer()
	_sync_outbreak_radar_from_world()
	_apply_time_of_day_atmosphere(true)
	_refresh_labels()
	_refresh_buff_pill()
	if AudioManager != null:
		AudioManager.bookmark_overworld_bgm()
		AudioManager.play_bgm("bgm_campfire", 0.55, false)
		AudioManager.play_ambient_loop("amb_fire_crackle", 0.65, -12.0)


func _process(delta: float) -> void:
	_t += delta
	_fire_boost_t = maxf(0.0, _fire_boost_t - delta)
	_stew_steam_boost_t = maxf(0.0, _stew_steam_boost_t - delta)
	_stir_feedback_t = maxf(0.0, _stir_feedback_t - delta)

	# 1. Smooth FastNoiseLite firepit & lantern flicker
	var tod_phase := get_effective_time_phase()
	var night_weight := _get_night_weight(tod_phase)
	var n1 := _noise.get_noise_1d(_t * 32.0)
	var n2 := _noise.get_noise_1d(_t * 21.0 + 47.3)
	var boost := 0.35 * clampf(_fire_boost_t / 0.45, 0.0, 1.0)

	if is_instance_valid(_firepit_light):
		var n_col := _noise.get_noise_1d(_t * 19.0 + 113.7)
		var base_e := lerpf(0.74, 1.48, night_weight) + boost
		_firepit_light.energy = maxf(0.30, base_e + n1 * 0.24)
		var base_sc := lerpf(2.05, 2.52, night_weight) + boost * 0.24
		_firepit_light.texture_scale = base_sc + n1 * 0.09
		var warmth_t := clampf(0.5 + n_col * 0.45 + boost * 0.35, 0.0, 1.0)
		_firepit_light.color = Color("#FF8E2B").lerp(Color("#FFC85E"), warmth_t)

	if is_instance_valid(_lantern_light):
		var l_base := lerpf(0.36, 0.95, night_weight)
		_lantern_light.energy = maxf(0.15, l_base + n2 * 0.10)
		_lantern_light.texture_scale = 0.88 + n2 * 0.04

	# Subtle magma vein breathing glow at dusk/night
	if is_instance_valid(_magma_sprite):
		var magma_a := clampf(night_weight * (0.72 + 0.26 * sin(_t * 2.1)), 0.0, 1.0)
		_magma_sprite.modulate = Color(1.0, 1.0, 1.0, magma_a)

	# Gently sway hanging lantern
	if is_instance_valid(_lantern_sprite):
		_lantern_sprite.rotation = sin(_t * 1.9) * 0.045

	# Boost cauldron steam rate while stirring or right after cooking
	if is_instance_valid(_steam_fx):
		_steam_fx.speed_scale = 1.65 if (stew_phase == StewPhase.STIRRING or _stew_steam_boost_t > 0.0) else 0.92

	# Tick stars & heart burst particles
	if is_instance_valid(_stars_node):
		_stars_node.tick(delta, night_weight)
	if is_instance_valid(_hearts_fx_node):
		_hearts_fx_node.tick(delta)

	# Tick interactive cauldron stirring bar
	if stew_phase == StewPhase.STIRRING:
		_stir_cursor += _stir_dir * delta * 1.18
		if _stir_cursor >= 1.0:
			_stir_cursor = 1.0
			_stir_dir = -1.0
		elif _stir_cursor <= 0.0:
			_stir_cursor = 0.0
			_stir_dir = 1.0
		if is_instance_valid(_stew_stir_bar):
			_stew_stir_bar.queue_redraw()


func _exit_tree() -> void:
	if MesozoicUIStyle != null:
		MesozoicUIStyle.pop_modal_overlay(self)


func _input(event: InputEvent) -> void:
	# Intercept ESC / ui_cancel / Joypad B BEFORE focused buttons or parent PauseMenu can swallow it!
	var is_esc := event.is_action_pressed("ui_cancel")
	if not is_esc and event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and not ek.echo and ek.keycode == KEY_ESCAPE:
			is_esc = true
	if not is_esc and event is InputEventJoypadButton:
		var ej := event as InputEventJoypadButton
		if ej.pressed and ej.button_index == JOY_BUTTON_B:
			is_esc = true
	if is_esc:
		var vp := get_viewport()
		if is_instance_valid(_active_radar_map_ui):
			return
		if vp != null:
			vp.set_input_as_handled()
		if stew_phase == StewPhase.PICK_INGREDIENTS or stew_phase == StewPhase.STIRRING:
			cancel_stew_loop()
		else:
			close_camp()
		return


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		if stew_phase == StewPhase.PICK_INGREDIENTS:
			if jb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				cancel_stew_loop()
				return
			elif jb.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				start_stew_stirring()
				return
		elif stew_phase == StewPhase.STIRRING:
			if jb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				cancel_stew_loop()
				return
			elif jb.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				tap_stew_stir()
				return
		match jb.button_index:
			JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				close_camp()
			JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				pet_creature(_get_selected_party_index())
			JOY_BUTTON_X:
				get_viewport().set_input_as_handled()
				toss_toy(_get_selected_party_index())
			JOY_BUTTON_Y:
				get_viewport().set_input_as_handled()
				open_stew_cooking_loop()
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				cycle_selected(-1)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				cycle_selected(1)
			JOY_BUTTON_BACK:
				if not _showcase_apex_card.is_empty():
					get_viewport().set_input_as_handled()
					open_radar_map_view()
		return

	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return

		# Interactive Stew Loop takes priority input while open
		if stew_phase == StewPhase.PICK_INGREDIENTS:
			if k.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				cancel_stew_loop()
				return
			elif k.keycode == KEY_SPACE or k.keycode == KEY_ENTER:
				get_viewport().set_input_as_handled()
				start_stew_stirring()
				return
		elif stew_phase == StewPhase.STIRRING:
			if k.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				cancel_stew_loop()
				return
			elif k.keycode == KEY_SPACE or k.keycode == KEY_ENTER:
				get_viewport().set_input_as_handled()
				tap_stew_stir()
				return

		if event.is_action_pressed("ui_cancel") or k.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_camp()
			return
		match k.keycode:
			KEY_1:
				get_viewport().set_input_as_handled()
				pet_creature(_get_selected_party_index())
			KEY_2:
				get_viewport().set_input_as_handled()
				toss_toy(_get_selected_party_index())
			KEY_3:
				get_viewport().set_input_as_handled()
				open_stew_cooking_loop()
			KEY_4:
				get_viewport().set_input_as_handled()
				rest_party()
			KEY_LEFT, KEY_A:
				get_viewport().set_input_as_handled()
				cycle_selected(-1)
			KEY_RIGHT, KEY_D:
				get_viewport().set_input_as_handled()
				cycle_selected(1)
			KEY_M:
				if not _showcase_apex_card.is_empty():
					get_viewport().set_input_as_handled()
					open_radar_map_view()


# ==============================================================================
# PUBLIC API: TIME-OF-DAY, RADAR PILL, SELECTION & BONDING ACTIONS
# ==============================================================================

func set_time_of_day_override(phase: String) -> void:
	_tod_override = phase.strip_edges().to_lower()
	_apply_time_of_day_atmosphere(true)


func get_effective_time_phase() -> String:
	if not _tod_override.is_empty():
		return _tod_override
	if TimeOfDayManager != null:
		var ph := str(TimeOfDayManager.current_phase).strip_edges().to_lower()
		if not ph.is_empty():
			return "morning" if ph == "dawn" else ph
	var h := float(GameState.world_time_hours) if GameState != null else 18.5
	if h >= 5.5 and h < 8.0:
		return "morning"
	elif h >= 8.0 and h < 17.5:
		return "day"
	elif h >= 17.5 and h < 20.0:
		return "dusk"
	return "night"


func set_showcase_apex_card(apex_encounter: Dictionary) -> void:
	_showcase_apex_card = apex_encounter.duplicate(true)
	_refresh_apex_radar_pill()


func toggle_radar_collapsed() -> void:
	_radar_collapsed = not _radar_collapsed
	if AudioManager != null:
		AudioManager.play_cue("sfx_pokenav_radar", false, -3.0)
	_refresh_apex_radar_pill()


var _active_radar_map_ui: Node = null


func open_radar_map_view() -> void:
	if not is_inside_tree() or is_instance_valid(_active_radar_map_ui):
		return
	var map_scene := load("res://ui/TownMapUI.tscn") as PackedScene
	if map_scene == null:
		return
	var map_ui := map_scene.instantiate()
	_active_radar_map_ui = map_ui
	map_ui.tree_exited.connect(func() -> void:
		if _active_radar_map_ui == map_ui:
			_active_radar_map_ui = null
	, CONNECT_ONE_SHOT)
	if map_ui is CanvasLayer:
		(map_ui as CanvasLayer).layer = 90
	get_tree().root.add_child(map_ui)
	if AudioManager != null:
		AudioManager.play_cue("sfx_pokenav_radar", false, -2.0)


func cycle_selected(dir: int) -> void:
	if _party_actors.is_empty():
		return
	_selected_party_idx = posmod(_selected_party_idx + dir, _party_actors.size())
	_sync_selected_actors()
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -4.0)
	_refresh_labels()


func _cycle_selected(dir: int) -> void:
	cycle_selected(dir)


func _get_selected_party_index() -> int:
	if _party_actors.is_empty():
		return 0
	var idx := clampi(_selected_party_idx, 0, _party_actors.size() - 1)
	return _party_actors[idx].party_index


func _select_actor_for_party_index(party_idx: int) -> CampCreatureAI:
	for i in range(_party_actors.size()):
		if _party_actors[i].party_index == party_idx:
			_selected_party_idx = i
			_sync_selected_actors()
			return _party_actors[i]
	return null


func _sync_selected_actors() -> void:
	for i in range(_party_actors.size()):
		if is_instance_valid(_party_actors[i]):
			_party_actors[i].set_selected(i == _selected_party_idx)


func close_camp() -> void:
	if AudioManager != null:
		AudioManager.stop_ambient_loop(0.45)
		if AudioManager.current_track_id == "bgm_campfire" or AudioManager.current_track_id == "bgm_cooking":
			AudioManager.resume_overworld_bgm("route_1", 0.55)
	camp_closed.emit()
	queue_free()


func pet_creature(party_idx: int = -1, auto_save: bool = false) -> Dictionary:
	var idx: int = party_idx if party_idx >= 0 else _get_selected_party_index()
	if idx < 0 or idx >= GameState.party.size():
		return { "ok": false, "reason": "invalid_party_index" }
	var mon: Dictionary = GameState.party[idx]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }

	var actor := _select_actor_for_party_index(idx)
	var sp_id: String = str(mon.get("species_id", "kindlony"))
	var m_name: String = str(mon.get("display_name", sp_id.capitalize()))
	var pet_cd: float = GameState.get_camp_bond_cooldown("pet", mon) if GameState != null else 0.0
	if AudioManager != null:
		AudioManager.play_cue("camp_pet_heart", true, -1.0)
		AudioManager.play_partner_cry(mon, 1.08)

	if is_instance_valid(actor):
		actor.refresh_from_gamestate()
		actor.react_pet()
	if is_instance_valid(_hearts_fx_node):
		var heart_pos := actor.get_heart_spawn_world_pos() if is_instance_valid(actor) else Vector2(192.0, 118.0)
		_hearts_fx_node.spawn_hearts(heart_pos, 2 if pet_cd > 0.0 else 4, Color("#FF6B9E"))

	if pet_cd > 0.0:
		var cur_fr: int = int(mon.get("friendship", 70))
		_set_status("%s is already happily beaming! Battle or explore before earning more Pet bond (%ds)." % [m_name, int(ceil(pet_cd))])
		_refresh_labels()
		return { "ok": false, "reason": "cooldown", "cooldown_sec": int(ceil(pet_cd)), "action": "pet", "party_index": idx, "friendship": cur_fr, "evolution": { "evolved": false } }

	var new_fr: int = GameState.add_creature_friendship(idx, 8, auto_save)
	if GameState != null:
		GameState.start_camp_bond_cooldown("pet", mon)

	var evo := check_party_friendship_evolution(idx, auto_save)
	if bool(evo.get("evolved", false)):
		_spawn_party_actors()
		_select_actor_for_party_index(idx)
		friendship_evolution_triggered.emit(idx, str(evo["from_species"]), str(evo["to_species"]))
		_set_status("HEART BOND! %s evolved into %s!" % [m_name, str(evo["to_species"]).capitalize()])
	else:
		var perk_txt := " ★LOYALTY ACTIVE!" if new_fr >= HIGH_BOND_PERK_THRESHOLD else ""
		_set_status("Petted %s! Friendship rose to %d/255.%s" % [m_name, new_fr, perk_txt])

	bonding_action_performed.emit("pet", idx, new_fr)
	_refresh_labels()
	return { "ok": true, "action": "pet", "party_index": idx, "friendship": new_fr, "evolution": evo }


func toss_toy(party_idx: int = -1, auto_save: bool = false) -> Dictionary:
	var idx: int = party_idx if party_idx >= 0 else _get_selected_party_index()
	if idx < 0 or idx >= GameState.party.size():
		return { "ok": false, "reason": "invalid_party_index" }
	var mon: Dictionary = GameState.party[idx]
	if bool(mon.get("is_egg", false)):
		return { "ok": false, "reason": "is_egg" }

	var actor := _select_actor_for_party_index(idx)
	var sp_id: String = str(mon.get("species_id", "kindlony"))
	var m_name: String = str(mon.get("display_name", sp_id.capitalize()))
	var toy_cd: float = GameState.get_camp_bond_cooldown("toy", mon) if GameState != null else 0.0

	var actor_pos := actor.position if is_instance_valid(actor) else Vector2(148.0, 154.0)
	var land_pos := CampCreatureAI._clamp_to_clearing(actor_pos + Vector2(24.0 if actor_pos.x < 192.0 else -24.0, 8.0))
	if is_instance_valid(_tossed_toy_node):
		_tossed_toy_node.launch(Vector2(192.0, 186.0), land_pos)
	if AudioManager != null:
		AudioManager.play_cue("sfx_toy_toss", true, -1.5)

	if is_instance_valid(actor):
		actor.refresh_from_gamestate()
		actor.react_toy(land_pos)
		# Optionally invite 1 awake nearby buddy to cheer from a respectful non-overlapping offset
		for other in _party_actors:
			if other != actor and is_instance_valid(other) and other.state != CampCreatureAI.State.NAP and other.position.distance_to(land_pos) < 105.0:
				var cheer_dir := 1.0 if other.position.x >= actor_pos.x else -1.0
				var cheer_target := CampCreatureAI._clamp_to_clearing(land_pos + Vector2(cheer_dir * 52.0, 5.0))
				other.react_toy(cheer_target)
				break

	if is_instance_valid(_hearts_fx_node):
		var toy_heart_pos := actor.get_heart_spawn_world_pos() if is_instance_valid(actor) else (land_pos + Vector2(0.0, -28.0))
		_hearts_fx_node.spawn_hearts(toy_heart_pos, 2 if toy_cd > 0.0 else 4, Color("#FFD25A"))

	if toy_cd > 0.0:
		var cur_fr: int = int(mon.get("friendship", 70))
		_set_status("%s already played fetch! Win battles or explore before earning more Toy bond (%ds)." % [m_name, int(ceil(toy_cd))])
		_refresh_labels()
		return { "ok": false, "reason": "cooldown", "cooldown_sec": int(ceil(toy_cd)), "action": "toss_toy", "party_index": idx, "friendship": cur_fr, "evolution": { "evolved": false } }

	var new_fr: int = GameState.add_creature_friendship(idx, 10, auto_save)
	if GameState != null:
		GameState.start_camp_bond_cooldown("toy", mon)

	var evo := check_party_friendship_evolution(idx, auto_save)
	if bool(evo.get("evolved", false)):
		_spawn_party_actors()
		_select_actor_for_party_index(idx)
		friendship_evolution_triggered.emit(idx, str(evo["from_species"]), str(evo["to_species"]))
		_set_status("PLAYTIME EVOLUTION! %s evolved into %s!" % [m_name, str(evo["to_species"]).capitalize()])
	else:
		_set_status("Tossed the Amber Toy! %s dashed over joyfully (+10 Friendship -> %d/255)." % [m_name, new_fr])

	bonding_action_performed.emit("toss_toy", idx, new_fr)
	_refresh_labels()
	return { "ok": true, "action": "toss_toy", "party_index": idx, "friendship": new_fr, "evolution": evo }


func rest_party(auto_save: bool = false) -> Dictionary:
	_clear_tossed_toy(0.14)
	var sel_idx := _get_selected_party_index()
	if GameState != null and GameState.camp_rest_cooldown_sec > 0.0:
		var rem_r := int(ceil(GameState.camp_rest_cooldown_sec))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
		_set_status("Your party already rested by the fire! Win battles or wait %ds (Med-Bays are always open!)." % rem_r)
		_refresh_labels()
		var cur_fr_r: int = int(GameState.party[sel_idx].get("friendship", 70)) if sel_idx < GameState.party.size() else 70
		return { "ok": false, "reason": "cooldown", "cooldown_sec": rem_r, "action": "rest", "friendship": cur_fr_r, "healed_all": false }

	if GameState != null:
		GameState.heal_full_party(false)
		GameState.add_party_friendship(5, auto_save)
		GameState.camp_rest_cooldown_sec = GameState.CAMP_REST_COOLDOWN_DURATION
	_fire_boost_t = 0.45
	if AudioManager != null:
		AudioManager.play_cue("camp_pet_heart", true, -1.0)
	for act in _party_actors:
		if is_instance_valid(act):
			act.refresh_from_gamestate()
			act.react_pet()
			if is_instance_valid(_hearts_fx_node):
				_hearts_fx_node.spawn_hearts(act.get_heart_spawn_world_pos(), 3, Color("#FFAA5C"))
	var new_fr: int = int(GameState.party[sel_idx].get("friendship", 70)) if (GameState != null and sel_idx < GameState.party.size()) else 70
	_set_status("Your party rested warmly by the fire! Full HP restored & +5 Bond to all!")
	bonding_action_performed.emit("rest", sel_idx, new_fr)
	_refresh_labels()
	return { "ok": true, "action": "rest", "friendship": new_fr, "healed_all": true }


static func get_bond_rank_level(friendship_val: int) -> int:
	if friendship_val >= 220:
		return 5
	if friendship_val >= 170:
		return 4
	if friendship_val >= 120:
		return 3
	if friendship_val >= 75:
		return 2
	return 1


# ==============================================================================
# INTERACTIVE PALEO-STEW LOOP (Picker -> 3-Tap Sweet-Spot Stir -> Dish + 15m Buff)
# ==============================================================================

func _clear_tossed_toy(fade_sec: float = 0.14) -> void:
	if is_instance_valid(_tossed_toy_node):
		_tossed_toy_node.dismiss(fade_sec)


func open_stew_cooking_loop() -> void:
	if stew_phase != StewPhase.NONE:
		return
	if GameState != null and GameState.camp_stew_cooldown_sec > 0.0:
		var rem_s := int(ceil(GameState.camp_stew_cooldown_sec))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
		_set_status("Your party is still full from their last Paleo-Stew! Win battles or wait %ds before cooking again." % rem_s)
		return
	_clear_tossed_toy(0.14)
	var focused_ctrl: Control = get_viewport().gui_get_focus_owner() if (is_inside_tree() and get_viewport() != null) else null
	if is_instance_valid(focused_ctrl):
		focused_ctrl.release_focus()
	stew_phase = StewPhase.PICK_INGREDIENTS
	_selected_ingredients.clear()
	_stir_count = 0
	_stir_sweet_hits = 0

	# Pre-select up to 2 available bag berries so the player can stir right away or customize!
	for ing in STEW_INGREDIENTS:
		var iid := str(ing["id"])
		if int(GameState.bag.get(iid, 0)) > 0:
			_selected_ingredients.append(iid)
			if _selected_ingredients.size() >= 2:
				break

	_rebuild_stew_picker_ui()
	if is_instance_valid(_stew_overlay):
		_stew_overlay.visible = true
	if is_instance_valid(_stew_picker_panel):
		_stew_picker_panel.visible = true
	if is_instance_valid(_stew_stir_panel):
		_stew_stir_panel.visible = false
	if AudioManager != null:
		AudioManager.play_bgm("bgm_cooking", 0.40, false)
	_set_status("Choose 2-3 ingredients for your Paleo-Stew (or cook with Wild Fern & Ember-Berry)!")


func toggle_stew_ingredient(item_id: String) -> void:
	if stew_phase != StewPhase.PICK_INGREDIENTS:
		return
	var idx := _selected_ingredients.find(item_id)
	if idx >= 0:
		_selected_ingredients.remove_at(idx)
	elif _selected_ingredients.size() < 3 and int(GameState.bag.get(item_id, 0)) > 0:
		_selected_ingredients.append(item_id)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.04, -3.5)
	_rebuild_stew_picker_ui()


func start_stew_stirring() -> void:
	if stew_phase != StewPhase.PICK_INGREDIENTS:
		return
	_clear_tossed_toy(0.0)
	stew_phase = StewPhase.STIRRING
	_stir_count = 0
	_stir_sweet_hits = 0
	_stir_cursor = 0.15
	_stir_dir = 1.0
	_stir_feedback_text = ""

	# Auto-collapse Apex Radar while stirring so the top-right sky band stays completely clear
	if not _radar_auto_collapsed_for_stir:
		_radar_was_collapsed_before_stir = _radar_collapsed
		_radar_auto_collapsed_for_stir = true
	if not _radar_collapsed:
		_radar_collapsed = true
		_refresh_apex_radar_pill()

	if is_instance_valid(_stew_picker_panel):
		_stew_picker_panel.visible = false
	if is_instance_valid(_stew_stir_panel):
		_stew_stir_panel.visible = true
	if is_instance_valid(_stew_stir_lbl):
		_stew_stir_lbl.text = "STIR 0 / 3  •  TAP [SPACE] OR CLICK IN GOLD ZONE!"
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	_set_status("Tap [SPACE] or click 3 times inside the glowing heat zone to stir the cauldron!")


func _restore_radar_after_stir() -> void:
	if not _radar_auto_collapsed_for_stir:
		return
	_radar_auto_collapsed_for_stir = false
	if _radar_collapsed != _radar_was_collapsed_before_stir:
		_radar_collapsed = _radar_was_collapsed_before_stir
		_refresh_apex_radar_pill()


func tap_stew_stir(force_sweet: bool = false) -> Dictionary:
	if stew_phase != StewPhase.STIRRING:
		return { "ok": false }
	var in_sweet := force_sweet or (_stir_cursor >= 0.36 and _stir_cursor <= 0.64)
	_stir_count += 1
	if in_sweet:
		_stir_sweet_hits += 1
		_fire_boost_t = 0.45
		_stir_feedback_text = "PERFECT STIR!"
		if AudioManager != null:
			AudioManager.play_cue("camp_stew_stir_perfect", true, -0.5)
			AudioManager.play_cue("sfx_curry_flame", true, -1.5)
		if is_instance_valid(_hearts_fx_node):
			_hearts_fx_node.spawn_hearts(Vector2(192.0, 124.0 if _using_hd2d_backdrop else 106.0), 3, Color("#FFD25A"))
	else:
		_stir_feedback_text = "GOOD STIR!"
		if AudioManager != null:
			AudioManager.play_cue("sfx_curry_stir", true, -3.5)
	_stir_feedback_t = 0.45

	if is_instance_valid(_stew_stir_lbl):
		_stew_stir_lbl.text = "STIR %d / 3  •  %s" % [_stir_count, _stir_feedback_text]
	if is_instance_valid(_stew_stir_bar):
		_stew_stir_bar.queue_redraw()

	if _stir_count >= 3:
		var res := _complete_stew_dish(_selected_ingredients.duplicate(), _stir_sweet_hits, false)
		return res
	return { "ok": true, "stir_count": _stir_count, "sweet_spot": in_sweet, "completed": false }


func cancel_stew_loop() -> void:
	stew_phase = StewPhase.NONE
	if is_instance_valid(_stew_overlay):
		_stew_overlay.visible = false
	_restore_radar_after_stir()
	if AudioManager != null and AudioManager.current_track_id == "bgm_cooking":
		AudioManager.play_bgm("bgm_campfire", 0.55, true)
	_set_status("Returned to the campfire. Warm embers crackle gently.")


## Direct backward-compatible entry point (also used by Phase 4.59 QA checks).
func cook_prehistoric_stew(auto_save: bool = false) -> Dictionary:
	var picks: Array[String] = []
	for ing in STEW_INGREDIENTS:
		var iid := str(ing["id"])
		if int(GameState.bag.get(iid, 0)) > 0:
			picks.append(iid)
			if picks.size() >= 2:
				break
	return _complete_stew_dish(picks, 3, auto_save)


func _resolve_stew_buff_id(ingredients: Array[String]) -> String:
	var counts := { "exp_boost": 0, "rare_fossil_luck": 0, "apex_lure": 0 }
	for iid in ingredients:
		for ing in STEW_INGREDIENTS:
			if str(ing["id"]) == iid:
				var bid := str(ing["buff"])
				counts[bid] = int(counts.get(bid, 0)) + 1
				break
	if int(counts["apex_lure"]) > 0:
		return "apex_lure"
	if int(counts["rare_fossil_luck"]) > 0:
		return "rare_fossil_luck"
	return "exp_boost"


func _complete_stew_dish(ingredients: Array[String], sweet_hits: int, auto_save: bool) -> Dictionary:
	stew_phase = StewPhase.NONE
	if is_instance_valid(_stew_overlay):
		_stew_overlay.visible = false
	_restore_radar_after_stir()

	if GameState != null and GameState.camp_stew_cooldown_sec > 0.0:
		var rem_sc := int(ceil(GameState.camp_stew_cooldown_sec))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
		_set_status("Your party is still full from their last Paleo-Stew! Win battles or wait %ds before cooking again." % rem_sc)
		return { "ok": false, "reason": "cooldown", "cooldown_sec": rem_sc, "action": "cook_stew", "healed_all": false }

	# Consume selected bag ingredients (real ingredients unlock 15-min EXP/Fossil/Apex Overworld Buffs!)
	var used_names: PackedStringArray = PackedStringArray()
	for iid in ingredients:
		if int(GameState.bag.get(iid, 0)) > 0:
			GameState.bag[iid] = maxi(0, int(GameState.bag[iid]) - 1)
			if int(GameState.bag[iid]) <= 0:
				GameState.bag.erase(iid)
			used_names.append(iid.replace("_", " ").capitalize())
	var used_real_ingredients: bool = not used_names.is_empty()
	var ing_label := ", ".join(used_names) if used_real_ingredients else "Wild Fern Broth (No Berries)"

	var buff_id := _resolve_stew_buff_id(ingredients) if used_real_ingredients else ""
	var recipe: Dictionary = STEW_RECIPES.get(buff_id, STEW_RECIPES["exp_boost"]) as Dictionary
	var stew_name := str(recipe["stew_name"]) if used_real_ingredients else "Campfire Wild Broth"
	var quality := "MASTERWORK" if (used_real_ingredients and sweet_hits >= 3) else ("HEARTY" if (used_real_ingredients and sweet_hits >= 2) else "HOMESTYLE")
	var fr_gain := (20 if sweet_hits >= 3 else 18) if used_real_ingredients else 18

	# Apply fullness cooldown so stew cannot be spammed back-to-back!
	if GameState != null:
		GameState.camp_stew_cooldown_sec = GameState.CAMP_STEW_COOLDOWN_DURATION
	# Heal HP & status, grant once-per-meal Friendship, and apply 15-min buff ONLY when real ingredients were used!
	GameState.heal_full_party(false)
	GameState.add_party_friendship(fr_gain, false)
	var buff_data: Dictionary = {}
	if used_real_ingredients:
		buff_data = GameState.apply_stew_buff(
			buff_id,
			stew_name,
			STEW_BUFF_DURATION_SEC,
			float(recipe["multiplier"]),
			str(recipe["label"]),
			false
		)
	_stew_steam_boost_t = 3.2
	_fire_boost_t = 0.55

	var actor_by_party_idx: Dictionary = {}
	for act in _party_actors:
		if is_instance_valid(act):
			actor_by_party_idx[int(act.party_index)] = act
	var evolutions: Array[Dictionary] = []
	for i in range(GameState.party.size()):
		var act_nd: CampCreatureAI = actor_by_party_idx.get(i, null) as CampCreatureAI
		if is_instance_valid(act_nd):
			act_nd.refresh_from_gamestate()
			act_nd.celebrate_stew()
			if is_instance_valid(_hearts_fx_node):
				_hearts_fx_node.spawn_hearts(act_nd.get_heart_spawn_world_pos(), 4, Color("#FF94B4"))
		var evo := check_party_friendship_evolution(i, false)
		if bool(evo.get("evolved", false)):
			evolutions.append(evo)
			friendship_evolution_triggered.emit(i, str(evo["from_species"]), str(evo["to_species"]))

	if not evolutions.is_empty():
		_spawn_party_actors()
	if auto_save:
		GameState.save_game()
	var camp_lead := GameState.get_first_non_egg_party_member(false) if GameState != null else {}
	if AudioManager != null:
		if AudioManager.current_track_id == "bgm_cooking":
			AudioManager.play_bgm("bgm_campfire", 0.55, true)
		AudioManager.play_cue("sfx_stew_fanfare", false, 0.0)
		if not camp_lead.is_empty():
			AudioManager.play_partner_cry(camp_lead, 1.08)

	if used_real_ingredients:
		_set_status("Served %s %s (%s)! Full HP & +%d Bond + 15m %s!" % [
			quality, stew_name, ing_label, fr_gain, str(recipe["label"])
		])
	else:
		_set_status("Served %s! Restored HP & +%d Bond — gather Berries/Honey for 15m Overworld Buffs!" % [
			stew_name, fr_gain
		])
	var lead_fr: int = int(camp_lead.get("friendship", 70)) if not camp_lead.is_empty() else 70
	stew_cooked.emit(stew_name, buff_id, quality)
	bonding_action_performed.emit("cook_stew", -1, lead_fr)
	_refresh_labels()
	_refresh_buff_pill()
	return {
		"ok": true,
		"action": "cook_stew",
		"stew_name": stew_name,
		"quality": quality,
		"ingredient": ing_label,
		"buff_id": buff_id,
		"buff": buff_data,
		"healed_all": true,
		"friendship_gain": fr_gain,
		"evolutions": evolutions,
	}


# ==============================================================================
# 4-LAYER HD-2D CAMPSITE WORLD & GODOT 4 LIGHTING / PARTICLES
# ==============================================================================

func _build_4layer_world() -> void:
	_tod_modulate = get_node_or_null("TimeOfDayModulate") as CanvasModulate
	if _tod_modulate == null:
		_tod_modulate = CanvasModulate.new()
		_tod_modulate.name = "TimeOfDayModulate"
		add_child(_tod_modulate)

	_world_root = get_node_or_null("WorldRoot") as Node2D
	if _world_root == null:
		_world_root = Node2D.new()
		_world_root.name = "WorldRoot"
		add_child(_world_root)
	_world_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# --- LAYER 1: FAR BACKGROUND ---
	_far_bg = _world_root.get_node_or_null("FarBackground") as Node2D
	if _far_bg == null:
		_far_bg = Node2D.new()
		_far_bg.name = "FarBackground"
		_world_root.add_child(_far_bg)
	_far_bg.z_index = -30

	_sky_sprite = _ensure_layer_sprite(_far_bg, "SkyBackdrop", "sky_backdrop.png", Vector2(0.0, 0.0), false, func() -> Texture2D: return _fallback_sky_tex())

	_stars_node = _TwinklingStarsNode.new()
	_stars_node.name = "StarsLayer"
	_stars_node.material = _unshaded_mat
	_far_bg.add_child(_stars_node)

	_caldera_sprite = _ensure_layer_sprite(_far_bg, "CalderaRidge", "caldera_ridge.png", Vector2(0.0, 32.0), false, func() -> Texture2D: return _fallback_caldera_tex())

	_magma_sprite = _ensure_layer_sprite(_far_bg, "MagmaVeins", "magma_veins.png", Vector2(0.0, 32.0), false, func() -> Texture2D: return _fallback_transparent_tex(16, 16))
	_magma_sprite.material = _unshaded_mat

	_trees_sprite = _ensure_layer_sprite(_far_bg, "DistantTrees", "distant_trees.png", Vector2(0.0, 56.0), false, func() -> Texture2D: return _fallback_transparent_tex(16, 16))

	# --- LAYER 2: MIDGROUND CAMPSITE ---
	_midground = _world_root.get_node_or_null("MidgroundCampsite") as Node2D
	if _midground == null:
		_midground = Node2D.new()
		_midground.name = "MidgroundCampsite"
		_world_root.add_child(_midground)
	_midground.z_index = -10

	_clearing_sprite = _ensure_layer_sprite(_midground, "ClearingGround", "clearing_ground.png", Vector2(0.0, 96.0), false, func() -> Texture2D: return _fallback_clearing_tex())
	_tent_sprite = _ensure_layer_sprite(_midground, "FieldTent", "field_tent.png", Vector2(10.0, 68.0), false, func() -> Texture2D: return _fallback_prop_tex(84, 56, Color("#B86838")))
	_lantern_sprite = _ensure_layer_sprite(_midground, "TentLantern", "tent_lantern.png", Vector2(98.0, 97.0), false, func() -> Texture2D: return _fallback_prop_tex(16, 24, Color("#FFB840")))
	_crates_sprite = _ensure_layer_sprite(_midground, "SupplyCrates", "supply_crates.png", Vector2(114.0, 94.0), false, func() -> Texture2D: return _fallback_prop_tex(44, 30, Color("#8A5A32")))
	_berry_rack_sprite = _ensure_layer_sprite(_midground, "BerryRack", "berry_rack.png", Vector2(298.0, 82.0), false, func() -> Texture2D: return _fallback_prop_tex(48, 44, Color("#7A5230")))
	_firepit_sprite = _ensure_layer_sprite(_midground, "FirepitBase", "firepit_base.png", Vector2(192.0, 148.0), true, func() -> Texture2D: return _fallback_prop_tex(48, 28, Color("#585864")))
	_tripod_sprite = _ensure_layer_sprite(_midground, "TripodAndCauldron", "tripod_cauldron.png", Vector2(192.0, 128.0), true, func() -> Texture2D: return _fallback_prop_tex(46, 46, Color("#363A44")))

	# --- LAYER 3: ACTIVE PLAY AREA (Y-SORTED!) ---
	_active_play_area = _world_root.get_node_or_null("ActivePlayArea") as Node2D
	if _active_play_area == null:
		_active_play_area = Node2D.new()
		_active_play_area.name = "ActivePlayArea"
		_world_root.add_child(_active_play_area)
	_active_play_area.y_sort_enabled = true
	_active_play_area.z_index = 0

	var old_flame := _active_play_area.get_node_or_null("CampfireFlame")
	if old_flame != null:
		old_flame.queue_free()
	_flame_sprite = _build_campfire_flame_sprite()
	_flame_sprite.position = Vector2(192.0, 145.0)
	_active_play_area.add_child(_flame_sprite)

	_amber_toy_tex = _load_camp_tex("amber_toy.png", func() -> Texture2D: return _fallback_toy_tex())
	_tossed_toy_node = _TossedToyNode.new()
	_tossed_toy_node.name = "TossedAmberToy"
	_tossed_toy_node.setup(_amber_toy_tex, _unshaded_mat)
	_active_play_area.add_child(_tossed_toy_node)

	# --- LAYER 4: FOREGROUND FRAMING (SILHOUETTED FERNS & MOSSY ROCKS) ---
	_foreground = _world_root.get_node_or_null("ForegroundFraming") as Node2D
	if _foreground == null:
		_foreground = Node2D.new()
		_foreground.name = "ForegroundFraming"
		_world_root.add_child(_foreground)
	_foreground.z_index = 25

	_fg_left_sprite = _ensure_layer_sprite(_foreground, "BottomLeftFerns", "fg_ferns_left.png", Vector2(0.0, 136.0), false, func() -> Texture2D: return _fallback_transparent_tex(16, 16))
	_fg_right_sprite = _ensure_layer_sprite(_foreground, "BottomRightFerns", "fg_ferns_right.png", Vector2(276.0, 136.0), false, func() -> Texture2D: return _fallback_transparent_tex(16, 16))

	# Unified Smooth HD-2D Volcanic Campsite Clearing Backdrop (replaces blocky procedural dithered sky/ground & props!)
	var hd2d_tex := _load_camp_tex(HD2D_BACKDROP_FILENAME, func() -> Texture2D: return null)
	_using_hd2d_backdrop = (hd2d_tex != null)
	if _using_hd2d_backdrop and is_instance_valid(_sky_sprite):
		_sky_sprite.texture = hd2d_tex
		_sky_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sky_sprite.centered = false
		_sky_sprite.position = Vector2.ZERO
		_sky_sprite.scale = Vector2(384.0 / maxf(1.0, float(hd2d_tex.get_width())), 240.0 / maxf(1.0, float(hd2d_tex.get_height())))
		# Hide legacy blocky procedural layers while keeping node tree intact for QA compatibility
		for legacy_spr in [
			_caldera_sprite, _magma_sprite, _trees_sprite, _clearing_sprite,
			_tent_sprite, _lantern_sprite, _crates_sprite, _berry_rack_sprite,
			_firepit_sprite, _tripod_sprite, _fg_left_sprite, _fg_right_sprite,
		]:
			if is_instance_valid(legacy_spr):
				legacy_spr.visible = false
		if is_instance_valid(_flame_sprite):
			_flame_sprite.position = Vector2(192.0, 173.0)
			_flame_sprite.scale = Vector2(0.72, 0.72)
			_flame_sprite.modulate = Color(1.0, 0.92, 0.78, 0.88)


func _build_lighting_and_particles() -> void:
	_lighting_vfx = _world_root.get_node_or_null("LightingAndVFX") as Node2D
	if _lighting_vfx == null:
		_lighting_vfx = Node2D.new()
		_lighting_vfx.name = "LightingAndVFX"
		_world_root.add_child(_lighting_vfx)
	_lighting_vfx.z_index = 10

	# Smooth radial GradientTexture2D for real warm firelight (NO concentric flat circles!)
	var light_tex := _build_radial_light_texture()

	# 1. Warm Amber Firepit PointLight2D (enabled immediately on load to avoid shader stutter!)
	_firepit_light = _lighting_vfx.get_node_or_null("FirepitLight") as PointLight2D
	if _firepit_light == null:
		_firepit_light = PointLight2D.new()
		_firepit_light.name = "FirepitLight"
		_lighting_vfx.add_child(_firepit_light)
	_firepit_light.position = Vector2(192.0, 170.0) if _using_hd2d_backdrop else Vector2(192.0, 146.0)
	_firepit_light.texture = light_tex
	_firepit_light.color = Color("#FFAE48")
	_firepit_light.energy = 1.15
	_firepit_light.texture_scale = 2.15
	_firepit_light.blend_mode = Light2D.BLEND_MODE_ADD
	_firepit_light.range_layer_min = layer
	_firepit_light.range_layer_max = layer
	_firepit_light.range_z_min = -1024
	_firepit_light.range_z_max = 1024
	_firepit_light.enabled = true

	# 2. Tent Hanging Lantern PointLight2D
	_lantern_light = _lighting_vfx.get_node_or_null("TentLanternLight") as PointLight2D
	if _lantern_light == null:
		_lantern_light = PointLight2D.new()
		_lantern_light.name = "TentLanternLight"
		_lighting_vfx.add_child(_lantern_light)
	_lantern_light.position = Vector2(109.0, 104.0) if _using_hd2d_backdrop else Vector2(108.0, 111.0)
	_lantern_light.texture = light_tex
	_lantern_light.color = Color("#FFB84C")
	_lantern_light.energy = 0.78
	_lantern_light.texture_scale = 0.88
	_lantern_light.blend_mode = Light2D.BLEND_MODE_ADD
	_lantern_light.range_layer_min = layer
	_lantern_light.range_layer_max = layer
	_lantern_light.range_z_min = -1024
	_lantern_light.range_z_max = 1024
	_lantern_light.enabled = true

	# --- 3 Lightweight GPUParticles2D Emitters (explicit ParticleProcessMaterial + visibility_rect) ---

	# 1. Campfire Embers
	_embers_fx = _lighting_vfx.get_node_or_null("CampfireEmbersFX") as GPUParticles2D
	if _embers_fx == null:
		_embers_fx = GPUParticles2D.new()
		_embers_fx.name = "CampfireEmbersFX"
		_lighting_vfx.add_child(_embers_fx)
	_embers_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_embers_fx.material = _unshaded_mat
	_embers_fx.position = Vector2(192.0, 165.0) if _using_hd2d_backdrop else Vector2(192.0, 140.0)
	_embers_fx.texture = _pixel_dot_tex
	_embers_fx.amount = 22
	_embers_fx.lifetime = 2.4
	_embers_fx.preprocess = 1.2
	_embers_fx.visibility_rect = Rect2(-180.0, -180.0, 360.0, 360.0)
	var em_mat := ParticleProcessMaterial.new()
	em_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	em_mat.emission_box_extents = Vector3(11.0, 3.0, 0.0)
	em_mat.direction = Vector3(0.0, -1.0, 0.0)
	em_mat.spread = 28.0
	em_mat.initial_velocity_min = 12.0
	em_mat.initial_velocity_max = 26.0
	em_mat.gravity = Vector3(0.0, -6.0, 0.0)
	em_mat.turbulence_enabled = true
	em_mat.turbulence_noise_strength = 4.5
	em_mat.turbulence_noise_scale = 2.0
	em_mat.scale_min = 0.75
	em_mat.scale_max = 1.35
	var em_grad := Gradient.new()
	em_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	em_grad.colors = PackedColorArray([
		Color(1.0, 0.94, 0.56, 1.0),
		Color(1.0, 0.56, 0.16, 0.90),
		Color(0.85, 0.24, 0.08, 0.0),
	])
	var em_gtex := GradientTexture1D.new()
	em_gtex.gradient = em_grad
	em_mat.color_ramp = em_gtex
	_embers_fx.process_material = em_mat
	_embers_fx.restart()

	# 2. Cauldron Steam
	_steam_fx = _lighting_vfx.get_node_or_null("CauldronSteamFX") as GPUParticles2D
	if _steam_fx == null:
		_steam_fx = GPUParticles2D.new()
		_steam_fx.name = "CauldronSteamFX"
		_lighting_vfx.add_child(_steam_fx)
	_steam_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_steam_fx.position = Vector2(192.0, 137.0) if _using_hd2d_backdrop else Vector2(192.0, 122.0)
	_steam_fx.texture = _steam_puff_tex
	_steam_fx.amount = 14
	_steam_fx.lifetime = 2.2
	_steam_fx.preprocess = 1.0
	_steam_fx.visibility_rect = Rect2(-180.0, -180.0, 360.0, 360.0)
	var st_mat := ParticleProcessMaterial.new()
	st_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	st_mat.emission_box_extents = Vector3(6.5, 1.5, 0.0)
	st_mat.direction = Vector3(0.0, -1.0, 0.0)
	st_mat.spread = 18.0
	st_mat.initial_velocity_min = 8.0
	st_mat.initial_velocity_max = 15.0
	st_mat.gravity = Vector3(0.0, -3.5, 0.0)
	st_mat.scale_min = 0.65
	st_mat.scale_max = 1.45
	var st_grad := Gradient.new()
	st_grad.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	st_grad.colors = PackedColorArray([
		Color(0.95, 0.94, 0.90, 0.0),
		Color(0.94, 0.93, 0.90, 0.36),
		Color(0.90, 0.90, 0.92, 0.0),
	])
	var st_gtex := GradientTexture1D.new()
	st_gtex.gradient = st_grad
	st_mat.color_ramp = st_gtex
	_steam_fx.process_material = st_mat
	_steam_fx.restart()

	# 3. Ambient Fireflies (floating near treeline at dusk/night)
	_fireflies_fx = _lighting_vfx.get_node_or_null("AmbientFirefliesFX") as GPUParticles2D
	if _fireflies_fx == null:
		_fireflies_fx = GPUParticles2D.new()
		_fireflies_fx.name = "AmbientFirefliesFX"
		_lighting_vfx.add_child(_fireflies_fx)
	_fireflies_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fireflies_fx.material = _unshaded_mat
	_fireflies_fx.position = Vector2(192.0, 108.0)
	_fireflies_fx.texture = _pixel_dot_tex
	_fireflies_fx.amount = 18
	_fireflies_fx.lifetime = 4.6
	_fireflies_fx.preprocess = 2.0
	_fireflies_fx.visibility_rect = Rect2(-220.0, -140.0, 440.0, 280.0)
	var ff_mat := ParticleProcessMaterial.new()
	ff_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ff_mat.emission_box_extents = Vector3(172.0, 34.0, 0.0)
	ff_mat.direction = Vector3(0.0, -1.0, 0.0)
	ff_mat.spread = 180.0
	ff_mat.initial_velocity_min = 2.0
	ff_mat.initial_velocity_max = 7.0
	ff_mat.gravity = Vector3.ZERO
	ff_mat.turbulence_enabled = true
	ff_mat.turbulence_noise_strength = 3.0
	ff_mat.turbulence_noise_scale = 2.4
	ff_mat.scale_min = 0.85
	ff_mat.scale_max = 1.45
	var ff_grad := Gradient.new()
	ff_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	ff_grad.colors = PackedColorArray([
		Color(1.0, 0.84, 0.36, 0.0),
		Color(1.0, 0.88, 0.44, 0.92),
		Color(1.0, 0.72, 0.24, 0.78),
		Color(1.0, 0.68, 0.20, 0.0),
	])
	var ff_gtex := GradientTexture1D.new()
	ff_gtex.gradient = ff_grad
	ff_mat.color_ramp = ff_gtex
	_fireflies_fx.process_material = ff_mat
	_fireflies_fx.restart()

	# Transient Floating Pixel Hearts Overlay Host
	_hearts_fx_node = _CampHeartsFXNode.new()
	_hearts_fx_node.name = "HeartsBurstHost"
	_hearts_fx_node.material = _unshaded_mat
	_lighting_vfx.add_child(_hearts_fx_node)


func _build_campfire_flame_sprite() -> AnimatedSprite2D:
	var spr := AnimatedSprite2D.new()
	spr.name = "CampfireFlame"
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.material = _unshaded_mat
	spr.offset = Vector2(0.0, -8.0)

	var frames := SpriteFrames.new()
	frames.add_animation("burn")
	frames.set_animation_speed("burn", 10.0)
	frames.set_animation_loop("burn", true)

	var sheet: Texture2D = _load_camp_tex("flame_sheet.png", func() -> Texture2D: return _fallback_flame_sheet_tex())
	var frame_w := int(sheet.get_width() / 6)
	var frame_h := sheet.get_height()
	for i in range(6):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(float(i * frame_w), 0.0, float(frame_w), float(frame_h))
		frames.add_frame("burn", at)

	spr.sprite_frames = frames
	spr.play("burn")
	return spr


func _spawn_party_actors() -> void:
	for a in _party_actors:
		if is_instance_valid(a):
			a.queue_free()
	_party_actors.clear()

	if not is_instance_valid(_active_play_area):
		return

	var slots: Array[Vector2] = [
		Vector2(96.0, 158.0),
		Vector2(134.0, 140.0),
		Vector2(248.0, 140.0),
		Vector2(306.0, 160.0),
		Vector2(134.0, 174.0),
		Vector2(254.0, 174.0),
	]
	if _using_hd2d_backdrop:
		slots = [
			Vector2(88.0, 174.0),
			Vector2(128.0, 160.0),
			Vector2(254.0, 162.0),
			Vector2(308.0, 174.0),
			Vector2(138.0, 182.0),
			Vector2(248.0, 182.0),
		]
	for i in range(mini(6, GameState.party.size())):
		var mon: Dictionary = GameState.party[i]
		if bool(mon.get("is_egg", false)):
			continue
		var ai := CampCreatureAI.new()
		ai.name = "CampCreature_%d" % i
		ai.setup(i, mon, slots[_party_actors.size() % slots.size()], i * 31)
		ai.toy_reached.connect(func(actor: CampCreatureAI) -> void:
			if is_instance_valid(_hearts_fx_node):
				_hearts_fx_node.spawn_hearts(actor.get_heart_spawn_world_pos(), 3, Color("#FFD25A"))
			if AudioManager != null:
				if actor.party_index >= 0 and actor.party_index < GameState.party.size():
					AudioManager.play_partner_cry(GameState.party[actor.party_index], 1.08)
				else:
					AudioManager.play_partner_cry(actor.species_id, 1.08)
		)
		_active_play_area.add_child(ai)
		_party_actors.append(ai)

	if _selected_party_idx >= _party_actors.size():
		_selected_party_idx = 0
	_sync_selected_actors()


func _apply_time_of_day_atmosphere(update_badge: bool = false) -> void:
	var ph := get_effective_time_phase()
	var mod_col := Color(0.76, 0.62, 0.58)
	var sky_tint := Color(1.0, 1.0, 1.0)
	match ph:
		"morning", "dawn":
			mod_col = Color(0.96, 0.88, 0.80)
			sky_tint = Color(1.08, 0.96, 0.88)
		"day":
			mod_col = Color(0.98, 0.98, 0.95)
			sky_tint = Color(0.76, 0.96, 1.15)
		"dusk":
			mod_col = Color(0.88, 0.80, 0.78) if _using_hd2d_backdrop else Color(0.78, 0.64, 0.60)
			sky_tint = Color(1.0, 0.98, 0.96) if _using_hd2d_backdrop else Color(1.0, 0.96, 0.92)
		"night":
			mod_col = Color(0.48, 0.54, 0.74)
			sky_tint = Color(0.55, 0.60, 0.88)

	if is_instance_valid(_tod_modulate):
		_tod_modulate.color = mod_col
	if is_instance_valid(_sky_sprite):
		_sky_sprite.modulate = sky_tint
	if is_instance_valid(_fireflies_fx):
		var show_ff := (ph == "dusk" or ph == "night")
		_fireflies_fx.visible = show_ff
		_fireflies_fx.emitting = show_ff
	if update_badge and is_instance_valid(_tod_badge_lbl):
		_tod_badge_lbl.text = ph.to_upper()


static func _get_night_weight(ph: String) -> float:
	match ph:
		"night":
			return 1.0
		"dusk":
			return 0.72
		"morning", "dawn":
			return 0.30
		_:
			return 0.08


# ==============================================================================
# SEPARATE CRISP HUD LAYER (Layer 75 — Unaffected by CanvasModulate!)
# ==============================================================================

func _build_hud_layer() -> void:
	_hud_layer = get_node_or_null("CampHUDLayer") as CanvasLayer
	if _hud_layer == null:
		_hud_layer = CanvasLayer.new()
		_hud_layer.name = "CampHUDLayer"
		add_child(_hud_layer)
	_hud_layer.layer = layer + 1

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud_root)

	# --- 1. TOP HEADER BAR (Carved Aged-Bronze 9-Slice) ---
	var top_bar := PanelContainer.new()
	top_bar.name = "TopHeaderBar"
	top_bar.position = Vector2(6.0, 5.0)
	top_bar.size = Vector2(372.0, 23.0)
	top_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 8.0, 3.0, 8.0, 3.0))
	_hud_root.add_child(top_bar)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 5)
	top_bar.add_child(top_hb)

	var title_lbl := Label.new()
	title_lbl.text = "KINDLE CAMPFIRE"
	_style_label(title_lbl, 7, HD2DMenuIcons.COL_AMBER_FOCUS, true)
	top_hb.add_child(title_lbl)

	_tod_badge_lbl = Label.new()
	_tod_badge_lbl.text = "DUSK"
	_style_label(_tod_badge_lbl, 6, Color("#B8C4DA"))
	top_hb.add_child(_tod_badge_lbl)

	# Notched Bond Level Meter Pill (inline carved-basalt track + amber-rose fill + rank label)
	var bond_pill := PanelContainer.new()
	bond_pill.name = "BondLevelMeterPill"
	bond_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bond_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bond_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	top_hb.add_child(bond_pill)

	var bond_hb := HBoxContainer.new()
	bond_hb.add_theme_constant_override("separation", 4)
	bond_pill.add_child(bond_hb)

	_party_info_lbl = Label.new()
	_party_info_lbl.name = "PartyLoyaltyLabel"
	_party_info_lbl.text = ""
	_party_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_info_lbl.clip_text = true
	_style_label(_party_info_lbl, 6, Color("#FFE7B8"), true)
	bond_hb.add_child(_party_info_lbl)

	_bond_rank_lbl = Label.new()
	_bond_rank_lbl.name = "BondRankLabel"
	_bond_rank_lbl.text = "BOND LV.3"
	_style_label(_bond_rank_lbl, 5, Color("#FF94B4"), true)
	bond_hb.add_child(_bond_rank_lbl)

	var meter_bg := ColorRect.new()
	meter_bg.name = "BondMeterTrack"
	meter_bg.custom_minimum_size = Vector2(34.0, 5.0)
	meter_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter_bg.color = Color("#121319")
	bond_hb.add_child(meter_bg)

	_bond_meter_fill = ColorRect.new()
	_bond_meter_fill.name = "BondMeterFill"
	_bond_meter_fill.position = Vector2(1.0, 1.0)
	_bond_meter_fill.size = Vector2(16.0, 3.0)
	_bond_meter_fill.color = Color("#FF7CA8")
	meter_bg.add_child(_bond_meter_fill)

	# --- 2. ACTIVE STEW BUFF PILL (top-left below header, visible when 15m buff active) ---
	_buff_pill = PanelContainer.new()
	_buff_pill.name = "ActiveBuffBadge"
	_buff_pill.position = Vector2(8.0, 31.0)
	_buff_pill.visible = false
	_buff_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_buff_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	_hud_root.add_child(_buff_pill)

	_buff_pill_lbl = Label.new()
	_style_label(_buff_pill_lbl, 6, Color("#B4FFD0"))
	_buff_pill.add_child(_buff_pill_lbl)

	# --- 3. SLEEK COLLAPSIBLE APEX RADAR PILL BADGE (top-right below header, zero tree obstruction!) ---
	_radar_pill = PanelContainer.new()
	_radar_pill.name = "ApexRadarPill"
	_radar_pill.position = Vector2(216.0, 31.0)
	_radar_pill.visible = false
	_radar_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_radar_pill.mouse_entered.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_cue("sfx_radar_alert", false, -4.5)
	)
	_radar_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 3.0, 6.0, 3.0))
	_hud_root.add_child(_radar_pill)

	var r_wrap := HBoxContainer.new()
	r_wrap.add_theme_constant_override("separation", 4)
	_radar_pill.add_child(r_wrap)

	_radar_expanded_box = HBoxContainer.new()
	_radar_expanded_box.add_theme_constant_override("separation", 4)
	r_wrap.add_child(_radar_expanded_box)

	# Riveted Amber-Bronze Apex Portrait Bezel (22x22)
	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(22.0, 22.0)
	port_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	port_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 2.0, 2.0, 2.0, 2.0))
	_radar_expanded_box.add_child(port_frame)

	_radar_portrait = TextureRect.new()
	_radar_portrait.custom_minimum_size = Vector2(18.0, 18.0)
	_radar_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_radar_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_radar_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_radar_portrait.material = _circle_mask_mat
	port_frame.add_child(_radar_portrait)

	var r_txt_vb := VBoxContainer.new()
	r_txt_vb.add_theme_constant_override("separation", 1)
	_radar_expanded_box.add_child(r_txt_vb)

	var r_hdr := Label.new()
	r_hdr.text = "● APEX RADAR"
	_style_label(r_hdr, 6, Color("#FF6658"), true)
	r_txt_vb.add_child(r_hdr)

	_radar_sub_lbl = Label.new()
	_radar_sub_lbl.text = "LV.29 OUTBREAK 4x"
	_style_label(_radar_sub_lbl, 6, Color("#FFE47A"))
	r_txt_vb.add_child(_radar_sub_lbl)

	var r_view_btn := Button.new()
	r_view_btn.name = "ApexRadarViewBtn"
	r_view_btn.text = "[M] VIEW"
	r_view_btn.add_theme_font_override("font", _title_font if _title_font != null else pixel_font)
	r_view_btn.add_theme_font_size_override("font_size", 6)
	_apply_cmd_btn_style(r_view_btn, false, false)
	r_view_btn.pressed.connect(open_radar_map_view)
	_radar_expanded_box.add_child(r_view_btn)

	_radar_collapsed_btn = Button.new()
	_radar_collapsed_btn.name = "ApexRadarCollapseBtn"
	_radar_collapsed_btn.text = "−"
	_radar_collapsed_btn.custom_minimum_size = Vector2(14.0, 16.0)
	_radar_collapsed_btn.add_theme_font_override("font", _title_font if _title_font != null else pixel_font)
	_radar_collapsed_btn.add_theme_font_size_override("font_size", 6)
	_apply_cmd_btn_style(_radar_collapsed_btn, false, false)
	_radar_collapsed_btn.pressed.connect(toggle_radar_collapsed)
	r_wrap.add_child(_radar_collapsed_btn)

	# --- 4. INTERACTIVE PALEO-STEW OVERLAY (Picker + Stirring Rhythm Bar) ---
	_build_stew_overlay_ui()

	# --- 5. BOTTOM COMMAND DECK (Carved Aged-Bronze & Dark-Basalt 9-Slice) ---
	var deck := PanelContainer.new()
	deck.name = "BottomCommandDeck"
	deck.position = Vector2(6.0, 190.0)
	deck.size = Vector2(372.0, 45.0)
	deck.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	deck.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 6.0, 9.0, 6.0))
	_hud_root.add_child(deck)

	var deck_vb := VBoxContainer.new()
	deck_vb.add_theme_constant_override("separation", 3)
	deck.add_child(deck_vb)

	_status_lbl = Label.new()
	_status_lbl.text = "Warm embers crackle! Pet your partners, toss an Amber Toy, cook Stew, or Rest."
	_style_label(_status_lbl, 6, HD2DMenuIcons.COL_IVORY)
	deck_vb.add_child(_status_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 3)
	deck_vb.add_child(btn_row)

	var specs: Array[Dictionary] = [
		{ "label": "[1] PET", "cb": func() -> void: pet_creature(_get_selected_party_index()), "active": true, "crimson": false },
		{ "label": "[2] PLAY", "cb": func() -> void: toss_toy(_get_selected_party_index()), "active": false, "crimson": false },
		{ "label": "[3] STEW", "cb": Callable(self, "open_stew_cooking_loop"), "active": false, "crimson": false },
		{ "label": "[4] REST", "cb": Callable(self, "rest_party"), "active": false, "crimson": false },
		{ "label": "[</>] NEXT", "cb": func() -> void: cycle_selected(1), "active": false, "crimson": false },
		{ "label": "[ESC] PACK", "cb": Callable(self, "close_camp"), "active": false, "crimson": true },
	]
	for sp in specs:
		var b := Button.new()
		b.text = str(sp["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.add_theme_font_override("font", _title_font if _title_font != null else pixel_font)
		b.add_theme_font_size_override("font_size", 5)
		_apply_cmd_btn_style(b, bool(sp["active"]), bool(sp["crimson"]))
		b.pressed.connect(sp["cb"] as Callable)
		btn_row.add_child(b)


func _build_stew_overlay_ui() -> void:
	_stew_overlay = Control.new()
	_stew_overlay.name = "StewOverlayRoot"
	_stew_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stew_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stew_overlay.visible = false
	_hud_root.add_child(_stew_overlay)

	# Stage 1: Compact Quick Ingredient Picker (Carved Aged-Bronze 9-Slice)
	_stew_picker_panel = PanelContainer.new()
	_stew_picker_panel.name = "StewIngredientPicker"
	_stew_picker_panel.position = Vector2(36.0, 56.0)
	_stew_picker_panel.size = Vector2(312.0, 122.0)
	_stew_picker_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stew_picker_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	_stew_overlay.add_child(_stew_picker_panel)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 4)
	_stew_picker_panel.add_child(pvb)

	var p_hdr := Label.new()
	p_hdr.text = "PALEO-STEW CAULDRON  •  SELECT 2-3 INGREDIENTS"
	p_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(p_hdr, 7, Color("#FFD278"), true)
	pvb.add_child(p_hdr)

	_stew_ing_grid = HBoxContainer.new()
	_stew_ing_grid.add_theme_constant_override("separation", 4)
	_stew_ing_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pvb.add_child(_stew_ing_grid)

	_stew_preview_lbl = Label.new()
	_stew_preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_stew_preview_lbl, 6, Color("#8CF0B8"))
	pvb.add_child(_stew_preview_lbl)

	var p_btns := HBoxContainer.new()
	p_btns.add_theme_constant_override("separation", 6)
	pvb.add_child(p_btns)

	var cook_go := Button.new()
	cook_go.name = "StartStirringBtn"
	cook_go.text = "[SPACE] START STIRRING"
	cook_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cook_go.add_theme_font_override("font", _title_font if _title_font != null else pixel_font)
	cook_go.add_theme_font_size_override("font_size", 6)
	_apply_cmd_btn_style(cook_go, true, false)
	cook_go.pressed.connect(start_stew_stirring)
	p_btns.add_child(cook_go)

	var cook_cancel := Button.new()
	cook_cancel.text = "[ESC] CANCEL"
	cook_cancel.add_theme_font_override("font", _title_font if _title_font != null else pixel_font)
	cook_cancel.add_theme_font_size_override("font_size", 6)
	_apply_cmd_btn_style(cook_cancel, false, true)
	cook_cancel.pressed.connect(cancel_stew_loop)
	p_btns.add_child(cook_cancel)

	# Stage 2: Rhythmic Cauldron Stirring Bar (tucked cleanly into the dusk sky band above ridge/tent/creatures!)
	_stew_stir_panel = PanelContainer.new()
	_stew_stir_panel.name = "StewStirPanel"
	_stew_stir_panel.position = Vector2(114.0, 33.0)
	_stew_stir_panel.size = Vector2(194.0, 32.0)
	_stew_stir_panel.visible = false
	_stew_stir_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stew_stir_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 8.0, 4.0, 8.0, 4.0))
	_stew_overlay.add_child(_stew_stir_panel)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 2)
	_stew_stir_panel.add_child(svb)

	_stew_stir_lbl = Label.new()
	_stew_stir_lbl.text = "STIR 0 / 3  •  TAP [SPACE] IN GOLD ZONE!"
	_stew_stir_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_stew_stir_lbl, 6, Color("#FFE7B8"), true)
	svb.add_child(_stew_stir_lbl)

	_stew_stir_bar = _StewStirBarCanvas.new()
	_stew_stir_bar.owner_camp = self
	_stew_stir_bar.custom_minimum_size = Vector2(168.0, 13.0)
	svb.add_child(_stew_stir_bar)


func _rebuild_stew_picker_ui() -> void:
	if not is_instance_valid(_stew_ing_grid):
		return
	for ch in _stew_ing_grid.get_children():
		ch.queue_free()

	var avail_any := false
	for ing in STEW_INGREDIENTS:
		var iid := str(ing["id"])
		var qty := int(GameState.bag.get(iid, 0))
		if qty <= 0:
			continue
		avail_any = true
		var is_sel := _selected_ingredients.has(iid)
		var b := Button.new()
		b.text = "%s\nx%d" % [str(ing["short"]), qty]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", pixel_font)
		b.add_theme_font_size_override("font_size", 6)
		_apply_cmd_btn_style(b, is_sel, false)
		b.pressed.connect(func() -> void: toggle_stew_ingredient(iid))
		_stew_ing_grid.add_child(b)
		if _stew_ing_grid.get_child_count() >= 5:
			break

	if not avail_any:
		var def_lbl := Label.new()
		def_lbl.text = "Bag has no berries — brewing Wild Fern & Ember-Berry Base!"
		def_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		def_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		def_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_label(def_lbl, 5, Color("#E4D8BC"))
		_stew_ing_grid.add_child(def_lbl)

	if is_instance_valid(_stew_preview_lbl):
		if _selected_ingredients.is_empty():
			_stew_preview_lbl.text = "RECIPE: CAMPFIRE WILD BROTH  ->  100%% HP +18 BOND (No Ingredients — No Buff)"
		else:
			var bid := _resolve_stew_buff_id(_selected_ingredients)
			var rec: Dictionary = STEW_RECIPES[bid] as Dictionary
			_stew_preview_lbl.text = "RECIPE: %s  ->  100%% HP +20 BOND + 15m %s" % [
				str(rec["stew_name"]).to_upper(), str(rec["label"])
			]


func _sync_outbreak_radar_from_world() -> void:
	if not _showcase_apex_card.is_empty():
		_refresh_apex_radar_pill()
		return
	var ob: Dictionary = MassOutbreakManager.get_active_outbreak()
	if not ob.is_empty():
		_showcase_apex_card = {
			"species_id": str(ob.get("species_id", "pyrodon")),
			"level": int(ob.get("level", 29)),
			"zone_id": str(ob.get("zone_id", "route_1")),
		}
	_refresh_apex_radar_pill()


func _refresh_apex_radar_pill() -> void:
	if not is_instance_valid(_radar_pill):
		return
	if _showcase_apex_card.is_empty():
		_radar_pill.visible = false
		return
	_radar_pill.visible = true
	var sp := str(_showcase_apex_card.get("species_id", "pyrodon")).strip_edges().to_lower()
	var lv := int(_showcase_apex_card.get("level", 29))
	if is_instance_valid(_radar_portrait):
		var tex := BW2SpriteAtlas.get_species_texture(sp)
		if tex == null:
			tex = FusionSpriteBuilder._resolve_base_texture(sp)
		_radar_portrait.texture = tex
	if is_instance_valid(_radar_sub_lbl):
		_radar_sub_lbl.text = "LV.%d OUTBREAK 4x" % lv

	if is_instance_valid(_radar_expanded_box):
		_radar_expanded_box.visible = not _radar_collapsed
	if is_instance_valid(_radar_collapsed_btn):
		_radar_collapsed_btn.text = "● APEX +" if _radar_collapsed else "−"
		_radar_collapsed_btn.custom_minimum_size = Vector2(44.0, 12.0) if _radar_collapsed else Vector2(14.0, 16.0)
	# Keep pill right-aligned cleanly below top header
	_radar_pill.reset_size()
	var pill_w := _radar_pill.get_combined_minimum_size().x
	_radar_pill.position = Vector2(376.0 - pill_w, 31.0)


func _refresh_labels() -> void:
	if not is_instance_valid(_party_info_lbl):
		return
	if _party_actors.is_empty():
		_party_info_lbl.text = "NO ACTIVE PARTNERS"
		if is_instance_valid(_bond_rank_lbl):
			_bond_rank_lbl.text = "BOND LV.1"
		if is_instance_valid(_bond_meter_fill):
			_bond_meter_fill.size.x = 4.0
		return
	var act: CampCreatureAI = _party_actors[clampi(_selected_party_idx, 0, _party_actors.size() - 1)]
	act.refresh_from_gamestate()
	var p_idx: int = act.party_index
	var fr: int = int(GameState.party[p_idx].get("friendship", 70)) if p_idx < GameState.party.size() else 70
	var bond_lv := get_bond_rank_level(fr)
	var loyalty_str := " ★" if fr >= HIGH_BOND_PERK_THRESHOLD else ""
	_party_info_lbl.text = "%s ♥ %d/255%s" % [act.display_name.to_upper(), fr, loyalty_str]
	if is_instance_valid(_bond_rank_lbl):
		_bond_rank_lbl.text = "BOND LV.%d" % bond_lv
		_bond_rank_lbl.add_theme_color_override("font_color", Color("#FFD66B") if bond_lv >= 5 else Color("#FF94B4"))
	if is_instance_valid(_bond_meter_fill):
		var frac := clampf(float(fr) / float(MAX_FRIENDSHIP), 0.0, 1.0)
		_bond_meter_fill.size.x = maxf(2.0, roundf(32.0 * frac))
		_bond_meter_fill.color = Color("#FFD66B") if fr >= HIGH_BOND_PERK_THRESHOLD else Color("#FF7CA8")


func _refresh_buff_pill() -> void:
	if not is_instance_valid(_buff_pill) or not is_instance_valid(_buff_pill_lbl):
		return
	var buff := GameState.get_active_stew_buff() if GameState != null else {}
	if buff.is_empty():
		_buff_pill.visible = false
		return
	var mins := maxi(1, int(ceilf(float(buff.get("remaining_sec", 0.0)) / 60.0)))
	_buff_pill_lbl.text = "★ %s • %dm" % [str(buff.get("label", "STEW BUFF")), mins]
	_buff_pill.visible = true


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg


func _style_label(lbl: Label, px_size: int, col: Color, bold: bool = false) -> void:
	var f: Font = (_title_font if (bold and _title_font != null) else pixel_font)
	lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", px_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)


func _apply_cmd_btn_style(btn: Button, is_selected: bool = false, is_crimson: bool = false) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if is_crimson:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_color_override("font_color", Color("#FFF3DC"))
	else:
		var base_key := "plaque_amber_selected" if is_selected else "plaque_slate_row"
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(base_key, 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 4.0, 2.0, 4.0, 2.0))
		btn.add_theme_color_override("font_color", Color("#FFF7D6") if is_selected else Color("#EFE5CE"))


# ==============================================================================
# ASSET LOADER + CLEAN PROCEDURAL PIXEL-ART FALLBACKS
# ==============================================================================

func _ensure_layer_sprite(parent: Node, node_name: String, filename: String, pos: Vector2, centered: bool, fallback_cb: Callable) -> Sprite2D:
	var spr := parent.get_node_or_null(node_name) as Sprite2D
	if spr == null:
		spr = Sprite2D.new()
		spr.name = node_name
		parent.add_child(spr)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = centered
	spr.position = pos
	spr.texture = _load_camp_tex(filename, fallback_cb)
	return spr


func _load_camp_tex(filename: String, fallback_cb: Callable) -> Texture2D:
	# Support hot-swapping custom backdrop/art dropped into res://assets/art/camp/ first!
	if filename == "sky_backdrop.png":
		var custom_bg := CUSTOM_ART_DIR + "camp_backdrop.png"
		if ResourceLoader.exists(custom_bg):
			var bg_res := load(custom_bg)
			if bg_res is Texture2D:
				return bg_res as Texture2D
	var hot_path := CUSTOM_ART_DIR + filename
	if ResourceLoader.exists(hot_path):
		var hot_res := load(hot_path)
		if hot_res is Texture2D:
			return hot_res as Texture2D
	var path := ASSET_DIR + filename
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res as Texture2D
	return fallback_cb.call() as Texture2D


func _build_particle_textures() -> void:
	var dimg := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	dimg.fill(Color.WHITE)
	_pixel_dot_tex = ImageTexture.create_from_image(dimg)

	var simg := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	simg.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(8):
		for x in range(8):
			var d := Vector2(float(x) - 3.5, float(y) - 3.5).length()
			if d < 3.4:
				var a := clampf(1.0 - d / 3.6, 0.0, 1.0)
				simg.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * 0.85))
	_steam_puff_tex = ImageTexture.create_from_image(simg)


static func _build_radial_light_texture() -> GradientTexture2D:
	var gtex := GradientTexture2D.new()
	gtex.width = 128
	gtex.height = 128
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.02)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.62, 0.90, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.80, 1.0),
		Color(1.0, 0.72, 0.34, 0.68),
		Color(0.88, 0.42, 0.14, 0.24),
		Color(0.42, 0.14, 0.04, 0.03),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	gtex.gradient = grad
	return gtex


static func _fallback_sky_tex() -> ImageTexture:
	var img := Image.create(384, 130, false, Image.FORMAT_RGBA8)
	for y in range(130):
		var t := float(y) / 129.0
		var col := Color("#121830").lerp(Color("#BA663B"), t)
		for x in range(384):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _fallback_caldera_tex() -> ImageTexture:
	var img := Image.create(384, 90, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for x in range(384):
		var dx := float(x) - 192.0
		var top_y := int(clampf(76.0 - 52.0 * exp(-pow(dx / 92.0, 2.0)), 14.0, 86.0))
		for y in range(top_y, 90):
			img.set_pixel(x, y, Color("#1D1928"))
	return ImageTexture.create_from_image(img)


static func _fallback_clearing_tex() -> ImageTexture:
	var img := Image.create(384, 144, false, Image.FORMAT_RGBA8)
	for y in range(144):
		for x in range(384):
			var d := Vector2((float(x) - 192.0) / 132.0, (float(y) - 56.0) / 46.0).length()
			img.set_pixel(x, y, Color("#6E5840") if d < 0.85 else Color("#304A34"))
	return ImageTexture.create_from_image(img)


static func _fallback_prop_tex(w: int, h: int, col: Color) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _fallback_transparent_tex(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(img)


static func _fallback_toy_tex() -> ImageTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(12):
		for x in range(12):
			if Vector2(float(x) - 5.5, float(y) - 5.5).length() <= 4.5:
				img.set_pixel(x, y, Color("#FFB840"))
	return ImageTexture.create_from_image(img)


static func _fallback_flame_sheet_tex() -> ImageTexture:
	var img := Image.create(144, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for fi in range(6):
		var ox := fi * 24
		for y in range(6, 22):
			for x in range(6, 18):
				if Vector2(float(x) - 11.5, float(y) - 15.0).length() < 6.5:
					img.set_pixel(ox + x, y, Color("#FF9C2E"))
	return ImageTexture.create_from_image(img)


# ==============================================================================
# HELPER RENDER NODES (STARS, TOSSED TOY ARC, HEARTS BURST, STIRRING BAR)
# ==============================================================================

class _TwinklingStarsNode extends Node2D:
	var _t: float = 0.0
	var _alpha_scale: float = 0.8
	const STARS: Array[Vector2] = [
		Vector2(24, 34), Vector2(54, 46), Vector2(88, 32), Vector2(124, 42),
		Vector2(156, 34), Vector2(216, 36), Vector2(252, 44), Vector2(288, 34),
		Vector2(326, 48), Vector2(358, 38), Vector2(104, 58), Vector2(272, 56),
		Vector2(42, 60), Vector2(342, 62),
	]

	func tick(delta: float, night_weight: float) -> void:
		_t += delta
		_alpha_scale = clampf((night_weight - 0.25) / 0.65, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		if _alpha_scale <= 0.02:
			return
		for i in range(STARS.size()):
			var tw := (0.35 + 0.65 * absf(sin(_t * (1.8 + float(i % 3) * 0.6) + float(i) * 1.4))) * _alpha_scale
			var sz := 2.0 if (i % 4 == 0) else 1.0
			draw_rect(Rect2(STARS[i], Vector2(sz, sz)), Color(1.0, 0.95, 0.80, tw))


class _TossedToyNode extends Node2D:
	var _spr: Sprite2D = null
	var _active: bool = false
	var _t: float = 0.0
	var _dur: float = 0.68
	var _start: Vector2 = Vector2.ZERO
	var _end: Vector2 = Vector2.ZERO
	var _cur_height: float = 0.0
	var _dismiss_tween: Tween = null

	func setup(tex: Texture2D, mat: CanvasItemMaterial) -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visible = false
		_spr = Sprite2D.new()
		_spr.texture = tex
		_spr.material = mat
		_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_spr)

	func is_active() -> bool:
		return _active or visible

	func launch(from_pos: Vector2, to_pos: Vector2) -> void:
		if is_instance_valid(_dismiss_tween):
			_dismiss_tween.kill()
			_dismiss_tween = null
		modulate.a = 1.0
		_start = from_pos
		_end = to_pos
		_t = 0.0
		_active = true
		visible = true
		position = from_pos

	func dismiss(fade_sec: float = 0.14) -> void:
		if is_instance_valid(_dismiss_tween):
			_dismiss_tween.kill()
			_dismiss_tween = null
		_active = false
		if not visible:
			modulate.a = 1.0
			queue_redraw()
			return
		if fade_sec <= 0.0 or not is_inside_tree():
			visible = false
			modulate.a = 1.0
			queue_redraw()
			return
		_dismiss_tween = create_tween()
		_dismiss_tween.tween_property(self, "modulate:a", 0.0, fade_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_dismiss_tween.tween_callback(func() -> void:
			visible = false
			modulate.a = 1.0
			queue_redraw()
		)

	func _process(delta: float) -> void:
		if not _active:
			return
		_t += delta
		var p := clampf(_t / _dur, 0.0, 1.0)
		position = _start.lerp(_end, p)
		# Parabolic flight + little rebound hop at the end!
		if p < 0.78:
			var f := p / 0.78
			_cur_height = sin(f * PI) * 38.0
		else:
			var f := (p - 0.78) / 0.22
			_cur_height = sin(f * PI) * 10.0
		if is_instance_valid(_spr):
			_spr.position = Vector2(0.0, -_cur_height)
			_spr.rotation = p * TAU * 2.0
		queue_redraw()
		if _t >= _dur + 0.55:
			_active = false
			visible = false

	func _draw() -> void:
		if not _active:
			return
		var sc := clampf(1.0 - _cur_height / 65.0, 0.45, 1.0)
		draw_circle(Vector2(0.0, 2.0), 4.5 * sc, Color(0.02, 0.03, 0.04, 0.45 * sc))


class _CampHeartsFXNode extends Node2D:
	const HEART_SCALE: float = 0.70
	var _hearts: Array[Dictionary] = []

	func spawn_hearts(origin: Vector2, count: int, col: Color) -> void:
		for i in range(count):
			var spread_x := lerpf(-8.0, 8.0, float(i) / float(maxi(1, count - 1))) if count > 1 else 0.0
			var h := {
				"pos": origin + Vector2(spread_x + randf_range(-2.0, 2.0), randf_range(-3.5, 0.0)),
				"vel": Vector2(randf_range(-4.5, 4.5), randf_range(-16.5, -10.5)),
				"col": col,
				"alpha": 1.0,
				"phase": randf_range(0.0, TAU),
				"life": 1.20,
				"max_life": 1.20,
			}
			_hearts.append(h)
			if is_inside_tree():
				var tw := create_tween()
				tw.tween_interval(0.35)
				tw.tween_method(func(a: float) -> void: h["alpha"] = a, 1.0, 0.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		queue_redraw()

	func tick(delta: float) -> void:
		if _hearts.is_empty():
			return
		for i in range(_hearts.size() - 1, -1, -1):
			var h: Dictionary = _hearts[i]
			h["life"] = float(h["life"]) - delta
			var age := float(h["max_life"]) - float(h["life"])
			var sway := sin(age * 4.5 + float(h["phase"])) * 4.5
			var v: Vector2 = h["vel"] as Vector2
			h["pos"] = (h["pos"] as Vector2) + Vector2(v.x + sway, v.y) * delta
			if float(h["life"]) <= 0.0:
				_hearts.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		var s := HEART_SCALE
		for h in _hearts:
			var hp: Vector2 = h["pos"] as Vector2
			var hc: Color = h["col"] as Color
			var life_ratio := clampf(float(h["life"]) / maxf(0.01, float(h["max_life"])), 0.0, 1.0)
			hc.a = clampf(minf(float(h.get("alpha", 1.0)), life_ratio * 1.4), 0.0, 1.0)
			if hc.a <= 0.02:
				continue
			var sh := Color(0.06, 0.04, 0.08, hc.a * 0.72)
			var so := Vector2(0.0, 0.8)
			draw_circle(hp + Vector2(-2.0, -1.0) * s + so, 2.1 * s, sh)
			draw_circle(hp + Vector2(2.0, -1.0) * s + so, 2.1 * s, sh)
			draw_colored_polygon(PackedVector2Array([
				hp + Vector2(-4.0, 0.0) * s + so,
				hp + Vector2(4.0, 0.0) * s + so,
				hp + Vector2(0.0, 4.4) * s + so,
			]), sh)
			draw_circle(hp + Vector2(-2.0, -1.0) * s, 2.1 * s, hc)
			draw_circle(hp + Vector2(2.0, -1.0) * s, 2.1 * s, hc)
			draw_colored_polygon(PackedVector2Array([
				hp + Vector2(-4.0, 0.0) * s,
				hp + Vector2(4.0, 0.0) * s,
				hp + Vector2(0.0, 4.4) * s,
			]), hc)
			draw_rect(Rect2(hp + Vector2(-2.5, -1.8) * s, Vector2(1.0, 1.0)), Color(1.0, 0.98, 0.92, hc.a * 0.85))


class _StewStirBarCanvas extends Control:
	var owner_camp: KindleCampfire = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _gui_input(event: InputEvent) -> void:
		if owner_camp == null or owner_camp.stew_phase != KindleCampfire.StewPhase.STIRRING:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				owner_camp.tap_stew_stir()

	func _draw() -> void:
		if owner_camp == null:
			return
		var r := Rect2(0.0, 2.0, size.x, size.y - 4.0)
		draw_rect(r, Color(0.12, 0.11, 0.14))
		# Outer cool zones + glowing golden sweet spot (0.36..0.64)
		var sw_x := r.position.x + r.size.x * 0.36
		var sw_w := r.size.x * 0.28
		draw_rect(Rect2(sw_x, r.position.y + 1.0, sw_w, r.size.y - 2.0), Color(0.95, 0.64, 0.18, 0.72))
		draw_rect(Rect2(sw_x + sw_w * 0.22, r.position.y + 1.0, sw_w * 0.56, r.size.y - 2.0), Color(1.0, 0.90, 0.44, 0.92))
		draw_rect(r, Color("#C89B4B"), false, 1.0)

		# Moving glowing ember cursor needle
		var cx := r.position.x + clampf(owner_camp._stir_cursor, 0.0, 1.0) * r.size.x
		draw_rect(Rect2(cx - 2.0, r.position.y - 2.0, 4.0, r.size.y + 4.0), Color("#FFFFFF"))
		draw_rect(Rect2(cx - 1.0, r.position.y - 1.0, 2.0, r.size.y + 2.0), Color("#FF6A24"))
