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
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		interact()


func get_last_toast() -> String:
	return _last_toast


func get_last_bgm_played() -> String:
	return _last_bgm_played


func get_last_payload() -> Dictionary:
	return _last_payload.duplicate(true)


func interact(_actor: Node = null, auto_choice: String = "") -> Dictionary:
	## Runs this overworld homage event. `auto_choice` ("accept" | "decline" | "") supports
	## deterministic choice resolution in automated tests while showing live modals in gameplay.
	if not should_be_visible() or _busy:
		return { "ok": false, "reason": "inactive" }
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

	_emit_toast(dlg)
	_active_choice_modal = ClassicHomagePayloads.show_choice_modal(
		self,
		"CHAMPION ALDER",
		"COASTAL COTTAGE" if not (GameState != null and GameState.alder_cottage_defeated) else "REMATCH READY",
		dlg,
		"BATTLE",
		"LEAVE",
		func() -> void: accept_fn.call(),
		func() -> void: decline_fn.call()
	)
	return { "ok": true, "choice": "prompted", "bgm": _last_bgm_played }


func _trigger_paleodex_boatman(auto_choice: String) -> Dictionary:
	var complete := GameState != null and GameState.is_regional_paleodex_complete()
	if not complete:
		var msg := "Harbor Boatman: \"The Amber Preserve Sanctuary is restricted to scholars who complete the Regional Paleodex!\""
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
		var snooze_msg := "A colossal, fluffy Chonk 2.0 is fast asleep, clutching its Sweet Strawberry... An Amber Flute might wake it."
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
	_emit_toast("Obtained the AMBER FLUTE! Its sweet melody can wake a sleeping Chonk 2.0.")
	refresh_visibility()
	return { "ok": true, "item": "amber_flute" }


func _trigger_odd_keystone_pickup() -> Dictionary:
	if GameState != null:
		GameState.has_odd_keystone = true
		GameState.set_flag("has_odd_keystone", true, false)
	if AudioManager != null and AudioManager.has_method("play_jingle"):
		AudioManager.play_jingle("item_get")
	_emit_toast("Obtained the ODD KEYSTONE! A faint whisper echoes from inside...")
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
			var roof := Polygon2D.new()
			roof.color = Color("#8D3D2B")
			roof.polygon = PackedVector2Array([Vector2(-24, -10), Vector2(0, -24), Vector2(24, -10)])
			_visual_2d.add_child(roof)
			var wall := Polygon2D.new()
			wall.color = Color("#D8C39E")
			wall.polygon = PackedVector2Array([Vector2(-20, -10), Vector2(20, -10), Vector2(20, 12), Vector2(-20, 12)])
			_visual_2d.add_child(wall)
			var door := Polygon2D.new()
			door.color = Color("#4B2E1E")
			door.polygon = PackedVector2Array([Vector2(-5, -2), Vector2(5, -2), Vector2(5, 12), Vector2(-5, 12)])
			_visual_2d.add_child(door)
		EventKind.PALEODEX_BOATMAN:
			var hat := Polygon2D.new()
			hat.color = Color("#2C5F8A")
			hat.polygon = PackedVector2Array([Vector2(-6, -12), Vector2(6, -12), Vector2(7, -6), Vector2(-7, -6)])
			_visual_2d.add_child(hat)
			var body := Polygon2D.new()
			body.color = Color("#D6B678")
			body.polygon = PackedVector2Array([Vector2(-6, -6), Vector2(6, -6), Vector2(6, 8), Vector2(-6, 8)])
			_visual_2d.add_child(body)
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
