class_name HearthstoneMessHall
extends LandmarkStageBase

## Side-Mission POI #2 — The Hearthstone Mess Hall (res://scenes/pois/HearthstoneMessHall.tscn).
## Carved-stone dining hall where defeated Wardens, Rival Rory, and Professor Buckland rotate in
## daily (keyed cleanly to GameState.save_day_counter) for high-level rematches, 3-course
## multi-course battle gauntlets, and rare Held Relic rewards!
## Uses ONLY carved aged-bronze & dark-basalt 9-slice StyleBoxTexture panels!
## Target Capture: _visual_check/80d_hearthstone_mess_hall.png

signal daily_guest_challenged(guest_id: String, course_index: int, battle_context: Dictionary)
signal daily_gauntlet_reward_claimed(day_num: int, relic_id: String)

const ROTATING_GUEST_POOL: Array[Dictionary] = [
	{
		"id": "warden_taro",
		"name": "Warden Monty",
		"role": "warden_taro",
		"title": "Ochre Town Fossil-Smith",
		"course_name": "Course I · Obsidian Pepper Stew",
		"ace": "tricerock",
		"team": ["ashenmaw", "tricerock", "ankylith"],
		"level": 66,
		"relic_reward": "cinder_amber",
		"relic_label": "Cinder Amber",
		"quote": "Pull up a bench! Nothing tempers a bond like magma-spiced stew and a full-strength rematch!",
	},
	{
		"id": "rival_vex",
		"name": "Rival Rory",
		"role": "rival_vex",
		"title": "Kindle Isles Rival",
		"course_name": "Course II · Caldera Flame Skewers",
		"ace": "spinosurge",
		"team": ["aerodactyl", "fulgurops", "spinosurge"],
		"level": 68,
		"relic_reward": "tideglass_pearl",
		"relic_label": "Nautilus Pearl",
		"quote": "Hmph—still chasing my shadow even at lunch? Fine: loser covers the feast tab, and I'm keeping my win streak intact!",
	},
	{
		"id": "prof_ginkgo",
		"name": "Prof. von Valencius",
		"role": "prof_ginkgo",
		"title": "Paleo-Tech Director",
		"course_name": "Course III · Ancient Amber Tart",
		"ace": "gildodon",
		"team": ["gildodon", "enhydrug", "spinosurge"],
		"level": 70,
		"relic_reward": "amber_heart",
		"relic_label": "Amber Heart",
		"quote": "Field data is best verified between courses! Let me test how far your partners have grown!",
	},
	{
		"id": "warden_glacia",
		"name": "Warden Ingrid",
		"role": "warden_glacia",
		"title": "Whitecap Village Glacier Warden",
		"course_name": "Course I · Permafrost Berry Broth",
		"ace": "cryodon",
		"team": ["cryobreon", "weavile", "cryodon"],
		"level": 68,
		"relic_reward": "fernspindle_charm",
		"relic_label": "Fernspindle Charm",
		"quote": "Even Whitecap Village's chill melts beside this hearth. Shall we spar before dessert?",
	},
	{
		"id": "warden_volt",
		"name": "Warden Winnie",
		"role": "warden_volt",
		"title": "Fernhollow Volt Warden",
		"course_name": "Course II · Charged Sap Fritters",
		"ace": "fulgurops",
		"team": ["pteravolt", "ankylith", "fulgurops"],
		"level": 69,
		"relic_reward": "leftovers",
		"relic_label": "Leftovers",
		"quote": "Three courses, zero cooldown mercy—let's light up the dining hall!",
	},
]

var todays_guests: Array[Dictionary] = []
var current_course_index: int = 0
var _guest_sprites: Array[Sprite3D] = []
var _hearth_light: OmniLight3D = null
var noticeboard_gag: AmberEpochGagInteractable = null


func _ready() -> void:
	landmark_id = "hearthstone_mess_hall"
	landmark_title = "THE HEARTHSTONE MESS HALL"
	landmark_subtitle = "DAILY REMATCH ROSTER · MULTI-COURSE GAUNTLET"
	_compute_daily_guests()
	super._ready()
	add_action_hint_bar("[E] DAILY FEAST ROSTER  ·  [N] 1-STAR NOTICEBOARD  ·  [ESC] EXIT")
	if QuestManager != null and not QuestManager.is_quest_completed("side_hearthstone_mess_hall"):
		if not QuestManager.is_quest_active("side_hearthstone_mess_hall"):
			QuestManager.start_quest("side_hearthstone_mess_hall", false)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 5.8, 10.4), "rot": Vector3(-24.0, 0.0, 0.0), "fov": 36.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#1C130E"),
		"ambient": Color("#6A4B34"),
		"ambient_energy": 0.96,
		"sun_color": Color("#FFD69B"),
		"sun_energy": 1.32,
		"sun_rot": Vector3(-42.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#241812"),
		"fog_density": 0.008,
		"glow_intensity": 0.58,
	}


const COURSE_NUMERALS: Array[String] = ["Course I", "Course II", "Course III"]


func _course_rank(course_name: String) -> int:
	if course_name.begins_with("Course I ") or course_name.begins_with("Course I ·"):
		return 0
	if course_name.begins_with("Course II ") or course_name.begins_with("Course II ·"):
		return 1
	if course_name.begins_with("Course III ") or course_name.begins_with("Course III ·"):
		return 2
	return 1


func _extract_dish_name(course_name: String) -> String:
	var sep_idx := course_name.find("·")
	if sep_idx >= 0:
		return course_name.substr(sep_idx + 1).strip_edges()
	return course_name.strip_edges()


func _compute_daily_guests() -> void:
	var day_num := QuestManager.get_daily_seed_day() if QuestManager != null else (GameState.save_day_counter if GameState != null else 1)
	todays_guests.clear()
	var n := ROTATING_GUEST_POOL.size()
	var picked: Array[Dictionary] = []
	for slot in range(3):
		var idx := (day_num - 1 + slot) % n
		picked.append((ROTATING_GUEST_POOL[idx] as Dictionary).duplicate(true))
	# Sort left-to-right chronologically: Course I -> Course II -> Course III
	picked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _course_rank(str(a.get("course_name", ""))) < _course_rank(str(b.get("course_name", "")))
	)
	for slot in range(picked.size()):
		var g: Dictionary = picked[slot]
		var dish := _extract_dish_name(str(g.get("course_name", "")))
		g["course_name"] = "%s · %s" % [COURSE_NUMERALS[mini(slot, 2)], dish]
		todays_guests.append(g)


func get_todays_guests() -> Array[Dictionary]:
	if todays_guests.is_empty():
		_compute_daily_guests()
	return todays_guests.duplicate(true)


func refresh_for_current_day() -> Array[Dictionary]:
	_compute_daily_guests()
	_rebuild_guest_sprites()
	return get_todays_guests()


func _build_landmark_geometry() -> void:
	var floor_mat := make_pixel_preset_mat("hearth_stone_masonry", Color("#A8907A"), Vector3(8.0, 6.0, 1.0))
	var wall_mat := make_pixel_preset_mat("hearth_stone_masonry", Color("#907A68"), Vector3(1.1, 1.1, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var wood_mat := make_pixel_preset_mat("wood_plank_grain", Color("#DCAC7A"), Vector3(1.4, 1.4, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#E2BA82"), Vector3(1.5, 1.0, 1.0), true, Color(0, 0, 0, 0), 0.0, true)
	var iron_mat := make_pixel_preset_mat("iron_riveted_plate", Color("#98A0B2"), Vector3(2.0, 1.0, 1.0), true)
	var runner_floor_mat := make_pixel_preset_mat("woven_runner_rug", Color.WHITE, Vector3(1.0, 4.0, 1.0))
	var runner_table_mat := make_pixel_preset_mat("woven_runner_rug", Color("#F4E4CE"), Vector3(1.0, 3.0, 1.0))
	var soot_mat := make_pixel_preset_mat("hearth_dark_soot", Color("#6A5854"), Vector3(2.0, 1.5, 1.0))
	var stew_glow := make_pixel_preset_mat("crystal_faceted_amber", Color("#FFAE3E"), Vector3(1.5, 1.5, 1.0), false, Color("#FF741A"), 0.85)
	stew_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Stone Hearth Masonry Floor, Woven Center Floor Runner & Timber-Framed Masonry Walls!
	add_plane(stage_root, Vector2(20.0, 16.0), Vector3(0.0, 0.0, -1.0), floor_mat)
	add_plane(stage_root, Vector2(2.6, 9.2), Vector3(0.0, 0.02, 0.6), runner_floor_mat)
	add_box(stage_root, Vector3(18.0, 5.2, 0.65), Vector3(0.0, 2.6, -6.2), wall_mat)
	add_box(stage_root, Vector3(0.65, 5.2, 15.0), Vector3(-9.0, 2.6, 0.0), wall_mat)
	add_box(stage_root, Vector3(0.65, 5.2, 15.0), Vector3(9.0, 2.6, 0.0), wall_mat)

	# Roaring Carved-Stone Grand Hearth Fireplace with Pixel-Art Flame Sprites cleanly visible above the counter!
	add_box(stage_root, Vector3(4.2, 3.6, 1.25), Vector3(0.0, 1.8, -5.6), wall_mat)
	add_box(stage_root, Vector3(4.55, 0.34, 1.48), Vector3(0.0, 2.75, -5.5), bronze_mat)
	add_box(stage_root, Vector3(2.4, 1.65, 0.85), Vector3(0.0, 1.45, -5.2), soot_mat)
	add_box(stage_root, Vector3(2.15, 0.24, 0.42), Vector3(0.0, 0.96, -4.68), iron_mat)
	var flame_main := Pixel3DMaterials.get_pixel_flame_tex(Color("#FF7A1C"))
	var flame_amber := Pixel3DMaterials.get_pixel_flame_tex(Color("#FFB638"))
	add_pixel_prop_sprite(stage_root, flame_main, Vector3(0.0, 1.06, -4.62), 1.38, 0.05)
	add_pixel_prop_sprite(stage_root, flame_amber, Vector3(-0.62, 1.04, -4.65), 1.02, 0.04)
	add_pixel_prop_sprite(stage_root, flame_amber, Vector3(0.62, 1.04, -4.65), 1.04, 0.04)
	_hearth_light = add_omni(stage_root, Vector3(0.0, 1.85, -4.2), Color("#FF8A2C"), 2.4, 12.5)

	# Twin Long Planked-Oak & Riveted-Bronze Feast Tables with Woven Runners, Cauldrons & Pixel Food/Mugs!
	var mug_tex := Pixel3DMaterials.get_wooden_mug_tex()
	for side_idx in range(2):
		var tx: float = -3.8 if side_idx == 0 else 3.8
		add_box(stage_root, Vector3(2.4, 0.18, 5.6), Vector3(tx, 0.92, -1.2), wood_mat)
		add_box(stage_root, Vector3(1.12, 0.03, 5.2), Vector3(tx, 1.025, -1.2), runner_table_mat, Vector3.ZERO, false)
		for lz: float in [-3.4, 1.0]:
			add_box(stage_root, Vector3(0.24, 0.92, 0.24), Vector3(tx - 0.95, 0.46, lz), bronze_mat)
			add_box(stage_root, Vector3(0.24, 0.92, 0.24), Vector3(tx + 0.95, 0.46, lz), bronze_mat)
		# Steaming Riveted-Iron Stew Cauldron
		add_cyl(stage_root, 0.36, 0.42, 0.38, 10, Vector3(tx, 1.18, -2.4), iron_mat)
		add_cyl(stage_root, 0.30, 0.30, 0.05, 10, Vector3(tx, 1.38, -2.4), stew_glow, Vector3.ZERO, false)
		# Crisp pixel-art banquet platters & frothy wooden mugs lined along each feast table!
		add_pixel_prop_sprite(stage_root, Pixel3DMaterials.get_feast_platter_tex(side_idx), Vector3(tx - 0.12, 1.03, -0.75), 0.56)
		add_pixel_prop_sprite(stage_root, Pixel3DMaterials.get_feast_platter_tex((side_idx + 1) % 3), Vector3(tx + 0.10, 1.03, 0.55), 0.54)
		add_pixel_prop_sprite(stage_root, mug_tex, Vector3(tx + 0.62, 1.03, -1.20), 0.38)
		add_pixel_prop_sprite(stage_root, mug_tex, Vector3(tx - 0.60, 1.03, 0.15), 0.38)
		add_pixel_prop_sprite(stage_root, mug_tex, Vector3(tx + 0.58, 1.03, 0.92), 0.38)
		add_brazier(stage_root, Vector3(tx, 0.0, -5.0), Color("#FF9B32"), 1.35)

	# Center Planked-Wood Feast Counter tucked behind the hearth seating with Pixel Tart & Mugs!
	add_box(stage_root, Vector3(3.6, 0.86, 1.1), Vector3(0.0, 0.43, -3.95), wood_mat)
	add_box(stage_root, Vector3(3.75, 0.12, 1.25), Vector3(0.0, 0.88, -3.95), bronze_mat)
	add_pixel_prop_sprite(stage_root, Pixel3DMaterials.get_feast_platter_tex(2), Vector3(0.0, 0.94, -3.85), 0.54)
	add_pixel_prop_sprite(stage_root, mug_tex, Vector3(-1.15, 0.94, -3.82), 0.38)
	add_pixel_prop_sprite(stage_root, mug_tex, Vector3(1.15, 0.94, -3.82), 0.38)

	# 3D Pixel-Art Carved-Bronze Noticeboard on the left stone wall (holds the notorious 1-Star Review!)
	add_box(stage_root, Vector3(1.85, 1.25, 0.12), Vector3(-5.8, 2.35, -5.84), bronze_mat)
	add_box(stage_root, Vector3(1.62, 1.02, 0.14), Vector3(-5.8, 2.35, -5.81), wood_mat)
	var paper_mat := make_pixel_preset_mat("woven_runner_rug", Color("#FFF3D4"), Vector3(1.0, 1.0, 1.0))
	add_box(stage_root, Vector3(0.46, 0.56, 0.04), Vector3(-6.08, 2.40, -5.73), paper_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(0.42, 0.44, 0.04), Vector3(-5.48, 2.26, -5.73), paper_mat, Vector3.ZERO, false)
	if not is_instance_valid(noticeboard_gag):
		noticeboard_gag = AmberEpochGagInteractable.new()
		noticeboard_gag.name = "MessHallYelpNoticeboard"
		noticeboard_gag.gag_type = AmberEpochGagInteractable.GagType.MESS_HALL_YELP
		noticeboard_gag.visible = false # Visualized by the 3D wall noticeboard above
		add_child(noticeboard_gag)

	# Spawn Today's 3 Rotating VIP Guests aligned directly above Course I (left), Course II (center), Course III (right)!
	spawn_player_at(Vector3(0.0, 0.0, 3.6), 3)
	_rebuild_guest_sprites()


func _rebuild_guest_sprites() -> void:
	if not is_instance_valid(stage_root):
		return
	for old_sp in _guest_sprites:
		if is_instance_valid(old_sp):
			old_sp.queue_free()
	_guest_sprites.clear()
	var seat_positions: Array[Vector3] = [
		Vector3(-2.35, 0.0, -1.75),
		Vector3(0.0, 0.0, -2.05),
		Vector3(2.35, 0.0, -1.75),
	]
	for gi in range(mini(3, todays_guests.size())):
		var g: Dictionary = todays_guests[gi]
		var sp := spawn_character_3d(str(g["role"]), seat_positions[gi], 0, 1.56)
		_guest_sprites.append(sp)


func _on_landmark_process(_delta: float) -> void:
	if is_instance_valid(_hearth_light):
		_hearth_light.light_energy = 2.6 + sin(_anim_t * 7.2) * 0.28


func open_daily_mess_hall_menu() -> CanvasLayer:
	## Opens the Carved Aged-Bronze & Dark-Basalt 9-slice Daily Roster & Multi-Course Menu!
	close_modal()
	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "HearthstoneMessHallMenu"
	_modal_layer.layer = 84
	add_child(_modal_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var day_num := QuestManager.get_daily_seed_day() if QuestManager != null else 1
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -108.0
	margin.offset_bottom = -6.0
	margin.offset_left = 10.0
	margin.offset_right = -10.0
	_modal_layer.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "MessHallRosterFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 8.0, 11.0, 8.0))
	margin.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	frame.add_child(vb)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	var title := Label.new()
	title.text = "HEARTHSTONE DAILY FEAST GAUNTLET — DAY %d ROTATION" % day_num
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", fnt)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color("#FFD872"))
	hdr.add_child(title)

	var pill := PanelContainer.new()
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	hdr.add_child(pill)
	var pl := Label.new()
	var wins := QuestManager.feast_wins()
	pl.text = "%d/3 COURSES CLEARED" % wins.size()
	pl.add_theme_font_override("font", fnt)
	pl.add_theme_font_size_override("font_size", 5)
	pl.add_theme_color_override("font_color", Color("#76F4FF"))
	pill.add_child(pl)

	var nb_btn := Button.new()
	nb_btn.name = "MessHallNoticeboardButton"
	nb_btn.text = "NOTICEBOARD ★"
	nb_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nb_btn.add_theme_font_override("font", fnt)
	nb_btn.add_theme_font_size_override("font_size", 5)
	nb_btn.add_theme_color_override("font_color", Color("#FFE07A"))
	nb_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	nb_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	nb_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	nb_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	nb_btn.pressed.connect(inspect_noticeboard)
	hdr.add_child(nb_btn)

	# 3 Daily Rotating Guest Cards (strictly 9-slice StyleBoxTexture!)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 6)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(cards)

	for i in range(mini(3, todays_guests.size())):
		var g: Dictionary = todays_guests[i]
		var card := PanelContainer.new()
		card.name = "MessHallGuestCard_%d" % i
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if i == current_course_index else "plaque_slate_row", 6.0, 4.0, 6.0, 4.0)
		)
		cards.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2)
		card.add_child(cvb)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 4)
		cvb.add_child(top_r)

		# Crisp Ace Creature Mini Icon
		PortedDexLoader.ensure_loaded()
		var ace_tex := PortedDexLoader.get_base_sprite(str(g["ace"]))
		if ace_tex == null:
			ace_tex = BW2SpriteAtlas.get_species_texture(str(g["ace"]))
		if ace_tex != null:
			var ic := TextureRect.new()
			ic.texture = ace_tex
			ic.custom_minimum_size = Vector2(20.0, 20.0)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			top_r.add_child(ic)

		var nvb := VBoxContainer.new()
		nvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nvb.add_theme_constant_override("separation", 1)
		top_r.add_child(nvb)

		var nm := Label.new()
		nm.text = "%s  LV.%d" % [str(g["name"]).to_upper(), int(g["level"])]
		nm.add_theme_font_override("font", fnt)
		nm.add_theme_font_size_override("font_size", 6)
		nm.add_theme_color_override("font_color", Color("#FFE876") if i == current_course_index else Color("#F6F0E4"))
		nvb.add_child(nm)

		var crs := Label.new()
		crs.text = str(g["course_name"])
		crs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		crs.max_lines_visible = 2
		crs.add_theme_font_override("font", fnt)
		crs.add_theme_font_size_override("font_size", 5)
		crs.add_theme_color_override("font_color", Color("#E6C68C"))
		nvb.add_child(crs)

		var rw := Label.new()
		rw.text = ("EARNED: " if i in wins else "REWARD: ") + str(g["relic_label"]).to_upper()
		rw.add_theme_font_override("font", fnt)
		rw.add_theme_font_size_override("font_size", 5)
		rw.add_theme_color_override("font_color", Color("#74F2A8"))
		cvb.add_child(rw)

		# Team Roster Preview + Guest Quote so every card reads richly with zero empty void!
		var q_lbl := Label.new()
		q_lbl.text = "\"%s\"" % str(g.get("quote", ""))
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_lbl.max_lines_visible = 3
		q_lbl.add_theme_font_override("font", fnt)
		q_lbl.add_theme_font_size_override("font_size", 5)
		q_lbl.add_theme_color_override("font_color", Color("#D8CEBC"))
		cvb.add_child(q_lbl)

		var ch_btn := build_bronze_button("REMATCH" if i in wins else "CHALLENGE", i not in wins, Vector2(68.0, 14.0))
		ch_btn.name = "ChallengeGuestBtn_%d" % i
		var cap_i := i
		ch_btn.pressed.connect(func() -> void:
			close_modal()
			challenge_daily_guest(cap_i, perform_scene_change or DisplayServer.get_name() != "headless")
		)
		cvb.add_child(ch_btn)

	return _modal_layer


func inspect_noticeboard() -> String:
	## Triggers the pinned 1-Star Review gag on The Hearthstone Mess Hall Noticeboard!
	if not is_instance_valid(noticeboard_gag):
		noticeboard_gag = AmberEpochGagInteractable.new()
		noticeboard_gag.name = "MessHallYelpNoticeboard"
		noticeboard_gag.gag_type = AmberEpochGagInteractable.GagType.MESS_HALL_YELP
		noticeboard_gag.visible = false
		add_child(noticeboard_gag)
	noticeboard_gag.interact(null)
	var review_msg := noticeboard_gag.get_last_toast()
	if DisplayServer.get_name() != "headless" and not review_msg.is_empty():
		show_bronze_dialogue("HEARTHSTONE NOTICEBOARD", "[PINNED GUEST REVIEW]", review_msg)
	return review_msg


func challenge_daily_guest(guest_slot: int, do_scene_change: bool = false) -> Dictionary:
	var idx := clampi(guest_slot, 0, maxi(0, todays_guests.size() - 1))
	var g: Dictionary = todays_guests[idx]
	current_course_index = idx
	var roster: Array[Dictionary] = []
	for sp_v in (g.get("team", ["ashenmaw"]) as Array):
		roster.append(GameState.create_creature(str(sp_v), int(g["level"])))
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": "mess_hall_%s_day_%d" % [str(g["id"]), QuestManager.get_daily_seed_day() if QuestManager != null else 1],
		"trainer_name": "%s (%s)" % [str(g["name"]), str(g["course_name"])],
		"arena_theme": "triassic_stadium",
		"battle_bgm": "battle_apex_warden",
		"party_roster": roster,
		"feast_day": QuestManager.get_daily_seed_day(),
		"feast_seat": idx,
		"reward_relic_id": str(g["relic_reward"]),
		"landmark_id": landmark_id,
		"return_scene_path": "res://scenes/pois/HearthstoneMessHall.tscn",
	}
	daily_guest_challenged.emit(str(g["id"]), idx, bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_modal_layer):
			close_modal()
		else:
			return_to_overworld_zone("res://scenes/overworld/ochrebasin.tscn")
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_N:
			get_viewport().set_input_as_handled()
			inspect_noticeboard()
			return
		elif kc == KEY_E and not is_instance_valid(_modal_layer):
			get_viewport().set_input_as_handled()
			open_daily_mess_hall_menu()
			return


func claim_daily_gauntlet_relic(guest_slot: int = 0) -> Dictionary:
	var idx := clampi(guest_slot, 0, maxi(0, todays_guests.size() - 1))
	var g: Dictionary = todays_guests[idx]
	var relic_id := str(g["relic_reward"])
	var day_num := QuestManager.get_daily_seed_day() if QuestManager != null else 1
	if not QuestManager.record_feast_victory({"feast_day": day_num, "feast_seat": idx, "reward_relic_id": relic_id}):
		return {"ok": false, "reason": "already_claimed"}
	daily_gauntlet_reward_claimed.emit(day_num, relic_id)
	return { "ok": true, "day": day_num, "relic_id": relic_id, "guest": str(g["name"]) }


func stage_mess_hall_showcase() -> void:
	## Deterministic framing for 80d_hearthstone_mess_hall.png!
	current_course_index = 1
	open_daily_mess_hall_menu()
	if QuestManager != null:
		QuestManager.show_quest_toast_pinned(
			"FEAST OF THE WARDENS",
			"Day %d Guests Seated — Clear 3 courses for rare relics!" % (QuestManager.get_daily_seed_day()),
			"DAILY",
			false
		)
