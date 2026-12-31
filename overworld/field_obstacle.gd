class_name FieldObstacle
extends StaticBody2D

## Partner & Badge-Gated HD-2D Field Traversal Obstacle (res://overworld/field_obstacle.gd).
## Supports three iconic Pokémon-style overworld obstacles:
##  - "boulder": Cracked Basalt Boulder (Smash — Badge #1 / Sonic Breaker OR Rock/Fighting/Fire partner)
##  - "vines":   Tangled Prehistoric Vines (Cut — Badge #1 / Sonic Breaker OR Grass/Bug/Steel/Slash partner)
##  - "stream":  Shallow Amber Stream (Cross — Badge #2 / Thermal Skimmer OR Water/Flying partner)
## Persists cleared obstacle_id in GameState.collected_pickups cleanly across saves.

signal obstacle_cleared(obstacle_id: String, obstacle_kind: String, unlocked_by: String)
signal obstacle_blocked(obstacle_id: String, hint_message: String)

@export var obstacle_id: String = ""
@export_enum("boulder", "vines", "stream", "mud_slope", "amber_ramp") var obstacle_kind: String = "boulder"
@export var allow_partner_trait_bypass: bool = true
@export var auto_save_on_clear: bool = true

var _col: CollisionShape2D = null
var _cleared: bool = false
var _anim_t: float = 0.0
var _banner_layer: CanvasLayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("field_obstacles"):
		add_to_group("field_obstacles")

	var clean_id := obstacle_id.strip_edges().to_lower()
	if not clean_id.is_empty() and GameState != null and GameState.is_pickup_collected(clean_id):
		_cleared = true
		if obstacle_kind == "stream":
			_set_stream_bridge_state()
		else:
			visible = false
			_disable_collision()
		return

	_ensure_collision()


func _ensure_collision() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26.0, 18.0) if obstacle_kind == "stream" else Vector2(22.0, 18.0)
		_col.shape = shape
		add_child(_col)


func _disable_collision() -> void:
	if is_instance_valid(_col):
		_col.set_deferred("disabled", true)
		_col.disabled = true


func _set_stream_bridge_state() -> void:
	_cleared = true
	_disable_collision()
	queue_redraw()


func check_unlock_source() -> Dictionary:
	if GameState == null:
		return { "can_clear": false, "source": "" }

	match obstacle_kind:
		"boulder":
			if MountSystem.can_smash_boulders():
				return { "can_clear": true, "source": "Prehistoric Mount (Rock Charge)" }
			if GameState.is_trial_cleared("trial_01_taro") or GameState.has_field_gear("sonic_breaker") or bool(GameState.get_flag(GameState.StoryFlags.APEX_TRIAL_1_CLEARED, false)):
				return { "can_clear": true, "source": "Basalt Emblem / Sonic Breaker" }
			if allow_partner_trait_bypass:
				var p_name := _find_partner_with_traits(["rock", "fighting", "fire"], ["rock_smash", "rock_slide", "brick_break"])
				if not p_name.is_empty():
					return { "can_clear": true, "source": "%s (Smash)" % p_name }
		"vines":
			if GameState.is_trial_cleared("trial_01_taro") or GameState.has_field_gear("sonic_breaker") or bool(GameState.get_flag(GameState.StoryFlags.APEX_TRIAL_1_CLEARED, false)):
				return { "can_clear": true, "source": "Basalt Emblem / Sonic Blade" }
			if allow_partner_trait_bypass:
				var p_name := _find_partner_with_traits(["grass", "bug", "steel"], ["cut", "razor_leaf", "scratch", "x_scissor", "shadow_claw"])
				if not p_name.is_empty():
					return { "can_clear": true, "source": "%s (Cut)" % p_name }
		"stream":
			if MountSystem.can_cross_water():
				return { "can_clear": true, "source": "Prehistoric Mount (Water Glide)" }
			if GameState.cleared_apex_trials.size() >= 2 or GameState.has_field_gear("thermal_skimmer"):
				return { "can_clear": true, "source": "Thermal Skimmer / 2 Badges" }
			if allow_partner_trait_bypass:
				var p_name := _find_partner_with_traits(["water", "flying"], ["surf", "aqua_jet", "water_pulse", "wing_attack"])
				if not p_name.is_empty():
					return { "can_clear": true, "source": "%s (Cross)" % p_name }
		"mud_slope":
			if GameState.has_bicycle() and GameState.is_riding_bicycle:
				return { "can_clear": true, "source": "Amber-Drive Paleo-Bike (Turbo Climb)" }
		"amber_ramp":
			if GameState.has_bicycle() and GameState.is_riding_bicycle:
				return { "can_clear": true, "source": "Amber-Drive Paleo-Bike (Acro-Hop)" }

	return { "can_clear": false, "source": "" }


func _find_partner_with_traits(allowed_types: Array[String], allowed_moves: Array[String]) -> String:
	if GameState == null:
		return ""
	for m in GameState.party:
		if int(m.get("hp", 0)) <= 0 or bool(m.get("is_egg", false)):
			continue
		var m_types: Variant = m.get("types", [])
		if m_types is Array:
			for t in (m_types as Array):
				if allowed_types.has(str(t).strip_edges().to_lower()):
					return str(m.get("display_name", m.get("species_id", "Partner"))).capitalize()
		var m_moves: Variant = m.get("moves", [])
		if m_moves is Array:
			for mv in (m_moves as Array):
				if allowed_moves.has(str(mv).strip_edges().to_lower()):
					return str(m.get("display_name", m.get("species_id", "Partner"))).capitalize()
	return ""


func interact(_player: OverworldPlayer = null) -> void:
	if _cleared:
		return

	var chk := check_unlock_source()
	if not bool(chk.get("can_clear", false)):
		var hint := _get_locked_hint()
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, 0.0)
		else:
			BattleSFX.play_cue("cancel", self)
		_show_banner(hint, Color(0.94, 0.44, 0.36))
		obstacle_blocked.emit(obstacle_id, hint)
		return

	clear_obstacle(str(chk.get("source", "Partner")))


func clear_obstacle(source_label: String = "Partner") -> bool:
	if _cleared:
		return false
	_cleared = true
	var clean_id := obstacle_id.strip_edges().to_lower()
	if not clean_id.is_empty() and GameState != null:
		GameState.collected_pickups[clean_id] = true
		GameState.pickup_collected.emit(clean_id, "field_clear_" + obstacle_kind, 1)
		if auto_save_on_clear:
			GameState.save_game()

	_disable_collision()
	if AudioManager != null:
		AudioManager.play_sfx("hit_super_effective" if obstacle_kind == "boulder" else "ui_confirm", 0.03, 0.0)
	else:
		BattleSFX.play_cue("parry", self)

	var verb := "smashed the Cracked Basalt Boulder!" if obstacle_kind == "boulder" else (
		"cut through the Tangled Prehistoric Vines!" if obstacle_kind == "vines" else (
			"cleared the Slippery Muddy Slope!" if obstacle_kind == "mud_slope" else (
				"vaulted the Amber Jump Ramp!" if obstacle_kind == "amber_ramp" else "formed an Amber Stepping Crossing over the stream!"
			)
		)
	)
	_show_banner("%s %s" % [source_label, verb], Color(1.0, 0.84, 0.36))
	obstacle_cleared.emit(clean_id, obstacle_kind, source_label)

	if obstacle_kind in ["stream", "mud_slope", "amber_ramp"]:
		queue_redraw()
	else:
		visible = false
	return true


func is_cleared() -> bool:
	return _cleared


func _get_locked_hint() -> String:
	match obstacle_kind:
		"boulder":
			return "A Cracked Basalt Boulder blocks the path. Clear Warden Trial #1 or bring a Smash-capable partner!"
		"vines":
			return "Tangled Prehistoric Vines block the path. Clear Warden Trial #1 or bring a Cut-capable partner!"
		"stream":
			return "A Shallow Amber Stream blocks the trail. Earn 2 Badges or bring a Water/Flying partner to cross!"
		"mud_slope":
			return "Too slick on foot! Mount the Amber-Drive Paleo-Bike ([B]) to power up this muddy slope!"
		"amber_ramp":
			return "An Amber Jump Ramp! Ride the Paleo-Bike ([B]) and hit speed to vault right across!"
	return "An obstacle blocks the path."


func _show_banner(message: String, accent: Color) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 78
	add_child(_banner_layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = -46
	center.offset_bottom = -10
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_layer.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.13, 0.96)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", BattleHUD.get_display_font())
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	panel.add_child(lbl)

	var banner_ref := _banner_layer
	var close_banner := func() -> void:
		if is_instance_valid(banner_ref):
			banner_ref.queue_free()
		if _banner_layer == banner_ref:
			_banner_layer = null
	var b_tw := _banner_layer.create_tween()
	b_tw.tween_interval(2.4)
	b_tw.tween_callback(close_banner)
	HD2DDialogueBox.attach_dismiss_on_confirm(banner_ref, b_tw, close_banner)


func _process(delta: float) -> void:
	_anim_t += delta
	if obstacle_kind == "stream":
		queue_redraw()


func _draw() -> void:
	match obstacle_kind:
		"boulder":
			draw_circle(Vector2(0.0, 2.0), 11.0, Color(0.18, 0.16, 0.18, 0.96))
			draw_circle(Vector2(0.0, 0.0), 9.5, Color(0.32, 0.28, 0.28, 1.0))
			draw_line(Vector2(-5.0, -3.0), Vector2(1.0, 1.0), Color(1.0, 0.68, 0.22, 0.90), 1.5)
			draw_line(Vector2(1.0, 1.0), Vector2(6.0, -2.0), Color(1.0, 0.68, 0.22, 0.90), 1.5)
		"vines":
			draw_rect(Rect2(-11.0, -8.0, 22.0, 16.0), Color(0.12, 0.30, 0.16, 0.94))
			draw_line(Vector2(-10.0, -6.0), Vector2(10.0, 6.0), Color(0.28, 0.68, 0.32), 2.0)
			draw_line(Vector2(-10.0, 6.0), Vector2(10.0, -6.0), Color(0.36, 0.78, 0.36), 2.0)
		"stream":
			var shimmer := 0.5 + 0.5 * sin(_anim_t * 3.0)
			draw_rect(Rect2(-14.0, -9.0, 28.0, 18.0), Color(0.18, 0.58, 0.72, 0.85))
			draw_line(Vector2(-10.0, -3.0), Vector2(10.0, -3.0), Color(0.72, 0.94, 1.0, 0.45 + shimmer * 0.35), 1.2)
			if _cleared:
				# Crisp amber stepping stones once crossed!
				draw_rect(Rect2(-10.0, -5.0, 7.0, 10.0), Color(0.86, 0.68, 0.34, 0.96))
				draw_rect(Rect2(3.0, -5.0, 7.0, 10.0), Color(0.86, 0.68, 0.34, 0.96))
		"mud_slope":
			draw_rect(Rect2(-12.0, -9.0, 24.0, 18.0), Color(0.36, 0.24, 0.14, 0.94))
			for my in [-5.0, 0.0, 5.0]:
				draw_line(Vector2(-8.0, my), Vector2(8.0, my - 2.0), Color(0.54, 0.38, 0.22, 0.9), 1.6)
		"amber_ramp":
			draw_rect(Rect2(-12.0, -8.0, 24.0, 16.0), Color(0.86, 0.56, 0.16, 0.95))
			draw_line(Vector2(-9.0, 5.0), Vector2(9.0, -5.0), Color(1.0, 0.88, 0.44, 0.95), 2.0)
