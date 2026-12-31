class_name ClassicHomagePayloads
extends RefCounted

## Shared battle payload builders, OfficialAudioLoader wrappers, procedural pixel icons,
## and carved-bronze choice modals for all 8 Classic Overworld Homage Events (A-H).

const ALDER_ROSTER_SPECS: Array[Dictionary] = [
	{ "species_id": "accelgor",   "level": 78, "moves": ["bug_buzz", "focus_blast", "energy_ball", "recover"] },
	{ "species_id": "bouffalant", "level": 78, "moves": ["head_charge", "earthquake", "megahorn", "stone_edge"] },
	{ "species_id": "druddigon",  "level": 79, "moves": ["dragon_claw", "crunch", "superpower", "flamethrower"] },
	{ "species_id": "vanilluxe",  "level": 79, "moves": ["blizzard", "flash_cannon", "ice_beam", "acid_armor"] },
	{ "species_id": "escavalier", "level": 80, "moves": ["megahorn", "iron_head", "x_scissor", "swords_dance"] },
	{ "species_id": "volcarona",  "level": 82, "moves": ["quiver_dance", "fiery_dance", "bug_buzz", "hurricane"], "is_ace": true },
]

const VOLO_ROSTER_SPECS: Array[Dictionary] = [
	{ "species_id": "spiritomb", "level": 80, "moves": ["shadow_ball", "dark_pulse", "calm_mind", "will_o_wisp"] },
	{ "species_id": "roserade",  "level": 80, "moves": ["energy_ball", "sludge_bomb", "dazzling_gleam", "synthesis"] },
	{ "species_id": "arcanine",  "level": 81, "moves": ["flare_blitz", "extreme_speed", "crunch", "wild_charge"] },
	{ "species_id": "togekiss",  "level": 81, "moves": ["air_slash", "aura_sphere", "moonblast", "roost"] },
	{ "species_id": "lucario",   "level": 82, "moves": ["aura_sphere", "close_combat", "flash_cannon", "extreme_speed"] },
	{ "species_id": "garchomp",  "level": 84, "moves": ["dragon_claw", "earthquake", "stone_edge", "swords_dance"], "is_ace": true },
]

static var _tex_pokeball: Texture2D = null
static var _tex_keystone: Texture2D = null
static var _tex_flute: Texture2D = null
static var _tex_ripple: ImageTexture = null


static func _build_party_from_specs(specs: Array[Dictionary]) -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	for spec: Dictionary in specs:
		var sid := str(spec.get("species_id", "kindlony")).strip_edges().to_lower()
		var lv := int(spec.get("level", 75))
		var mon: Dictionary = GameState.create_creature(sid, lv) if GameState != null else { "species_id": sid, "level": lv }
		var valid_moves: Array[String] = []
		for raw_m in (spec.get("moves", []) as Array):
			var mid := str(raw_m).strip_edges().to_lower()
			if not mid.is_empty() and MoveDatabase.get_move(mid) != null:
				valid_moves.append(mid)
		if valid_moves.size() >= 2:
			mon["moves"] = valid_moves
		if bool(spec.get("is_ace", false)):
			mon["is_ace"] = true
		roster.append(mon)
	return roster


static func _build_static_wild_encounter(species_id: String, level: int, force_shiny: bool = false) -> Dictionary:
	var sid := species_id.strip_edges().to_lower()
	var mon: Dictionary = GameState.create_creature(sid, level) if GameState != null else { "species_id": sid, "level": level }
	if force_shiny:
		mon["is_shiny"] = true
	return mon


static func build_red_gyarados_payload(return_scene: String = "res://scenes/overworld/tideglass_cove.tscn") -> Dictionary:
	var enc := _build_static_wild_encounter("gyarados", 40, true)
	return {
		"mode": "wild",
		"homage_event_id": "red_gyarados",
		"species_id": "gyarados",
		"enemy_species_id": "gyarados",
		"level": 40,
		"is_static": true,
		"is_shiny": true,
		"force_shiny": true,
		"can_catch": true,
		"habitat": "coastal_lagoon",
		"habitat_id": "coastal_lagoon",
		"battle_bgm": "johto_legend_battle",
		"battle_bgm_fallback": "legendary_battle_default",
		"encounter": enc,
		"return_scene_path": return_scene,
		"source": "homage_red_gyarados",
	}


static func build_alder_cottage_payload(return_scene: String = "res://scenes/overworld/tideglass_cove.tscn") -> Dictionary:
	var roster := _build_party_from_specs(ALDER_ROSTER_SPECS)
	return {
		"mode": "trainer",
		"is_trainer_battle": true,
		"is_superboss": true,
		"battle_type": "superboss",
		"homage_event_id": "alder_cottage",
		"trainer_id": "alder",
		"trainer_role": "alder",
		"trainer_name": "Champion Alder",
		"portrait_path": "res://assets/characters/bw2/portraits/alder_portrait.png",
		"prize_money": 15000 if (GameState != null and GameState.alder_cottage_defeated) else 50000,
		"habitat": "coastal_lagoon",
		"habitat_id": "coastal_lagoon",
		"battle_bgm": "alder_battle",
		"battle_bgm_fallback": "rival_battle",
		"ace_send_out_quote": "Volcarona! Let our blazing spirit shine across the cove!",
		"party_roster": roster,
		"return_scene_path": return_scene,
		"source": "homage_alder_cottage",
	}


static func build_volo_sanctum_payload(return_scene: String = "res://scenes/pois/KindleMuseum.tscn") -> Dictionary:
	var roster := _build_party_from_specs(VOLO_ROSTER_SPECS)
	return {
		"mode": "trainer",
		"is_trainer_battle": true,
		"is_superboss": true,
		"battle_type": "superboss",
		"homage_event_id": "volo_sanctum",
		"trainer_id": "volo",
		"trainer_role": "volo",
		"trainer_name": "Wielder Volo",
		"portrait_path": "res://assets/characters/bw2/portraits/volo_portrait.png",
		"prize_money": 18000 if (GameState != null and GameState.volo_sanctum_defeated) else 60000,
		"habitat": "obsidian_badlands",
		"habitat_id": "obsidian_badlands",
		"battle_bgm": "volo_battle",
		"battle_bgm_fallback": "pif_cynthia_battle",
		"ace_send_out_quote": "Garchomp! Show them the resolve that tore open the sky!",
		"party_roster": roster,
		"chained_encounter": {
			"species_id": "giratina",
			"level": 85,
			"uncatchable": true,
			"allow_catch": false,
			"is_legendary": true,
			"ability": "pressure",
			"moves": ["shadow_force", "dragon_pulse", "aura_sphere", "earth_power"],
			"intro_banner": "A DISTORTION TEARS OPEN! GIRATINA STRIKES AT VOLO'S COMMAND!",
		},
		"return_scene_path": return_scene,
		"source": "homage_volo_sanctum",
	}


static func build_shiny_haxorus_payload(return_scene: String = "res://scenes/pois/AmberPreserveSanctuary.tscn") -> Dictionary:
	var enc := _build_static_wild_encounter("haxorus", 60, true)
	return {
		"mode": "wild",
		"homage_event_id": "shiny_haxorus",
		"species_id": "haxorus",
		"enemy_species_id": "haxorus",
		"level": 60,
		"is_static": true,
		"is_shiny": true,
		"force_shiny": true,
		"can_catch": true,
		"habitat": "amber_canopy",
		"habitat_id": "amber_canopy",
		"battle_bgm": "legendary_battle_default",
		"encounter": enc,
		"return_scene_path": return_scene,
		"source": "homage_shiny_haxorus",
	}


static func build_ruin_volcarona_payload(return_scene: String = "res://scenes/landmarks/SparkcragSanctum.tscn") -> Dictionary:
	var lv: int = GameState.get_ruin_volcarona_level() if GameState != null else 35
	var enc := _build_static_wild_encounter("volcarona", lv, false)
	return {
		"mode": "wild",
		"homage_event_id": "ruin_volcarona",
		"species_id": "volcarona",
		"enemy_species_id": "volcarona",
		"level": lv,
		"is_static": true,
		"can_catch": true,
		"habitat": "volcanic_caldera",
		"habitat_id": "volcanic_caldera",
		"battle_bgm": "legendary_battle_default",
		"encounter": enc,
		"return_scene_path": return_scene,
		"source": "homage_ruin_volcarona",
	}


static func build_chonk_roadblock_payload(
	return_scene: String = "res://scenes/overworld/route_1.tscn",
	level: int = 35,
	force_shiny: bool = false
) -> Dictionary:
	# Dedicated 50% shiny chance for static Chonk 2.0 encounters (or guaranteed if previously fled/lost as Shiny!).
	var already_locked_shiny := GameState != null and GameState.has_method("has_flag") and GameState.has_flag("chonk_2_0_shiny_locked")
	var shiny: bool = true if (force_shiny or already_locked_shiny) else ChonkSpeciesDB.roll_static_shiny()
	var enc := _build_static_wild_encounter("chonk_2_0", level, shiny)
	enc["held_item"] = "sweet_strawberry"
	enc["held_relic"] = "sweet_strawberry"
	return {
		"mode": "wild",
		"homage_event_id": "sleeping_snorlax",
		"species_id": "chonk_2_0",
		"enemy_species_id": "chonk_2_0",
		"level": level,
		"ability": "gluttony",
		"held_item": "sweet_strawberry",
		"signature_item": "sweet_strawberry",
		"is_static": true,
		"is_shiny": shiny,
		"can_catch": true,
		"flag_on_capture": "chonk_2_0_caught",
		"habitat": "triassic_basin",
		"habitat_id": "triassic_basin",
		"battle_bgm": "battle_wild",
		"encounter": enc,
		"return_scene_path": return_scene,
		"source": "chonk_roadblock",
	}


static func build_sleeping_snorlax_payload(return_scene: String = "res://scenes/overworld/route_1.tscn") -> Dictionary:
	return build_chonk_roadblock_payload(return_scene, 35)


static func build_spiritomb_cairn_payload(return_scene: String = "res://scenes/pois/ObsidianOssuary.tscn") -> Dictionary:
	var enc := _build_static_wild_encounter("spiritomb", 50, false)
	return {
		"mode": "wild",
		"homage_event_id": "spiritomb_cairn",
		"species_id": "spiritomb",
		"enemy_species_id": "spiritomb",
		"level": 50,
		"is_static": true,
		"can_catch": true,
		"habitat": "obsidian_badlands",
		"habitat_id": "obsidian_badlands",
		"battle_bgm": "legendary_battle_default",
		"encounter": enc,
		"return_scene_path": return_scene,
		"source": "homage_spiritomb_cairn",
	}


static func build_ambush_ball_payload(
	ambush_id: String,
	species_id: String,
	level: int = 32,
	habitat: String = "coastal_lagoon",
	return_scene: String = ""
) -> Dictionary:
	var sid := species_id.strip_edges().to_lower()
	var enc := _build_static_wild_encounter(sid, level, false)
	return {
		"mode": "wild",
		"homage_event_id": "ambush_item_ball",
		"ambush_id": ambush_id.strip_edges().to_lower(),
		"species_id": sid,
		"enemy_species_id": sid,
		"level": level,
		"is_static": true,
		"can_catch": true,
		"habitat": habitat,
		"habitat_id": habitat,
		"encounter": enc,
		"return_scene_path": return_scene,
		"source": "homage_ambush_ball",
	}


static func play_official_cry(species_id: String) -> bool:
	var clean := species_id.strip_edges().to_lower()
	var stream: AudioStream = OfficialAudioLoader.load_stream("cries", clean, false)
	if stream != null and AudioManager != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx(stream)
		return true
	if AudioManager != null and AudioManager.has_method("play_cry"):
		AudioManager.play_cry(clean, 1.0)
		return true
	return false


static func play_official_bgm_with_fallback(bgm_name: String, fallback_name: String) -> String:
	var primary: AudioStream = OfficialAudioLoader.load_stream("bgm", bgm_name, true)
	if primary != null:
		if AudioManager != null and AudioManager.has_method("play_bgm"):
			AudioManager.play_bgm(primary, true)
		return bgm_name
	var fb: AudioStream = OfficialAudioLoader.load_stream("bgm", fallback_name, true)
	if fb != null:
		if AudioManager != null and AudioManager.has_method("play_bgm"):
			AudioManager.play_bgm(fb, true)
		return fallback_name
	return ""


static func dispatch_battle(owner: Node, payload: Dictionary, perform_scene_change: bool = true) -> Dictionary:
	var ctx := payload.duplicate(true)
	if GameState != null:
		GameState.pending_battle_context = ctx.duplicate(true)
	if not perform_scene_change or owner == null or not owner.is_inside_tree():
		return ctx
	var tree := owner.get_tree()
	var scene := tree.current_scene if tree != null else null
	if scene is OverworldZone2D and is_instance_valid(scene.player):
		GameState.launch_battle(ctx, scene.player)
		return ctx
	if scene != null and scene.has_method("start_battle"):
		scene.call("start_battle", ctx)
		return ctx
	var zm := tree.root.get_node_or_null("ZoneManager") if tree != null else null
	if zm != null and zm.has_method("start_battle"):
		zm.call("start_battle", ctx, null)
		return ctx
	if tree != null:
		tree.change_scene_to_file("res://scenes/arena_battle.tscn")
	return ctx


static func show_dialogue_lines(
	owner: Node,
	speaker: String,
	lines: PackedStringArray,
	on_done: Callable = Callable(),
	portrait_id: String = ""
) -> HD2DDialogueBox:
	## Opens the unified HD2DDialogueBox (typewriter + player lock + Spacebar debounce)
	## for overworld gags, static encounters, and hints in live gameplay.
	if owner == null or not owner.is_inside_tree() or lines.is_empty():
		if on_done.is_valid():
			on_done.call()
		return null
	var host := owner.get_tree().current_scene if owner.get_tree() != null else owner
	if host == null:
		host = owner
	var existing := host.get_node_or_null("SharedHomageDialogueBox") as HD2DDialogueBox
	if not is_instance_valid(existing):
		existing = HD2DDialogueBox.instantiate_in(host)
		existing.name = "SharedHomageDialogueBox"
	existing.open_dialogue(speaker, lines, on_done, null, portrait_id, null, null)
	return existing


static func show_choice_modal(
	owner: Node,
	speaker: String,
	subtitle: String,
	body_text: String,
	accept_label: String,
	decline_label: String,
	on_accept: Callable,
	on_decline: Callable = Callable()
) -> CanvasLayer:
	if owner == null:
		return null
	var layer := CanvasLayer.new()
	layer.name = "HomageChoiceModalLayer"
	layer.layer = 88
	owner.add_child(layer)
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(layer)
	var opened_msec: int = Time.get_ticks_msec()

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_left = 12.0
	margin.offset_right = -12.0
	margin.offset_top = -84.0
	margin.offset_bottom = -8.0
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "HomageChoicePanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 8.0, 12.0, 8.0))
	margin.add_child(panel)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var spk_lbl := Label.new()
	spk_lbl.text = speaker.to_upper()
	spk_lbl.add_theme_font_override("font", fnt)
	spk_lbl.add_theme_font_size_override("font_size", 7)
	spk_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	hdr.add_child(spk_lbl)

	if not subtitle.is_empty():
		var sub_lbl := Label.new()
		sub_lbl.text = subtitle.to_upper()
		sub_lbl.add_theme_font_override("font", fnt)
		sub_lbl.add_theme_font_size_override("font_size", 5)
		sub_lbl.add_theme_color_override("font_color", Color("#78F4FF"))
		hdr.add_child(sub_lbl)

	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("font", fnt)
	body.add_theme_font_size_override("font_size", 6)
	body.add_theme_color_override("font_color", Color("#F6F0E4"))
	body.add_theme_constant_override("line_spacing", 2)
	vb.add_child(body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	var yes_btn := Button.new()
	yes_btn.name = "AcceptChoiceButton"
	yes_btn.text = accept_label
	yes_btn.custom_minimum_size = Vector2(78.0, 16.0)
	yes_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	yes_btn.add_theme_font_override("font", fnt)
	yes_btn.add_theme_font_size_override("font_size", 6)
	yes_btn.add_theme_color_override("font_color", Color("#FFF4D2"))
	yes_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
	yes_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
	yes_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
	btn_row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.name = "DeclineChoiceButton"
	no_btn.text = decline_label
	no_btn.custom_minimum_size = Vector2(78.0, 16.0)
	no_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	no_btn.add_theme_font_override("font", fnt)
	no_btn.add_theme_font_size_override("font_size", 6)
	no_btn.add_theme_color_override("font_color", Color("#E6DCC6"))
	no_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 2.0, 6.0, 2.0))
	no_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 6.0, 2.0, 6.0, 2.0))
	no_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	btn_row.add_child(no_btn)

	var state := { "resolved": false }
	var finish_choice := func(accepted: bool) -> void:
		if bool(state["resolved"]):
			return
		state["resolved"] = true
		yes_btn.disabled = true
		no_btn.disabled = true
		if is_instance_valid(layer):
			if MesozoicUIStyle != null:
				MesozoicUIStyle.unregister_active_dialogue(layer)
			layer.queue_free()
		if accepted:
			if on_accept.is_valid():
				on_accept.call()
		else:
			if on_decline.is_valid():
				on_decline.call()

	yes_btn.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - opened_msec < 160:
			return
		finish_choice.call(true)
	)
	no_btn.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - opened_msec < 160:
			return
		finish_choice.call(false)
	)
	var esc_catcher := _ChoiceModalEscHandler.new()
	esc_catcher.opened_msec = opened_msec
	esc_catcher.on_cancel = func() -> void: finish_choice.call(false)
	layer.add_child(esc_catcher)
	yes_btn.call_deferred("grab_focus")
	return layer


class _ChoiceModalEscHandler extends Node:
	var opened_msec: int = 0
	var on_cancel: Callable = Callable()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		var is_cancel := event.is_action_pressed("ui_cancel")
		if not is_cancel and event is InputEventKey:
			var k := event as InputEventKey
			if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
				is_cancel = true
		if not is_cancel:
			return
		if Time.get_ticks_msec() - opened_msec < 160:
			return
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		if on_cancel.is_valid():
			on_cancel.call()


static func _load_hd2d_item_png(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var t := ResourceLoader.load(res_path)
		if t is Texture2D:
			return t as Texture2D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			return ImageTexture.create_from_image(img)
	return null


static func make_pokeball_sprite_tex() -> Texture2D:
	if _tex_pokeball != null:
		return _tex_pokeball
	var loaded := _load_hd2d_item_png("res://assets/sprites/items/overworld_hd2d/item_ball_pokeball.png")
	if loaded != null:
		_tex_pokeball = loaded
		return _tex_pokeball
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(16):
		for x in range(16):
			var dx := float(x) - 7.5
			var dy := float(y) - 7.5
			var d := sqrt(dx * dx + dy * dy)
			if d > 6.6:
				continue
			if d > 5.5:
				img.set_pixel(x, y, Color("#15121B"))
			elif y == 7 or y == 8:
				if d <= 2.3:
					img.set_pixel(x, y, Color("#FFFDF4") if d <= 1.3 else Color("#15121B"))
				else:
					img.set_pixel(x, y, Color("#1A1822"))
			elif y < 7:
				var col := Color("#E23B3B")
				if x >= 4 and x <= 6 and y >= 3 and y <= 4:
					col = Color("#FF9A8A")
				elif dy > -1.0:
					col = Color("#B5242A")
				img.set_pixel(x, y, col)
			else:
				var wcol := Color("#F4F0E8") if dy < 3.4 else Color("#C8C2B8")
				if d <= 2.3:
					wcol = Color("#FFFDF4") if d <= 1.3 else Color("#15121B")
				img.set_pixel(x, y, wcol)
	_tex_pokeball = ImageTexture.create_from_image(img)
	return _tex_pokeball


static func make_keystone_sprite_tex() -> Texture2D:
	if _tex_keystone != null:
		return _tex_keystone
	var loaded := _load_hd2d_item_png("res://assets/sprites/items/overworld_hd2d/item_odd_keystone.png")
	if loaded != null:
		_tex_keystone = loaded
		return _tex_keystone
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(2, 15):
		for x in range(3, 13):
			var border := (x == 3 or x == 12 or y == 2 or y == 14)
			var col := Color("#231D2E") if border else Color("#6C6378")
			if not border and ((x == 7 or x == 8) and y >= 5 and y <= 11):
				col = Color("#C46AFF")
			elif not border and (y == 7 and x >= 5 and x <= 10):
				col = Color("#8E42D8")
			img.set_pixel(x, y, col)
	_tex_keystone = ImageTexture.create_from_image(img)
	return _tex_keystone


static func make_flute_sprite_tex() -> Texture2D:
	if _tex_flute != null:
		return _tex_flute
	var loaded := _load_hd2d_item_png("res://assets/sprites/items/overworld_hd2d/item_amber_flute.png")
	if loaded != null:
		_tex_flute = loaded
		return _tex_flute
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in range(12):
		var px := 2 + i
		var py := 13 - i
		for dy in range(-1, 2):
			if py + dy >= 0 and py + dy < 16:
				var c := Color("#2A1A0B") if dy == 1 else (Color("#FFE278") if dy == -1 else Color("#F4A236"))
				img.set_pixel(px, py + dy, c)
		if i in [3, 6, 9]:
			img.set_pixel(px, py, Color("#3A2412"))
	_tex_flute = ImageTexture.create_from_image(img)
	return _tex_flute


static func make_water_ripple_tex() -> ImageTexture:
	if _tex_ripple != null:
		return _tex_ripple
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(8):
		for x in range(8):
			var dx := float(x) - 3.5
			var dy := float(y) - 3.5
			var d := sqrt(dx * dx + dy * dy)
			if d <= 2.6:
				img.set_pixel(x, y, Color("#E4FAFF") if d <= 1.2 else Color("#5AD4FF", 0.85))
	_tex_ripple = ImageTexture.create_from_image(img)
	return _tex_ripple
