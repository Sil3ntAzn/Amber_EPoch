class_name OverworldHomageEvent2D
extends Area2D

## Unified OverworldZone2D interactable for Classic Overworld Homage Events
## (Red Gyarados, Alder Beach Cottage, Paleodex Boatman, Sleeping Snorlax,
## Amber Flute pickup, Odd Keystone pickup).
## Mirrored into HD2DOverworldStage as crisp nearest-neighbor 3D Sprite3D / Area3D props!

signal homage_interacted(event_kind: int, message: String)
signal homage_battle_started(payload: Dictionary)
signal homage_warp_requested(target_scene: String)

enum EventKind {
	RED_GYARADOS,
	ALDER_COTTAGE,
	PALEODEX_BOATMAN,
	SLEEPING_SNORLAX,
	AMBER_FLUTE_PICKUP,
	ODD_KEYSTONE_PICKUP,
}

@export var event_kind: EventKind = EventKind.RED_GYARADOS
@export var perform_scene_change: bool = true

var _player_in_range: bool = false
var _busy: bool = false
var _last_toast: String = ""
var _last_bgm_played: String = ""
var _last_payload: Dictionary = {}
var _active_choice_modal: CanvasLayer = null
var _linked_3d_root: Node3D = null
var _anim_t: float = 0.0
var _visual_2d: Node2D = null
var _snorlax_z_lbl: Label = null
var _last_interact_msec: int = -1000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("classic_homage_events"):
		add_to_group("classic_homage_events")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(36, 30) if event_kind in [EventKind.RED_GYARADOS, EventKind.ALDER_COTTAGE, EventKind.SLEEPING_SNORLAX] else Vector2(24, 22)
		col.shape = shp
		add_child(col)

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	if GameState != null and not GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.connect(_on_homage_resolved)

	_build_2d_visual()
	refresh_visibility()


func _exit_tree() -> void:
	if is_instance_valid(_active_choice_modal):
		_active_choice_modal.queue_free()
		_active_choice_modal = null
	if GameState != null and GameState.homage_event_resolved.is_connected(_on_homage_resolved):
		GameState.homage_event_resolved.disconnect(_on_homage_resolved)


func link_3d_visual(node_3d: Node3D) -> void:
	_linked_3d_root = node_3d
	refresh_visibility()


func _on_homage_resolved(_event_id: String, _outcome: String, _summary: Dictionary) -> void:
	refresh_visibility()


func should_be_visible() -> bool:
	if GameState == null:
		return true
	match event_kind:
		EventKind.RED_GYARADOS:
			return not GameState.red_gyarados_resolved
		EventKind.SLEEPING_SNORLAX:
			return not GameState.sleeping_snorlax_resolved
		EventKind.AMBER_FLUTE_PICKUP:
			return not GameState.has_amber_flute
		EventKind.ODD_KEYSTONE_PICKUP:
			return not GameState.has_odd_keystone
		_:
			return true


func refresh_visibility() -> void:
	var vis := should_be_visible()
	visible = vis
	monitoring = vis
	monitorable = vis
	if is_instance_valid(_linked_3d_root):
		_linked_3d_root.visible = vis


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	if event_kind == EventKind.SLEEPING_SNORLAX and is_instance_valid(_snorlax_z_lbl):
		_snorlax_z_lbl.position.y = roundf(-22.0 + sin(_anim_t * 2.4) * 2.5)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _player_in_range or _busy or is_instance_valid(_active_choice_modal):
		return
	if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		if Time.get_ticks_msec() - _last_interact_msec < 200:
			return
		get_viewport().set_input_as_handled()
		interact()


func get_last_toast() -> String:
	return _last_toast


func get_last_bgm_played() -> String:
	return _last_bgm_played


func get_last_payload() -> Dictionary:
	return _last_payload.duplicate(true)


func interact(actor: Node = null, auto_choice: String = "") -> Dictionary:
	## Runs this overworld homage event. `auto_choice` ("accept" | "decline" | "") supports
	## deterministic choice resolution in automated tests while showing live modals in gameplay.
	if not should_be_visible() or _busy:
		return { "ok": false, "reason": "inactive" }
	if auto_choice.is_empty() and actor != null and Time.get_ticks_msec() - _last_interact_msec < 160:
		return { "ok": false, "reason": "debounced" }
	_last_interact_msec = Time.get_ticks_msec()
	match event_kind:
		EventKind.RED_GYARADOS:
			return _trigger_red_gyarados()
		EventKind.ALDER_COTTAGE:
			return _trigger_alder_cottage(auto_choice)
		EventKind.PALEODEX_BOATMAN:
			return _trigger_paleodex_boatman(auto_choice)
		EventKind.SLEEPING_SNORLAX:
			return _trigger_sleeping_snorlax(auto_choice)
		EventKind.AMBER_FLUTE_PICKUP:
			return _trigger_amber_flute_pickup()
		EventKind.ODD_KEYSTONE_PICKUP:
			return _trigger_odd_keystone_pickup()
	return { "ok": false }


func _trigger_red_gyarados() -> Dictionary:
	_busy = true
	if GameState != null:
		GameState.set_flag("red_gyarados_spotted", true, false)
	ClassicHomagePayloads.play_official_cry("gyarados")
	if AudioManager != null and AudioManager.has_method("play_shiny_chime"):
		AudioManager.play_shiny_chime(0.55)
	_shake_active_camera(4.0, 0.28)
	_emit_toast("GYAAAOOH!! A furious crimson Gyarados thrashes across the lagoon!")
	var payload := ClassicHomagePayloads.build_red_gyarados_payload()
	_last_payload = payload.duplicate(true)
	homage_battle_started.emit(payload)
	ClassicHomagePayloads.dispatch_battle(self, payload, perform_scene_change)
	_busy = false
	return { "ok": true, "started_battle": true, "payload": payload }


func _trigger_alder_cottage(auto_choice: String) -> Dictionary:
	if GameState != null:
		GameState.set_flag("alder_cottage_visited", true, false)
	_last_bgm_played = ClassicHomagePayloads.play_official_bgm_with_fallback("alder_battle", "rival_battle")
	var dlg := "Hahaha! Came in out of the sea breeze, did you? Tell me, traveler—do you and your Pokémon still love to battle?"
	var accept_fn := func() -> Dictionary:
		var payload := ClassicHomagePayloads.build_alder_cottage_payload()
		_last_payload = payload.duplicate(true)
		homage_battle_started.emit(payload)
		ClassicHomagePayloads.dispatch_battle(self, payload, perform_scene_change)
		return { "ok": true, "choice": "battle", "started_battle": true, "bgm": _last_bgm_played, "payload": payload }
	var decline_fn := func() -> Dictionary:
		_emit_toast("Alder: \"Haha, no rush! The sea breeze will still be here whenever you're ready.\"")
		if AudioManager != null and AudioManager.has_method("resume_overworld_bgm"):
			AudioManager.resume_overworld_bgm()
		return { "ok": true, "choice": "leave", "started_battle": false, "bgm": _last_bgm_played }

	if auto_choice == "accept":
		return accept_fn.call()
	if auto_choice == "decline":
		return decline_fn.call()

	var player_max_lv := 1
	if GameState != null:
		for mon in GameState.party:
			if not bool(mon.get("is_egg", false)):
				player_max_lv = maxi(player_max_lv, int(mon.get("level", 1)))
	var levels: Array[int] = []
	for member in ClassicHomagePayloads.ALDER_ROSTER_SPECS:
		levels.append(member.level)
	var band := "Lv. %d–%d" % [levels.min(), levels.max()]
	var warn_line := "\n\n%d Pokémon  •  %s     Your highest  •  Lv. %d" % [levels.size(), band, player_max_lv]
	_active_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"CHAMPION ALDER",
		"REMATCH" if GameState != null and GameState.alder_cottage_defeated else "SEASIDE COTTAGE",
		dlg + warn_line,
		"ACCEPT BATTLE",
		"STEP BACK",
		func() -> void: accept_fn.call(),
		func() -> void: decline_fn.call()
	)
	return { "ok": true, "choice": "prompted", "bgm": _last_bgm_played }


func _trigger_paleodex_boatman(auto_choice: String) -> Dictionary:
	var complete := GameState != null and GameState.is_regional_paleodex_complete()
	if not complete:
		var caught_cnt: int = GameState.get_regional_paleodex_caught_count() if (GameState != null and GameState.has_method("get_regional_paleodex_caught_count")) else 0
		var total_cnt: int = GameState.get_regional_paleodex_total_count() if (GameState != null and GameState.has_method("get_regional_paleodex_total_count")) else 0
		var prog_str := (" (Progress: %d / %d Regional species registered — explore routes & hatch fossils to complete your Paleodex!)" % [caught_cnt, total_cnt]) if total_cnt > 0 else " (Hint: Catch every Kindle Isles Regional species to unlock the voyage!)"
		var msg := "Harbor Boatman: \"The Amber Preserve Sanctuary is restricted to scholars who complete the Regional Paleodex!\"%s" % prog_str
		if auto_choice.is_empty() and DisplayServer.get_name() != "headless" and is_inside_tree():
			_last_toast = msg
			homage_interacted.emit(event_kind, msg)
			ClassicHomagePayloads.show_dialogue_lines(self, "HARBOR BOATMAN", PackedStringArray([msg]))
		else:
			_emit_toast(msg)
		return { "ok": false, "gated": true, "message": msg }

	var dlg := "Harbor Boatman: \"By the Amber Crest—your Regional Paleodex is complete! Set sail for the Amber Preserve Sanctuary?\""
	var target := "res://scenes/pois/AmberPreserveSanctuary.tscn"
	var accept_fn := func() -> Dictionary:
		_emit_toast("Setting sail for the Amber Preserve Sanctuary!")
		homage_warp_requested.emit(target)
		if perform_scene_change and is_inside_tree():
			get_tree().change_scene_to_file(target)
		return { "ok": true, "warped": true, "target_scene": target }
	var decline_fn := func() -> Dictionary:
		_emit_toast("Harbor Boatman: \"The skiff stays moored right here whenever you're ready!\"")
		return { "ok": true, "warped": false }

	if auto_choice == "accept":
		return accept_fn.call()
	if auto_choice == "decline":
		return decline_fn.call()

	_active_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"HARBOR BOATMAN",
		"PALEODEX COMPLETE",
		dlg,
		"SET SAIL",
		"STAY",
		func() -> void: accept_fn.call(),
		func() -> void: decline_fn.call()
	)
	return { "ok": true, "gated": false, "choice": "prompted" }


func _trigger_sleeping_snorlax(auto_choice: String) -> Dictionary:
	if GameState == null or not GameState.has_amber_flute:
		var snooze_msg := "A colossal, fluffy Chonk 2.0 is fast asleep, clutching its Sweet Strawberry... An Amber Flute might wake it! (Hint: Search the glowing Amber Shrine in Route 1's northwest clearing!)"
		if MissionManager != null and MissionManager.has_method("discover_chonk_hint_mission"):
			MissionManager.discover_chonk_hint_mission(false)
		if auto_choice.is_empty() and DisplayServer.get_name() != "headless" and is_inside_tree():
			_last_toast = snooze_msg
			homage_interacted.emit(event_kind, snooze_msg)
			ClassicHomagePayloads.show_dialogue_lines(self, "SLEEPING CHONK 2.0", PackedStringArray([snooze_msg]))
		else:
			_emit_toast(snooze_msg)
		return { "ok": false, "blocked_by_flute": true, "message": snooze_msg }

	var dlg := "Chonk 2.0 is fast asleep across the bridge with its Sweet Strawberry. Play the AMBER FLUTE to wake it up?"
	var accept_fn := func() -> Dictionary:
		if AudioManager != null and AudioManager.has_method("play_jingle"):
			AudioManager.play_jingle("item_get")
		ClassicHomagePayloads.play_official_cry("chonk_2_0")
		_shake_active_camera(3.2, 0.22)
		_emit_toast("The Amber Flute's sweet melody echoed... Chonk 2.0's ears perked up and it bounced awake!")
		var payload := ClassicHomagePayloads.build_chonk_roadblock_payload()
		_last_payload = payload.duplicate(true)
		homage_battle_started.emit(payload)
		ClassicHomagePayloads.dispatch_battle(self, payload, perform_scene_change)
		return { "ok": true, "woke_snorlax": true, "woke_chonk": true, "started_battle": true, "payload": payload }
	var decline_fn := func() -> Dictionary:
		_emit_toast("You let the colossal Chonk 2.0 keep napping.")
		return { "ok": true, "woke_snorlax": false, "woke_chonk": false, "started_battle": false }

	if auto_choice == "accept":
		return accept_fn.call()
	if auto_choice == "decline":
		return decline_fn.call()

	_active_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"SLEEPING CHONK 2.0",
		"[E] PLAY AMBER FLUTE",
		dlg,
		"PLAY AMBER FLUTE",
		"LEAVE",
		func() -> void: accept_fn.call(),
		func() -> void: decline_fn.call()
	)
	return { "ok": true, "choice": "prompted" }


func _trigger_amber_flute_pickup() -> Dictionary:
	if GameState != null:
		GameState.has_amber_flute = true
		GameState.set_flag("has_amber_flute", true, false)
	if AudioManager != null and AudioManager.has_method("play_jingle"):
		AudioManager.play_jingle("item_get")
	var msg := "Obtained the AMBER FLUTE! Its sweet melody can wake a sleeping Chonk 2.0. (Hint: Return to Route 1's eastern bridge and press [E] in front of Chonk 2.0!)"
	if MissionManager != null and MissionManager.has_method("advance_chonk_flute_obtained"):
		MissionManager.advance_chonk_flute_obtained(false)
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		_last_toast = msg
		homage_interacted.emit(event_kind, msg)
		ClassicHomagePayloads.show_dialogue_lines(self, "AMBER SHRINE", PackedStringArray([msg]))
	else:
		_emit_toast(msg)
	refresh_visibility()
	return { "ok": true, "item": "amber_flute" }


func _trigger_odd_keystone_pickup() -> Dictionary:
	if GameState != null:
		GameState.has_odd_keystone = true
		GameState.set_flag("has_odd_keystone", true, false)
	if AudioManager != null and AudioManager.has_method("play_jingle"):
		AudioManager.play_jingle("item_get")
	var msg := "Obtained the ODD KEYSTONE! A faint whisper echoes from inside... (Hint: Slot it into the Hallowed Cairn inside the Bone Cathedral!)"
	if MissionManager != null and MissionManager.has_method("advance_spiritomb_keystone_obtained"):
		MissionManager.advance_spiritomb_keystone_obtained(false)
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		_last_toast = msg
		homage_interacted.emit(event_kind, msg)
		ClassicHomagePayloads.show_dialogue_lines(self, "ODD KEYSTONE", PackedStringArray([msg]))
	else:
		_emit_toast(msg)
	refresh_visibility()
	return { "ok": true, "item": "odd_keystone" }


func _shake_active_camera(intensity_px: float, duration_sec: float) -> void:
	if not is_inside_tree():
		return
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		var orig := cam.offset
		var tw := create_tween()
		tw.tween_property(cam, "offset", orig + Vector2(-intensity_px, intensity_px * 0.5), duration_sec * 0.25)
		tw.tween_property(cam, "offset", orig + Vector2(intensity_px, -intensity_px * 0.5), duration_sec * 0.25)
		tw.tween_property(cam, "offset", orig, duration_sec * 0.5)


func _emit_toast(msg: String) -> void:
	_last_toast = msg
	homage_interacted.emit(int(event_kind), msg)
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(msg)


func _build_2d_visual() -> void:
	if _visual_2d != null:
		return
	_visual_2d = Node2D.new()
	_visual_2d.name = "HomageVisual2D"
	_visual_2d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_visual_2d)

	match event_kind:
		EventKind.RED_GYARADOS:
			var sp := Sprite2D.new()
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var stex := ShinyVisuals.load_dedicated_shiny_texture("gyarados")
			if stex == null:
				stex = PortedDexLoader.get_base_sprite("gyarados")
			sp.texture = stex
			sp.scale = Vector2(0.36, 0.36)
			sp.modulate = Color(1.08, 0.88, 0.88)
			_visual_2d.add_child(sp)
		EventKind.ALDER_COTTAGE:
			var cot := Sprite2D.new()
			cot.name = "AlderCottagePixelSprite"
			cot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			cot.texture = _make_alder_cottage_pixel_tex()
			cot.position = Vector2(0, -6)
			_visual_2d.add_child(cot)
		EventKind.PALEODEX_BOATMAN:
			var bm_sp := Sprite2D.new()
			bm_sp.name = "BoatmanPixelSprite"
			bm_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bm_sp.texture = _make_boatman_pixel_tex()
			bm_sp.position = Vector2(0, -4)
			_visual_2d.add_child(bm_sp)
		EventKind.SLEEPING_SNORLAX:
			var sp_s := Sprite2D.new()
			sp_s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var ov_sheet := load("res://assets/pokemon/chonk/chonk_2_0_overworld.png") as Texture2D
			if ov_sheet != null:
				sp_s.texture = ov_sheet
				sp_s.hframes = 4
				sp_s.frame = 0
				sp_s.scale = Vector2(0.85, 0.85)
			else:
				sp_s.texture = BW2SpriteAtlas.get_species_texture("chonk_2_0")
				sp_s.scale = Vector2(0.42, 0.42)
			_visual_2d.add_child(sp_s)
			_snorlax_z_lbl = Label.new()
			_snorlax_z_lbl.text = "Zzz"
			_snorlax_z_lbl.position = Vector2(10, -24)
			_snorlax_z_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
			_snorlax_z_lbl.add_theme_font_size_override("font_size", 5)
			_snorlax_z_lbl.add_theme_color_override("font_color", Color("#98E8FF"))
			_visual_2d.add_child(_snorlax_z_lbl)
		EventKind.AMBER_FLUTE_PICKUP:
			var sp_f := Sprite2D.new()
			sp_f.texture = ClassicHomagePayloads.make_flute_sprite_tex()
			sp_f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_visual_2d.add_child(sp_f)
		EventKind.ODD_KEYSTONE_PICKUP:
			var sp_k := Sprite2D.new()
			sp_k.texture = ClassicHomagePayloads.make_keystone_sprite_tex()
			sp_k.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_visual_2d.add_child(sp_k)


static func _make_alder_cottage_pixel_tex() -> ImageTexture:
	var img := Image.create(52, 42, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Stone chimney (right roof)
	for y in range(3, 14):
		for x in range(35, 41):
			img.set_pixel(x, y, Color("#241914") if (x == 35 or x == 40 or y == 3) else (Color("#786B62") if (y % 2 == 0) else Color("#5E524B")))
	# Pitched terracotta-shingle roof (y: 4..18)
	for y in range(4, 19):
		var span := int(roundf(float(y - 4) * 1.65)) + 3
		var x0 := clampi(26 - span, 1, 50)
		var x1 := clampi(26 + span, 1, 50)
		for x in range(x0, x1 + 1):
			var edge := (x == x0 or x == x1 or y == 4 or y == 18)
			if edge:
				img.set_pixel(x, y, Color("#2A120E"))
			elif y % 3 == 0:
				img.set_pixel(x, y, Color("#7A3122"))
			else:
				img.set_pixel(x, y, Color("#B44E34") if ((x + y) % 2 == 0) else Color("#9C3E2A"))
	# Timber-framed plaster walls (y: 19..38, x: 6..45)
	for y in range(19, 39):
		for x in range(6, 46):
			var beam := (x == 6 or x == 45 or y == 19 or y == 38 or x == 18 or x == 33)
			if x == 6 or x == 45 or y == 38:
				img.set_pixel(x, y, Color("#24170E"))
			elif beam:
				img.set_pixel(x, y, Color("#6D4A2B"))
			elif y >= 34:
				img.set_pixel(x, y, Color("#6E655A") if ((x + y) % 2 == 0) else Color("#574F47"))
			else:
				img.set_pixel(x, y, Color("#E2CFA8") if (y < 28) else Color("#D0BA8F"))
	# Arched timber door (x: 21..30, y: 24..37)
	for y in range(24, 38):
		for x in range(21, 31):
			var out := (x == 21 or x == 30 or y == 24)
			img.set_pixel(x, y, Color("#24150C") if out else (Color("#694127") if x % 2 == 0 else Color("#58341E")))
	img.set_pixel(28, 31, Color("#FFD166"))
	# Warm sunlit paned windows (left & right)
	for wx: int in [9, 36]:
		for y in range(23, 30):
			for x in range(wx, wx + 7):
				var is_frame: bool = (x == wx or x == wx + 6 or y == 23 or y == 29 or x == wx + 3 or y == 26)
				img.set_pixel(x, y, Color("#4E321C") if is_frame else Color("#FFE28A"))
	# Salt-green shutters, scallop tiles and flower boxes over the sea wall.
	var ink := Color("#342939")
	var pine := Color("#286568")
	var brass := Color("#FFCC68")
	var white := Color("#FFEAA4")
	var clay := Color("#A24938")
	for row in range(7, 18, 3):
		var width := int((row - 4) * 1.65)
		for x in range(26 - width, 27 + width):
			var joint := (x + row) % 5
			img.set_pixel(x, row, Color("#713127") if joint == 0 else Color("#E98045"))
			img.set_pixel(x, row + 1, Color("#87352E") if joint == 0 else clay)
	img.fill_rect(Rect2i(34, 2, 8, 2), ink)
	img.fill_rect(Rect2i(35, 2, 6, 1), Color("#CCA17E"))
	img.fill_rect(Rect2i(4, 18, 44, 2), ink)
	img.fill_rect(Rect2i(6, 19, 40, 1), pine)
	for x in [7,16,34,43]:
		img.fill_rect(Rect2i(x,22,2,9), pine)
		for y in [23,25,27,29]:
			img.set_pixel(x, y, Color("#72B89C"))
	for x in [8,35]:
		img.fill_rect(Rect2i(x-1,31,11,4), ink)
		img.fill_rect(Rect2i(x,32,9,2), clay)
		img.fill_rect(Rect2i(x,32,9,1), Color("#D68348"))
		for j in 9:
			img.set_pixel(x+j, 30, Color("#54834C") if j % 2 == 0 else Color("#295346"))
			if j % 3 != 1: img.set_pixel(x+j, 29, white if j % 2 else Color("#F67B46"))
	# A brass ammonite on the gable, portico and striped awning.
	for y in range(9,19):
		var w := mini(y-9,7)
		img.fill_rect(Rect2i(26-w,y,1+w*2,1),ink)
		if w>1: img.fill_rect(Rect2i(27-w,y,2*w-1,1),pine)
	for p in [Vector2i(26,12),Vector2i(27,12),Vector2i(25,13),Vector2i(28,13),Vector2i(24,14),Vector2i(26,14),Vector2i(28,14),Vector2i(24,15),Vector2i(27,15),Vector2i(25,16),Vector2i(26,16),Vector2i(27,16)]:
		img.set_pixelv(p,brass)
	img.fill_rect(Rect2i(18,22,16,3),ink)
	for x in range(19,33):
		img.fill_rect(Rect2i(x,21,1,3), white if x % 4 < 2 else pine)
	for y in range(38,42):
		var w := 6 + (y-38)/2
		img.fill_rect(Rect2i(26-w,y,w*2,1),Color("#C2A582") if y % 2 == 0 else Color("#6C5144"))
	for x in [19,31]:
		img.fill_rect(Rect2i(x,25,2,13),ink)
		img.fill_rect(Rect2i(x,26,1,10),Color("#9C6848"))
	img.fill_rect(Rect2i(23,26,5,3),pine)
	img.fill_rect(Rect2i(24,26,1,3),white)
	img.fill_rect(Rect2i(26,26,1,3),brass)
	return ImageTexture.create_from_image(img)


static func _make_boatman_pixel_tex() -> ImageTexture:
	var img := Image.create(16, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(2, 6):
		for x in range(4, 12):
			img.set_pixel(x, y, Color("#13263B") if (y == 2 or x == 4 or x == 11) else Color("#2C6494"))
	for y in range(6, 10):
		for x in range(5, 11):
			img.set_pixel(x, y, Color("#141218") if (x == 5 or x == 10) else Color("#F0C59A"))
	img.set_pixel(6, 7, Color("#18141C"))
	img.set_pixel(9, 7, Color("#18141C"))
	for y in range(10, 18):
		for x in range(3, 13):
			img.set_pixel(x, y, Color("#141218") if (x == 3 or x == 12 or y == 10 or y == 17) else Color("#D6B678"))
	for y in range(18, 21):
		for x in [5, 6, 9, 10]:
			img.set_pixel(x, y, Color("#2A1D16"))
	return ImageTexture.create_from_image(img)
