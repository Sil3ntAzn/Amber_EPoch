class_name OverworldSuperbossNPC
extends StaticBody2D

## Interactive Overworld Superboss Champion NPC (res://overworld/overworld_superboss_npc.gd).
## Places canonical Champion Superbosses (Red, Cynthia, Ash, Steven, N, Blue, Lance)
## directly inside Kindle Isles towns & overlooks with crisp nearest-neighbor pixel sprites,
## floating golden Champion Star badge, full SuperbossNPC typewriter/BGM/portrait dialogue,
## carved-bronze challenge modal, and 6-creature Champion battle launch!
## Automatically mirrored into crisp 3D HD-2D by HD2DOverworldStage.

signal superboss_interacted(trainer_key: String)
signal superboss_battle_started(trainer_key: String, battle_context: Dictionary)
signal superboss_dialogue_closed(trainer_key: String)

@export var trainer_key: String = "red"
@export var perform_scene_change: bool = true

var _data: SuperbossTrainerData = null
var _controller: SuperbossNPC = null
var _sprite_tex: Texture2D = null
var _active_player: OverworldPlayer = null
var _busy: bool = false
var _anim_t: float = 0.0
var _last_battle_context: Dictionary = {}
var _linked_3d_badge: Sprite3D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("overworld_superbosses"):
		add_to_group("overworld_superbosses")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(18.0, 14.0)
		col.shape = shp
		add_child(col)
	ensure_data_loaded()
	if trainer_key == "first_accord_champion":
		var unlocked := SecretSuperbossManager.is_summit_unlocked()
		visible = unlocked
		var cshape := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if cshape != null:
			cshape.disabled = not unlocked
	elif GameState != null:
		var pend := GameState.consume_pending_superboss_victory(trainer_key)
		if not pend.is_empty():
			call_deferred("_play_pending_victory_return", pend.get("payout", {}) as Dictionary)


func _play_pending_victory_return(payout: Dictionary) -> void:
	if not is_inside_tree():
		return
	var ctrl := _ensure_controller()
	ctrl.perform_scene_change = false
	ctrl.play_defeat_dialogue(false, payout)
	refresh_badge_state()


func _exit_tree() -> void:
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null


static func _load_first_accord_standing_tex() -> Texture2D:
	var sheet_p := "res://assets/characters/bw2/aurelius_walk.png"
	if ResourceLoader.exists(sheet_p):
		var sheet := ResourceLoader.load(sheet_p) as Texture2D
		if sheet != null:
			var img := sheet.get_image()
			if img != null and img.get_width() >= 32 and img.get_height() >= 32:
				var fw := img.get_width() / 4
				var fh := img.get_height() / 4
				var sub := img.get_region(Rect2i(0, 0, fw, fh))
				return ImageTexture.create_from_image(sub)
	return null


func ensure_data_loaded() -> SuperbossTrainerData:
	if trainer_key == "first_accord_champion":
		if _sprite_tex == null:
			_sprite_tex = _load_first_accord_standing_tex()
		return null
	if _data == null:
		_data = SuperbossTrainerData.load_from_json(trainer_key)
		if _data != null:
			_sprite_tex = _data.get_overworld_texture()
	return _data


func get_overworld_texture() -> Texture2D:
	ensure_data_loaded()
	return _sprite_tex


func get_trainer_data() -> SuperbossTrainerData:
	return ensure_data_loaded()


func is_defeated() -> bool:
	if trainer_key == "first_accord_champion":
		return SecretSuperbossManager.is_superboss_defeated()
	var d := ensure_data_loaded()
	if d == null or GameState == null:
		return false
	if GameState.defeated_superbosses.has(d.trainer_key):
		return true
	if GameState.has_method("is_trainer_defeated"):
		return bool(GameState.is_trainer_defeated(d.trainer_id))
	return GameState.defeated_trainers.has(d.trainer_id)


func get_interact_prompt() -> String:
	if trainer_key == "first_accord_champion":
		return "REMATCH FIRST ACCORD CHAMPION" if is_defeated() else "CHALLENGE ???"
	var d := ensure_data_loaded()
	var nm := d.display_name if d != null else trainer_key.capitalize()
	return ("REMATCH %s" % nm.to_upper()) if is_defeated() else ("CHALLENGE %s" % nm.to_upper())


func link_3d_badge(badge: Sprite3D) -> void:
	_linked_3d_badge = badge
	refresh_badge_state()


func refresh_badge_state() -> void:
	if is_instance_valid(_linked_3d_badge):
		_linked_3d_badge.modulate = Color("#5CE8A8") if is_defeated() else Color("#FFD868")


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()
	if is_instance_valid(_linked_3d_badge):
		_linked_3d_badge.position.y = 1.88 + sin(_anim_t * 3.8) * 0.06


func _ensure_controller() -> SuperbossNPC:
	if is_instance_valid(_controller):
		return _controller
	_controller = SuperbossNPC.new()
	_controller.name = "SuperbossController_" + trainer_key
	_controller.trainer_key = trainer_key
	_controller.spawn_overworld_sprite = false
	_controller.perform_scene_change = perform_scene_change
	var ret_scene := "res://scenes/overworld/basalt_haven.tscn"
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		ret_scene = get_tree().current_scene.scene_file_path
	_controller.return_scene_path = ret_scene
	_controller.challenge_accepted.connect(_on_challenge_accepted)
	_controller.challenge_declined.connect(_on_challenge_declined)
	add_child(_controller)
	return _controller


func interact(player: OverworldPlayer = null, instant_showcase: bool = false) -> Dictionary:
	if _busy:
		return { "ok": false, "reason": "busy" }
	if trainer_key == "first_accord_champion":
		var fac := SecretSuperbossManager.interact_with_champion()
		if not bool(fac.get("ok", false)):
			HD2DDialogueBox.show_quick_dialogue(self, "CALDERA SUMMIT", str(fac.get("message", "Win the Apex League first.")), "", player)
			return fac
		var fctx: Dictionary = (fac.get("battle_context", {}) as Dictionary).duplicate(true)
		var ret_s := "res://scenes/overworld/geyserwind_hall.tscn"
		if is_inside_tree() and get_tree() != null and get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
			ret_s = get_tree().current_scene.scene_file_path
		fctx["return_scene_path"] = ret_s
		_last_battle_context = fctx.duplicate(true)
		superboss_interacted.emit(trainer_key)
		superboss_battle_started.emit(trainer_key, fctx.duplicate(true))
		if perform_scene_change and DisplayServer.get_name() != "headless" and GameState != null and is_inside_tree():
			var launch_cb := func() -> void:
				GameState.launch_battle(fctx, player, "res://scenes/arena_battle.tscn")
			var max_p_lv := 1
			for pm in GameState.party:
				if pm is Dictionary and not bool((pm as Dictionary).get("is_egg", false)):
					max_p_lv = maxi(max_p_lv, int((pm as Dictionary).get("level", 1)))
			var warn_body := "...\n\n! EXTREME LEVEL WARNING: Lv. 85–90 SECRET CHAMPION (6 Pokémon)\nYour Highest Party Level: Lv. %d%s\nChallenge the First Accord Champion?" % [
				max_p_lv,
				" — FAR STRONGER THAN YOUR PARTY!" if max_p_lv + 5 < 86 else "",
			]
			_busy = true
			_active_player = player
			if is_instance_valid(_active_player):
				_active_player.set_movement_locked(true)
			ClassicHomagePayloads.show_choice_modal(
				self,
				"FIRST ACCORD CHAMPION ???",
				"LV. 85–90 SECRET SUPERBOSS · 6 MONS",
				warn_body,
				"CHALLENGE",
				"STEP BACK",
				func() -> void:
					_busy = false
					if is_instance_valid(_active_player):
						_active_player.set_movement_locked(false)
						_active_player = null
					var dlg := HD2DDialogueBox.instantiate_in(self)
					dlg.open_dialogue("???", PackedStringArray(["...", "...!"]), func() -> void:
						if is_instance_valid(dlg):
							dlg.queue_free()
						launch_cb.call()
					, null, "aurelius", player, null),
				func() -> void:
					_busy = false
					if is_instance_valid(_active_player):
						_active_player.set_movement_locked(false)
						_active_player = null
			)
		return {
			"ok": true,
			"trainer_key": "first_accord_champion",
			"trainer_id": "first_accord_champion",
			"display_name": SecretSuperbossManager.CHAMPION_NAME,
			"battle_context": fctx,
			"defeated_before": is_defeated(),
		}
	var d := ensure_data_loaded()
	if d == null:
		return { "ok": false, "reason": "missing_data" }
	_busy = true
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		if GameState != null:
			GameState.last_saved_position = _active_player.global_position
	var ctrl := _ensure_controller()
	ctrl.perform_scene_change = perform_scene_change and DisplayServer.get_name() != "headless"
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
		ctrl.return_scene_path = get_tree().current_scene.scene_file_path
	superboss_interacted.emit(d.trainer_key)
	if GameState != null and not d.trainer_key.is_empty():
		GameState.set_flag("superboss_met_%s" % d.trainer_key.strip_edges().to_lower(), true, false)
	ctrl.interact(instant_showcase)
	return {
		"ok": true,
		"trainer_key": d.trainer_key,
		"trainer_id": d.trainer_id,
		"display_name": d.display_name,
		"defeated_before": is_defeated(),
	}


func get_controller() -> SuperbossNPC:
	return _ensure_controller()


func get_last_battle_context() -> Dictionary:
	return _last_battle_context.duplicate(true)


func _on_challenge_accepted(ctx: Dictionary) -> void:
	_last_battle_context = ctx.duplicate(true)
	_busy = false
	if is_instance_valid(_active_player):
		# The controller changes scenes directly after this signal. Remember
		# the exact doorway so its victory conversation runs in this town.
		var source := str(ctx.get("return_scene_path", ""))
		if perform_scene_change and not source.is_empty() and GameState != null:
			GameState.snapshot_overworld_return_state(source, _active_player.global_position, _active_player.facing_dir)
		_active_player.set_movement_locked(false)
		_active_player = null
	superboss_battle_started.emit(trainer_key, _last_battle_context.duplicate(true))


func _on_challenge_declined(_d: SuperbossTrainerData) -> void:
	_busy = false
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null
	superboss_dialogue_closed.emit(trainer_key)


func _draw() -> void:
	# Soft grounded contact shadow + golden Champion crest ring
	var defeated := is_defeated()
	var ring_col := Color(0.36, 0.90, 0.66, 0.36) if defeated else Color(1.0, 0.80, 0.28, 0.45)
	draw_circle(Vector2(0.0, 4.0), 10.0, Color(0.04, 0.03, 0.05, 0.35))
	draw_arc(Vector2(0.0, 4.0), 11.0, 0.0, TAU, 20, ring_col, 1.2)
	if _sprite_tex != null:
		var tw := float(_sprite_tex.get_width())
		var th := float(_sprite_tex.get_height())
		var scale_f := 24.0 / maxf(16.0, th)
		var dw := roundf(tw * scale_f)
		var dh := roundf(th * scale_f)
		draw_texture_rect(_sprite_tex, Rect2(-dw * 0.5, -dh + 6.0, dw, dh), false)
	# Floating golden Champion Star pip above head
	var bob := roundf(sin(_anim_t * 3.8) * 1.5)
	var pip_col := Color("#5CE8A8") if defeated else Color("#FFD868")
	draw_rect(Rect2(-3.0, -24.0 + bob, 6.0, 6.0), Color("#1A130D"), true)
	draw_rect(Rect2(-2.0, -23.0 + bob, 4.0, 4.0), pip_col, true)
