class_name StarterShowcaseUI
extends StarterSelectionPopup

## Polished HD-2D Starter Selection Showcase for Professor Von Valencius / Ginkgo's Lab
## (res://ui/starter_showcase_ui.gd).
##
## Extends StarterSelectionPopup for 100% backward compatibility while adding:
##  - Clean Recessed Carved-Stone Poké Ball Selector Tray mounted cleanly inside the layout
##    with 3 spaced canonical Poké Balls, elemental under-glow, and crisp full-name labels
##    below each ball (ZERO ring clipping on KINDLONY / FINNYX / CYCYLO!).
##  - Direct click support on each stone Poké Ball slot to switch starters with cry + hop.
##  - Static helper claim_starter_for_player() preserving Rival Vex counter-starter assignment.

signal spotlight_changed(species_id: String, orb_index: int)

const STARTER_SIGNATURES: Dictionary = {
	"kindlony": {
		"title": "Agile Volcanic Theropod",
		"signature_move": "Scratch / Growl  ->  Lv.6 Ember",
		"orb_color": Color("#E86A2C"),
	},
	"finnyx": {
		"title": "Sleek Coastal Swimmer",
		"signature_move": "Tackle / Tail Whip  ->  Lv.6 Water Gun",
		"orb_color": Color("#38A8F2"),
	},
	"cycylo": {
		"title": "Armored Cycad Herbivore",
		"signature_move": "Tackle / Leer  ->  Lv.6 Vine Whip",
		"orb_color": Color("#48B85C"),
	},
}

var _spotlight_strip: _OrbSpotlightStrip = null


func _ready() -> void:
	super._ready()
	_attach_orb_spotlight_strip()
	if not starter_cycled.is_connected(_on_showcase_cycled):
		starter_cycled.connect(_on_showcase_cycled)
	_on_showcase_cycled(get_selected_species_id())


func _attach_orb_spotlight_strip() -> void:
	_spotlight_strip = _OrbSpotlightStrip.new()
	_spotlight_strip.name = "StarterOrbSpotlightBar"
	_spotlight_strip.owner_ui = self
	_spotlight_strip.custom_minimum_size = Vector2(212.0, 34.0)
	_spotlight_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spotlight_strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spotlight_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	if is_instance_valid(_ball_tray_host):
		_ball_tray_host.add_child(_spotlight_strip)
	else:
		_spotlight_strip.position = Vector2(150.0, 158.0)
		_spotlight_strip.size = Vector2(212.0, 34.0)
		add_child(_spotlight_strip)


func _on_showcase_cycled(species_id: String) -> void:
	var idx := _find_species_index(species_id)
	if is_instance_valid(_spotlight_strip):
		_spotlight_strip.active_index = idx
		_spotlight_strip.queue_redraw()
	spotlight_changed.emit(species_id, idx)


func cancel_selection() -> void:
	cancelled.emit()
	queue_free()


static func get_rival_counter_starter(player_species_id: String) -> String:
	match player_species_id.strip_edges().to_lower():
		"kindlony":
			return "finnyx"
		"finnyx":
			return "cycylo"
		"cycylo":
			return "kindlony"
		_:
			return "finnyx"


static func claim_starter_for_player(
	species_id: String,
	follower_node: Node = null,
	auto_save: bool = false
) -> Dictionary:
	var clean_sp := species_id.strip_edges().to_lower()
	if not STARTER_SIGNATURES.has(clean_sp):
		clean_sp = "kindlony"
	var starter: Dictionary = GameState.select_starter(clean_sp, false)
	var rival_sp: String = get_rival_counter_starter(clean_sp)
	GameState.rival_starter_id = rival_sp
	GameState.set_flag(StoryFlags.STARTER_CHOSEN, true, false)
	GameState.set_flag("rival_vex_starter", rival_sp, false)
	GameState.mark_species_seen(clean_sp, false, false)
	GameState.mark_species_caught(clean_sp, false, false)

	var follow_enabled: bool = TrainerSettings.follow_partner_enabled if TrainerSettings != null else true
	if is_instance_valid(follower_node):
		if follower_node.has_method("sync_with_lead_party_member"):
			follower_node.call("sync_with_lead_party_member")
		if follower_node is CanvasItem:
			(follower_node as CanvasItem).visible = follow_enabled

	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"player_starter": clean_sp,
		"rival_starter": rival_sp,
		"level": int(starter.get("level", 5)),
		"follower_active": follow_enabled,
		"flag_set": bool(GameState.get_flag(StoryFlags.STARTER_CHOSEN, false)),
		"starter": starter,
	}


class _OrbSpotlightStrip extends Control:
	var owner_ui: StarterShowcaseUI = null
	var active_index: int = 0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(owner_ui):
				var third := size.x / 3.0
				var clicked_idx := clampi(int(mb.position.x / maxf(1.0, third)), 0, 2)
				owner_ui.select_species_by_index(clicked_idx)

	func _draw() -> void:
		# Recessed Carved-Basalt Stone Selector Tray with 3 Spaced Canonical Poké Ball Slots
		# and clean vertical padding above each full starter name (ZERO ring-on-text clipping!)
		var tray_sb := StyleBoxFlat.new()
		tray_sb.bg_color = Color(0.052, 0.058, 0.084, 0.96)
		tray_sb.border_color = Color("#9B7A3E")
		tray_sb.border_width_left = 1
		tray_sb.border_width_right = 1
		tray_sb.border_width_top = 1
		tray_sb.border_width_bottom = 2
		tray_sb.set_corner_radius_all(4)
		tray_sb.anti_aliasing = false
		tray_sb.draw(get_canvas_item(), Rect2(0.0, 0.0, size.x, size.y))
		draw_line(Vector2(3.0, 1.2), Vector2(size.x - 3.0, 1.2), Color(0.0, 0.0, 0.0, 0.55), 1.0)

		var fnt := BattleHUD.get_display_font()
		var ids: Array[String] = ["kindlony", "finnyx", "cycylo"]
		var slot_w := (size.x - 10.0) / 3.0
		var ball_y := 11.0
		var lbl_y := size.y - 6.0

		for i in range(3):
			var sp_id := ids[i]
			var meta: Dictionary = StarterShowcaseUI.STARTER_SIGNATURES[sp_id] as Dictionary
			var col: Color = meta["orb_color"] as Color
			var sx := 5.0 + float(i) * slot_w
			var cx := sx + slot_w * 0.5
			var is_sel := (i == active_index)
			var pulse := 0.85 + 0.15 * sin(_t * 5.2)

			# Recessed individual stone pad for each starter Poké Ball
			var slot_rect := Rect2(sx + 2.0, 2.5, slot_w - 4.0, size.y - 5.5)
			var slot_sb := StyleBoxFlat.new()
			slot_sb.bg_color = Color(0.11, 0.10, 0.09, 0.94).lerp(col.darkened(0.68), 0.35) if is_sel else Color(0.072, 0.078, 0.106, 0.86)
			slot_sb.border_color = Color("#F0BE52") if is_sel else Color(0.34, 0.30, 0.24, 0.55)
			slot_sb.set_border_width_all(1)
			slot_sb.set_corner_radius_all(3)
			slot_sb.anti_aliasing = false
			slot_sb.draw(get_canvas_item(), slot_rect)

			# Soft elemental under-glow beneath the canonical Poké Ball (NEVER overlapping text below!)
			if is_sel:
				var glow_pts := PackedVector2Array()
				for k in range(20):
					var a := float(k) * TAU / 20.0
					glow_pts.append(Vector2(cx + cos(a) * 10.5 * pulse, ball_y + 4.8 + sin(a) * 2.8 * pulse))
				draw_colored_polygon(glow_pts, Color(col.r, col.g, col.b, 0.42))
				draw_circle(Vector2(cx, ball_y), 8.2 * pulse, Color(1.0, 0.86, 0.36, 0.18))
			else:
				var sh_pts := PackedVector2Array()
				for k in range(16):
					var a := float(k) * TAU / 16.0
					sh_pts.append(Vector2(cx + cos(a) * 7.5, ball_y + 4.8 + sin(a) * 2.0))
				draw_colored_polygon(sh_pts, Color(0.02, 0.02, 0.04, 0.52))

			# Crisp 16x16 canonical pixel-art Poké Ball sprite (13px selected, 11px unselected)
			var b_tex := CaptureSequence.get_canonical_ball_texture("amber_orb", false, is_sel)
			var b_sz := 13.0 if is_sel else 11.0
			var bob := -1.0 * absf(sin(_t * 4.5)) if is_sel else 0.0
			draw_texture_rect(b_tex, Rect2(cx - b_sz * 0.5, ball_y - b_sz * 0.5 + bob, b_sz, b_sz), false, Color.WHITE)

			# Full starter name cleanly centered below the ball with generous clearance
			if fnt != null:
				var nm := sp_id.to_upper()
				draw_string(fnt, Vector2(sx + 2.0, lbl_y), nm, HORIZONTAL_ALIGNMENT_CENTER, slot_w - 4.0, 5, Color("#FFE89C") if is_sel else Color("#A89E8E"))
