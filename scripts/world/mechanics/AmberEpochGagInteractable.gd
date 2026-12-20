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
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		_trigger_gag()


func interact(actor: Node = null) -> void:
	if _busy:
		return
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


func _handle_fossil_salesman() -> void:
	if _has_flag("bought_scam_rock"):
		_toast("Shady Salesman: \"No refunds, kid! That Slightly Warm Rock is a collector's item!\"")
		return

	var gold: int = int(GameState.gold) if (GameState != null and "gold" in GameState) else 0
	if gold < 500:
		_toast("Shady Salesman: \"Psst! 100% genuine Apex Fossil, only 500G! Come back when you've got the cash.\"")
		return

	GameState.gold -= 500
	if GameState.has_method("add_item"):
		GameState.add_item("slightly_warm_rock", 1)
	_set_flag("bought_scam_rock", true)
	_toast("Paid 500G for an 'Apex Fossil'... Received Slightly Warm Rock! (It's a regular rock. You got scammed.)")


func _handle_prehistoric_joey() -> void:
	if _has_flag("defeated_prehistoric_joey"):
		_toast("Youngster Joey: \"My pelts are STILL comfy and easy to wear!\"")
		return

	_busy = true
	_toast("Youngster Joey: \"I like pelts! They're comfy and easy to wear! Meet TOP PERCENT!\"")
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
			_toast("The rock had enough and lunged at you!")
			await get_tree().create_timer(0.45).timeout
			_start_battle({
				"species_id": rock_ambush_species,
				"level": rock_ambush_level,
				"is_static": true,
				"flag_on_capture": "defeated_suspicious_rock",
				"flag_on_victory": "defeated_suspicious_rock",
				"source": "gag_suspicious_rock",
			})
			_busy = false


func _start_battle(payload: Dictionary) -> void:
	gag_battle_started.emit(payload)
	var scene := get_tree().current_scene if get_tree() != null else null
	if scene != null and scene.has_method("start_battle"):
		scene.call("start_battle", payload)
	elif ZoneManager != null and ZoneManager.has_method("start_battle"):
		ZoneManager.start_battle(payload, _player_ref)


func _has_flag(flag: String) -> bool:
	return GameState != null and GameState.has_method("has_flag") and GameState.has_flag(flag)


func _set_flag(flag: String, val: bool) -> void:
	if GameState != null and GameState.has_method("set_flag"):
		GameState.set_flag(flag, val)


func _toast(msg: String) -> void:
	_last_toast = msg
	gag_interacted.emit(int(gag_type), msg)
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(msg)


func _build_2d_visual() -> void:
	if get_node_or_null("GagVisual2D") != null:
		return
	var vis := Node2D.new()
	vis.name = "GagVisual2D"
	vis.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(vis)

	var shadow := Polygon2D.new()
	shadow.color = Color(0.05, 0.04, 0.07, 0.38)
	shadow.position = Vector2(0, 6)
	shadow.polygon = PackedVector2Array([
		Vector2(-9, 0), Vector2(-6, -3), Vector2(0, -4),
		Vector2(6, -3), Vector2(9, 0), Vector2(6, 3),
		Vector2(0, 4), Vector2(-6, 3),
	])
	vis.add_child(shadow)

	match get_visual_kind():
		"rock":
			var boulder := Polygon2D.new()
			boulder.color = Color("#46424E")
			boulder.polygon = PackedVector2Array([
				Vector2(-10, 4), Vector2(-11, -3), Vector2(-6, -9),
				Vector2(2, -10), Vector2(9, -6), Vector2(11, 2), Vector2(6, 6), Vector2(-6, 6),
			])
			vis.add_child(boulder)
			var hi := Polygon2D.new()
			hi.color = Color("#6A6476")
			hi.polygon = PackedVector2Array([Vector2(-6, -7), Vector2(1, -8), Vector2(5, -4), Vector2(-3, -3)])
			vis.add_child(hi)
		"sign", "review_board":
			var post := Polygon2D.new()
			post.color = Color("#5A3E24")
			post.polygon = PackedVector2Array([Vector2(-2, -1), Vector2(2, -1), Vector2(2, 6), Vector2(-2, 6)])
			vis.add_child(post)
			var board := Polygon2D.new()
			board.color = Color("#8C6239") if gag_type == GagType.F11_SIGN else Color("#C9964C")
			board.polygon = PackedVector2Array([Vector2(-9, -11), Vector2(9, -11), Vector2(9, -1), Vector2(-9, -1)])
			vis.add_child(board)
		_:
			var body_col := Color("#D96236")
			match gag_type:
				GagType.LAVA_FISHERMAN:
					body_col = Color("#D95B2B")
				GagType.CHRONO_COMMUTER:
					body_col = Color("#3D6E9E")
				GagType.SHADY_FOSSIL_SALESMAN:
					body_col = Color("#4A365C")
				GagType.PREHISTORIC_JOEY:
					body_col = Color("#A87C4F")
			var torso := Polygon2D.new()
			torso.color = body_col
			torso.polygon = PackedVector2Array([Vector2(-6, -8), Vector2(6, -8), Vector2(6, 4), Vector2(-6, 4)])
			vis.add_child(torso)
			var head := Polygon2D.new()
			head.color = Color("#F2C9A0")
			head.polygon = PackedVector2Array([Vector2(-4, -15), Vector2(4, -15), Vector2(4, -8), Vector2(-4, -8)])
			vis.add_child(head)
