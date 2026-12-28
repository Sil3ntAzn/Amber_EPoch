class_name GuildClerkNPC
extends StaticBody2D

## Infinite Fusion-Style Kindle Guild Clerk NPC (res://overworld/guild_clerk_npc.gd).
## Stationed at the 2F Med-Bay Guild Desk in every town.
## - Displays a subtle golden '?' alert bubble whenever a mission is Ready to Turn In
##   or a cumulative Guild Milestone Reward is ready to claim!
## - Interacting ([E]) opens the Kindle Guild Desk modal (Available / Turn In / Milestones).

signal modal_closed

@export var clerk_name: String = "GUILD CLERK LYRA"
@export var pixel_font: Font

var _modal_layer: CanvasLayer = null
var _active_tab: int = 0
var _list_box: VBoxContainer = null
var _status_lbl: Label = null
var _tab_btns: Array[Button] = []
var _alert_bubble_phase: float = 0.0
var _alert_bubble_3d: Sprite3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 2
	collision_mask = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("guild_clerk"):
		add_to_group("guild_clerk")
	if get_node_or_null("ClerkBody") == null:
		var col := CollisionShape2D.new()
		col.name = "ClerkBody"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(20.0, 16.0)
		col.shape = rect
		add_child(col)
	if get_node_or_null("GuildDeskBody") == null:
		# 1:1 Kindle Guild Desk counter directly in front of Clerk Lyra (solid + triggers [E] across whole desk!)
		var dcol := CollisionShape2D.new()
		dcol.name = "GuildDeskBody"
		var drect := RectangleShape2D.new()
		drect.size = Vector2(52.0, 18.0)
		dcol.shape = drect
		dcol.position = Vector2(0.0, 14.0)
		add_child(dcol)
	queue_redraw()


func _process(delta: float) -> void:
	_alert_bubble_phase += delta * 3.8
	var show_alert: bool = MissionManager != null and MissionManager.has_clerk_alert()
	if is_instance_valid(_alert_bubble_3d):
		_alert_bubble_3d.visible = show_alert
		if show_alert:
			_alert_bubble_3d.position.y = 1.88 + sin(_alert_bubble_phase) * 0.06
	if show_alert:
		queue_redraw()


func _draw() -> void:
	if MissionManager != null and MissionManager.has_clerk_alert():
		var bob := sin(_alert_bubble_phase) * 2.0
		var box := Rect2(-6.0, -28.0 + bob, 12.0, 12.0)
		draw_rect(box, Color(0.08, 0.06, 0.03, 0.94), true)
		draw_rect(box, Color("#FFB830"), false, 1.5)
		draw_string(ThemeDB.fallback_font, Vector2(-3.0, -18.5 + bob), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#FFE47A"))


func attach_3d_alert_bubble(parent_3d: Node3D) -> Sprite3D:
	if is_instance_valid(_alert_bubble_3d):
		return _alert_bubble_3d
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(1, 11):
		for x in range(1, 11):
			var border := (x == 1 or x == 10 or y == 1 or y == 10)
			img.set_pixel(x, y, Color("#FFB830") if border else Color(0.10, 0.08, 0.05, 0.94))
	# Crisp golden '?' glyph
	for pt in [
		Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3),
		Vector2i(7, 4), Vector2i(6, 5), Vector2i(5, 6), Vector2i(5, 8),
	]:
		img.set_pixel(pt.x, pt.y, Color("#FFF094"))
	var sp := Sprite3D.new()
	sp.name = "GuildClerkAlertBubble"
	sp.texture = ImageTexture.create_from_image(img)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.pixel_size = 0.034
	sp.position = Vector3(0.0, 1.88, 0.0)
	sp.visible = MissionManager != null and MissionManager.has_clerk_alert()
	parent_3d.add_child(sp)
	_alert_bubble_3d = sp
	return sp


func get_interact_prompt() -> String:
	if MissionManager != null and MissionManager.has_clerk_alert():
		return "Guild Desk (Rewards Ready!)"
	return "Kindle Guild Missions"


func interact(_actor: Node = null) -> Dictionary:
	open_clerk_ui()
	return { "ok": true, "clerk": clerk_name }


func open_clerk_ui() -> CanvasLayer:
	if is_instance_valid(_modal_layer):
		return _modal_layer
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)

	# Default to Turn In tab if any mission is ready!
	if MissionManager != null and not MissionManager.get_ready_missions().is_empty():
		_active_tab = 1
	elif MissionManager != null and not MissionManager.get_claimable_milestones().is_empty():
		_active_tab = 2
	else:
		_active_tab = 0

	var cl := CanvasLayer.new()
	cl.name = "GuildClerkModalLayer"
	cl.layer = 82
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)
	_modal_layer = cl

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
	cl.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.76)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
	MesozoicUIStyle.push_modal_overlay(cl)
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := Label.new()
	title.text = "KINDLE GUILD DESK — %s" % clerk_name
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(title, 8, Color("#FFD26A"))
	hdr.add_child(title)

	var close_btn := _make_btn("CLOSE [ESC]", Color(0.28, 0.12, 0.14), Color(0.92, 0.40, 0.44))
	close_btn.pressed.connect(close_clerk_ui)
	hdr.add_child(close_btn)

	_status_lbl = Label.new()
	_status_lbl.text = "Accept contracts or turn in completed Guild Missions right here for instant payouts!"
	_style_lbl(_status_lbl, 6, Color(0.76, 0.88, 0.96))
	vb.add_child(_status_lbl)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	_tab_btns.clear()
	for idx_t in range(3):
		var lbls := ["AVAILABLE", "TURN IN", "MILESTONES"]
		var tb := _make_btn(lbls[idx_t], Color(0.10, 0.13, 0.20), Color(0.40, 0.52, 0.68))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_t := idx_t
		tb.pressed.connect(func() -> void:
			_active_tab = cap_t
			_refresh_modal()
		)
		tabs.add_child(tb)
		_tab_btns.append(tb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	vb.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	if get_tree() != null:
		get_tree().paused = true
	_refresh_modal()
	close_btn.call_deferred("grab_focus")
	return cl


func _exit_tree() -> void:
	if is_instance_valid(_modal_layer):
		MesozoicUIStyle.pop_modal_overlay(_modal_layer)
		_modal_layer.queue_free()
		_modal_layer = null
		if get_tree() != null:
			get_tree().paused = false


func close_clerk_ui() -> void:
	if is_instance_valid(_modal_layer):
		MesozoicUIStyle.pop_modal_overlay(_modal_layer)
		_modal_layer.queue_free()
	_modal_layer = null
	if get_tree() != null:
		get_tree().paused = false
	modal_closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_modal_layer):
		return
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		close_clerk_ui()


func _refresh_modal() -> void:
	if MissionManager == null or not is_instance_valid(_list_box):
		return
	var avail := MissionManager.get_available_missions()
	var ready := MissionManager.get_ready_missions()
	var claims := MissionManager.get_claimable_milestones()
	var lbls := [
		"AVAILABLE (%d)" % avail.size(),
		"TURN IN (%d)" % ready.size(),
		"MILESTONES (%d)" % claims.size(),
	]
	for i in range(_tab_btns.size()):
		var cur := (i == _active_tab)
		_tab_btns[i].text = lbls[i]
		var col := Color("#5EF2A8") if ((i == 1 and not ready.is_empty()) or (i == 2 and not claims.is_empty())) else (Color("#FFB020") if cur else Color(0.38, 0.48, 0.62))
		_style_btn(_tab_btns[i], Color(0.18, 0.15, 0.10) if cur else Color(0.10, 0.13, 0.20), col)

	for ch in _list_box.get_children():
		ch.queue_free()

	if _active_tab == 0:
		if avail.is_empty():
			var el := Label.new()
			el.text = "All local Kindle Guild contracts have been accepted or completed! Check [J] Mission Log."
			_style_lbl(el, 6, Color(0.76, 0.84, 0.92))
			_list_box.add_child(el)
		for m in avail:
			var mid := str(m["id"])
			_add_mission_row(m, "ACCEPT", Color(0.10, 0.24, 0.28), Color("#4AC8E8"), func() -> void:
				var r := MissionManager.accept_mission(mid, false)
				_status_lbl.text = "Accepted '%s'! Track progress anytime with [J]." % str(m["title"]) if bool(r.get("ok", false)) else "Could not accept mission."
				_refresh_modal()
			)
	elif _active_tab == 1:
		if ready.is_empty():
			var el := Label.new()
			el.text = "No missions are ready to turn in yet. Complete active contracts and return anytime!"
			_style_lbl(el, 6, Color(0.76, 0.84, 0.92))
			_list_box.add_child(el)
		for m in ready:
			var mid := str(m["id"])
			_add_mission_row(m, "TURN IN", Color(0.10, 0.28, 0.18), Color("#5EF2A8"), func() -> void:
				var r := MissionManager.turn_in_mission(mid, false)
				_status_lbl.text = "Turned in '%s'! Received: %s" % [str(m["title"]), str(r.get("reward_summary", ""))] if bool(r.get("ok", false)) else "Not ready yet."
				_refresh_modal()
			)
	else:
		var tot := MissionManager.get_total_completed_count()
		var claimed_arr: Array = (GameState.missions.get("claimed_milestones", []) as Array) if GameState != null else []
		for ms in MissionManager.MILESTONE_REWARDS:
			var th := int(ms["threshold"])
			var is_done := claimed_arr.has(th)
			var can_claim := (tot >= th) and not is_done
			var card := PanelContainer.new()
			card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if can_claim else "recessed_slate_pill", 7.0, 5.0, 7.0, 5.0))
			_list_box.add_child(card)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 6)
			card.add_child(h)
			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(tv)
			var t1 := Label.new()
			t1.text = "%d MISSIONS — %s" % [th, str(ms["title"]).to_upper()]
			_style_lbl(t1, 7, Color("#FFD26A") if can_claim else Color("#F5EFE6"))
			tv.add_child(t1)
			var t2 := Label.new()
			t2.text = str(ms["desc"])
			t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_lbl(t2, 5, Color(0.80, 0.88, 0.94))
			tv.add_child(t2)

			if is_done:
				var dl := Label.new()
				dl.text = "CLAIMED ✓"
				_style_lbl(dl, 6, Color("#5EF2A8"))
				h.add_child(dl)
			elif can_claim and ms.has("choice_items"):
				for c_item in (ms["choice_items"] as Array):
					var c_id := str(c_item)
					var cb := _make_btn("TAKE %s" % c_id.replace("_", " ").to_upper(), Color(0.14, 0.24, 0.22), Color("#FFD26A"))
					cb.pressed.connect(func() -> void:
						var res := MissionManager.claim_milestone(th, c_id, false)
						_status_lbl.text = "Milestone %d claimed: %s!" % [th, str(res.get("reward_summary", ""))]
						_refresh_modal()
					)
					h.add_child(cb)
			else:
				var cb := _make_btn("CLAIM" if can_claim else "%d/%d" % [tot, th], Color(0.14, 0.26, 0.18) if can_claim else Color(0.12, 0.14, 0.18), Color("#FFD26A") if can_claim else Color(0.36, 0.42, 0.50))
				cb.disabled = not can_claim
				cb.pressed.connect(func() -> void:
					var res := MissionManager.claim_milestone(th, "primal_fang", false)
					_status_lbl.text = "Milestone %d claimed: %s!" % [th, str(res.get("reward_summary", ""))]
					_refresh_modal()
				)
				h.add_child(cb)


func _add_mission_row(m: Dictionary, btn_txt: String, bg: Color, border: Color, cb: Callable) -> void:
	var card := PanelContainer.new()
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 5.0, 7.0, 5.0))
	_list_box.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	card.add_child(h)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var t1 := Label.new()
	t1.text = "[%s] %s" % [str(m["category"]), str(m["title"]).to_upper()]
	_style_lbl(t1, 7, Color("#FFD26A"))
	tv.add_child(t1)
	var t2 := Label.new()
	t2.text = "%s  |  Reward: %s" % [str(m["description"]), str(m["reward_label"])]
	t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_lbl(t2, 5, Color(0.84, 0.90, 0.96))
	tv.add_child(t2)
	var hint_txt := str(m.get("hint", "")).strip_edges()
	if not hint_txt.is_empty():
		var t_hint := Label.new()
		t_hint.text = hint_txt
		t_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_lbl(t_hint, 5, Color("#8CEEFF"))
		tv.add_child(t_hint)
	var b := _make_btn(btn_txt, bg, border)
	b.pressed.connect(cb)
	h.add_child(b)


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


func _make_btn(txt: String, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	_style_btn(b, bg, border)
	return b


func _style_btn(b: Button, _bg: Color, border: Color) -> void:
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
	var is_danger := (border.r > 0.75 and border.g < 0.50)
	var is_accent := (border.r > 0.85 and border.g > 0.65) or (border.g > 0.80)
	MesozoicUIStyle.style_bronze_button(b, fnt, 6, is_accent, is_danger)


func _make_box(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb
