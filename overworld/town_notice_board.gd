class_name TownNoticeBoard
extends StaticBody2D

## Interactive Bronze-Framed Town Notice Board & Help-Desk Micro-Quest Hub (res://overworld/town_notice_board.gd).
## Placed in every Kindle Isles settlement & route rest house. Pressing [E] opens a crisp
## carved-basalt (#1A1B20) & aged-bronze (#8C6239) notice modal with exact integer pixel typography
## showing a local tip, Warden rumor (updating when cleared!), town directory, AND an interactive
## Infinite Fusion-style Help-Desk Micro-Quest card (Accept / Turn In & Claim Held Relics, Balls, or Gold!).

signal board_opened(town_name: String)
signal board_closed(town_name: String)
signal micro_quest_accepted(quest_id: String)
signal micro_quest_completed(quest_id: String, rewards: Dictionary)

@export var board_id: String = "town_notice_board"
@export var zone_id: String = ""
@export var town_name: String = "Kindle Settlement"
@export var town_motto: String = "Where Prehistoric Trails Meet"
@export var local_tip: String = "Rest at the local Med-Bay and talk with townsfolk for regional tips."
@export var warden_rumor: String = "Challengers say the local Warden favors tactical timing and field awareness."
@export var warden_cleared_note: String = "Town bulletins celebrate your victory over the local Warden Trial!"
@export var trial_cleared_flag: String = ""
@export var facility_entries: PackedStringArray = PackedStringArray()

static var _open_board_ids: Array[int] = []

var is_open: bool = false
var _modal_layer: NoticeBoardModal = null
var _locked_player: OverworldPlayer = null
var _anim_t: float = 0.0
var _lockout: float = 0.0
var _status_flash_msg: String = ""


static func is_any_open() -> bool:
	for i in range(_open_board_ids.size() - 1, -1, -1):
		var obj := instance_from_id(_open_board_ids[i])
		if obj == null or not is_instance_valid(obj) or not (obj as TownNoticeBoard).is_open:
			_open_board_ids.remove_at(i)
	return not _open_board_ids.is_empty()


func _ready() -> void:
	z_index = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 4
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("town_notice_boards"):
		add_to_group("town_notice_boards")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := RectangleShape2D.new()
		sh.size = Vector2(24.0, 14.0)
		col.shape = sh
		add_child(col)
	queue_redraw()


func _exit_tree() -> void:
	_close_modal(true)


func _process(delta: float) -> void:
	_anim_t += delta
	if _lockout > 0.0:
		_lockout = maxf(0.0, _lockout - delta)
	queue_redraw()


func get_effective_zone_id() -> String:
	var z := zone_id.strip_edges().to_lower()
	if not z.is_empty():
		return z
	var bid := board_id.strip_edges().to_lower()
	if bid.ends_with("_notice_board"):
		return bid.substr(0, bid.length() - "_notice_board".length())
	var cur := get_parent()
	while cur != null:
		if cur is OverworldZone2D:
			return (cur as OverworldZone2D).zone_id.strip_edges().to_lower()
		cur = cur.get_parent()
	return ""


func get_micro_quest_data() -> Dictionary:
	return DialogueDatabase.get_town_micro_quest(get_effective_zone_id())


func has_micro_quest() -> bool:
	return not get_micro_quest_data().is_empty()


func get_micro_quest_state() -> String:
	var q := get_micro_quest_data()
	if q.is_empty():
		return "none"
	var qid := str(q.get("id", "")).strip_edges()
	if GameState != null and bool(GameState.get_flag("mq_completed_" + qid, false)):
		return "completed"
	var accepted: bool = GameState != null and bool(GameState.get_flag("mq_accepted_" + qid, false))
	var req := check_micro_quest_requirement(q)
	if bool(req.get("satisfied", false)):
		return "ready" if accepted else "available_ready"
	return "accepted" if accepted else "available"


func check_micro_quest_requirement(q_in: Dictionary = {}) -> Dictionary:
	var q := q_in if not q_in.is_empty() else get_micro_quest_data()
	if q.is_empty() or GameState == null:
		return { "satisfied": false, "detail": "" }
	var req_type := str(q.get("req_type", "")).strip_edges().to_lower()
	match req_type:
		"party_any_type":
			var want: Array = q.get("req_types", []) as Array
			var want_lo: Array[String] = []
			for w in want:
				want_lo.append(str(w).strip_edges().to_lower())
			for mon in GameState.party:
				if bool(mon.get("is_egg", false)):
					continue
				var mtypes: Array = mon.get("types", []) as Array
				if mtypes.is_empty():
					var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
					if GameState.SPECIES_BASE_DATA.has(sp):
						mtypes = (GameState.SPECIES_BASE_DATA[sp] as Dictionary).get("types", []) as Array
				for mt in mtypes:
					if want_lo.has(str(mt).strip_edges().to_lower()):
						var dname := str(mon.get("nickname", mon.get("display_name", str(mon.get("species_id", "Partner")).capitalize())))
						return { "satisfied": true, "detail": "Matched: %s" % dname, "matched_name": dname }
			return { "satisfied": false, "detail": str(q.get("req_summary", "Show a matching partner")) }
		"party_fused":
			for mon in GameState.party:
				if bool(mon.get("is_egg", false)):
					continue
				if bool(mon.get("is_fused", false)) or bool(mon.get("is_triple_fused", false)):
					var dname := str(mon.get("nickname", mon.get("display_name", "Fused Partner")))
					return { "satisfied": true, "detail": "Matched Fused Partner: %s" % dname, "matched_name": dname }
			return { "satisfied": false, "detail": str(q.get("req_summary", "Bring any Fused partner")) }
		"deliver_any_item":
			var want_items: Array = q.get("req_items", []) as Array
			var qty_need := maxi(1, int(q.get("req_qty", 1)))
			for raw_item in want_items:
				var iid := str(raw_item).strip_edges().to_lower()
				if int(GameState.bag.get(iid, 0)) >= qty_need:
					return { "satisfied": true, "detail": "Ready in Bag: %dx %s" % [qty_need, iid.replace("_", " ").capitalize()], "consume_item_id": iid, "consume_qty": qty_need }
			return { "satisfied": false, "detail": str(q.get("req_summary", "Deliver required item")) }
		_:
			return { "satisfied": false, "detail": "" }


func accept_micro_quest() -> Dictionary:
	var q := get_micro_quest_data()
	if q.is_empty() or GameState == null:
		return { "ok": false, "reason": "no_quest" }
	var qid := str(q.get("id", "")).strip_edges()
	if bool(GameState.get_flag("mq_completed_" + qid, false)):
		return { "ok": false, "reason": "already_completed" }
	GameState.set_flag("mq_accepted_" + qid, true, false)
	_status_flash_msg = "REQUEST ACCEPTED! %s" % str(q.get("req_summary", ""))
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -1.5)
	micro_quest_accepted.emit(qid)
	if is_open:
		_build_modal()
	return { "ok": true, "quest_id": qid }


func try_complete_micro_quest() -> Dictionary:
	var q := get_micro_quest_data()
	if q.is_empty() or GameState == null:
		return { "ok": false, "reason": "no_quest" }
	var qid := str(q.get("id", "")).strip_edges()
	if bool(GameState.get_flag("mq_completed_" + qid, false)):
		return { "ok": false, "reason": "already_completed" }
	var req := check_micro_quest_requirement(q)
	if not bool(req.get("satisfied", false)):
		_status_flash_msg = "NEEDED: %s" % str(q.get("req_summary", ""))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		if is_open:
			_build_modal()
		return { "ok": false, "reason": "requirement_not_met", "detail": str(req.get("detail", "")) }

	# Consume delivery item if applicable
	var consume_id := str(req.get("consume_item_id", "")).strip_edges().to_lower()
	var consume_qty := int(req.get("consume_qty", 0))
	if not consume_id.is_empty() and consume_qty > 0:
		var have := int(GameState.bag.get(consume_id, 0))
		GameState.bag[consume_id] = maxi(0, have - consume_qty)
		if int(GameState.bag[consume_id]) <= 0:
			GameState.bag.erase(consume_id)

	# Grant rewards (Official Pokédollars ₽ + Held Relics / Poké Balls / Items)
	var reward_pokedollars := maxi(0, int(q.get("reward_pok_dollars", q.get("reward_gold", 0))))
	if reward_pokedollars > 0:
		GameState.pok_dollars += reward_pokedollars
	var granted_items: Array[Dictionary] = []
	var raw_items: Variant = q.get("reward_items", [])
	if raw_items is Array:
		for raw_it in (raw_items as Array):
			if raw_it is Dictionary:
				var it_d := raw_it as Dictionary
				var iid := str(it_d.get("id", "")).strip_edges().to_lower()
				var iqty := maxi(1, int(it_d.get("qty", 1)))
				if not iid.is_empty():
					GameState.add_item(iid, iqty, false)
					granted_items.append({ "id": iid, "qty": iqty, "label": str(it_d.get("label", iid.replace("_", " ").capitalize())) })

	GameState.set_flag("mq_accepted_" + qid, true, false)
	GameState.set_flag("mq_completed_" + qid, true, false)
	_status_flash_msg = str(q.get("completion_line", "Request completed! Rewards sent to your Bag!"))
	if AudioManager != null:
		if AudioManager.has_method("play_jingle"):
			AudioManager.play_jingle("item_get")
		else:
			AudioManager.play_sfx("item_pickup", 0.01, -1.0)
	var rewards := { "pok_dollars": reward_pokedollars, "gold": reward_pokedollars, "items": granted_items }
	micro_quest_completed.emit(qid, rewards)
	if is_open:
		_build_modal()
	return { "ok": true, "quest_id": qid, "rewards": rewards, "completion_line": _status_flash_msg }


func _format_reward_summary(q: Dictionary) -> String:
	var parts := PackedStringArray()
	var raw_items: Variant = q.get("reward_items", [])
	if raw_items is Array:
		for raw_it in (raw_items as Array):
			if raw_it is Dictionary:
				var it_d := raw_it as Dictionary
				parts.append("%dx %s" % [maxi(1, int(it_d.get("qty", 1))), str(it_d.get("label", "Item"))])
	var pd := maxi(0, int(q.get("reward_pok_dollars", q.get("reward_gold", 0))))
	if pd > 0:
		parts.append(GameState.format_pokedollars(pd) if GameState != null else ("₽%d" % pd))
	return " + ".join(parts)


func get_interact_prompt() -> String:
	var q_state := get_micro_quest_state()
	if q_state in ["available", "available_ready", "ready"]:
		return "HELP-DESK & %s BOARD" % town_name.to_upper()
	return "READ %s NOTICE BOARD" % town_name.to_upper()


func get_active_rumor_text() -> String:
	if not trial_cleared_flag.strip_edges().is_empty() and GameState != null:
		if bool(GameState.get_flag(trial_cleared_flag.strip_edges(), false)):
			return warden_cleared_note
	return warden_rumor


func interact(player_node: OverworldPlayer = null) -> Dictionary:
	if is_open:
		_close_modal()
		return { "ok": true, "action": "closed" }
	_locked_player = player_node
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(true)
	is_open = true
	var my_id := get_instance_id()
	if not _open_board_ids.has(my_id):
		_open_board_ids.append(my_id)
	_lockout = 0.20
	_status_flash_msg = ""
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	_build_modal()
	board_opened.emit(town_name)
	return {
		"ok": true,
		"board_id": board_id,
		"zone_id": get_effective_zone_id(),
		"town_name": town_name,
		"tip": local_tip,
		"rumor": get_active_rumor_text(),
		"facilities": facility_entries,
		"micro_quest_state": get_micro_quest_state(),
		"micro_quest": get_micro_quest_data(),
	}


func _build_modal() -> void:
	if is_instance_valid(_modal_layer):
		_modal_layer.rebuild(_status_flash_msg)
		return
	_modal_layer = NoticeBoardModal.new()
	_modal_layer.configure(self, _status_flash_msg)
	_modal_layer.quest_action_pressed.connect(_trigger_micro_quest_primary_action)
	_modal_layer.close_pressed.connect(_close_modal)
	add_child(_modal_layer)
	if MesozoicUIStyle != null:
		MesozoicUIStyle.push_modal_overlay(_modal_layer)
		MesozoicUIStyle.register_active_dialogue(_modal_layer)


func _trigger_micro_quest_primary_action() -> void:
	var st := get_micro_quest_state()
	if st in ["ready", "available_ready", "accepted"]:
		try_complete_micro_quest()
	elif st == "available":
		accept_micro_quest()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or _lockout > 0.0:
		return

	# Left / Right Arrow keys (or Joypad D-Pad) cycle and inspect bottom Town Directory facility buttons
	if is_instance_valid(_modal_layer) and not facility_entries.is_empty():
		var dir_step := 0
		if event is InputEventKey:
			var dk := event as InputEventKey
			if dk.pressed and not dk.echo:
				if dk.keycode in [KEY_LEFT, KEY_A]:
					dir_step = -1
				elif dk.keycode in [KEY_RIGHT, KEY_D]:
					dir_step = 1
		elif event is InputEventJoypadButton:
			var dj := event as InputEventJoypadButton
			if dj.pressed:
				if dj.button_index == JOY_BUTTON_DPAD_LEFT:
					dir_step = -1
				elif dj.button_index == JOY_BUTTON_DPAD_RIGHT:
					dir_step = 1
		if dir_step != 0:
			get_viewport().set_input_as_handled()
			_modal_layer.step_facility_selection(dir_step)
			return

	# [SPACE] / [F] triggers the Help-Desk Micro-Quest claim/accept action without closing the board!
	if has_micro_quest() and get_micro_quest_state() != "completed":
		var action_hit := false
		if event is InputEventKey:
			var ak := event as InputEventKey
			if ak.pressed and not ak.echo and ak.keycode in [KEY_SPACE, KEY_F]:
				action_hit = true
		elif event is InputEventJoypadButton:
			var jb := event as InputEventJoypadButton
			if jb.pressed and jb.button_index == JOY_BUTTON_X:
				action_hit = true
		if action_hit:
			get_viewport().set_input_as_handled()
			_lockout = 0.16
			_trigger_micro_quest_primary_action()
			return

	# [E] or [ESC] dismisses the modal cleanly with a smooth fade/scale transition
	var close_hit := (
		event.is_action_pressed("ui_cancel")
		or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	)
	if not close_hit and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ESCAPE]:
			close_hit = true
	if close_hit:
		get_viewport().set_input_as_handled()
		_close_modal()


func _close_modal(immediate: bool = false) -> void:
	if not is_open and not is_instance_valid(_modal_layer):
		return
	is_open = false
	_open_board_ids.erase(get_instance_id())
	if not immediate and AudioManager != null:
		AudioManager.play_sfx("menu_close", 0.02, -3.0)
	if is_instance_valid(_modal_layer):
		var closing_modal := _modal_layer
		_modal_layer = null
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(closing_modal)
			MesozoicUIStyle.pop_modal_overlay(closing_modal)
		if immediate:
			closing_modal.queue_free()
		else:
			closing_modal.play_close_transition()
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
		_locked_player = null
	board_closed.emit(town_name)


func _draw() -> void:
	var pulse := 0.65 + 0.35 * sin(_anim_t * 3.2)
	var has_open_quest := has_micro_quest() and get_micro_quest_state() != "completed"
	# Contact shadow
	var sh := PackedVector2Array()
	for i in range(14):
		var a := float(i) * TAU / 14.0
		sh.append(Vector2(cos(a) * 14.0, 4.0 + sin(a) * 3.5))
	draw_colored_polygon(sh, Color(0.02, 0.03, 0.06, 0.36))
	# Basalt base legs
	draw_rect(Rect2(-11.0, -4.0, 3.0, 8.0), Color("#2B2D36"))
	draw_rect(Rect2(8.0, -4.0, 3.0, 8.0), Color("#2B2D36"))
	# Bronze double frame + dark basalt board
	draw_rect(Rect2(-14.0, -23.0, 28.0, 19.0), Color("#4A321D"))
	draw_rect(Rect2(-13.0, -22.0, 26.0, 17.0), Color("#8C6239"))
	draw_rect(Rect2(-11.0, -20.0, 22.0, 13.0), Color("#1A1B20"))
	# Pitched bronze roof cap + glowing amber lantern bulb (brighter pulse when a Help-Desk request is posted!)
	draw_rect(Rect2(-15.0, -25.0, 30.0, 3.0), Color("#634427"))
	draw_rect(Rect2(-14.0, -25.0, 28.0, 1.0), Color("#B8844A"))
	draw_circle(Vector2(0.0, -25.5), 2.5 if has_open_quest else 2.0, Color(0.96, 0.64, 0.21, pulse))
	# Corner amber rivets
	for rv in [Vector2(-12.0, -21.0), Vector2(11.0, -21.0), Vector2(-12.0, -6.0), Vector2(11.0, -6.0)]:
		draw_rect(Rect2(rv, Vector2(1.0, 1.0)), Color("#F4A236"))
	# Pinned flyers & amber wax seal
	draw_rect(Rect2(-9.0, -18.0, 7.0, 9.0), Color("#EFE1BD"))
	draw_rect(Rect2(-8.0, -16.0, 5.0, 1.0), Color("#8C6239"))
	draw_rect(Rect2(-8.0, -13.0, 4.0, 1.0), Color("#58422A"))
	draw_rect(Rect2(0.0, -18.0, 8.0, 8.0), Color("#FFF1C8") if has_open_quest else Color("#E6D2A5"))
	draw_rect(Rect2(1.0, -17.0, 6.0, 2.0), Color("#F4A236") if has_open_quest else Color("#D85B2A"))
	draw_circle(Vector2(6.0, -11.0), 1.6, Color("#F4A236"))
