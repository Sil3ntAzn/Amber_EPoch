class_name AmberHollow
extends Area2D

## Gen 5 Hidden Grotto-style Daily Amber Hollow (res://scripts/world/mechanics/AmberHollow.gd).
## Deterministic daily roll per hollow_id + YYYY-MM-DD:
##  - 45% Hidden Ability wild encounter (with +1 bonus shiny roll)
##  - 35% Held Relic drop (amber_claw, obsidian_lens, tidal_shell, focus_fossil)
##  - 20% Arceus Multitype Plate drop
## Enforces TEXTURE_FILTER_NEAREST and integer-snapped positioning.

signal hollow_interacted(hollow_id: String, reward: Dictionary)

@export var hollow_id: String = "hollow_route_2"
@export var encounter_level: int = 32
@export var ha_species_pool: Array[String] = ["kindlony", "finnyx", "cycylo"]
@export var relic_pool: Array[String] = ["amber_claw", "obsidian_lens", "tidal_shell", "focus_fossil"]
@export var plate_pool: Array[String] = [
	"flame_plate", "splash_plate", "zap_plate", "meadow_plate",
	"icicle_plate", "draco_plate", "dread_plate", "pixie_plate"
]

var _player_in_range: bool = false
var _player_ref: Node = null
var _glint_node: Polygon2D = null
var _anim_t: float = 0.0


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
		shp.size = Vector2(24, 20)
		col.shape = shp
		add_child(col)
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("amber_hollows"):
		add_to_group("amber_hollows")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_build_glint_indicator()
	_refresh_visual_state()
	queue_redraw()


func _process(delta: float) -> void:
	_anim_t += delta
	if is_instance_valid(_glint_node) and _glint_node.visible:
		var pulse := 0.72 + 0.28 * sin(_anim_t * 5.2)
		_glint_node.color = Color("#FFE14D", pulse)
		var sc := 1.0 if int(floor(_anim_t * 4.0)) % 2 == 0 else 1.25
		_glint_node.scale = Vector2(sc, sc)


func _draw() -> void:
	# Carved amber tree-root / basalt hollow recess (pixel-snapped, nearest-neighbor)
	draw_rect(Rect2(-12, -10, 24, 20), Color("#2B211A"), true)
	draw_rect(Rect2(-12, -10, 24, 20), Color("#987038"), false, 1.0)
	draw_rect(Rect2(-9, -7, 18, 14), Color("#130E0D"), true)
	draw_rect(Rect2(-7, -9, 14, 3), Color("#D8A648"), true)
	var claimed := _is_claimed_today()
	var ember_col := Color("#4A3D34") if claimed else Color("#FFBE3B")
	draw_rect(Rect2(-4, -2, 8, 5), ember_col, true)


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
	if not _player_in_range:
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		_interact()


func interact(actor: Node = null) -> Dictionary:
	if is_instance_valid(actor):
		_player_ref = actor
	return _interact()


func _interact() -> Dictionary:
	if _is_claimed_today():
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("The Amber Hollow is quiet. Check back tomorrow.")
		return { "ok": false, "claimed": false, "reason": "already_claimed_today" }

	var reward := _roll_daily_reward()
	reward["ok"] = true
	reward["claimed"] = true
	_mark_claimed_today()
	_refresh_visual_state()
	hollow_interacted.emit(hollow_id, reward)

	match str(reward.get("kind", "")):
		"encounter":
			var payload: Dictionary = (reward["payload"] as Dictionary).duplicate(true)
			var scene := get_tree().current_scene if get_tree() != null else null
			if scene != null and scene.has_method("start_battle"):
				scene.call("start_battle", payload)
			elif ZoneManager != null and ZoneManager.has_method("start_battle"):
				ZoneManager.start_battle(payload, _player_ref)
		"item":
			var item_id: String = str(reward["item_id"])
			if GameState != null and GameState.has_method("add_item"):
				GameState.add_item(item_id, 1)
			if AudioManager != null:
				AudioManager.play_sfx("item_pickup")
			if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
				HUDToastManager.show_toast("Found %s in the Amber Hollow!" % item_id.replace("_", " ").capitalize())
	return reward


func _roll_daily_reward() -> Dictionary:
	# Deterministic daily roll per hollow_id + YYYY-MM-DD + save_day_counter
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s_%s" % [hollow_id, _today_key()])
	var roll: float = rng.randf()

	# 45% Hidden Ability encounter | 35% Held Relic | 20% Arceus Multitype Plate
	if roll < 0.45 and not ha_species_pool.is_empty():
		var species_id: String = ha_species_pool[rng.randi() % ha_species_pool.size()]
		var shiny: bool = GameState.roll_is_shiny(1) if (GameState != null and GameState.has_method("roll_is_shiny")) else false
		return {
			"kind": "encounter",
			"payload": {
				"species_id": species_id,
				"level": encounter_level,
				"hidden_ability": true,
				"has_hidden_ability": true,
				"guaranteed_hidden_ability": true,
				"is_hidden_grotto_encounter": true,
				"is_shiny": shiny,
				"source": "amber_hollow",
			},
		}
	elif roll < 0.80 and not relic_pool.is_empty():
		return {
			"kind": "item",
			"item_id": relic_pool[rng.randi() % relic_pool.size()],
		}
	else:
		return {
			"kind": "item",
			"item_id": plate_pool[rng.randi() % plate_pool.size()],
		}


func _today_key() -> String:
	var day_num: int = maxi(1, int(GameState.save_day_counter)) if GameState != null else 1
	return "%s_d%d" % [Time.get_date_string_from_system(), day_num]


func _is_claimed_today() -> bool:
	var flag := "hollow_claimed_%s_%s" % [hollow_id, _today_key()]
	if GameState != null and GameState.has_method("has_flag"):
		return GameState.has_flag(flag)
	return false


func _mark_claimed_today() -> void:
	var flag := "hollow_claimed_%s_%s" % [hollow_id, _today_key()]
	if GameState != null and GameState.has_method("set_flag"):
		GameState.set_flag(flag, true)


func _build_glint_indicator() -> void:
	if is_instance_valid(_glint_node):
		return
	_glint_node = Polygon2D.new()
	_glint_node.name = "AmberGlintStar"
	_glint_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glint_node.position = Vector2(0, -14)
	_glint_node.color = Color("#FFE14D", 0.9)
	_glint_node.polygon = PackedVector2Array([
		Vector2(0, -4), Vector2(1, -1), Vector2(4, 0), Vector2(1, 1),
		Vector2(0, 4), Vector2(-1, 1), Vector2(-4, 0), Vector2(-1, -1),
	])
	add_child(_glint_node)


func _refresh_visual_state() -> void:
	if is_instance_valid(_glint_node):
		_glint_node.visible = not _is_claimed_today()
	queue_redraw()
