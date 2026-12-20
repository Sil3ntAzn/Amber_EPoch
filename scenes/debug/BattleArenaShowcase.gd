class_name BattleArenaShowcase
extends Node2D

## Interactive HD-2D BattleArena Visual Showcase & QA Inspector (52 Species / 5 Categories)
## (res://scenes/debug/BattleArenaShowcase.gd)
##
## Categories:
##   1. ORIGINALS (16)        — 13 Original Amber Epoch Legendaries + 3 Story Fossil Legendaries
##   2. TRIPLE BOSSES (10)    — 10 Infinite Fusion & Mesozoic 3-Head Triple Fusion Bosses
##   3. ULTRA BEASTS (11)     — 11 Ultra Beasts with Beast Boost (0..3 stacks) & Ultra Rift Entry
##   4. ANCIENT PARADOX (10)  — 10 Ancient Paradox Pokémon with Protosynthesis Solar Aura
##   5. SHADOW ANOMALIES (5)  — 5 Exclusive Shadow / Spin-Off Anomalies with Shadow Aura Flame
##
## Hotkeys:
##   [TAB] or [Q / E]         : Switch Category
##   [A / LEFT] / [D / RIGHT] : Previous / Next Creature
##   [S]                      : Toggle Shiny Palette + Golden Sheen & 3D Sparkles
##   [M] (or [I])             : Cycle Idle Motion Mode (0: Breathing / 1: Wing-Flap / 2: Hover)
##   [SPACE] / [V]            : Trigger Signature 3-Stage Pixel VFX
##   [H] / [SHIFT+H]          : Cycle Arena Habitat Background Forward / Backward (8 Habitats)
##   [O]                      : Toggle Overdrive (Triple Bosses)
##   [T]                      : Trigger 3-Head Tri-Convergence VFX (Triple Bosses)
##   [B]                      : Cycle Beast Boost 0/3 -> 3/3 (Ultra Beasts)
##   [R]                      : Trigger Ultra Rift Entry Wormhole (Ultra Beasts)
##   [P]                      : Toggle Protosynthesis Solar Aura (Ancient Paradox)
##   [X]                      : Toggle Shadow Aura Flames (Shadow Anomalies)
##   [F12]                    : Capture PNG -> res://_visual_check/showcase_<id>[_shiny].png
##   [F1]                     : Hide / Show Showcase Toolbar

@onready var arena: Node = $BattleArena

# --- 1. Original Legendaries (16 fallback; auto-populated from res://data/original_legendaries.json) ---
const ORIGINAL_LEGENDARIES: Array[Dictionary] = [
	{"id": "pyrotitan", "vfx": "caldera_collapse", "idle": 0},
	{"id": "zephyrodon", "vfx": "geyserwind_tempest", "idle": 1},
	{"id": "kretaclaw", "vfx": "extinction_fang", "idle": 0},
	{"id": "glaciopleur", "vfx": "permafrost_maelstrom", "idle": 0},
	{"id": "fulguiraptor", "vfx": "voltaic_ambush", "idle": 0},
	{"id": "mireloth", "vfx": "primordial_mire", "idle": 0},
	{"id": "sylvasaur", "vfx": "cycad_bloom", "idle": 0},
	{"id": "bronzolith", "vfx": "crucible_slam", "idle": 0},
	{"id": "aetherwing", "vfx": "harmonic_gale", "idle": 1},
	{"id": "ochregeist", "vfx": "amber_requiem", "idle": 2},
	{"id": "ambrix", "vfx": "epoch_stasis", "idle": 2},
	{"id": "chicxulux", "vfx": "impact_winter", "idle": 2},
	{"id": "accordia", "vfx": "primal_covenant", "idle": 2},
	{"id": "ignition_fossil", "vfx": "meteor_dash", "idle": 0},
	{"id": "conduit_fossil", "vfx": "aura_pillar", "idle": 0},
	{"id": "extinction_fossil", "vfx": "cosmic_beam", "idle": 1},
]

# --- 2. Triple Fusion Bosses (10) ---
const TRIPLE_BOSSES: Array[Dictionary] = [
	{"id": "fossil_triple_apex", "vfx": "meteor_dash", "idle": 0, "is_boss": true},
	{"id": "kindle_tri_starter", "vfx": "aura_pillar", "idle": 0, "is_boss": true},
	{"id": "zapmolcuno", "vfx": "prism_starburst", "idle": 1, "is_boss": true},
	{"id": "enraicune", "vfx": "meteor_dash", "idle": 0, "is_boss": true},
	{"id": "regiregi", "vfx": "prism_starburst", "idle": 0, "is_boss": true},
	{"id": "mewlebichi", "vfx": "aura_pillar", "idle": 2, "is_boss": true},
	{"id": "mewdeosect", "vfx": "cosmic_beam", "idle": 2, "is_boss": true},
	{"id": "paldiatina", "vfx": "roar_of_time_dark", "idle": 2, "is_boss": true},
	{"id": "kyodonquaza", "vfx": "cosmic_beam", "idle": 1, "is_boss": true},
	{"id": "zekyushiram", "vfx": "blade_cleave", "idle": 1, "is_boss": true},
]

# --- 3. Ultra Beasts (11) ---
const ULTRA_BEASTS: Array[Dictionary] = [
	{"id": "nihilego", "vfx": "cosmic_beam", "idle": 2, "boost_stat": "spd"},
	{"id": "buzzwole", "vfx": "meteor_dash", "idle": 1, "boost_stat": "atk"},
	{"id": "pheromosa", "vfx": "blade_cleave", "idle": 0, "boost_stat": "spe"},
	{"id": "xurkitree", "vfx": "thunderclap", "idle": 0, "boost_stat": "spa"},
	{"id": "celesteela", "vfx": "cosmic_beam", "idle": 2, "boost_stat": "def"},
	{"id": "kartana", "vfx": "blade_cleave", "idle": 2, "boost_stat": "atk"},
	{"id": "guzzlord", "vfx": "aura_pillar", "idle": 0, "boost_stat": "atk"},
	{"id": "poipole", "vfx": "prism_starburst", "idle": 2, "boost_stat": "spe"},
	{"id": "naganadel", "vfx": "cosmic_beam", "idle": 1, "boost_stat": "spa"},
	{"id": "stakataka", "vfx": "meteor_dash", "idle": 0, "boost_stat": "def"},
	{"id": "blacephalon", "vfx": "prism_starburst", "idle": 0, "boost_stat": "spa"},
]

# --- 4. Ancient Paradox Pokémon (10) ---
const ANCIENT_PARADOX: Array[Dictionary] = [
	{"id": "great_tusk", "vfx": "meteor_dash", "idle": 0, "proto_stat": "atk"},
	{"id": "scream_tail", "vfx": "aura_pillar", "idle": 2, "proto_stat": "spd"},
	{"id": "brute_bonnet", "vfx": "aura_pillar", "idle": 0, "proto_stat": "atk"},
	{"id": "flutter_mane", "vfx": "cosmic_beam", "idle": 2, "proto_stat": "spa"},
	{"id": "slither_wing", "vfx": "meteor_dash", "idle": 0, "proto_stat": "atk"},
	{"id": "sandy_shocks", "vfx": "thunderclap", "idle": 2, "proto_stat": "spa"},
	{"id": "roaring_moon", "vfx": "blade_cleave", "idle": 1, "proto_stat": "atk"},
	{"id": "walking_wake", "vfx": "hydro_steam", "idle": 0, "proto_stat": "spa"},
	{"id": "gouging_fire", "vfx": "burning_bulwark", "idle": 0, "proto_stat": "def"},
	{"id": "raging_bolt", "vfx": "thunderclap", "idle": 0, "proto_stat": "spa"},
]

# --- 5. Shadow & Exclusive Anomalies (5) ---
const SHADOW_ANOMALIES: Array[Dictionary] = [
	{"id": "shadow_lugia", "vfx": "shadow_blast", "idle": 1, "is_shadow": true},
	{"id": "shadow_ho_oh", "vfx": "sacred_fire_plus", "idle": 1, "is_shadow": true},
	{"id": "primal_dialga", "vfx": "roar_of_time_dark", "idle": 0, "is_shadow": true},
	{"id": "armored_mewtwo", "vfx": "psystrike_barrier", "idle": 2, "is_shadow": false},
	{"id": "crystal_onix", "vfx": "crystal_avalanche", "idle": 0, "is_shadow": false},
]

# --- 6. Necrozma Forms & Ultra Burst (4) ---
const NECROZMA_FORMS: Array[Dictionary] = [
	{"id": "necrozma",            "vfx": "photon_geyser",            "idle": 2, "is_necrozma": true},
	{"id": "necrozma_dusk_mane",  "vfx": "sunsteel_strike",          "idle": 0, "is_necrozma": true, "can_ultra_burst": true},
	{"id": "necrozma_dawn_wings", "vfx": "moongeist_beam",           "idle": 1, "is_necrozma": true, "can_ultra_burst": true},
	{"id": "necrozma_ultra",      "vfx": "light_that_burns_the_sky", "idle": 2, "is_necrozma": true, "is_ultra": true},
]

# --- 7. Wave 5 Major Alternate, Primal, Origin & Fusion Forms (11) ---
const WAVE5_FORMS: Array[Dictionary] = [
	{"id": "groudon_primal",   "vfx": "precipice_blades",  "idle": 0, "wave5_form": true},
	{"id": "kyogre_primal",    "vfx": "origin_pulse",      "idle": 2, "wave5_form": true},
	{"id": "dialga_origin",    "vfx": "roar_of_time",      "idle": 0, "wave5_form": true},
	{"id": "palkia_origin",    "vfx": "spacial_rend",      "idle": 0, "wave5_form": true},
	{"id": "giratina_origin",  "vfx": "shadow_force",      "idle": 2, "wave5_form": true},
	{"id": "kyurem_black",     "vfx": "freeze_shock",      "idle": 0, "wave5_form": true},
	{"id": "kyurem_white",     "vfx": "ice_burn",          "idle": 0, "wave5_form": true},
	{"id": "calyrex_ice",      "vfx": "glacial_lance",     "idle": 0, "wave5_form": true},
	{"id": "calyrex_shadow",   "vfx": "astral_barrage",    "idle": 2, "wave5_form": true},
	{"id": "hoopa_unbound",    "vfx": "hyperspace_fury",   "idle": 2, "wave5_form": true},
	{"id": "zygarde_complete", "vfx": "core_enforcer",     "idle": 0, "wave5_form": true},
]

# --- 8. Wave 5 Mythicals & Special Species (9) ---
const WAVE5_MYTHICALS: Array[Dictionary] = [
	{"id": "type_null", "vfx": "blade_cleave",    "idle": 0},
	{"id": "silvally",  "vfx": "prism_starburst", "idle": 0},
	{"id": "magearna",  "vfx": "aura_pillar",     "idle": 2},
	{"id": "meltan",    "vfx": "thunderclap",     "idle": 0},
	{"id": "melmetal",  "vfx": "meteor_dash",     "idle": 0},
	{"id": "zarude",    "vfx": "blade_cleave",    "idle": 0},
	{"id": "phione",    "vfx": "aura_pillar",     "idle": 2},
	{"id": "cosmog",    "vfx": "cosmic_beam",     "idle": 2},
	{"id": "cosmoem",   "vfx": "cosmic_beam",     "idle": 2},
]

const IDLE_MODE_NAMES: Array[String] = ["0: BREATHING", "1: WING-FLAP", "2: HOVER"]

# 8 Showcase Arena Habitat Backgrounds cycled via [H] / [Shift+H]
const HABITAT_IDS: Array[String] = [
	"triassic_basin",
	"volcanic_caldera",
	"amber_canopy",
	"coastal_lagoon",
	"obsidian_badlands",
	"glacial_ridge",
	"sunken_reef",
	"chrono_ossuary",
]

# Fallback map for non-Original showcase categories (Ultra Beasts, Shadow Anomalies, Chrono-Rift)
const EXTRA_SIGNATURE_MOVES: Dictionary = {
	"shadow_lugia": "shadow_blast",
	"shadow_ho_oh": "sacred_fire_plus",
	"apex_shadow_ho_oh": "sacred_fire_plus",
	"primal_dialga": "roar_of_time_primal",
	"eternatus": "dynamax_cannon",
	"guzzlord": "ultra_breach",
	"nihilego": "ultra_breach",
	"buzzwole": "ultra_breach",
	"pheromosa": "ultra_breach",
	"xurkitree": "ultra_breach",
	"celesteela": "ultra_breach",
	"kartana": "ultra_breach",
	"necrozma": "photon_geyser",
	"necrozma_dusk_mane": "sunsteel_strike",
	"necrozma_dawn_wings": "moongeist_beam",
	"necrozma_ultra": "light_that_burns_the_sky",
}

var _categories: Dictionary = {}
var _category_keys: Array[String] = [
	"ORIGINALS (16)",
	"TRIPLE BOSSES (10)",
	"ULTRA BEASTS (11)",
	"ANCIENT PARADOX (10)",
	"SHADOW ANOMALIES (5)",
	"NECROZMA FORMS (4)",
	"WAVE 5 FORMS (11)",
	"WAVE 5 MYTHICALS (9)",
	"SWARM EXPANSION (37)",
]
var _cat_idx: int = 0
var _entry_idx: int = 0
var _habitat_idx: int = 0

var _is_shiny: bool = false
var _idle_mode: int = 0
var _boss_overdrive: bool = false
var _beast_boost_stacks: int = 0
var _protosynthesis_active: bool = false
var _shadow_aura_active: bool = false
var _ultra_burst_active: bool = false
var _vfx_playing: bool = false
var _is_playing_vfx: bool = false

# UI Refs
var _ui_layer: CanvasLayer
var _toolbar_panel: PanelContainer
var _cat_btn: Button
var _title_label: Label
var _status_label: Label
var _shiny_btn: Button
var _idle_btn: Button
var _vfx_btn: Button
var _habitat_btn: Button
var _overdrive_btn: Button
var _tri_btn: Button
var _beast_boost_btn: Button
var _rift_entry_btn: Button
var _proto_btn: Button
var _shadow_btn: Button
var _ultra_burst_btn: Button
var _capture_btn: Button


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_showcase_party()
	_load_dynamic_rosters()
	_build_debug_toolbar()

	# Wait 1 frame so embedded BattleArena completes _ready(), then pause AI combat cleanly
	await get_tree().process_frame
	if is_instance_valid(arena):
		if arena.get("battle_tutorial") != null and is_instance_valid(arena.get("battle_tutorial")):
			(arena.get("battle_tutorial") as Node).queue_free()
		if arena.has_method("set_battle_pause_reason"):
			arena.call("set_battle_pause_reason", "tutorial_overlay", false)
		if arena.has_method("set_debug_showcase_mode"):
			arena.set_debug_showcase_mode(true)

	_apply_current_entry()


func _ensure_showcase_party() -> void:
	if GameState == null:
		return
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	if GameState.party.is_empty():
		var lead := GameState.create_creature("kindlony", 75)
		GameState.party = [lead]


func _infer_idle_mode_for_species(sp_id: String) -> int:
	return SpriteIdleAnimator.classify_motion_mode(sp_id)


func _load_dynamic_rosters() -> void:
	var originals: Array[Dictionary] = []
	if FileAccess.file_exists("res://data/original_legendaries.json"):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/original_legendaries.json"))
		if raw is Dictionary:
			var d := raw as Dictionary
			var order_v: Variant = d.get("legendary_order", [])
			var map_v: Variant = d.get("legendaries", {})
			if order_v is Array and map_v is Dictionary:
				var lmap := map_v as Dictionary
				for raw_id in (order_v as Array):
					var sid := str(raw_id).strip_edges().to_lower()
					var item: Dictionary = lmap.get(sid, {}) as Dictionary
					if not sid.is_empty() and not item.is_empty():
						originals.append({
							"id": sid,
							"vfx": str(item.get("signature_move_id", "prism_starburst")),
							"idle": int(item.get("idle_mode", _infer_idle_mode_for_species(sid))),
							"custom_hue": float(item.get("shiny_hue_shift", -1.0)),
						})
			var fos_v: Variant = d.get("preserved_story_fossil_legendaries", {})
			if fos_v is Dictionary:
				var f_vfx := {
					"ignition_fossil": "meteor_dash",
					"conduit_fossil": "aura_pillar",
					"extinction_fossil": "cosmic_beam",
				}
				var f_idle := {
					"ignition_fossil": 0,
					"conduit_fossil": 0,
					"extinction_fossil": 1,
				}
				for raw_f in ((fos_v as Dictionary).get("species_ids", []) as Array):
					var fid := str(raw_f).strip_edges().to_lower()
					if not fid.is_empty():
						originals.append({
							"id": fid,
							"vfx": str(f_vfx.get(fid, "prism_starburst")),
							"idle": int(f_idle.get(fid, 0)),
							"custom_hue": -1.0,
						})
		elif raw is Array and not (raw as Array).is_empty():
			for item_v in (raw as Array):
				if item_v is Dictionary:
					var item := item_v as Dictionary
					var sid := str(item.get("species_id", "")).strip_edges().to_lower()
					originals.append({
						"id": sid,
						"vfx": str(item.get("signature_move_id", "prism_starburst")),
						"idle": int(item.get("idle_mode", _infer_idle_mode_for_species(sid))),
						"custom_hue": float(item.get("shiny_hue_shift", -1.0)),
					})
	if originals.is_empty():
		originals = ORIGINAL_LEGENDARIES.duplicate(true)

	_categories["ORIGINALS (16)"] = originals
	_categories["TRIPLE BOSSES (10)"] = TRIPLE_BOSSES.duplicate(true)
	_categories["ULTRA BEASTS (11)"] = ULTRA_BEASTS.duplicate(true)
	_categories["ANCIENT PARADOX (10)"] = ANCIENT_PARADOX.duplicate(true)
	_categories["SHADOW ANOMALIES (5)"] = SHADOW_ANOMALIES.duplicate(true)
	_categories["NECROZMA FORMS (4)"] = NECROZMA_FORMS.duplicate(true)
	_categories["WAVE 5 FORMS (11)"] = WAVE5_FORMS.duplicate(true)
	_categories["WAVE 5 MYTHICALS (9)"] = WAVE5_MYTHICALS.duplicate(true)

	# --- 6. Operation Synapse: Swarm Expansion (37 Tyranid Bio-Forms, #081–#117) ---
	var swarm_list: Array[Dictionary] = []
	var spotlight_order: Array[String] = [
		"swarmlord", "norn_emissary", "screamer_killer", "harridan",
		"norn_assimilator", "hierotitan", "old_one_eye",
	]
	var ordered_swarm_ids: Array[String] = []
	for sp_id in spotlight_order:
		if TyranidSpeciesDB.is_tyranid(sp_id):
			ordered_swarm_ids.append(sp_id)
	for tid in TyranidSpeciesDB.get_all_species_ids():
		if not ordered_swarm_ids.has(tid):
			ordered_swarm_ids.append(tid)
	for tid in ordered_swarm_ids:
		var sig := TyranidSpeciesDB.get_signature_move(tid)
		if sig.is_empty():
			sig = "psychic_overload"
		var idle_m := 1 if tid in ["gargoyl", "harpy", "parasite_of_mortrex", "winged_hive_tyrant", "harridan"] else (2 if tid in ["zoanthrope", "neurotyrant", "venomthrope", "maleceptor"] else 0)
		swarm_list.append({
			"id": tid,
			"vfx": sig,
			"idle": idle_m,
			"custom_hue": -1.0,
		})
	_categories["SWARM EXPANSION (37)"] = swarm_list


func _make_toolbar_btn(txt: String, is_primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(0.0, 14.0)
	var base_sb := MesozoicUIStyle.load_paleo_tech_stylebox(
		"plaque_amber_selected" if is_primary else "plaque_slate_row",
		8.0, 2.0, 8.0, 2.0
	)
	var hov_sb := MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 2.0, 8.0, 2.0)
	var prs_sb := MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 2.0, 8.0, 2.0)
	btn.add_theme_stylebox_override("normal", base_sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("pressed", prs_sb)
	btn.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	btn.add_theme_font_size_override("font_size", 5)
	btn.add_theme_color_override("font_color", Color("#FFF8E0") if is_primary else Color("#E8DFC8"))
	btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	return btn


func _style_toggle_btn(btn: Button, active: bool) -> void:
	if not is_instance_valid(btn):
		return
	var sb_key := "plaque_amber_selected" if active else "plaque_slate_row"
	btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(sb_key, 8.0, 2.0, 8.0, 2.0))
	btn.add_theme_color_override("font_color", Color("#FFF8DC") if active else Color("#D8CEB6"))


func _build_debug_toolbar() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "ShowcaseDebugToolbarLayer"
	_ui_layer.layer = 100
	add_child(_ui_layer)

	# Carved aged-bronze Paleo-Tech bottom showcase console (replaces paused move dock; 0 StyleBoxFlat!)
	_toolbar_panel = PanelContainer.new()
	_toolbar_panel.name = "ShowcaseToolbarPanel"
	_toolbar_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toolbar_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toolbar_panel.offset_left = 4.0
	_toolbar_panel.offset_right = -4.0
	_toolbar_panel.offset_top = -55.0
	_toolbar_panel.offset_bottom = -2.0
	_toolbar_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 6.0, 11.0, 5.0)
	)
	_ui_layer.add_child(_toolbar_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_toolbar_panel.add_child(vbox)

	# Row 1: Category Selector + Prev/Next Entry + Live Creature Title + [F12] Capture PNG
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 4)
	vbox.add_child(row1)

	_cat_btn = _make_toolbar_btn("[TAB] ORIGINALS (16)", true)
	_cat_btn.pressed.connect(func() -> void: cycle_category(1))
	row1.add_child(_cat_btn)

	var prev_btn := _make_toolbar_btn("<")
	prev_btn.custom_minimum_size = Vector2(20.0, 14.0)
	prev_btn.pressed.connect(func() -> void: cycle_entry(-1))
	row1.add_child(prev_btn)

	_title_label = Label.new()
	_title_label.name = "ShowcaseTitleLabel"
	_title_label.text = "#01/16 PYROTITAN"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.clip_text = true
	_title_label.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_title_label.add_theme_font_size_override("font_size", 6)
	_title_label.add_theme_color_override("font_color", Color("#FFE484"))
	_title_label.add_theme_color_override("font_shadow_color", Color("#120A08"))
	_title_label.add_theme_constant_override("shadow_offset_x", 1)
	_title_label.add_theme_constant_override("shadow_offset_y", 1)
	row1.add_child(_title_label)

	var next_btn := _make_toolbar_btn(">")
	next_btn.custom_minimum_size = Vector2(20.0, 14.0)
	next_btn.pressed.connect(func() -> void: cycle_entry(1))
	row1.add_child(next_btn)

	_capture_btn = _make_toolbar_btn("[F12] PNG")
	_capture_btn.pressed.connect(capture_visual_check)
	row1.add_child(_capture_btn)

	# Row 2: Shaders, Signature VFX & Context-Aware Mechanic Toggles
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 3)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row2)

	_shiny_btn = _make_toolbar_btn("[S] SHINY: OFF")
	_shiny_btn.pressed.connect(toggle_shiny)
	row2.add_child(_shiny_btn)

	_idle_btn = _make_toolbar_btn("[M] 0: BREATHING")
	_idle_btn.pressed.connect(cycle_idle_mode)
	row2.add_child(_idle_btn)

	_vfx_btn = _make_toolbar_btn("[SPACE] VFX", true)
	_vfx_btn.pressed.connect(func() -> void: _preview_current_signature_vfx())
	row2.add_child(_vfx_btn)

	_habitat_btn = _make_toolbar_btn("[H] HABITAT (1/8)")
	_habitat_btn.pressed.connect(func() -> void: _cycle_arena_habitat(1))
	row2.add_child(_habitat_btn)

	# Tab-specific mechanic controls (only visible on matching category!)
	_overdrive_btn = _make_toolbar_btn("[O] OVERDRIVE: OFF")
	_overdrive_btn.pressed.connect(toggle_overdrive)
	row2.add_child(_overdrive_btn)

	_tri_btn = _make_toolbar_btn("[T] TRI-CONV")
	_tri_btn.pressed.connect(func() -> void: trigger_current_vfx(true))
	row2.add_child(_tri_btn)

	_beast_boost_btn = _make_toolbar_btn("[B] BOOST (SPD): 0/3")
	_beast_boost_btn.pressed.connect(cycle_beast_boost)
	row2.add_child(_beast_boost_btn)

	_rift_entry_btn = _make_toolbar_btn("[R] RIFT")
	_rift_entry_btn.pressed.connect(trigger_ultra_rift_entry)
	row2.add_child(_rift_entry_btn)

	_proto_btn = _make_toolbar_btn("[P] PROTO (ATK): OFF")
	_proto_btn.pressed.connect(toggle_protosynthesis)
	row2.add_child(_proto_btn)

	_shadow_btn = _make_toolbar_btn("[X] SHADOW: OFF")
	_shadow_btn.pressed.connect(toggle_shadow_aura)
	row2.add_child(_shadow_btn)

	_ultra_burst_btn = _make_toolbar_btn("[U] ULTRA BURST: OFF", true)
	_ultra_burst_btn.pressed.connect(toggle_ultra_burst)
	row2.add_child(_ultra_burst_btn)

	# Row 3: Dedicated full-width Status & VFX Readout Strip (never crowds Row 2 buttons)
	_status_label = Label.new()
	_status_label.name = "ShowcaseStatusLabel"
	_status_label.text = "VFX: CALDERA COLLAPSE  |  [H] HIDE TOOLBAR"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.clip_text = true
	_status_label.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_status_label.add_theme_font_size_override("font_size", 5)
	_status_label.add_theme_color_override("font_color", Color("#BFE6FF"))
	vbox.add_child(_status_label)


func _get_current_category_key() -> String:
	return _category_keys[posmod(_cat_idx, _category_keys.size())]


func _get_current_list() -> Array:
	return _categories.get(_get_current_category_key(), []) as Array


func get_current_entry() -> Dictionary:
	var lst := _get_current_list()
	if lst.is_empty():
		return {}
	return lst[posmod(_entry_idx, lst.size())] as Dictionary


func _get_current_showcase_entry() -> Dictionary:
	var ent := get_current_entry().duplicate(true)
	if not ent.is_empty():
		var sid := str(ent.get("species_id", ent.get("id", ""))).strip_edges().to_lower()
		ent["species_id"] = sid
		if not ent.has("signature_move_id"):
			var mapped := str(EXTRA_SIGNATURE_MOVES.get(sid, ent.get("vfx", "")))
			ent["signature_move_id"] = mapped
	return ent


func _resolve_signature_move_id_for_entry(entry: Dictionary) -> String:
	var species_id: String = str(entry.get("species_id", entry.get("id", ""))).strip_edges().to_lower()
	if EXTRA_SIGNATURE_MOVES.has(species_id):
		return str(EXTRA_SIGNATURE_MOVES[species_id])
	var direct := str(entry.get("signature_move_id", entry.get("vfx", ""))).strip_edges().to_lower()
	if not direct.is_empty():
		return direct
	return MesozoicVFXManager.get_species_signature_move(species_id)


func _update_vfx_hint(text: String) -> void:
	if has_node("ShowcaseHUD/VFXHintLabel"):
		var lbl := get_node("ShowcaseHUD/VFXHintLabel") as Label
		if is_instance_valid(lbl):
			lbl.text = text
	if is_instance_valid(_status_label):
		_status_label.text = text


func _preview_current_signature_vfx() -> void:
	if _is_playing_vfx or _vfx_playing:
		return

	var entry: Dictionary = _get_current_showcase_entry()
	var species_id: String = str(entry.get("species_id", ""))
	var move_id: String = _resolve_signature_move_id_for_entry(entry)

	if move_id.is_empty():
		_update_vfx_hint("No signature_move_id mapped for %s" % species_id)
		return

	_is_playing_vfx = true
	_vfx_playing = true
	_update_vfx_hint("[V] Playing: %s" % move_id)

	var sig_entry := MesozoicVFXManager.get_signature_vfx_entry(move_id)
	var enemy_node: Node = arena.get("enemy_battler") if is_instance_valid(arena) else get_node_or_null("EnemyBattlerSlot")
	var player_node: Node = arena.get("player_battler") if is_instance_valid(arena) else get_node_or_null("PlayerBattlerSlot")
	var cam_node: Node = arena.get("battle_camera") if is_instance_valid(arena) else get_node_or_null("BattleCamera")

	if _ultra_burst_active:
		move_id = "light_that_burns_the_sky"
	if is_instance_valid(arena) and arena.has_method("play_showcase_vfx") and MesozoicVFXManager.is_legendary_3stage_move(move_id):
		await arena.play_showcase_vfx(move_id, bool(entry.get("is_boss", false)), species_id, 0.0)
	elif not sig_entry.is_empty() and sig_entry.has("stages") and is_instance_valid(enemy_node) and is_instance_valid(player_node):
		await MesozoicVFXManager.play_signature_move_vfx(move_id, enemy_node, player_node, cam_node)
	elif is_instance_valid(arena) and arena.has_method("play_showcase_vfx"):
		await arena.play_showcase_vfx(move_id, bool(entry.get("is_boss", false)), species_id, 0.0)

	_is_playing_vfx = false
	_vfx_playing = false
	_update_vfx_hint("[V] Preview VFX: %s" % move_id)


func _cycle_arena_habitat(step: int = 1) -> void:
	_habitat_idx = posmod(_habitat_idx + step, HABITAT_IDS.size())
	var habitat_id: String = HABITAT_IDS[_habitat_idx]

	if is_instance_valid(arena) and arena.has_method("set_showcase_habitat"):
		arena.set_showcase_habitat(habitat_id)
	elif has_node("ArenaEnvironment"):
		var env := get_node("ArenaEnvironment")
		if env.has_method("set_habitat"):
			env.set_habitat(habitat_id)
		elif env.has_method("load_habitat"):
			env.load_habitat(habitat_id)
		elif "habitat_index" in env:
			env.set("habitat_index", _habitat_idx)

	_update_habitat_hint(habitat_id)


func _update_habitat_hint(habitat_id: String) -> void:
	var display_name := habitat_id.replace("_", " ").capitalize()
	var hint_text := "[H] Habitat (%d/%d): %s" % [
		_habitat_idx + 1,
		HABITAT_IDS.size(),
		display_name,
	]
	if has_node("ShowcaseHUD/HabitatHintLabel"):
		var h_lbl := get_node("ShowcaseHUD/HabitatHintLabel") as Label
		if is_instance_valid(h_lbl):
			h_lbl.text = hint_text
	if is_instance_valid(_habitat_btn):
		_habitat_btn.text = "[H] %s (%d/%d)" % [display_name.to_upper(), _habitat_idx + 1, HABITAT_IDS.size()]
	if is_instance_valid(_status_label):
		_status_label.text = hint_text


func _reset_transient_toggles() -> void:
	_boss_overdrive = false
	_beast_boost_stacks = 0
	_protosynthesis_active = false
	_shadow_aura_active = false
	_ultra_burst_active = false
	if is_instance_valid(arena) and arena.has_method("clear_showcase_transient_auras"):
		arena.clear_showcase_transient_auras()


func set_category_and_entry(cat_index: int, entry_index: int) -> void:
	_cat_idx = posmod(cat_index, _category_keys.size())
	var lst := _get_current_list()
	_entry_idx = posmod(entry_index, maxi(1, lst.size()))
	_reset_transient_toggles()
	_apply_current_entry()


func cycle_category(delta: int = 1) -> void:
	_cat_idx = posmod(_cat_idx + delta, _category_keys.size())
	_entry_idx = 0
	_reset_transient_toggles()
	_apply_current_entry()


func cycle_entry(delta: int) -> void:
	var lst := _get_current_list()
	if lst.is_empty():
		return
	_entry_idx = posmod(_entry_idx + delta, lst.size())
	_reset_transient_toggles()
	_apply_current_entry()


func toggle_shiny() -> void:
	_is_shiny = not _is_shiny
	_apply_shader_state()
	if is_instance_valid(_status_label):
		var sid := str(get_current_entry().get("id", ""))
		if _is_shiny and ShinyVisuals.has_curated_palette(sid):
			var pal := ShinyVisuals.get_curated_palette(sid)
			_status_label.text = "SHINY: ON · %s" % str(pal.get("theme", "CURATED PALETTE")).to_upper()
		else:
			_status_label.text = "SHINY: %s" % ("ON (SPARKLE + CHIME)" if _is_shiny else "OFF")


func cycle_idle_mode() -> void:
	_idle_mode = (_idle_mode + 1) % IDLE_MODE_NAMES.size()
	_apply_shader_state()


func toggle_overdrive() -> void:
	_boss_overdrive = not _boss_overdrive
	if is_instance_valid(arena) and arena.has_method("set_boss_overdrive_visual"):
		arena.set_boss_overdrive_visual(_boss_overdrive)
	if is_instance_valid(_status_label):
		_status_label.text = "APEX OVERDRIVE: %s" % ("ACTIVE (+20% CAST SPD)" if _boss_overdrive else "OFF")
	_refresh_toolbar_labels()


func cycle_beast_boost() -> void:
	_beast_boost_stacks = (_beast_boost_stacks + 1) % 4
	var stat_name := str(get_current_entry().get("boost_stat", "atk"))
	if is_instance_valid(arena) and arena.has_method("set_showcase_beast_boost"):
		arena.set_showcase_beast_boost(_beast_boost_stacks, stat_name)
	if is_instance_valid(_status_label):
		if _beast_boost_stacks == 0:
			_status_label.text = "BEAST BOOST CLEARED"
		else:
			_status_label.text = "BEAST BOOST +%d%% (%s) — %d/3 STACKS" % [_beast_boost_stacks * 15, stat_name.to_upper(), _beast_boost_stacks]
	_refresh_toolbar_labels()


func trigger_ultra_rift_entry() -> void:
	if _vfx_playing or not is_instance_valid(arena) or not arena.has_method("play_showcase_ultra_rift_entry"):
		return
	_vfx_playing = true
	if is_instance_valid(_status_label):
		_status_label.text = "PLAYING ULTRA RIFT ENTRY..."
	await arena.play_showcase_ultra_rift_entry()
	_vfx_playing = false
	if is_instance_valid(_status_label):
		_status_label.text = "PLAYED ULTRA RIFT ENTRY"


func toggle_protosynthesis() -> void:
	_protosynthesis_active = not _protosynthesis_active
	var stat_name := str(get_current_entry().get("proto_stat", "atk"))
	if is_instance_valid(arena) and arena.has_method("set_showcase_protosynthesis"):
		arena.set_showcase_protosynthesis(_protosynthesis_active, stat_name)
	if is_instance_valid(_status_label):
		var pct := 50 if stat_name.to_lower() == "spe" else 30
		_status_label.text = "PROTOSYNTHESIS (%s +%d%%): %s" % [stat_name.to_upper(), pct, "ACTIVE" if _protosynthesis_active else "OFF"]
	_refresh_toolbar_labels()


func toggle_shadow_aura() -> void:
	_shadow_aura_active = not _shadow_aura_active
	_apply_shadow_aura_visual()
	_refresh_toolbar_labels()


func toggle_ultra_burst() -> void:
	var ent := get_current_entry()
	if ent.is_empty() or not bool(ent.get("is_necrozma", false)):
		return
	_ultra_burst_active = not _ultra_burst_active
	if is_instance_valid(arena) and arena.has_method("set_showcase_ultra_burst"):
		arena.call("set_showcase_ultra_burst", _ultra_burst_active, str(ent.get("id", "necrozma_dusk_mane")), _is_shiny, _idle_mode)
	if is_instance_valid(_status_label):
		if _ultra_burst_active:
			_status_label.text = "ULTRA BURST: ACTIVE! ULTRA NECROZMA (PSYCHIC/DRAGON · NEUROFORCE)"
		else:
			_status_label.text = "ULTRA BURST: OFF — REVERTED TO %s" % str(ent.get("id", "")).replace("_", " ").to_upper()
	_refresh_toolbar_labels()


func _apply_shadow_aura_visual() -> void:
	if is_instance_valid(arena) and arena.has_method("set_showcase_shadow_aura"):
		arena.set_showcase_shadow_aura(_shadow_aura_active)
	if is_instance_valid(_status_label):
		_status_label.text = "SHADOW AURA: %s" % ("ACTIVE (+20% DMG / +15% TAKEN)" if _shadow_aura_active else "OFF")


func trigger_current_vfx(force_tri_convergence: bool = false, hold_stage2_sec: float = 0.0) -> void:
	if _vfx_playing or not is_instance_valid(arena) or not arena.has_method("play_showcase_vfx"):
		return
	var ent := get_current_entry()
	if ent.is_empty():
		return
	var sid := str(ent.get("id", ""))
	var is_boss := bool(ent.get("is_boss", false))
	var vfx_key := "tri_convergence" if (force_tri_convergence and is_boss) else ("light_that_burns_the_sky" if _ultra_burst_active else str(ent.get("vfx", "prism_starburst")))
	_vfx_playing = true
	if is_instance_valid(_status_label):
		_status_label.text = "PLAYING VFX: %s" % vfx_key.replace("_", " ").to_upper()
	await arena.play_showcase_vfx(vfx_key, is_boss, sid, hold_stage2_sec)
	_vfx_playing = false
	if is_instance_valid(_status_label):
		_status_label.text = "PLAYED VFX: %s" % vfx_key.replace("_", " ").to_upper()


func capture_visual_check(custom_out_path: String = "") -> String:
	var ent := get_current_entry()
	var sid := str(ent.get("id", "unknown"))
	var suffix := "_shiny" if _is_shiny else ""
	var out_path := custom_out_path if not custom_out_path.is_empty() else ("res://_visual_check/showcase_%s%s.png" % [sid, suffix])
	var abs_path := ProjectSettings.globalize_path(out_path) if out_path.begins_with("res://") or out_path.begins_with("user://") else out_path
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and img.save_png(abs_path) == OK:
		if is_instance_valid(_status_label):
			_status_label.text = "SAVED: %s" % out_path.get_file()
		return abs_path
	return ""


func _apply_current_entry() -> void:
	var cat_key := _get_current_category_key()
	var ent := get_current_entry()
	if ent.is_empty():
		return
	var sid := str(ent.get("id", ""))
	var is_boss := bool(ent.get("is_boss", false))
	var custom_hue := float(ent.get("custom_hue", -1.0))
	_idle_mode = clampi(int(ent.get("idle", 0)), 0, 2)

	if is_instance_valid(arena) and arena.has_method("load_showcase_enemy"):
		arena.load_showcase_enemy(sid, is_boss, _is_shiny, _idle_mode, custom_hue)

	# Context-aware mechanic button visibility per category tab
	var is_tri_tab := (cat_key == "TRIPLE BOSSES (10)")
	var is_ub_tab := (cat_key == "ULTRA BEASTS (11)")
	var is_para_tab := (cat_key == "ANCIENT PARADOX (10)")
	var is_shad_tab := (cat_key == "SHADOW ANOMALIES (5)")
	var is_necro_tab := (cat_key == "NECROZMA FORMS (4)")

	if is_instance_valid(_overdrive_btn):
		_overdrive_btn.visible = is_tri_tab
	if is_instance_valid(_tri_btn):
		_tri_btn.visible = is_tri_tab
	if is_instance_valid(_beast_boost_btn):
		_beast_boost_btn.visible = is_ub_tab
	if is_instance_valid(_rift_entry_btn):
		_rift_entry_btn.visible = is_ub_tab
	if is_instance_valid(_proto_btn):
		_proto_btn.visible = is_para_tab
	if is_instance_valid(_shadow_btn):
		_shadow_btn.visible = is_shad_tab
	if is_instance_valid(_ultra_burst_btn):
		_ultra_burst_btn.visible = is_necro_tab
	_ultra_burst_active = bool(ent.get("is_ultra", false))

	# Auto-enable Shadow Aura on true Shadow species
	if is_shad_tab and bool(ent.get("is_shadow", false)):
		_shadow_aura_active = true
		_apply_shadow_aura_visual()
	else:
		_shadow_aura_active = false
		if is_instance_valid(arena) and arena.has_method("set_showcase_shadow_aura"):
			arena.set_showcase_shadow_aura(false)

	var resolved_mv := _resolve_signature_move_id_for_entry(ent)
	_update_vfx_hint("[V] Preview VFX: %s  |  [H] HABITAT (%d/%d)" % [resolved_mv, _habitat_idx + 1, HABITAT_IDS.size()])
	_refresh_toolbar_labels()


func _apply_shader_state() -> void:
	var ent := get_current_entry()
	var custom_hue := float(ent.get("custom_hue", -1.0))
	if is_instance_valid(arena) and arena.has_method("set_showcase_shader_state"):
		arena.set_showcase_shader_state(_is_shiny, _idle_mode, custom_hue)
	_refresh_toolbar_labels()


func _refresh_toolbar_labels() -> void:
	var ck := _get_current_category_key()
	var lst := _get_current_list()
	var ent := get_current_entry()
	var sid := str(ent.get("id", ""))
	var disp := sid.replace("_", " ").to_upper()
	if is_instance_valid(arena) and arena.get("enemy_battler") != null:
		var eb: Object = arena.get("enemy_battler")
		if is_instance_valid(eb) and not str(eb.get("display_name")).is_empty():
			disp = str(eb.get("display_name")).to_upper()

	if is_instance_valid(_cat_btn):
		_cat_btn.text = "[TAB] %s" % ck
	if is_instance_valid(_title_label):
		_title_label.text = "#%02d/%02d %s" % [_entry_idx + 1, maxi(1, lst.size()), disp]
	if is_instance_valid(_shiny_btn):
		_shiny_btn.text = "[S] SHINY: %s" % ("ON" if _is_shiny else "OFF")
		_style_toggle_btn(_shiny_btn, _is_shiny)
	if is_instance_valid(_idle_btn):
		_idle_btn.text = "[M] %s" % IDLE_MODE_NAMES[_idle_mode]
	if is_instance_valid(_overdrive_btn):
		_overdrive_btn.text = "[O] OVERDRIVE: %s" % ("ON" if _boss_overdrive else "OFF")
		_style_toggle_btn(_overdrive_btn, _boss_overdrive)
	if is_instance_valid(_beast_boost_btn):
		var b_stat := str(ent.get("boost_stat", "atk")).to_upper()
		_beast_boost_btn.text = "[B] BOOST(%s): %d/3" % [b_stat, _beast_boost_stacks]
		_style_toggle_btn(_beast_boost_btn, _beast_boost_stacks > 0)
	if is_instance_valid(_proto_btn):
		var p_stat := str(ent.get("proto_stat", "atk")).to_upper()
		_proto_btn.text = "[P] PROTO(%s): %s" % [p_stat, "ON" if _protosynthesis_active else "OFF"]
		_style_toggle_btn(_proto_btn, _protosynthesis_active)
	if is_instance_valid(_shadow_btn):
		_shadow_btn.text = "[X] SHADOW: %s" % ("ON" if _shadow_aura_active else "OFF")
		_style_toggle_btn(_shadow_btn, _shadow_aura_active)
	if is_instance_valid(_ultra_burst_btn):
		_ultra_burst_btn.text = "[U] ULTRA BURST: %s" % ("ON" if _ultra_burst_active else "OFF")
		_style_toggle_btn(_ultra_burst_btn, _ultra_burst_active)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	match ke.keycode:
		KEY_TAB, KEY_E:
			cycle_category(1)
		KEY_Q:
			cycle_category(-1)
		KEY_LEFT, KEY_A:
			cycle_entry(-1)
		KEY_RIGHT, KEY_D:
			cycle_entry(1)
		KEY_S:
			toggle_shiny()
		KEY_M, KEY_I:
			cycle_idle_mode()
		KEY_O:
			if is_instance_valid(_overdrive_btn) and _overdrive_btn.visible:
				toggle_overdrive()
		KEY_T:
			if is_instance_valid(_tri_btn) and _tri_btn.visible:
				trigger_current_vfx(true)
		KEY_B:
			if is_instance_valid(_beast_boost_btn) and _beast_boost_btn.visible:
				cycle_beast_boost()
		KEY_R:
			if is_instance_valid(_rift_entry_btn) and _rift_entry_btn.visible:
				trigger_ultra_rift_entry()
		KEY_P:
			if is_instance_valid(_proto_btn) and _proto_btn.visible:
				toggle_protosynthesis()
		KEY_X:
			if is_instance_valid(_shadow_btn) and _shadow_btn.visible:
				toggle_shadow_aura()
		KEY_U:
			if is_instance_valid(_ultra_burst_btn) and _ultra_burst_btn.visible:
				toggle_ultra_burst()
		KEY_SPACE:
			trigger_current_vfx(false)
			get_viewport().set_input_as_handled()
		KEY_V:
			_preview_current_signature_vfx()
			get_viewport().set_input_as_handled()
		KEY_H:
			var step: int = -1 if ke.shift_pressed else 1
			_cycle_arena_habitat(step)
			get_viewport().set_input_as_handled()
		KEY_F12:
			capture_visual_check()
		KEY_F1:
			if is_instance_valid(_toolbar_panel):
				_toolbar_panel.visible = not _toolbar_panel.visible
