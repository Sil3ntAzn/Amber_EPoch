class_name AmberRushPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Minigame: AMBER RUSH (res://ui/minigames/amber_rush_popup.gd).
## Inspired by Ogre Oustin' (Scarlet & Violet):
##  - 45-second top-down mini-arena inside a storm-glass arcade screen.
##  - Move your mini-sprite (WASD / Arrow keys / Gamepad D-pad) to pop colored Amber Orbs
##    (Red, Cyan, Gold) and carry up to 5 back to the central Deposit Pedestal.
##  - Wild mini-critters periodically dash in to steal unbanked orbs from the pedestal—bump them
##    to shoo them away for bonus points!
##  - Completing a full Red/Cyan/Gold color-set quota awards a 2x Combo Token Bonus!
##  - Pays out directly into GameState.add_tokens(), wired with UIFocusHelper & InputPromptPill.

signal game_started
signal orb_collected(color_id: String, carried_count: int)
signal orbs_deposited(deposited_count: int, quota_completed: bool, total_score: int)
signal critter_shooed(shoo_count: int)
signal orb_stolen(remaining_banked: int)
signal game_finished(score: int, combos: int, tokens_awarded: int)
signal closed

const ROUND_DURATION_SEC: float = 45.0
const MAX_CARRY: int = 5
const ARENA_W: float = 248.0
const ARENA_H: float = 152.0
const PEDESTAL_POS: Vector2 = Vector2(124.0, 76.0)
const PEDESTAL_RADIUS: float = 18.0
const PLAYER_SPEED: float = 104.0
const MAX_ACTIVE_ORBS: int = 9

const ORB_COLORS: Dictionary = {
	"red":  Color(1.0, 0.34, 0.30, 1.0),
	"cyan": Color(0.0, 0.898, 1.0, 1.0),
	"gold": Color(1.0, 0.690, 0.125, 1.0),
}
const ORB_KEYS: Array[String] = ["red", "cyan", "gold"]

const COLOR_OBSIDIAN: Color = Color("#1A1B20")
const COLOR_CARD: Color = Color("#14151B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_CYAN: Color = Color("#C89B4B")
const COLOR_EMERALD: Color = Color(0.38, 0.88, 0.56, 1.0)
const COLOR_RED: Color = Color(0.92, 0.34, 0.36, 1.0)

@export var pixel_font: Font
@export var auto_save_on_finish: bool = true

var is_running: bool = false
var time_left: float = ROUND_DURATION_SEC
var score: int = 0
var combos_completed: int = 0
var critters_shooed: int = 0
var last_tokens_awarded: int = 0

var player_pos: Vector2 = Vector2(124.0, 114.0)
var player_facing: Vector2 = Vector2.UP
var carried_orbs: Array[String] = []
var quota_banked: Dictionary = { "red": 0, "cyan": 0, "gold": 0 }
var quota_target: Dictionary = { "red": 2, "cyan": 2, "gold": 2 }
var active_orbs: Array[Dictionary] = []      # { "pos": Vector2, "color": String, "pulse": float }
var active_critters: Array[Dictionary] = []  # { "pos": Vector2, "vel": Vector2, "fleeing": bool, "steal_cd": float }

var _orb_spawn_timer: float = 0.0
var _critter_spawn_timer: float = 4.5
var _anim_t: float = 0.0

var _root: Control = null
var _panel: PanelContainer = null
var _arena_view: _AmberRushArena = null
var _timer_lbl: Label = null
var _score_lbl: Label = null
var _carry_lbl: Label = null
var _quota_lbl: Label = null
var _status_lbl: Label = null
var _start_btn: Button = null
var _close_btn: Button = null
var _burst_particles: CPUParticles2D = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	start_game()
	_wire_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func start_game() -> void:
	is_running = true
	time_left = ROUND_DURATION_SEC
	score = 0
	combos_completed = 0
	critters_shooed = 0
	last_tokens_awarded = 0
	player_pos = Vector2(ARENA_W * 0.5, ARENA_H * 0.76)
	player_facing = Vector2.UP
	carried_orbs.clear()
	quota_banked = { "red": 0, "cyan": 0, "gold": 0 }
	quota_target = { "red": 2, "cyan": 2, "gold": 2 }
	active_orbs.clear()
	active_critters.clear()
	_orb_spawn_timer = 0.0
	_critter_spawn_timer = 4.5

	for _i in range(6):
		spawn_orb()

	if is_instance_valid(_start_btn):
		_start_btn.visible = false
		_start_btn.release_focus()
	_wire_focus()
	_set_status("Pop Red/Cyan/Gold Shards (max 5) & deposit at center pedestal!", COLOR_CYAN)
	_refresh_hud()
	if is_instance_valid(_arena_view):
		_arena_view.queue_redraw()
	game_started.emit()


func _process(delta: float) -> void:
	_anim_t += delta
	if not is_running:
		if is_instance_valid(_arena_view):
			_arena_view.queue_redraw()
		return

	var move_vec := _read_move_input()
	step_simulation(delta, move_vec)


func _read_move_input() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A):
		v.x -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D):
		v.x += 1.0
	if Input.is_action_pressed("ui_up") or Input.is_action_pressed("move_up") or Input.is_key_pressed(KEY_W):
		v.y -= 1.0
	if Input.is_action_pressed("ui_down") or Input.is_action_pressed("move_down") or Input.is_key_pressed(KEY_S):
		v.y += 1.0
	return v.normalized() if v.length_squared() > 0.01 else Vector2.ZERO


func step_simulation(delta: float, move_dir: Vector2 = Vector2.ZERO) -> void:
	if not is_running or delta <= 0.0:
		return

	time_left = maxf(0.0, time_left - delta)
	if move_dir.length_squared() > 0.01:
		player_facing = move_dir.normalized()
		player_pos += player_facing * PLAYER_SPEED * delta
		player_pos.x = clampf(player_pos.x, 12.0, ARENA_W - 12.0)
		player_pos.y = clampf(player_pos.y, 12.0, ARENA_H - 12.0)

	# 1. Collect Amber Orbs (up to MAX_CARRY)
	if carried_orbs.size() < MAX_CARRY:
		for i in range(active_orbs.size() - 1, -1, -1):
			var orb: Dictionary = active_orbs[i]
			if player_pos.distance_to(orb["pos"] as Vector2) <= 13.0:
				var col_id: String = str(orb["color"])
				active_orbs.remove_at(i)
				carried_orbs.append(col_id)
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.0, 1.05 + float(carried_orbs.size()) * 0.07)
				orb_collected.emit(col_id, carried_orbs.size())
				if carried_orbs.size() >= MAX_CARRY:
					_set_status("BAG FULL (5/5)! Dash to the central Deposit Pedestal!", COLOR_AMBER)
					break

	# 2. Deposit carried orbs at central Pedestal
	if not carried_orbs.is_empty() and player_pos.distance_to(PEDESTAL_POS) <= PEDESTAL_RADIUS + 4.0:
		deposit_carried_orbs()

	# 3. Spawn replacement orbs
	_orb_spawn_timer += delta
	if _orb_spawn_timer >= 1.35 and active_orbs.size() < MAX_ACTIVE_ORBS:
		_orb_spawn_timer = 0.0
		spawn_orb()

	# 4. Spawn & update mischievous orb-stealing critters
	_critter_spawn_timer -= delta
	if _critter_spawn_timer <= 0.0 and active_critters.size() < 2:
		_critter_spawn_timer = maxf(3.2, 5.5 - float(combos_completed) * 0.4)
		spawn_critter()

	for i in range(active_critters.size() - 1, -1, -1):
		var cr: Dictionary = active_critters[i]
		var pos: Vector2 = cr["pos"] as Vector2
		if bool(cr.get("fleeing", false)):
			pos += (cr["vel"] as Vector2) * delta
			cr["pos"] = pos
			if pos.x < -20.0 or pos.x > ARENA_W + 20.0 or pos.y < -20.0 or pos.y > ARENA_H + 20.0:
				active_critters.remove_at(i)
			continue

		# Player bump shooes critter away!
		if player_pos.distance_to(pos) <= 15.0:
			cr["fleeing"] = true
			var away: Vector2 = (pos - player_pos).normalized()
			if away.length_squared() < 0.01:
				away = Vector2.RIGHT
			cr["vel"] = away * 155.0
			critters_shooed += 1
			score += 15
			if AudioManager != null:
				AudioManager.play_sfx("hit_normal", 0.0, 1.25)
			_trigger_burst(pos, COLOR_CYAN)
			_set_status("SHOOED CRITTERS! +15 PTS!", COLOR_EMERALD)
			critter_shooed.emit(critters_shooed)
			continue

		# Move toward central pedestal to steal an orb
		var to_ped: Vector2 = PEDESTAL_POS - pos
		if to_ped.length() > PEDESTAL_RADIUS - 2.0:
			pos += to_ped.normalized() * 44.0 * delta
			cr["pos"] = pos
		else:
			_steal_from_pedestal()
			cr["fleeing"] = true
			cr["vel"] = (pos - PEDESTAL_POS).normalized() * 110.0

	if time_left <= 0.0:
		finish_game()
	else:
		_refresh_hud()
	if is_instance_valid(_arena_view):
		_arena_view.queue_redraw()


func spawn_orb(forced_color: String = "", forced_pos: Vector2 = Vector2(-1.0, -1.0)) -> Dictionary:
	var col_id: String = forced_color if ORB_COLORS.has(forced_color) else ORB_KEYS[randi() % ORB_KEYS.size()]
	var pos: Vector2 = forced_pos
	if pos.x < 0.0:
		for _attempt in range(10):
			var cand := Vector2(randf_range(16.0, ARENA_W - 16.0), randf_range(16.0, ARENA_H - 16.0))
			if cand.distance_to(PEDESTAL_POS) >= PEDESTAL_RADIUS + 18.0:
				pos = cand
				break
		if pos.x < 0.0:
			pos = Vector2(24.0, 24.0)
	var orb := { "pos": pos, "color": col_id, "pulse": randf() * TAU }
	active_orbs.append(orb)
	return orb


func spawn_critter(forced_pos: Vector2 = Vector2(-1.0, -1.0)) -> Dictionary:
	var pos: Vector2 = forced_pos
	if pos.x < 0.0:
		var edge: int = randi() % 4
		match edge:
			0:
				pos = Vector2(randf_range(16.0, ARENA_W - 16.0), 4.0)
			1:
				pos = Vector2(randf_range(16.0, ARENA_W - 16.0), ARENA_H - 4.0)
			2:
				pos = Vector2(4.0, randf_range(16.0, ARENA_H - 16.0))
			_:
				pos = Vector2(ARENA_W - 4.0, randf_range(16.0, ARENA_H - 16.0))
	var cr := { "pos": pos, "vel": Vector2.ZERO, "fleeing": false }
	active_critters.append(cr)
	return cr


func deposit_carried_orbs() -> Dictionary:
	if carried_orbs.is_empty():
		return { "deposited": 0, "quota_completed": false }
	var count: int = carried_orbs.size()
	for c_id in carried_orbs:
		quota_banked[c_id] = int(quota_banked.get(c_id, 0)) + 1
	carried_orbs.clear()

	score += count * 10
	var quota_met := true
	for k in ORB_KEYS:
		if int(quota_banked.get(k, 0)) < int(quota_target.get(k, 2)):
			quota_met = false
			break

	if quota_met:
		combos_completed += 1
		score += 40 * combos_completed
		for k in ORB_KEYS:
			quota_banked[k] = maxi(0, int(quota_banked[k]) - int(quota_target[k]))
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		_trigger_burst(PEDESTAL_POS, COLOR_AMBER)
		_set_status("2x COLOR-SET QUOTA COMPLETE! (Combos: %d)" % combos_completed, COLOR_EMERALD)
	else:
		if AudioManager != null:
			AudioManager.play_sfx("stat_up", 0.0, 1.15)
		_trigger_burst(PEDESTAL_POS, COLOR_CYAN)
		_set_status("Deposited %d Amber Orb(s)!" % count, COLOR_AMBER)

	_refresh_hud()
	orbs_deposited.emit(count, quota_met, score)
	return { "deposited": count, "quota_completed": quota_met }


func _steal_from_pedestal() -> void:
	for k in ORB_KEYS:
		if int(quota_banked.get(k, 0)) > 0:
			quota_banked[k] = int(quota_banked[k]) - 1
			var rem_total := int(quota_banked["red"]) + int(quota_banked["cyan"]) + int(quota_banked["gold"])
			if AudioManager != null:
				AudioManager.play_sfx("ui_cancel", 0.0, 0.85)
			_set_status("A wild critter swiped a %s orb! Bump them to shoo!" % k.to_upper(), COLOR_RED)
			orb_stolen.emit(rem_total)
			return


func finish_game() -> int:
	if not is_running:
		return last_tokens_awarded
	is_running = false
	var base_tokens: int = maxi(5, int(round(float(score) * 0.45))) if score > 0 else 0
	var combo_mult: float = 2.0 if combos_completed >= 1 else 1.0
	var tokens_earned: int = int(round(float(base_tokens) * combo_mult))
	last_tokens_awarded = tokens_earned
	if tokens_earned > 0 and GameState != null:
		GameState.add_tokens(tokens_earned, auto_save_on_finish)
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
	_set_status("TIME UP! Score %d | %dx Combo -> +%d TOKENS!" % [score, int(combo_mult), tokens_earned], COLOR_EMERALD)
	if is_instance_valid(_start_btn):
		_start_btn.visible = true
		_start_btn.text = "PLAY AGAIN"
	_refresh_hud()
	_wire_focus()
	game_finished.emit(score, combos_completed, tokens_earned)
	return tokens_earned


func close() -> void:
	is_running = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _trigger_burst(local_arena_pos: Vector2, col: Color) -> void:
	if not is_instance_valid(_burst_particles) or not is_instance_valid(_arena_view):
		return
	_burst_particles.global_position = _arena_view.global_position + local_arena_pos
	_burst_particles.color = col
	_burst_particles.restart()
	_burst_particles.emitting = true


func _refresh_hud() -> void:
	if is_instance_valid(_timer_lbl):
		_timer_lbl.text = "TIME: %04.1fs" % time_left
		_timer_lbl.add_theme_color_override("font_color", COLOR_RED if time_left <= 10.0 else COLOR_CYAN)
	if is_instance_valid(_score_lbl):
		_score_lbl.text = "SCORE: %d  |  COMBO: x%d" % [score, 2 if combos_completed >= 1 else 1]
	if is_instance_valid(_carry_lbl):
		_carry_lbl.text = "CARRY: %d / %d" % [carried_orbs.size(), MAX_CARRY]
	if is_instance_valid(_quota_lbl):
		_quota_lbl.text = "QUOTA\nR: %d/%d\nC: %d/%d\nG: %d/%d\nSETS: %d" % [
			int(quota_banked["red"]), int(quota_target["red"]),
			int(quota_banked["cyan"]), int(quota_target["cyan"]),
			int(quota_banked["gold"]), int(quota_target["gold"]),
			combos_completed,
		]


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _wire_focus() -> void:
	var btns: Array[Control] = []
	if is_instance_valid(_start_btn) and _start_btn.visible:
		btns.append(_start_btn)
	if is_instance_valid(_close_btn):
		_close_btn.focus_mode = Control.FOCUS_NONE if is_running else Control.FOCUS_ALL
		if is_running:
			_close_btn.release_focus()
		else:
			btns.append(_close_btn)
	if not btns.is_empty():
		UIFocusHelper.ensure_focus_mode_all(btns)
		UIFocusHelper.wire_vertical_list(btns, true)
	if not is_running and not btns.is_empty():
		btns[0].grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "AmberRushRoot"
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "AmberRushCabinet"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(366.0, 222.0)
	_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "AMBER RUSH — SHARD HARVEST ARENA"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 8, COLOR_AMBER)
	hdr.add_child(title)

	_timer_lbl = Label.new()
	_style_label(_timer_lbl, 8, COLOR_CYAN)
	hdr.add_child(_timer_lbl)

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	vbox.add_child(mid)

	_arena_view = _AmberRushArena.new()
	_arena_view.owner_popup = self
	_arena_view.custom_minimum_size = Vector2(ARENA_W, ARENA_H)
	mid.add_child(_arena_view)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 4)
	mid.add_child(side)

	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, Color("#8C6239")))
	side.add_child(info_card)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 3)
	info_card.add_child(iv)

	_score_lbl = Label.new()
	_style_label(_score_lbl, 6, COLOR_AMBER)
	iv.add_child(_score_lbl)

	_carry_lbl = Label.new()
	_style_label(_carry_lbl, 6, COLOR_CYAN)
	iv.add_child(_carry_lbl)

	_quota_lbl = Label.new()
	_style_label(_quota_lbl, 6, Color(0.86, 0.92, 0.98))
	iv.add_child(_quota_lbl)

	_start_btn = Button.new()
	_start_btn.text = "PLAY AGAIN"
	_start_btn.visible = false
	_start_btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_start_btn, pixel_font, 6, true)
	_start_btn.pressed.connect(start_game)
	side.add_child(_start_btn)

	_close_btn = Button.new()
	_close_btn.text = "EXIT"
	_close_btn.custom_minimum_size = Vector2(0.0, 18.0)
	MesozoicUIStyle.style_bronze_button(_close_btn, pixel_font, 6, false, true)
	_close_btn.pressed.connect(close)
	side.add_child(_close_btn)

	var move_pill := InputPromptPill.new()
	move_pill.configure("move_up", "MOVE", COLOR_AMBER, "WASD", "D-PAD", true, pixel_font)
	side.add_child(move_pill)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_status_lbl, 6, COLOR_CYAN)
	vbox.add_child(_status_lbl)

	_burst_particles = CPUParticles2D.new()
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.88
	_burst_particles.emitting = false
	_burst_particles.amount = 18
	_burst_particles.lifetime = 0.42
	_burst_particles.spread = 180.0
	_burst_particles.gravity = Vector2.ZERO
	_burst_particles.initial_velocity_min = 32.0
	_burst_particles.initial_velocity_max = 88.0
	_burst_particles.scale_amount_min = 1.5
	_burst_particles.scale_amount_max = 3.0
	_root.add_child(_burst_particles)


func _style_label(lbl: Label, size: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _style_button(btn: Button, bg: Color, border: Color) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border.darkened(0.25), 1, 2))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.10), COLOR_AMBER, 2, 2))
	btn.add_theme_stylebox_override("focus", _make_box(bg.lightened(0.14), COLOR_CYAN, 2, 2))


func _make_box(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = false
	return sb


class _AmberRushArena extends Control:
	var owner_popup: AmberRushPopup = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_popup == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111218"))
		# Subtle basalt arena floor grid
		for gx in range(16, int(size.x), 24):
			draw_line(Vector2(gx, 0), Vector2(gx, size.y), Color(0.55, 0.39, 0.22, 0.16), 1.0)
		for gy in range(16, int(size.y), 24):
			draw_line(Vector2(0, gy), Vector2(size.x, gy), Color(0.55, 0.39, 0.22, 0.16), 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#8C6239"), false, 2.0)

		# Central Deposit Pedestal
		var ped := AmberRushPopup.PEDESTAL_POS
		var pulse := 1.0 + sin(owner_popup._anim_t * 4.5) * 0.08
		draw_circle(ped, AmberRushPopup.PEDESTAL_RADIUS, Color(0.14, 0.18, 0.24, 0.95))
		draw_arc(ped, AmberRushPopup.PEDESTAL_RADIUS * pulse, 0.0, TAU, 24, Color(1.0, 0.69, 0.125, 0.92), 2.0)
		draw_arc(ped, AmberRushPopup.PEDESTAL_RADIUS * 0.58, 0.0, TAU, 16, Color(0.0, 0.90, 1.0, 0.72), 1.0)

		# Active Amber Orbs
		for orb in owner_popup.active_orbs:
			var p: Vector2 = orb["pos"] as Vector2
			var col: Color = AmberRushPopup.ORB_COLORS.get(str(orb["color"]), Color.WHITE) as Color
			var r: float = 5.5 + sin(owner_popup._anim_t * 5.0 + float(orb.get("pulse", 0.0))) * 0.8
			draw_circle(p, r + 2.0, Color(col.r, col.g, col.b, 0.22))
			draw_circle(p, r, col)
			draw_circle(p + Vector2(-1.5, -1.5), 1.5, Color(1.0, 1.0, 1.0, 0.85))

		# Wild Critters
		for cr in owner_popup.active_critters:
			var cp: Vector2 = cr["pos"] as Vector2
			var fleeing: bool = bool(cr.get("fleeing", false))
			var body_col := Color(0.95, 0.55, 0.25) if fleeing else Color(0.92, 0.24, 0.42)
			draw_circle(cp, 6.5, body_col)
			draw_circle(cp + Vector2(-2, -1), 1.4, Color.WHITE)
			draw_circle(cp + Vector2(2, -1), 1.4, Color.WHITE)

		# Player Mini-Sprite + Carried Orb Trail
		var pp: Vector2 = owner_popup.player_pos
		draw_circle(pp, 7.5, Color(0.0, 0.90, 1.0, 0.28))
		draw_rect(Rect2(pp.x - 5, pp.y - 5, 10, 10), Color(0.24, 0.94, 1.0))
		draw_rect(Rect2(pp.x - 5, pp.y - 5, 10, 10), Color(1.0, 0.92, 0.56), false, 1.0)
		for ci in range(owner_popup.carried_orbs.size()):
			var ang: float = owner_popup._anim_t * 4.0 + float(ci) * (TAU / maxf(1.0, float(owner_popup.carried_orbs.size())))
			var op: Vector2 = pp + Vector2(cos(ang), sin(ang)) * 11.5
			var oc: Color = AmberRushPopup.ORB_COLORS.get(owner_popup.carried_orbs[ci], Color.WHITE) as Color
			draw_circle(op, 2.8, oc)
