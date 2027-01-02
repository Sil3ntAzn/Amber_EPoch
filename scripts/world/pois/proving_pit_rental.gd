class_name ProvingPitRental
extends LandmarkStageBase

## Side-Mission POI #7 — The Proving Pit — Rental Wing (res://scenes/pois/ProvingPitRental.tscn).
## Side wing to the Battle Tower / Dojo:
##  - Drafts 3 random prehistoric creatures from a 6-creature pool (including rare Fusions
##    and late-game species) inside a Carved Aged-Bronze & Dark-Basalt 9-slice Draft UI.
##  - Allows swapping 1 creature from the defeated opponent's team after each win via
##    BattleTowerManager (`draft_rental` ruleset)!
## Target Capture: _visual_check/80f_proving_pit_rental_draft.png

signal draft_pool_rolled(pool: Array[Dictionary])
signal rental_team_locked(team: Array[Dictionary])
signal opponent_swap_completed(swapped_out_name: String, swapped_in_name: String, new_team: Array[Dictionary])

const RENTAL_CANDIDATE_POOL: Array[Dictionary] = [
	{
		"species_id": "pyrodon",
		"is_fused": true,
		"head_species_id": "pyrodon",
		"body_species_id": "fulgurops",
		"display_name": "Pyrogurops",
		"types": ["Fire", "Electric"],
		"ability": "ember_rush",
		"held_item": "cinder_amber",
		"moves": ["flamethrower", "thunderbolt", "quick_attack", "dragon_claw"],
		"tag": "RARE FUSION",
	},
	{
		"species_id": "tidalyx",
		"is_fused": true,
		"head_species_id": "tidalyx",
		"body_species_id": "verdalo",
		"display_name": "Tidalalo",
		"types": ["Water", "Grass"],
		"ability": "cycad_bloom",
		"held_item": "tideglass_pearl",
		"moves": ["surf", "leaf_blade", "ice_beam", "recover"],
		"tag": "RARE FUSION",
	},
	{
		"species_id": "tyrantrum",
		"is_fused": false,
		"display_name": "Tyrantrum",
		"types": ["Rock", "Dragon"],
		"ability": "strong_jaw",
		"held_item": "focus_sash",
		"moves": ["head_smash", "dragon_claw", "crunch", "earthquake"],
		"tag": "LATE-GAME",
	},
	{
		"species_id": "ashenmaw",
		"is_fused": false,
		"display_name": "Ashenmaw",
		"types": ["Fire", "Rock"],
		"ability": "drought",
		"held_item": "amber_heart",
		"moves": ["lava_plume", "stone_edge", "earthquake", "flare_blitz"],
		"tag": "WEATHER APEX",
	},
	{
		"species_id": "monsoodon",
		"is_fused": false,
		"display_name": "Monsoodon",
		"types": ["Water", "Ice"],
		"ability": "riptide_slip",
		"held_item": "leftovers",
		"moves": ["hydro_pump", "blizzard", "aqua_jet", "protect"],
		"tag": "WEATHER APEX",
	},
	{
		"species_id": "aerodactyl",
		"is_fused": false,
		"display_name": "Aerodactyl",
		"types": ["Rock", "Flying"],
		"ability": "pressure",
		"held_item": "scope_lens",
		"moves": ["rock_slide", "aerial_ace", "crunch", "iron_head"],
		"tag": "ANCIENT SKY",
	},
]

var tower_manager: BattleTowerManager = null
var draft_pool: Array[Dictionary] = []
var selected_indices: Array[int] = []
var active_rental_team: Array[Dictionary] = []
var last_opponent_team: Array[Dictionary] = []
var current_streak: int = 0
static var _burnished_selected_sb: StyleBoxTexture = null


static func _get_burnished_selected_card_stylebox() -> StyleBoxTexture:
	## Rich burnished-bronze (#4A3312) 9-slice StyleBoxTexture with bright gold pixel border
	## so cyan RARE FUSION tags and white move/item text stay crisp and high-contrast!
	if _burnished_selected_sb != null:
		return _burnished_selected_sb
	var w := 24
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var outer_dark := Color("#160E06")
	var gold_bright := Color("#FFD866")
	var gold_mid := Color("#E2A83B")
	var bronze_rim := Color("#7C541E")
	var fill_base := Color("#4A3312")
	var fill_hatch := Color("#3E2A0E")
	var rivet_hi := Color("#FFF3B8")
	for y in range(h):
		for x in range(w):
			var on_outer := (x == 0 or y == 0 or x == w - 1 or y == h - 1)
			var on_gold := (x == 1 or y == 1 or x == w - 2 or y == h - 2)
			var on_inner_rim := (x == 2 or y == 2 or x == w - 3 or y == h - 3)
			if on_outer:
				img.set_pixel(x, y, outer_dark)
			elif on_gold:
				img.set_pixel(x, y, gold_bright if (y <= 1 or x <= 1) else gold_mid)
			elif on_inner_rim:
				img.set_pixel(x, y, bronze_rim)
			else:
				var hatch := ((x + y) % 4 == 0)
				img.set_pixel(x, y, fill_hatch if hatch else fill_base)
	# Bright gold corner rivets (3x3 corner studs)
	for corner: Vector2i in [Vector2i(2, 2), Vector2i(w - 3, 2), Vector2i(2, h - 3), Vector2i(w - 3, h - 3)]:
		img.set_pixel(corner.x, corner.y, rivet_hi)
	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.texture_margin_left = 5.0
	sb.texture_margin_right = 5.0
	sb.texture_margin_top = 5.0
	sb.texture_margin_bottom = 5.0
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	_burnished_selected_sb = sb
	return sb


func _ready() -> void:
	landmark_id = "proving_pit_rental"
	landmark_title = "PROVING PIT · RENTAL WING"
	landmark_subtitle = "DRAFT 3 CREATURES · SWAP 1 AFTER EACH WIN"
	tower_manager = BattleTowerManager.new()
	tower_manager.name = "ProvingPitTowerManager"
	add_child(tower_manager)
	super._ready()
	roll_draft_pool(0)
	if is_live_standalone_scene() and not GameState.pending_rental_exchange.is_empty():
		resume_exchange(GameState.pending_rental_exchange)
		GameState.pending_rental_exchange = {}
		open_rental_draft_ui.call_deferred()
	if QuestManager != null and not QuestManager.is_quest_completed("side_proving_pit_rental"):
		if not QuestManager.is_quest_active("side_proving_pit_rental"):
			QuestManager.start_quest("side_proving_pit_rental", false)
	add_action_hint_bar("[E] OPEN RENTAL DRAFT CONSOLE  ·  [ESC] EXIT")


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 6.2, 10.6), "rot": Vector3(-25.0, 0.0, 0.0), "fov": 36.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#211A16"),
		"ambient": Color("#766250"),
		"ambient_energy": 0.94,
		"sun_color": Color("#FFE4B2"),
		"sun_energy": 1.02,
		"sun_rot": Vector3(-42.0, -28.0, 0.0),
		"fog_enabled": false,
		"fog_color": Color("#241E1A"),
		"fog_density": 0.0,
		"glow_intensity": 0.42,
	}


func _build_landmark_geometry() -> void:
	## Warm Sandstone-and-Oak HD-2D Draft Colosseum Hall matching Professor's Lab & Battle Dojo!
	var oak_mat := make_px_mat("res://assets/interiors/house_soft_oak_floor.png", Color("#EFE2CC"), Vector3(6.0, 5.0, 1.0), 0.88)
	var slate_mat := make_px_mat("res://assets/interiors/lab_center_stone_tile.png", Color("#ABA496"), Vector3(4.0, 3.5, 1.0), 0.90)
	var wall_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.74, 0.66, 0.57))
	var wainscot := make_pixel_preset_mat("wood_plank_grain", Color("#8A5B36"), Vector3(2.2, 1.0, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var walnut := make_pixel_preset_mat("wood_plank_grain", Color("#52341E"), Vector3(1.8, 1.4, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var masonry := make_pixel_preset_mat("hearth_stone_masonry", Color("#8C7E70"), Vector3(1.4, 1.4, 1.0))
	var bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#DFB880"), Vector3(1.5, 1.0, 1.0), true, Color(0, 0, 0, 0), 0.0, true)
	var runner_mat := make_pixel_preset_mat("woven_runner_rug", Color.WHITE, Vector3(1.0, 4.0, 1.0))

	# 1. Enclosed 3-Wall Sandstone & Wainscoting Draft Hall + Inlaid Oak/Slate Floor + Crimson Runner
	add_plane(stage_root, Vector2(18.0, 15.0), Vector3(0.0, 0.0, -1.0), oak_mat)
	add_plane(stage_root, Vector2(11.6, 8.8), Vector3(0.0, 0.014, -1.4), slate_mat)
	add_plane(stage_root, Vector2(2.6, 8.4), Vector3(0.0, 0.024, 0.6), runner_mat)
	add_box(stage_root, Vector3(18.0, 5.2, 0.6), Vector3(0.0, 2.6, -6.5), wall_mat)
	add_box(stage_root, Vector3(0.6, 5.2, 15.0), Vector3(-8.8, 2.6, -0.5), wall_mat)
	add_box(stage_root, Vector3(0.6, 5.2, 15.0), Vector3(8.8, 2.6, -0.5), wall_mat)
	add_box(stage_root, Vector3(17.6, 1.15, 0.66), Vector3(0.0, 0.58, -6.44), wainscot)
	add_box(stage_root, Vector3(0.66, 1.15, 14.8), Vector3(-8.72, 0.58, -0.5), wainscot)
	add_box(stage_root, Vector3(0.66, 1.15, 14.8), Vector3(8.72, 0.58, -0.5), wainscot)
	add_box(stage_root, Vector3(18.0, 0.22, 0.72), Vector3(0.0, 5.1, -6.44), walnut)

	# Fluted Stone Pilasters, Sunlit Clerestory Windows & Hanging Honor Banners!
	var win_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_sunset_window.png")
	var wmat := StandardMaterial3D.new()
	if win_tex != null:
		wmat.albedo_texture = win_tex
		wmat.emission_texture = win_tex
	wmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wmat.emission_enabled = true
	wmat.emission = Color("#FFE2A6")
	wmat.emission_energy_multiplier = 0.22
	for wx: float in [-4.8, 4.8]:
		add_box(stage_root, Vector3(2.2, 1.75, 0.16), Vector3(wx, 3.0, -6.18), walnut)
		HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.94, 1.52), Vector3(wx, 3.0, -6.08), wmat)
		stage_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.6, -4.6), 1.6, 3.8, Vector3(22.0, -12.0 if wx < 0.0 else 12.0, 12.0), Color("#FFE2A4"), 0.12))
	for px: float in [-7.6, -2.5, 2.5, 7.6]:
		add_cyl(stage_root, 0.36, 0.42, 5.0, 10, Vector3(px, 2.5, -6.05), masonry)
		add_box(stage_root, Vector3(0.92, 0.22, 0.92), Vector3(px, 0.11, -6.05), bronze_mat)
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(2.2, 1.48), Vector3(0.0, 3.15, -6.12), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/guild_arena_plaque.png"))
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.35, 1.65), Vector3(-6.8, 2.8, -6.12), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/dojo_honor_banner.png"))
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.35, 1.65), Vector3(6.8, 2.8, -6.12), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/dojo_honor_banner.png"))

	# 2. Sculpted Carved-Bronze Draft Stage + 6 Glowing Rental Capsule Pedestals!
	add_box(stage_root, Vector3(7.4, 0.45, 2.6), Vector3(0.0, 0.225, -4.8), masonry)
	add_box(stage_root, Vector3(7.6, 0.12, 2.8), Vector3(0.0, 0.46, -4.8), bronze_mat)
	var orb_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_starter_pokeball.png")
	for ci in range(6):
		var cx: float = -3.0 + float(ci) * 1.2
		var cz: float = -3.75
		add_cyl(stage_root, 0.30, 0.36, 0.72, 10, Vector3(cx, 0.36, cz), walnut)
		add_cyl(stage_root, 0.34, 0.32, 0.08, 10, Vector3(cx, 0.74, cz), bronze_mat)
		if orb_tex != null:
			add_pixel_prop_sprite(stage_root, orb_tex, Vector3(cx, 0.82, cz), 0.44, 0.035)
		add_omni(stage_root, Vector3(cx, 1.12, cz + 0.12), Color("#FFD258") if ci % 2 == 0 else Color("#46DCF4"), 0.72, 3.0)

	# 3. Flanking Timber Spectator Benches, 4 Warm Braziers & Potted Triassic Ferns!
	for sx: float in [-6.8, 6.8]:
		add_box(stage_root, Vector3(1.1, 0.48, 5.4), Vector3(sx, 0.24, -0.2), walnut)
		add_box(stage_root, Vector3(1.18, 0.08, 5.5), Vector3(sx, 0.50, -0.2), wainscot)
	for bp: Vector3 in [Vector3(-5.2, 0.0, -4.4), Vector3(5.2, 0.0, -4.4), Vector3(-5.2, 0.0, 2.4), Vector3(5.2, 0.0, 2.4)]:
		var brazier := add_brazier(stage_root, bp, Color("#F4A236"), 1.48)
		for light: OmniLight3D in brazier.find_children("*", "OmniLight3D", true, false):
			light.light_energy = 0.82
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_plant_triassic_fern.png")
	if fern_tex != null:
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(-7.4, 0.0, 4.1), 1.45)
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(7.4, 0.0, 4.1), 1.45)

	add_omni(stage_root, Vector3(0.0, 3.8, -0.8), Color("#FFE2A8"), 0.84, 13.0)
	spawn_player_at(Vector3(0.0, 0.0, 2.22), 3)
	spawn_character_3d("trial_guide", Vector3(0.0, 0.52, -4.85), 0, 1.50)


func roll_draft_pool(seed_offset: int = 0) -> Array[Dictionary]:
	## Rolls 6 Lv.50 prehistoric rental creatures (guaranteed 2 rare Fusions + 4 late-game species!).
	draft_pool.clear()
	selected_indices.clear()
	var n := RENTAL_CANDIDATE_POOL.size()
	for i in range(6):
		var tpl: Dictionary = RENTAL_CANDIDATE_POOL[(i + seed_offset) % n]
		var sp_id := str(tpl["species_id"])
		var mon := GameState.create_creature(sp_id, 50)
		mon["display_name"] = str(tpl["display_name"])
		mon["types"] = (tpl["types"] as Array).duplicate()
		# Rentals are fixed builds. The base species' level-up moves can even
		# omit the second type of a fusion, so keep the draft's slot order.
		mon["moves"] = (tpl["moves"] as Array).duplicate()
		mon["ability"] = str(tpl["ability"])
		mon["held_item"] = str(tpl["held_item"])
		mon["is_fused"] = bool(tpl.get("is_fused", false))
		if mon["is_fused"]:
			mon["head_species_id"] = str(tpl.get("head_species_id", sp_id))
			mon["body_species_id"] = str(tpl.get("body_species_id", sp_id))
		mon["rental_tag"] = str(tpl.get("tag", "RENTAL"))
		mon["hp"] = int(mon.get("max_hp", 145))
		draft_pool.append(mon)
	draft_pool_rolled.emit(draft_pool.duplicate(true))
	return draft_pool.duplicate(true)


func resume_exchange(result: Dictionary) -> void:
	active_rental_team.assign(result.team.duplicate(true))
	last_opponent_team.assign(result.rivals.duplicate(true))
	current_streak = result.streak
	draft_pool.assign(active_rental_team + last_opponent_team)
	selected_indices = [0, 1, 2]


func toggle_draft_pick(pool_index: int) -> Array[int]:
	if current_streak > 0 and not selected_indices.has(pool_index):
		# First row is yours. At most one card from the defeated opponent.
		if pool_index >= 3 and selected_indices.any(func(i: int) -> bool: return i >= 3):
			return selected_indices.duplicate()
	if pool_index < 0 or pool_index >= draft_pool.size():
		return selected_indices.duplicate()
	if selected_indices.has(pool_index):
		selected_indices.erase(pool_index)
	elif selected_indices.size() < 3:
		selected_indices.append(pool_index)
	if is_instance_valid(_modal_layer):
		open_rental_draft_ui()
	return selected_indices.duplicate()


func confirm_draft_team(do_scene_change: bool = false) -> Dictionary:
	if selected_indices.size() != 3:
		return { "ok": false, "reason": "must_select_3" }
	active_rental_team.clear()
	for idx in selected_indices:
		active_rental_team.append((draft_pool[idx] as Dictionary).duplicate(true))
	var visitors := [
		["fulgurops", "gildodon", "verdalo"],
		["flygon", "aggron", "monsoodon"],
		["gyarados", "tyrantrum", "ashenmaw"],
		["quillark", "pyrodon", "ankylith"],
	]
	last_opponent_team.clear()
	for species in visitors[current_streak % visitors.size()]:
		var rival := GameState.create_creature(species, 50)
		rival["rental_tag"] = "CHALLENGER"
		last_opponent_team.append(rival)
	rental_team_locked.emit(active_rental_team.duplicate(true))
	if do_scene_change and GameState != null:
		if GameState.tower_party_backup.is_empty():
			GameState.tower_party_backup = GameState.party.duplicate(true)
		GameState.is_tower_run_active = true
		GameState.party = active_rental_team.duplicate(true)
		if is_inside_tree() and not str(scene_file_path).is_empty():
			GameState.snapshot_overworld_return_state(str(scene_file_path), Vector2.ZERO, Vector2.DOWN)
	var bctx := {
		"mode": "trainer",
		"is_battle_tower": true,
		"is_battle_factory": true,
		"is_simulated_bout": true,
		"rental_draft": {"team": active_rental_team.duplicate(true), "rivals": last_opponent_team.duplicate(true)},
		"rental_streak": current_streak,
		"trainer_id": "proving_pit_rental_r%d" % (current_streak + 1),
		"trainer_name": "Rental Ace Renn",
		"opening_line": "Three borrowed partners. Let's see how fast you learn their habits.",
		"in_battle_defeat_line": "That last one kept looking at your bench. Want to offer it a spot?",
		"post_battle_lines": ["You can take one of mine into the next round."],
		"arena_theme": "triassic_stadium",
		"battle_bgm": "battle_trainer",
		"party_roster": last_opponent_team.duplicate(true),
		"bp_reward": 12,
		"landmark_id": landmark_id,
	}
	return { "ok": true, "team": active_rental_team.duplicate(true), "battle_context": launch_landmark_battle(bctx, do_scene_change) }


func execute_post_win_opponent_swap(my_slot_idx: int, opp_slot_idx: int) -> Dictionary:
	## Swaps 1 rental creature for 1 creature from the defeated opponent's team after a win!
	if current_streak < 1:
		return {"ok": false, "reason": "win_required"}
	if my_slot_idx < 0 or my_slot_idx >= active_rental_team.size():
		return { "ok": false, "reason": "invalid_my_slot" }
	if opp_slot_idx < 0 or opp_slot_idx >= last_opponent_team.size():
		return { "ok": false, "reason": "invalid_opp_slot" }
	var out_name := str((active_rental_team[my_slot_idx] as Dictionary).get("display_name", "Rental"))
	var incoming: Dictionary = (last_opponent_team[opp_slot_idx] as Dictionary).duplicate(true)
	incoming["hp"] = int(incoming.get("max_hp", 145))
	var in_name := str(incoming.get("display_name", str(incoming.get("species_id", "")).capitalize()))
	active_rental_team[my_slot_idx] = incoming
	selected_indices.assign([0, 1, 2])
	selected_indices[my_slot_idx] = opp_slot_idx + 3
	opponent_swap_completed.emit(out_name, in_name, active_rental_team.duplicate(true))
	return {
		"ok": true,
		"streak": current_streak,
		"swapped_out": out_name,
		"swapped_in": in_name,
		"team": active_rental_team.duplicate(true),
	}


func _resolve_draft_sprite(mon: Dictionary) -> Texture2D:
	if bool(mon.get("is_fused", false)):
		var h_id := str(mon.get("head_species_id", mon.get("species_id", "pyrodon")))
		var b_id := str(mon.get("body_species_id", mon.get("species_id", "fulgurops")))
		var vis := FusionSpriteBuilder.build_fusion_visual(h_id, b_id, false, "", FusionSpriteBuilder.VARIANT_BADASS, 0)
		var ft := vis.get("texture") as Texture2D
		if ft != null:
			return ft
	PortedDexLoader.ensure_loaded()
	var sp := str(mon.get("species_id", "tyrantrum"))
	var tex := PortedDexLoader.get_base_sprite(sp)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp)
	return tex


func open_rental_draft_ui() -> CanvasLayer:
	## Full Carved Aged-Bronze & Dark-Basalt 9-Slice Rental Wing Draft Console (ZERO StyleBoxFlat!)
	## Carefully proportioned for exact 384x240 integer pixel layout with zero horizontal clipping!
	close_modal()
	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "ProvingPitRentalDraftUI"
	_modal_layer.layer = 84
	add_child(_modal_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.offset_left = 6.0
	margin.offset_right = -6.0
	margin.offset_top = 46.0
	margin.offset_bottom = -6.0
	_modal_layer.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "RentalDraftOuterFrame"
	frame.clip_contents = true
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	margin.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	frame.add_child(vb)

	# Top Bar: Title + Pick Counter Pill (fits comfortably within 354px inner width!)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)

	var tl := Label.new()
	tl.text = "STREAK %d  •  YOUR TEAM ABOVE, RIVALS BELOW" % current_streak if current_streak > 0 else "RENTAL DRAFT POOL — SELECT 3 PARTNERS (LV.50)"
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.clip_text = true
	tl.add_theme_font_override("font", fnt)
	tl.add_theme_font_size_override("font_size", 6)
	tl.add_theme_color_override("font_color", Color("#FFD872"))
	hdr.add_child(tl)

	var cnt_pill := PanelContainer.new()
	cnt_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cnt_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	hdr.add_child(cnt_pill)
	var cl := Label.new()
	cl.text = "DRAFTED: %d / 3" % selected_indices.size()
	cl.add_theme_font_override("font", fnt)
	cl.add_theme_font_size_override("font_size", 5)
	cl.add_theme_color_override("font_color", Color("#74F2A8") if selected_indices.size() == 3 else Color("#F4A236"))
	cnt_pill.add_child(cl)

	# 3x2 Grid of Rental Creature Draft Cards (each ~114px wide -> fits 354px with zero overflow!)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)

	var card_controls: Array[Control] = []
	for i in range(draft_pool.size()):
		var mon: Dictionary = draft_pool[i]
		var picked := selected_indices.has(i)
		var is_fused := bool(mon.get("is_fused", false))
		var card := PanelContainer.new()
		card.name = "RentalDraftCard_%d" % i
		card.clip_contents = true
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.focus_mode = Control.FOCUS_ALL
		card.add_theme_stylebox_override(
			"panel",
			_get_burnished_selected_card_stylebox() if picked else MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 4.0, 4.0, 4.0, 4.0)
		)
		var pick_idx := i
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				toggle_draft_pick(pick_idx)
			elif ev.is_action_pressed("ui_accept") or (ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo and (ev as InputEventKey).keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
				get_viewport().set_input_as_handled()
				toggle_draft_pick(pick_idx)
		)
		grid.add_child(card)
		card_controls.append(card)

		var details := VBoxContainer.new()
		details.alignment = BoxContainer.ALIGNMENT_CENTER
		details.add_theme_constant_override("separation", 2)
		card.add_child(details)
		var chb := HBoxContainer.new()
		chb.add_theme_constant_override("separation", 4)
		details.add_child(chb)

		var bezel := PanelContainer.new()
		bezel.custom_minimum_size = Vector2(30.0, 30.0)
		bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bezel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if (picked or is_fused) else "portrait_bezel_bronze", 2.0, 2.0, 2.0, 2.0)
		)
		chb.add_child(bezel)

		var spr := TextureRect.new()
		spr.texture = _resolve_draft_sprite(mon)
		spr.custom_minimum_size = Vector2(24.0, 24.0)
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bezel.add_child(spr)

		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ivb.add_theme_constant_override("separation", 1)
		chb.add_child(ivb)

		var nm := Label.new()
		nm.text = ("%s%s" % ["★ " if picked else "", str(mon.get("display_name", mon.get("species_id", ""))).to_upper()])
		nm.clip_text = true
		nm.add_theme_font_override("font", fnt)
		nm.add_theme_font_size_override("font_size", 5)
		nm.add_theme_color_override("font_color", Color("#FFE876") if picked else Color("#F6F0E4"))
		ivb.add_child(nm)

		var tag_l := Label.new()
		var t_arr := PackedStringArray()
		for tv in (mon.get("types", []) as Array):
			t_arr.append(str(tv).to_upper())
		tag_l.text = "%s" % str(mon.get("rental_tag", "RENTAL"))
		tag_l.clip_text = true
		tag_l.add_theme_font_override("font", fnt)
		tag_l.add_theme_font_size_override("font_size", 4)
		tag_l.add_theme_color_override("font_color", Color("#7EF8FF") if is_fused else Color("#F2D28C"))
		tag_l.add_theme_color_override("font_shadow_color", Color("#0C0906"))
		tag_l.add_theme_constant_override("shadow_offset_x", 1)
		tag_l.add_theme_constant_override("shadow_offset_y", 1)
		ivb.add_child(tag_l)

		var type_l := Label.new()
		type_l.text = "/".join(t_arr)
		type_l.clip_text = true
		type_l.add_theme_font_override("font", fnt)
		type_l.add_theme_font_size_override("font_size", 4)
		type_l.add_theme_color_override("font_color", Color("#FFFFFF") if picked else Color("#F2EAD3"))
		type_l.add_theme_color_override("font_shadow_color", Color("#0C0906"))
		type_l.add_theme_constant_override("shadow_offset_x", 1)
		type_l.add_theme_constant_override("shadow_offset_y", 1)
		ivb.add_child(type_l)

		var item_l := Label.new()
		item_l.text = str(mon.get("held_item", "none")).replace("_", " ").to_upper()
		item_l.clip_text = true
		item_l.add_theme_font_override("font", fnt)
		item_l.add_theme_font_size_override("font_size", 4)
		item_l.add_theme_color_override("font_color", Color("#E4EBF4") if picked else Color("#B4C6DC"))
		item_l.add_theme_color_override("font_shadow_color", Color("#0C0906"))
		item_l.add_theme_constant_override("shadow_offset_x", 1)
		item_l.add_theme_constant_override("shadow_offset_y", 1)
		ivb.add_child(item_l)

		var names := PackedStringArray()
		for move_id in mon.get("moves", []):
			var move := MoveDatabase.get_move(str(move_id))
			names.append(move.display_name if move != null else str(move_id).capitalize())
		for start in range(0, names.size(), 2):
			var attacks := Label.new()
			attacks.text = "  /  ".join(names.slice(start, start + 2))
			attacks.clip_text = true
			attacks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			attacks.add_theme_font_override("font", fnt)
			attacks.add_theme_font_size_override("font_size", 5)
			attacks.add_theme_color_override("font_color", Color("#F6F0E4"))
			details.add_child(attacks)

	# Bottom Action Bar: Post-Win Swap Info + Confirm Draft Button (zero overflow!)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	vb.add_child(foot)

	var hint := Label.new()
	hint.text = "KEEP ALL OR REPLACE ONE PICK WITH A RIVAL" if current_streak else "ONE SWAP AFTER EACH WIN • +12 BP"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.clip_text = true
	hint.add_theme_font_override("font", fnt)
	hint.add_theme_font_size_override("font_size", 5)
	hint.add_theme_color_override("font_color", Color("#D8C9AA"))
	foot.add_child(hint)

	var btn := build_bronze_button("LOCK SQUAD & ENTER", selected_indices.size() == 3, Vector2(92.0, 17.0))
	btn.add_theme_font_size_override("font_size", 5)
	btn.pressed.connect(func() -> void: confirm_draft_team(perform_scene_change or is_live_standalone_scene()))
	foot.add_child(btn)

	if not card_controls.is_empty():
		UIFocusHelper.wire_grid(card_controls, 3, false)
		for ci in range(maxi(0, card_controls.size() - 3), card_controls.size()):
			card_controls[ci].focus_neighbor_bottom = btn.get_path()
		btn.focus_neighbor_top = card_controls[card_controls.size() - 1].get_path()
		(btn if selected_indices.size() == 3 else card_controls[0]).call_deferred("grab_focus")

	return _modal_layer


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_modal_layer):
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_modal()
		return
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked:
		return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		open_rental_draft_ui()
		return
	super._unhandled_input(event)


func stage_rental_draft_showcase() -> void:
	## Deterministic framing for 80f_proving_pit_rental_draft.png:
	## 2 Rare Fusions + 1 Late-Game Tyrantrum drafted (3/3 locked ready for Proving Pit)!
	selected_indices = [0, 1, 2]
	open_rental_draft_ui()
	if QuestManager != null:
		QuestManager.show_quest_toast_pinned(
			"PROVING PIT · RENTAL",
			"3/3 Drafted (2 Rare Fusions!) — Win to unlock Opponent Swap!",
			"RENTAL",
			false
		)
