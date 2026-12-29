class_name DinoCardTablePopup
extends CanvasLayer

## Classic Pokémon Game Corner Tabletop Card Game: DINO 21 & HIGH-LOW DOUBLE-UP
## (res://ui/minigames/dino_card_table_popup.gd).
## Features:
##  - Crisp custom pixel-art dinosaur playing cards (4 prehistoric suits: Amber ◆, Claw ♥, Obsidian ♠, Fern ♣).
##  - Adjustable wagers: 5 / 15 / 30 / 50 Tokens from GameState.game_tokens.
##  - Full Blackjack ("DINO 21") gameplay: DEAL, HIT, STAND, DOUBLE DOWN, Natural 21 (2.5x payout!), Push refund.
##  - Classic Pokémon Game Corner High-Low Double-Up bonus round after any win (guess HIGHER or LOWER to 2x your pot, or COLLECT!).
##  - Carved-bronze Paleo-Tech UI matching AmberFlipPopup & ConduitSlotsPopup, with keyboard + mouse + gamepad support.

signal round_started(bet: int)
signal round_resolved(outcome: String, net_payout: int)
signal closed

const COLOR_OBSIDIAN: Color = Color("#16181F")
const COLOR_FELT: Color = Color("#133A28")
const COLOR_FELT_EDGE: Color = Color("#1D553B")
const COLOR_AMBER: Color = Color("#F4A236")
const COLOR_GOLD: Color = Color("#FFD468")
const COLOR_CYAN: Color = Color("#5CE6FF")
const COLOR_RED: Color = Color("#EE4E4E")
const COLOR_EMERALD: Color = Color("#5AE68A")
const COLOR_CREAM: Color = Color("#F7EFE0")

const BET_TIERS: Array[int] = [5, 15, 30, 50]
const SUIT_GLYPHS: Array[String] = ["♦", "♥", "♠", "♣"]
const SUIT_NAMES: Array[String] = ["AMBER", "CLAW", "BASALT", "FERN"]
const RANK_LABELS: Array[String] = ["", "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

@export var pixel_font: Font

var current_bet: int = 15
var phase: String = "betting" # betting | player_turn | dealer_turn | double_up | result
var deck: Array[Dictionary] = []
var player_hand: Array[Dictionary] = []
var dealer_hand: Array[Dictionary] = []
var pending_pot: int = 0
var hl_current_card: Dictionary = {}
var hl_streak: int = 0
var _rng := RandomNumberGenerator.new()

var _root: Control = null
var _tokens_lbl: Label = null
var _bet_lbl: Label = null
var _status_lbl: Label = null
var _dealer_score_lbl: Label = null
var _player_score_lbl: Label = null
var _table_canvas: _DinoCardTableView = null
var _bet_buttons: Array[Button] = []
var _btn_deal: Button = null
var _btn_hit: Button = null
var _btn_stand: Button = null
var _btn_double: Button = null
var _btn_higher: Button = null
var _btn_lower: Button = null
var _btn_collect: Button = null
var _btn_close: Button = null


func _init(font: Font = null) -> void:
	pixel_font = font
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_rng.randomize()
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	if GameState != null and not GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.connect(_on_tokens_changed)
	_refresh_ui()
	if is_instance_valid(_btn_deal):
		_btn_deal.grab_focus()


func _exit_tree() -> void:
	if GameState != null and GameState.tokens_changed.is_connected(_on_tokens_changed):
		GameState.tokens_changed.disconnect(_on_tokens_changed)


func _on_tokens_changed(_new_total: int) -> void:
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_popup()


func _close_popup() -> void:
	# If player leaves during Double-Up bonus, safely bank pending winnings!
	if phase == "double_up" and pending_pot > 0 and GameState != null:
		GameState.add_tokens(pending_pot, true)
		pending_pot = 0
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.0, "SFX_UI")
	closed.emit()
	queue_free()


func _new_shuffled_deck() -> void:
	deck.clear()
	for s in range(4):
		for r in range(1, 14):
			deck.append({ "suit": s, "rank": r })
	for i in range(deck.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := deck[i]
		deck[i] = deck[j]
		deck[j] = tmp


func _draw_card() -> Dictionary:
	if deck.is_empty():
		_new_shuffled_deck()
	return deck.pop_back() as Dictionary


static func _hand_value(hand: Array[Dictionary]) -> int:
	var total := 0
	var aces := 0
	for c in hand:
		var r: int = int(c.get("rank", 1))
		if r == 1:
			total += 11
			aces += 1
		elif r >= 10:
			total += 10
		else:
			total += r
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total


func _set_bet(amount: int) -> void:
	if phase != "betting" and phase != "result":
		return
	current_bet = amount
	if AudioManager != null:
		AudioManager.play_sfx("ui_move", 0.0, -4.0, "SFX_UI")
	_refresh_ui()


func _start_deal() -> void:
	if GameState == null:
		return
	if GameState.game_tokens < current_bet:
		_status_lbl.text = "Need %d Tokens! Visit the NW Token Desk." % current_bet
		_status_lbl.add_theme_color_override("font_color", COLOR_RED)
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0, "SFX_UI")
		return
	GameState.spend_tokens(current_bet, false)
	_new_shuffled_deck()
	player_hand = [_draw_card(), _draw_card()]
	dealer_hand = [_draw_card(), _draw_card()]
	pending_pot = 0
	hl_streak = 0
	phase = "player_turn"
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.04, -3.0, "SFX_UI")
	round_started.emit(current_bet)

	var pv := _hand_value(player_hand)
	var dv := _hand_value(dealer_hand)
	if pv == 21:
		if dv == 21:
			_finish_hand("push", current_bet, "PUSH! Both drew Natural 21 — Bet refunded.")
		else:
			var nat_win := int(round(float(current_bet) * 2.5))
			_enter_double_up_or_win(nat_win, "NATURAL DINO 21! +%d Tokens — Double-Up or Collect?" % nat_win)
		return
	_status_lbl.text = "Your hand: %d. HIT, STAND, or DOUBLE DOWN!" % pv
	_status_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	_refresh_ui()
	if is_instance_valid(_btn_hit):
		_btn_hit.grab_focus()


func _on_hit() -> void:
	if phase != "player_turn":
		return
	player_hand.append(_draw_card())
	if AudioManager != null:
		AudioManager.play_sfx("ui_move", 0.08, -2.0, "SFX_UI")
	var pv := _hand_value(player_hand)
	if pv > 21:
		_finish_hand("bust", 0, "BUST (%d)! Dealer takes the pot." % pv)
	elif pv == 21:
		_on_stand()
	else:
		_status_lbl.text = "Drew a card! Total: %d — HIT or STAND?" % pv
		_refresh_ui()


func _on_double_down() -> void:
	if phase != "player_turn" or player_hand.size() != 2 or GameState == null:
		return
	if GameState.game_tokens < current_bet:
		_status_lbl.text = "Not enough Tokens to Double Down!"
		_status_lbl.add_theme_color_override("font_color", COLOR_RED)
		return
	GameState.spend_tokens(current_bet, false)
	current_bet *= 2
	player_hand.append(_draw_card())
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.08, -2.0, "SFX_UI")
	var pv := _hand_value(player_hand)
	if pv > 21:
		var orig_bet := current_bet / 2
		current_bet = orig_bet
		_finish_hand("bust", 0, "DOUBLE DOWN BUST (%d)!" % pv)
		return
	_resolve_dealer_turn(true)


func _on_stand() -> void:
	if phase != "player_turn":
		return
	_resolve_dealer_turn(false)


func _resolve_dealer_turn(was_doubled: bool) -> void:
	phase = "dealer_turn"
	while _hand_value(dealer_hand) < 17:
		dealer_hand.append(_draw_card())
	var pv := _hand_value(player_hand)
	var dv := _hand_value(dealer_hand)
	var active_stake := current_bet
	if was_doubled:
		current_bet = maxi(5, current_bet / 2)
	if dv > 21:
		_enter_double_up_or_win(active_stake * 2, "DEALER BUSTS (%d)! Won %d Tokens — High-Low 2x or Collect?" % [dv, active_stake * 2])
	elif pv > dv:
		_enter_double_up_or_win(active_stake * 2, "YOU WIN %d vs %d! Pot %d — High-Low 2x or Collect?" % [pv, dv, active_stake * 2])
	elif pv == dv:
		_finish_hand("push", active_stake, "PUSH (%d vs %d)! Your %d Tokens returned." % [pv, dv, active_stake])
	else:
		_finish_hand("lose", 0, "Dealer wins (%d vs %d). Deal again!" % [dv, pv])


func _enter_double_up_or_win(pot: int, msg: String) -> void:
	pending_pot = pot
	hl_current_card = _draw_card()
	phase = "double_up"
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.12, -1.0, "SFX_UI")
	_refresh_ui()
	if is_instance_valid(_btn_collect):
		_btn_collect.grab_focus()


func _on_high_low_guess(guess_higher: bool) -> void:
	if phase != "double_up" or pending_pot <= 0:
		return
	var prev_rank: int = int(hl_current_card.get("rank", 7))
	var prev_val: int = 14 if prev_rank == 1 else prev_rank
	var next_card := _draw_card()
	var next_rank: int = int(next_card.get("rank", 7))
	var next_val: int = 14 if next_rank == 1 else next_rank
	hl_current_card = next_card

	if next_val == prev_val:
		_status_lbl.text = "TIE CARD (%s)! Pot stays %d — Guess again or COLLECT!" % [RANK_LABELS[next_rank], pending_pot]
		_status_lbl.add_theme_color_override("font_color", COLOR_CYAN)
		_refresh_ui()
		return
	var won := (next_val > prev_val) if guess_higher else (next_val < prev_val)
	if won:
		pending_pot *= 2
		hl_streak += 1
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		if hl_streak >= 3:
			_on_collect_pot()
			return
		_status_lbl.text = "NICE CALL (%s)! Pot DOUBLED to %d! Risk again or COLLECT?" % [RANK_LABELS[next_rank], pending_pot]
		_status_lbl.add_theme_color_override("font_color", COLOR_EMERALD)
		_refresh_ui()
	else:
		pending_pot = 0
		_finish_hand("double_up_bust", 0, "OOOH! Drew %s — High-Low busted!" % RANK_LABELS[next_rank])


func _on_collect_pot() -> void:
	if phase != "double_up":
		return
	var payout := pending_pot
	pending_pot = 0
	_finish_hand("win", payout, "COLLECTED +%d TOKENS! Ready for the next hand." % payout)


func _finish_hand(outcome: String, payout: int, msg: String) -> void:
	phase = "result"
	if payout > 0 and GameState != null:
		GameState.add_tokens(payout, true)
	if AudioManager != null:
		if outcome == "win":
			AudioManager.play_jingle("item_get")
		elif outcome == "push":
			AudioManager.play_sfx("ui_confirm", 0.0, -3.0, "SFX_UI")
		else:
			AudioManager.play_sfx("ui_cancel", -0.1, -2.0, "SFX_UI")
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", COLOR_EMERALD if outcome == "win" else (COLOR_CYAN if outcome == "push" else COLOR_RED))
	round_resolved.emit(outcome, payout)
	_refresh_ui()
	if is_instance_valid(_btn_deal):
		_btn_deal.grab_focus()


func _refresh_ui() -> void:
	var tok := GameState.game_tokens if GameState != null else 0
	if is_instance_valid(_tokens_lbl):
		_tokens_lbl.text = "◆ TOKENS: %d" % tok
	if is_instance_valid(_bet_lbl):
		_bet_lbl.text = "BET: %d" % current_bet if phase != "double_up" else "POT: %d" % pending_pot
	var hide_dealer_hole := (phase == "player_turn")
	if is_instance_valid(_dealer_score_lbl):
		if phase == "double_up":
			var r_lbl: String = RANK_LABELS[int(hl_current_card.get("rank", 1))]
			_dealer_score_lbl.text = "HIGH-LOW CARD: %s (ACE HIGH)" % r_lbl
		elif dealer_hand.is_empty():
			_dealer_score_lbl.text = "DEALER: --"
		elif hide_dealer_hole:
			var vis_val := _hand_value([dealer_hand[0]])
			_dealer_score_lbl.text = "DEALER: %d + ?" % vis_val
		else:
			_dealer_score_lbl.text = "DEALER: %d" % _hand_value(dealer_hand)
	if is_instance_valid(_player_score_lbl):
		if phase == "double_up":
			_player_score_lbl.text = "STREAK: %d / 3  ·  POT: %d ◆" % [hl_streak, pending_pot]
		elif player_hand.is_empty():
			_player_score_lbl.text = "YOUR HAND: --"
		else:
			_player_score_lbl.text = "YOUR HAND: %d" % _hand_value(player_hand)

	var can_bet := (phase == "betting" or phase == "result")
	for b in _bet_buttons:
		b.disabled = not can_bet
		var amt: int = int(b.get_meta("bet_amt", 15))
		b.modulate = COLOR_GOLD if amt == current_bet else Color(0.84, 0.84, 0.88)
	if is_instance_valid(_btn_deal):
		_btn_deal.visible = can_bet
		_btn_deal.disabled = not can_bet
	if is_instance_valid(_btn_hit):
		_btn_hit.visible = (phase == "player_turn")
	if is_instance_valid(_btn_stand):
		_btn_stand.visible = (phase == "player_turn")
	if is_instance_valid(_btn_double):
		_btn_double.visible = (phase == "player_turn")
		_btn_double.disabled = (player_hand.size() != 2 or tok < current_bet)
	if is_instance_valid(_btn_higher):
		_btn_higher.visible = (phase == "double_up")
	if is_instance_valid(_btn_lower):
		_btn_lower.visible = (phase == "double_up")
	if is_instance_valid(_btn_collect):
		_btn_collect.visible = (phase == "double_up")
	if is_instance_valid(_table_canvas):
		_table_canvas.sync_state(phase, dealer_hand, player_hand, hide_dealer_hole, hl_current_card)


func _make_btn(text: String, accent: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.custom_minimum_size = Vector2(54.0, 18.0)
	var is_danger := (accent == COLOR_RED)
	var is_primary := (accent == COLOR_EMERALD or accent == COLOR_GOLD)
	var f := MesozoicUIStyle.get_pixel_font(pixel_font)
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 6)
	if is_danger:
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0))
	elif is_primary:
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0))
	else:
		b.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 3.0, 7.0, 3.0))
		b.add_theme_stylebox_override("disabled", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0))
	b.add_theme_color_override("font_color", COLOR_CREAM)
	b.add_theme_color_override("font_hover_color", COLOR_GOLD)
	b.add_theme_color_override("font_focus_color", COLOR_GOLD)
	b.add_theme_color_override("font_disabled_color", Color("#7C7362"))
	return b


func _build_ui() -> void:
	_root = Control.new()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.72)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -156.0
	panel.offset_right = 156.0
	panel.offset_top = -102.0
	panel.offset_bottom = 102.0
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	_root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var title := Label.new()
	title.text = "♠ DINO 21 CARD TABLE ♥"
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", COLOR_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if pixel_font != null:
		title.add_theme_font_override("font", pixel_font)
	hdr.add_child(title)

	_tokens_lbl = Label.new()
	_tokens_lbl.add_theme_font_size_override("font_size", 6)
	_tokens_lbl.add_theme_color_override("font_color", COLOR_AMBER)
	if pixel_font != null:
		_tokens_lbl.add_theme_font_override("font", pixel_font)
	hdr.add_child(_tokens_lbl)

	_bet_lbl = Label.new()
	_bet_lbl.add_theme_font_size_override("font_size", 6)
	_bet_lbl.add_theme_color_override("font_color", COLOR_CYAN)
	if pixel_font != null:
		_bet_lbl.add_theme_font_override("font", pixel_font)
	hdr.add_child(_bet_lbl)

	# Score readout row
	var scores := HBoxContainer.new()
	scores.add_theme_constant_override("separation", 8)
	vb.add_child(scores)

	_dealer_score_lbl = Label.new()
	_dealer_score_lbl.add_theme_font_size_override("font_size", 6)
	_dealer_score_lbl.add_theme_color_override("font_color", Color("#D8E6DC"))
	_dealer_score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if pixel_font != null:
		_dealer_score_lbl.add_theme_font_override("font", pixel_font)
	scores.add_child(_dealer_score_lbl)

	_player_score_lbl = Label.new()
	_player_score_lbl.add_theme_font_size_override("font_size", 6)
	_player_score_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	if pixel_font != null:
		_player_score_lbl.add_theme_font_override("font", pixel_font)
	scores.add_child(_player_score_lbl)

	# Emerald Felt Table Card Viewport
	_table_canvas = _DinoCardTableView.new()
	_table_canvas.pixel_font = pixel_font
	_table_canvas.custom_minimum_size = Vector2(288.0, 108.0)
	_table_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_table_canvas)

	# Status line
	_status_lbl = Label.new()
	_status_lbl.text = "Pick a Token wager and press DEAL! Beat 21, then Double-Up!"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 5)
	_status_lbl.add_theme_color_override("font_color", COLOR_CREAM)
	if pixel_font != null:
		_status_lbl.add_theme_font_override("font", pixel_font)
	vb.add_child(_status_lbl)

	# Wager Row
	var bet_row := HBoxContainer.new()
	bet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bet_row.add_theme_constant_override("separation", 4)
	vb.add_child(bet_row)
	for amt in BET_TIERS:
		var bb := _make_btn("%d ◆" % amt, COLOR_AMBER)
		bb.custom_minimum_size = Vector2(36.0, 15.0)
		bb.set_meta("bet_amt", amt)
		bb.pressed.connect(_set_bet.bind(amt))
		bet_row.add_child(bb)
		_bet_buttons.append(bb)

	# Action Row
	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 5)
	vb.add_child(act_row)

	_btn_deal = _make_btn("DEAL", COLOR_EMERALD)
	_btn_deal.pressed.connect(_start_deal)
	act_row.add_child(_btn_deal)

	_btn_hit = _make_btn("HIT", COLOR_CYAN)
	_btn_hit.pressed.connect(_on_hit)
	act_row.add_child(_btn_hit)

	_btn_stand = _make_btn("STAND", COLOR_GOLD)
	_btn_stand.pressed.connect(_on_stand)
	act_row.add_child(_btn_stand)

	_btn_double = _make_btn("2X DOWN", COLOR_AMBER)
	_btn_double.pressed.connect(_on_double_down)
	act_row.add_child(_btn_double)

	_btn_higher = _make_btn("▲ HIGHER", COLOR_EMERALD)
	_btn_higher.pressed.connect(_on_high_low_guess.bind(true))
	act_row.add_child(_btn_higher)

	_btn_lower = _make_btn("▼ LOWER", COLOR_RED)
	_btn_lower.pressed.connect(_on_high_low_guess.bind(false))
	act_row.add_child(_btn_lower)

	_btn_collect = _make_btn("COLLECT", COLOR_GOLD)
	_btn_collect.pressed.connect(_on_collect_pot)
	act_row.add_child(_btn_collect)

	_btn_close = _make_btn("EXIT [ESC]", COLOR_RED)
	_btn_close.pressed.connect(_close_popup)
	act_row.add_child(_btn_close)


class _DinoCardTableView extends Control:
	var pixel_font: Font = null
	var _phase: String = "betting"
	var _dealer: Array[Dictionary] = []
	var _player: Array[Dictionary] = []
	var _hide_hole: bool = false
	var _hl_card: Dictionary = {}

	func sync_state(p: String, d: Array[Dictionary], pl: Array[Dictionary], hide_h: bool, hl: Dictionary) -> void:
		_phase = p
		_dealer = d.duplicate(true)
		_player = pl.duplicate(true)
		_hide_hole = hide_h
		_hl_card = hl.duplicate(true)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Deep woven casino-emerald felt backing with subtle recessed rail & diagonal pixel weave
		draw_rect(r, Color("#0E2D1F"), true)
		var inner := r.grow(-3.0)
		draw_rect(inner, Color("#133D29"), true)
		# Subtle woven felt diagonal grain + soft center spotlight
		var step := 6
		var gx := 4
		while gx < int(size.x) - 4:
			draw_line(Vector2(float(gx), 4.0), Vector2(float(gx), size.y - 4.0), Color(1.0, 1.0, 1.0, 0.025), 1.0)
			gx += step
		var gy := 4
		while gy < int(size.y) - 4:
			draw_line(Vector2(4.0, float(gy)), Vector2(size.x - 4.0, float(gy)), Color(0.0, 0.0, 0.0, 0.055), 1.0)
			gy += step
		draw_rect(Rect2(inner.position + Vector2(18.0, 10.0), inner.size - Vector2(36.0, 20.0)), Color(0.18, 0.56, 0.36, 0.14), true)
		# Gilded inner trim + brass corner filigree brackets
		draw_rect(inner, Color("#246245"), false, 1.5)
		var trim := r.grow(-6.0)
		draw_rect(trim, Color(0.88, 0.72, 0.34, 0.45), false, 1.0)
		for cp in [
			trim.position,
			Vector2(trim.end.x - 4.0, trim.position.y),
			Vector2(trim.position.x, trim.end.y - 4.0),
			trim.end - Vector2(4.0, 4.0),
		]:
			draw_rect(Rect2(cp, Vector2(4.0, 4.0)), Color(0.92, 0.74, 0.34, 0.50), false, 1.0)

		# Subtle gilded tabletop motto stamped across felt center
		if pixel_font != null and _phase != "double_up":
			var motto := "DINO 21  •  NATURAL PAYS 2.5x  •  DOUBLE-UP 2x"
			draw_string(pixel_font, Vector2(0.0, size.y * 0.5 + 2.0), motto, HORIZONTAL_ALIGNMENT_CENTER, size.x, 4, Color(0.94, 0.80, 0.42, 0.26))

		if _phase == "double_up" and not _hl_card.is_empty():
			_draw_card(Vector2(size.x * 0.5 - 45.0, size.y * 0.5 - 26.0), _hl_card, false, true)
			_draw_card(Vector2(size.x * 0.5 + 9.0, size.y * 0.5 - 26.0), {}, true, true)
			if pixel_font != null:
				draw_string(pixel_font, Vector2(size.x * 0.5 - 10.0, size.y * 0.5 + 3.0), "VS", HORIZONTAL_ALIGNMENT_CENTER, 20.0, 6, Color("#FFD468"))
			return

		if _dealer.is_empty() and _player.is_empty():
			# Decorative fanned deck in center when idle
			for fi in range(3):
				_draw_card(Vector2(size.x * 0.5 - 28.0 + float(fi) * 14.0, size.y * 0.5 - 22.0 + float(absi(fi - 1)) * 2.0), {}, true, false)
			return

		var d_step := 33.0
		var d_start_x := size.x * 0.5 - (float(_dealer.size() - 1) * d_step + 30.0) * 0.5
		for i in range(_dealer.size()):
			var face_down := (_hide_hole and i == 1)
			_draw_card(Vector2(d_start_x + float(i) * d_step, 7.0), _dealer[i], face_down, false)

		var p_step := 33.0
		var p_start_x := size.x * 0.5 - (float(_player.size() - 1) * p_step + 30.0) * 0.5
		for j in range(_player.size()):
			_draw_card(Vector2(p_start_x + float(j) * p_step, size.y - 49.0), _player[j], false, false)

	func _draw_card(pos: Vector2, card: Dictionary, face_down: bool, big: bool) -> void:
		var cw := 36.0 if big else 30.0
		var ch := 52.0 if big else 42.0
		var rc := Rect2(pos, Vector2(cw, ch))
		var center := pos + Vector2(cw * 0.5, ch * 0.5)
		# Crisp cast drop shadow onto felt
		draw_rect(Rect2(pos + Vector2(2.0, 2.0), Vector2(cw, ch)), Color(0.0, 0.0, 0.0, 0.48), true)
		if face_down:
			# Ornate Paleo-Tech Crimson & Gold Card Back with filigree lattice & amber ammonite seal
			draw_rect(rc, Color("#F6ECCE"), true)
			draw_rect(rc, Color("#24150E"), false, 1.0)
			var inner := rc.grow(-2.0)
			draw_rect(inner, Color("#7A1F1D"), true)
			draw_rect(inner, Color("#D89B3C"), false, 1.0)
			var fil := rc.grow(-4.0)
			draw_rect(fil, Color("#5A1414"), true)
			draw_rect(fil, Color("#F2C258"), false, 1.0)
			# Subtle diamond filigree cross lines
			draw_line(Vector2(center.x, fil.position.y + 1.0), Vector2(fil.end.x - 1.0, center.y), Color(0.95, 0.74, 0.30, 0.35), 1.0)
			draw_line(Vector2(fil.end.x - 1.0, center.y), Vector2(center.x, fil.end.y - 1.0), Color(0.95, 0.74, 0.30, 0.35), 1.0)
			draw_line(Vector2(center.x, fil.end.y - 1.0), Vector2(fil.position.x + 1.0, center.y), Color(0.95, 0.74, 0.30, 0.35), 1.0)
			draw_line(Vector2(fil.position.x + 1.0, center.y), Vector2(center.x, fil.position.y + 1.0), Color(0.95, 0.74, 0.30, 0.35), 1.0)
			# 4 gold corner pips
			for cp in [
				fil.position + Vector2(2.0, 2.0),
				Vector2(fil.end.x - 3.0, fil.position.y + 2.0),
				Vector2(fil.position.x + 2.0, fil.end.y - 3.0),
				fil.end - Vector2(3.0, 3.0),
			]:
				draw_rect(Rect2(cp, Vector2(1.5, 1.5)), Color("#FFE088"), true)
			# Centered amber fossil medallion
			var rad := 7.0 if big else 5.5
			draw_circle(center, rad + 1.0, Color("#2E140B"))
			draw_circle(center, rad, Color("#E89B2E"))
			draw_arc(center, rad, 0.0, TAU, 16, Color("#FFE48F"), 1.0)
			draw_arc(center + Vector2(0.5, 0.0), rad * 0.55, 0.2, PI * 1.65, 12, Color("#6E3208"), 1.2)
			draw_circle(center - Vector2(1.5, 1.5), 1.2, Color("#FFF7D0"))
			return

		# Crisp Vintage Ivory Playing Card Face
		draw_rect(rc, Color("#FAF4E6"), true)
		# Subtle bottom-right parchment shading strip for tactile card thickness
		draw_rect(Rect2(pos.x + 1.0, pos.y + ch - 3.0, cw - 2.0, 2.0), Color("#E5D8BD"), true)
		draw_rect(Rect2(pos.x + cw - 2.0, pos.y + 1.0, 1.0, ch - 2.0), Color("#E5D8BD"), true)
		draw_rect(rc, Color("#2A1D16"), false, 1.2)
		var suit: int = int(card.get("suit", 0))
		var rank: int = int(card.get("rank", 1))
		var is_red := (suit == 0 or suit == 1)
		var col := Color("#C92A2A") if is_red else Color("#1A2438")
		var rtxt := RANK_LABELS[clampi(rank, 1, 13)]
		var stxt := SUIT_GLYPHS[clampi(suit, 0, 3)]
		var is_royal := (rank == 1 or rank >= 11)
		if is_royal:
			# Ornate gilded inner court frame inset cleanly clear of corner rank/suit indices!
			var court_rc := Rect2(pos.x + 8.0, pos.y + 8.0, cw - 16.0, ch - 16.0)
			draw_rect(court_rc, Color(0.95, 0.85, 0.58, 0.28), true)
			draw_rect(court_rc, Color("#D69E3A"), false, 1.0)
		if pixel_font != null:
			# Top-left rank + mini suit pip
			draw_string(pixel_font, pos + Vector2(3.0, 9.0), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, col)
			draw_string(pixel_font, pos + Vector2(3.0, 15.0), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, col)
			# Center hero suit emblem
			draw_string(pixel_font, Vector2(pos.x, center.y + (5.0 if big else 4.0)), stxt, HORIZONTAL_ALIGNMENT_CENTER, cw, 11 if big else 9, col)
			# Bottom-right rank properly right-aligned inside card (even for "10"!)
			draw_string(pixel_font, Vector2(pos.x, pos.y + ch - 3.5), rtxt, HORIZONTAL_ALIGNMENT_RIGHT, cw - 3.0, 5, col)
