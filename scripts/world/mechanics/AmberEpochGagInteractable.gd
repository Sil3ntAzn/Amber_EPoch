class_name AmberEpochGagInteractable
extends Area2D

## 7-Archetype Overworld Comedy & Secret Encounter Interactable
## (res://scripts/world/mechanics/AmberEpochGagInteractable.gd).
## Supports Lava Fisherman, Chrono Commuter, Shady Fossil Salesman (500G Slightly Warm Rock scam),
## Prehistoric Joey (Lv. 6 "TOP PERCENT" Kindlony), Definitely Just A Rock (5-poke Chonk 2.0 ambush),
## F11 Fourth-Wall Sign, and Hearthstone Mess Hall 1-Star Review plaque.

signal gag_interacted(gag_type: int, message: String)
signal gag_battle_started(payload: Dictionary)

enum GagType {
	LAVA_FISHERMAN,
	CHRONO_COMMUTER,
	SHADY_FOSSIL_SALESMAN,
	PREHISTORIC_JOEY,
	DEFINITELY_JUST_A_ROCK,
	F11_SIGN,
	MESS_HALL_YELP,
}

@export var gag_type: GagType = GagType.LAVA_FISHERMAN
@export var rock_ambush_species: String = "chonk_2_0"
@export var rock_ambush_level: int = 38

var _player_in_range: bool = false
var _player_ref: Node = null
var _rock_pokes: int = 0
var _busy: bool = false
var _last_toast: String = ""
var _last_interact_msec: int = -1000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	for child in get_children():
		if child is CollisionShape2D:
			(child as CollisionShape2D).position = (child as CollisionShape2D).position.round()
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(26, 24)
		col.shape = shp
		add_child(col)
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_build_2d_visual()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = true
		_player_ref = body


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = false
		if _player_ref == body:
			_player_ref = null


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or _busy:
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
		interact(_player_ref)


func interact(actor: Node = null) -> void:
	if _busy:
		return
	if actor != null and Time.get_ticks_msec() - _last_interact_msec < 160:
		return
	_last_interact_msec = Time.get_ticks_msec()
	if is_instance_valid(actor):
		_player_ref = actor
	await _trigger_gag()


func get_last_toast() -> String:
	return _last_toast


func get_visual_kind() -> String:
	match gag_type:
		GagType.F11_SIGN:
			return "sign"
		GagType.MESS_HALL_YELP:
			return "review_board"
		GagType.DEFINITELY_JUST_A_ROCK:
			return "rock"
		_:
			return "npc"


func get_npc_role_hint() -> String:
	match gag_type:
		GagType.LAVA_FISHERMAN:
			return "angler"
		GagType.CHRONO_COMMUTER:
			return "paleo_tech_guy"
		GagType.SHADY_FOSSIL_SALESMAN:
			return "syndicate_grunt"
		GagType.PREHISTORIC_JOEY:
			return "youngster"
		_:
			return "scout_male"


func _trigger_gag() -> void:
	match gag_type:
		GagType.LAVA_FISHERMAN:
			_toast("Lava Angler: \"Bites are a little slow today. Might need a heavier sinker.\"")

		GagType.CHRONO_COMMUTER:
			_toast("Lost Commuter: \"Still no signal. Wait—is that a raptor?\"")

		GagType.F11_SIGN:
			_toast("SIGN: \"REMINDER: Press F11 to expand your field of vision. (Signed, a mysterious voice from the sky. Please stop asking what an 'F11' is.)\"")

		GagType.MESS_HALL_YELP:
			_toast("1-STAR REVIEW: \"Food was incredible, 10/10, but a giant orb-shaped creature ate my entire table. — Anonymous\"")

		GagType.SHADY_FOSSIL_SALESMAN:
			_handle_fossil_salesman()

		GagType.PREHISTORIC_JOEY:
			await _handle_prehistoric_joey()

		GagType.DEFINITELY_JUST_A_ROCK:
			await _handle_suspicious_rock()


func _handle_fossil_salesman(auto_choice: String = "") -> void:
	if _has_flag("bought_scam_rock"):
		_toast("Shady Salesman: \"No refunds, kid! That Slightly Warm Rock is a collector's item!\" (Hint: Bring it to Prof. von Valencius's Lab Revival Matrix for an appraisal!)")
		return

	var gold: int = int(GameState.gold) if (GameState != null and "gold" in GameState) else 0
	if gold < 500:
		_toast("Shady Salesman: \"Psst! 100% genuine Apex Fossil, only 500G! Come back when you've got the cash.\"")
		return

	var complete_purchase := func() -> void:
		if _has_flag("bought_scam_rock"):
			return
		var cur_gold: int = int(GameState.wallet) if GameState != null else 0
		if cur_gold < 500:
			return
		GameState.gold -= 500
		if GameState.has_method("add_item"):
			GameState.add_item("slightly_warm_rock", 1)
		_set_flag("bought_scam_rock", true)
		_toast("Paid 500G for an 'Apex Fossil'... Received Slightly Warm Rock! (Show Prof. von Valencius's Lab!)")

	var decline_purchase := func() -> void:
		_toast("Shady Salesman: \"Tch! Your loss, kid! Come back when you recognize a genuine 500G bargain!\"")

	if auto_choice == "decline":
		decline_purchase.call()
		return
	if auto_choice == "accept" or DisplayServer.get_name() == "headless":
		complete_purchase.call()
		return

	_busy = true
	_set_player_locked(true)
	ClassicHomagePayloads.show_choice_modal(
		self,
		"SHADY SALESMAN",
		"SUSPICIOUS DEAL · 500G",
		"\"Psst! Hey kid! Keep it down... I've got a 100%% genuine, super-rare Apex Fossil right here! Only 500G — once-in-a-lifetime deal! What do you say?\"\n\nYour Wallet: %dG" % gold,
		"BUY (500G)",
		"NO THANKS",
		func() -> void:
			_busy = false
			_set_player_locked(false)
			complete_purchase.call(),
		func() -> void:
			_busy = false
			_set_player_locked(false)
			decline_purchase.call()
	)


func _handle_prehistoric_joey() -> void:
	if _has_flag("defeated_prehistoric_joey"):
		_toast("Youngster Joey: \"My pelts are STILL comfy and easy to wear!\"")
		return

	_busy = true
	_set_player_locked(true)
	_toast("Youngster Joey: \"I like pelts! They're comfy and easy to wear! Meet TOP PERCENT!\"", false)
	await get_tree().create_timer(0.55).timeout

	_start_battle({
		"species_id": "kindlony",
		"nickname": "TOP PERCENT",
		"level": 6,
		"is_trainer_battle": true,
		"trainer_name": "Prehistoric Joey",
		"flag_on_victory": "defeated_prehistoric_joey",
		"source": "gag_joey",
	})
	_set_player_locked(false)
	_busy = false


func _handle_suspicious_rock() -> void:
	if _has_flag("defeated_suspicious_rock"):
		_toast("Now it's actually just a rock.")
		return

	_rock_pokes += 1
	match _rock_pokes:
		1:
			_toast("It's a rock.")
		2:
			_toast("Still a rock.")
		3:
			_toast("Seriously, it's just basalt.")
		4:
			_toast("Stop poking it.")
		_:
			_busy = true
			_set_player_locked(true)
			_toast("The rock had enough and lunged at you!", false)
			await get_tree().create_timer(0.45).timeout
			var ambush_payload := {
				"species_id": rock_ambush_species,
				"level": rock_ambush_level,
				"is_static": true,
				"flag_on_capture": "defeated_suspicious_rock",
				"flag_on_victory": "defeated_suspicious_rock",
				"source": "gag_suspicious_rock",
			}
			if rock_ambush_species.strip_edges().to_lower() == ChonkSpeciesDB.SPECIES_ID:
				ambush_payload["is_shiny"] = ChonkSpeciesDB.roll_static_shiny()
			_start_battle(ambush_payload)
			_set_player_locked(false)
			_busy = false


func _set_player_locked(locked: bool) -> void:
	if is_instance_valid(_player_ref) and _player_ref.has_method("set_movement_locked"):
		_player_ref.call("set_movement_locked", locked)


func _start_battle(payload: Dictionary) -> void:
	var ctx := payload.duplicate(true)
	if not ctx.has("return_scene_path") and is_inside_tree() and get_tree().current_scene != null:
		ctx["return_scene_path"] = get_tree().current_scene.scene_file_path
	if not ctx.has("habitat_id") and GameState != null:
		ctx["habitat_id"] = GameState.current_habitat_id
	gag_battle_started.emit(ctx)
	var scene := get_tree().current_scene if get_tree() != null else null
	if scene != null and scene.has_method("start_battle"):
		scene.call("start_battle", ctx)
	elif ZoneManager != null and ZoneManager.has_method("start_battle"):
		ZoneManager.start_battle(ctx, _player_ref)
	elif GameState != null and GameState.has_method("launch_battle"):
		GameState.launch_battle(ctx, _player_ref)


func _has_flag(flag: String) -> bool:
	return GameState != null and GameState.has_method("has_flag") and GameState.has_flag(flag)


func _set_flag(flag: String, val: bool) -> void:
	if GameState != null and GameState.has_method("set_flag"):
		GameState.set_flag(flag, val)


func _speaker_title_for_gag() -> String:
	match gag_type:
		GagType.LAVA_FISHERMAN: return "LAVA ANGLER"
		GagType.CHRONO_COMMUTER: return "LOST COMMUTER"
		GagType.SHADY_FOSSIL_SALESMAN: return "SHADY SALESMAN"
		GagType.PREHISTORIC_JOEY: return "YOUNGSTER JOEY"
		GagType.DEFINITELY_JUST_A_ROCK: return "SUSPICIOUS ROCK"
		GagType.F11_SIGN: return "MYSTERIOUS SIGN"
		GagType.MESS_HALL_YELP: return "MESS HALL NOTICEBOARD"
		_: return "INSPECT"


func _toast(msg: String, show_live_dialogue: bool = true) -> void:
	_last_toast = msg
	gag_interacted.emit(int(gag_type), msg)
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(msg)
	# In live player interactions, also open locked Pokémon dialogue box so players never walk off mid-line!
	if show_live_dialogue and is_instance_valid(_player_ref) and DisplayServer.get_name() != "headless" and is_inside_tree():
		ClassicHomagePayloads.show_dialogue_lines(self, _speaker_title_for_gag(), PackedStringArray([msg]))


func _build_2d_visual() -> void:
	if get_node_or_null("GagVisual2D") != null:
		return
	var vis := Node2D.new()
	vis.name = "GagVisual2D"
	vis.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(vis)

	var shadow := Sprite2D.new()
	shadow.name = "ContactShadow"
	shadow.position = Vector2(0, 6)
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.texture = _make_oval_shadow_tex(18, 7)
	vis.add_child(shadow)

	var sp := Sprite2D.new()
	sp.name = "GagPixelSprite"
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	match get_visual_kind():
		"rock":
			sp.texture = _make_pixel_boulder_tex()
			sp.position = Vector2(0, -2)
		"sign", "review_board":
			sp.texture = _make_pixel_sign_tex(gag_type == GagType.MESS_HALL_YELP)
			sp.position = Vector2(0, -4)
		_:
			sp.texture = _make_pixel_npc_tex(gag_type)
			sp.position = Vector2(0, -6)
	vis.add_child(sp)


static func _make_oval_shadow_tex(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	for y in range(h):
		for x in range(w):
			var nx := (float(x) - cx) / maxf(1.0, cx - 1.0)
			var ny := (float(y) - cy) / maxf(1.0, cy - 1.0)
			if nx * nx + ny * ny <= 1.0:
				img.set_pixel(x, y, Color(0.05, 0.04, 0.07, 0.40))
	return ImageTexture.create_from_image(img)


static func _make_pixel_boulder_tex() -> ImageTexture:
	var img := Image.create(22, 18, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(18):
		for x in range(22):
			var nx := (float(x) - 10.5) / 9.5
			var ny := (float(y) - 9.5) / 7.5
			var d := nx * nx + ny * ny + sin(float(x) * 0.7) * 0.06
			if d > 0.96:
				continue
			if d > 0.78:
				img.set_pixel(x, y, Color("#1E1A24"))
			elif y < 7 and x < 13:
				img.set_pixel(x, y, Color("#7A748A") if ((x + y) % 2 == 0) else Color("#5F5A6E"))
			elif y > 12:
				img.set_pixel(x, y, Color("#353040"))
			else:
				img.set_pixel(x, y, Color("#4D4858"))
	# Subtle moss pixels along upper-left boulder rim
	for pt: Vector2i in [Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 3), Vector2i(5, 5)]:
		img.set_pixel(pt.x, pt.y, Color("#4E8A4C"))
	return ImageTexture.create_from_image(img)


static func _make_pixel_sign_tex(is_board: bool) -> ImageTexture:
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Post
	for y in range(11, 19):
		for x in range(8, 12):
			img.set_pixel(x, y, Color("#24170E") if (x == 8 or x == 11 or y == 18) else Color("#6A4728"))
	# Board face
	var face_c := Color("#C9964C") if is_board else Color("#8F643B")
	var hi_c := Color("#E4BA72") if is_board else Color("#B38252")
	for y in range(2, 12):
		for x in range(2, 18):
			var border := (x == 2 or x == 17 or y == 2 or y == 11)
			if border:
				img.set_pixel(x, y, Color("#24170E"))
			elif y == 3:
				img.set_pixel(x, y, hi_c)
			elif (y == 5 or y == 8) and x >= 4 and x <= 15 and x % 2 == 0:
				img.set_pixel(x, y, Color("#2F1E12"))
			else:
				img.set_pixel(x, y, face_c)
	return ImageTexture.create_from_image(img)


static func _make_pixel_npc_tex(kind: int) -> ImageTexture:
	var img := Image.create(16, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hat_c := Color("#D9A84E")
	var coat_c := Color("#D95B2B")
	match kind:
		GagType.CHRONO_COMMUTER:
			hat_c = Color("#2C3548")
			coat_c = Color("#3D6E9E")
		GagType.SHADY_FOSSIL_SALESMAN:
			hat_c = Color("#2B1C3A")
			coat_c = Color("#583E70")
		GagType.PREHISTORIC_JOEY:
			hat_c = Color("#C83E2B")
			coat_c = Color("#A87C4F")
	# Hat / Hair (y: 1..5, x: 4..11)
	for y in range(1, 6):
		for x in range(4, 12):
			var out := (y == 1 or x == 4 or x == 11)
			img.set_pixel(x, y, Color("#141218") if out else hat_c)
	# Face (y: 6..9, x: 5..10)
	for y in range(6, 10):
		for x in range(5, 11):
			var out := (x == 5 or x == 10)
			img.set_pixel(x, y, Color("#141218") if out else Color("#F2C9A0"))
	img.set_pixel(6, 7, Color("#18141C"))
	img.set_pixel(9, 7, Color("#18141C"))
	# Tunic / Coat (y: 10..17, x: 3..12)
	for y in range(10, 18):
		for x in range(3, 13):
			var out := (x == 3 or x == 12 or y == 10 or y == 17)
			img.set_pixel(x, y, Color("#141218") if out else (coat_c.lightened(0.12) if x < 8 else coat_c))
	# Boots (y: 18..20)
	for y in range(18, 21):
		for x in [5, 6, 9, 10]:
			img.set_pixel(x, y, Color("#2A1D16"))
	return ImageTexture.create_from_image(img)
