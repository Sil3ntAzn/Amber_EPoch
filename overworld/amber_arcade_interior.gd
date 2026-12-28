class_name AmberArcadeInterior
extends BuildingInterior

## The Amber Arcade — Gen 5 Paleo-Tech Game Corner Interior (res://overworld/amber_arcade_interior.gd).
## Designed to drop cleanly into Obsidian Spire City (Act 1) or Amberlink Hub (Act 2).
## Extends BuildingInterior with:
##  - Procedural glowing neon amber (#FFB020) & cyan (#00E5FF) floor conduit strips
##  - Interactable Token Exchange Desk NPC -> ArcadeTokenDeskPopup
##  - Interactable Prize Exchange Counter NPC -> ArcadePrizePopup
##  - 6 Interactable Paleo-Tech Arcade Cabinets:
##      1. amber_flip       -> AmberFlipPopup
##      2. conduit_slots    -> ConduitSlotsPopup
##      3. amber_rush       -> AmberRushPopup
##      4. thermal_wave     -> ThermalWavePopup
##      5. conduit_spinner  -> ConduitSpinnerPopup
##      6. amber_fabricator -> AmberFabricatorPopup
##  - Plays AudioManager.play_bgm("bgm_amber_arcade") on entry and shows live Token Case HUD.

signal station_opened(station_id: String, popup: CanvasLayer)
signal station_closed(station_id: String)

const CABINET_SPECS: Array[Dictionary] = [
	{ "id": "conduit_slots",    "label": "777 SLOTS",     "pos": Vector2(-118.0, -28.0), "accent": Color(1.0, 0.690, 0.125), "sub": "FEVER 777" },
	{ "id": "amber_rush",       "label": "AMBER RUSH",    "pos": Vector2(-118.0, 48.0),  "accent": Color(1.0, 0.42, 0.24),   "sub": "ORB ARENA" },
	{ "id": "thermal_wave",     "label": "WAVE RUSH",     "pos": Vector2(-74.0, 48.0),   "accent": Color(0.18, 0.90, 1.0),   "sub": "SKIM SURF" },
	{ "id": "amber_flip",       "label": "AMBER FLIP",    "pos": Vector2(18.0, -28.0),   "accent": Color(1.0, 0.72, 0.22),   "sub": "VOLTORB 5x5" },
	{ "id": "dino_cards",       "label": "DINO 21 CARDS", "pos": Vector2(98.0, -24.0),   "accent": Color(0.32, 0.94, 0.56),  "sub": "CARD TABLE" },
	{ "id": "conduit_spinner",  "label": "ROULETTE",      "pos": Vector2(18.0, 48.0),    "accent": Color(0.32, 0.96, 0.60),  "sub": "LUCKY SPIN" },
	{ "id": "amber_fabricator", "label": "FABRICATOR",    "pos": Vector2(102.0, 50.0),   "accent": Color(0.92, 0.56, 1.0),   "sub": "LOOT PRINT" },
]

@export var arcade_bgm_id: String = "bgm_amber_arcade"

var token_desk_npc: _ArcadeCounterNPC = null
var prize_desk_npc: _ArcadeCounterNPC = null
var arcade_patrons: Array[Node] = []
var arcade_mascot: AmbientTownCreature = null
var cabinets: Dictionary = {} # cabinet_id -> _ArcadeCabinetProp
var active_popup: CanvasLayer = null
var active_station_id: String = ""

var _neon_floor: _ArcadeNeonFloor = null
var _hud_layer: CanvasLayer = null
var _hud_tokens_lbl: Label = null
var _hud_credits_lbl: Label = null
var _locked_player: OverworldPlayer = null


func _ready() -> void:
	interior_preset = "custom"
	hd2d_room_kind_override = "amber_arcade"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(360.0, 232.0)
	if accent_color.a <= 0.01:
		accent_color = Color(1.0, 0.690, 0.125, 1.0)
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(0.0, 0.898, 1.0, 1.0)
	override_follower_policy = true
	allow_follower = true
	_title_text = "THE AMBER ARCADE"

	super._ready()
	if is_instance_valid(_neon_floor):
		_neon_floor.visible = false
	_build_arcade_hud()
	if GameState != null:
		if not GameState.tokens_changed.is_connected(_on_arcade_economy_changed):
			GameState.tokens_changed.connect(_on_arcade_economy_changed)
		if not GameState.wallet_changed.is_connected(_on_arcade_economy_changed):
			GameState.wallet_changed.connect(_on_arcade_economy_changed)
	_refresh_arcade_hud()

	if AudioManager != null:
		AudioManager.bookmark_overworld_bgm()
		AudioManager.play_bgm(arcade_bgm_id, 0.55, false)


func _exit_tree() -> void:
	if GameState != null:
		if GameState.tokens_changed.is_connected(_on_arcade_economy_changed):
			GameState.tokens_changed.disconnect(_on_arcade_economy_changed)
		if GameState.wallet_changed.is_connected(_on_arcade_economy_changed):
			GameState.wallet_changed.disconnect(_on_arcade_economy_changed)
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
		_locked_player = null


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("ArcadeProps") != null:
		return

	# Neon glowing floor conduit strips beneath entities
	_neon_floor = _ArcadeNeonFloor.new()
	_neon_floor.name = "ArcadeNeonFloor"
	_neon_floor.room_size = room_size
	_neon_floor.z_index = -1
	add_child(_neon_floor)

	var props_root := Node2D.new()
	props_root.name = "ArcadeProps"
	props_root.y_sort_enabled = true
	props_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props_root)

	# 1. Token Exchange Desk NPC (North-West Counter)
	token_desk_npc = _ArcadeCounterNPC.new()
	token_desk_npc.name = "TokenDeskNPC"
	token_desk_npc.station_id = "token_desk"
	token_desk_npc.desk_title = "TOKEN DESK"
	token_desk_npc.accent = Color(1.0, 0.690, 0.125)
	token_desk_npc.position = Vector2(-96.0, -78.0)
	token_desk_npc.owner_arcade = self
	token_desk_npc.pixel_font = pixel_font
	props_root.add_child(token_desk_npc)

	# 2. Prize Exchange Counter NPC (North-East Counter)
	prize_desk_npc = _ArcadeCounterNPC.new()
	prize_desk_npc.name = "PrizeDeskNPC"
	prize_desk_npc.station_id = "prize_desk"
	prize_desk_npc.desk_title = "PRIZE COUNTER"
	prize_desk_npc.accent = Color(0.0, 0.898, 1.0)
	prize_desk_npc.position = Vector2(96.0, -78.0)
	prize_desk_npc.owner_arcade = self
	prize_desk_npc.pixel_font = pixel_font
	props_root.add_child(prize_desk_npc)

	# 3. Seven Classic Pokémon Game Corner Stations (777 Slots Bank, Voltorb/Amber Flip, Dino 21 Card Table, Roulette & Arcade Cabinets!)
	cabinets.clear()
	for spec in CABINET_SPECS:
		var cid: String = str(spec["id"])
		var cab := _ArcadeCabinetProp.new()
		cab.name = "Cabinet_%s" % cid.capitalize()
		cab.cabinet_id = cid
		cab.cabinet_label = str(spec["label"])
		cab.cabinet_sub = str(spec["sub"])
		cab.accent = spec["accent"] as Color
		cab.position = spec["pos"] as Vector2
		cab.owner_arcade = self
		cab.pixel_font = pixel_font
		props_root.add_child(cab)
		cabinets[cid] = cab

	# Sister 777 Slot Machine beside primary Slots so the entire Pokémon slot bank is playable!
	var slot_b := _ArcadeCabinetProp.new()
	slot_b.name = "Cabinet_ConduitSlots_B"
	slot_b.cabinet_id = "conduit_slots"
	slot_b.cabinet_label = "777 SLOTS"
	slot_b.cabinet_sub = "FEVER 777"
	slot_b.accent = Color(1.0, 0.55, 0.22)
	slot_b.position = Vector2(-74.0, -28.0)
	slot_b.owner_arcade = self
	slot_b.pixel_font = pixel_font
	props_root.add_child(slot_b)

	# 4. Three Lively Game Corner Patrons (flanking the aisles so every Slot, Card & Voltorb table stays 100% unobstructed!)
	arcade_patrons.clear()
	var patron_specs: Array[Dictionary] = [
		{
			"name": "ArcadePatronRico", "id": "arcade_patron_rico", "display": "High-Roller Rico",
			"role": "scout_male", "pos": Vector2(-154.0, 10.0), "facing": Vector2.RIGHT,
			"lines": ["Just hit a triple-amber fever on 777 SLOTS! Watch the center reel timing — you'll swim in tokens!"],
		},
		{
			"name": "ArcadePatronMina", "id": "arcade_patron_mina", "display": "Card-Shark Mina",
			"role": "villager_lass", "pos": Vector2(-34.0, 14.0), "facing": Vector2.RIGHT,
			"lines": ["Try AMBER FLIP on the 5x5 board or DINO 21 CARDS with Dealer Vance at the emerald table — pure strategy, zero luck needed!"],
		},
		{
			"name": "ArcadePatronTobi", "id": "arcade_patron_tobi", "display": "Arcade Kid Tobi",
			"role": "youngster", "pos": Vector2(154.0, 14.0), "facing": Vector2.LEFT,
			"lines": ["Dealer Vance let me double-up twice on HIGH-LOW after hitting 21! Saving my tokens for rare prizes at the northeast counter!"],
		},
	]
	for pspec in patron_specs:
		var pat := DynamicLoreNPC.new()
		pat.name = str(pspec["name"])
		pat.npc_id = str(pspec["id"])
		pat.dialogue_id = pat.npc_id
		pat.npc_name = str(pspec["display"])
		pat.character_role_hint = str(pspec["role"])
		pat.prop_style = "npc"
		pat.enable_ambient_bark = false
		pat.pixel_font = pixel_font
		pat.position = pspec["pos"] as Vector2
		pat.set_meta("character_role", str(pspec["role"]))
		pat.set_meta("base_facing", pspec["facing"] as Vector2)
		pat.dialogue_by_act = { 1: pspec["lines"], 2: pspec["lines"], 3: pspec["lines"] }
		props_root.add_child(pat)
		arcade_patrons.append(pat)

	# 5. Lucky Arcade Pteravolt perched beside the Prize Counter!
	arcade_mascot = AmbientTownCreature.new()
	arcade_mascot.name = "ArcadeLuckyPteravolt"
	arcade_mascot.species_id = "pteravolt"
	arcade_mascot.display_name = "Lucky Pteravolt"
	arcade_mascot.behavior = "sniff"
	arcade_mascot.sprite_height_m = 0.80
	arcade_mascot.facing_flip_h = true
	arcade_mascot.position = Vector2(146.0, -52.0)
	arcade_mascot.flavor_lines = PackedStringArray([
		"The Amber Arcade's mascot Pteravolt crackles with celebratory blue sparks whenever someone hits a 777 jackpot or Dino 21!",
	])
	props_root.add_child(arcade_mascot)


func _get_extra_diorama_refs() -> Dictionary:
	var npcs: Array[Node] = []
	if is_instance_valid(token_desk_npc):
		var t_anchor := Node2D.new()
		t_anchor.name = "ArcadeTokenClerkAnchor"
		t_anchor.position = token_desk_npc.position + Vector2(0.0, -18.0)
		t_anchor.set_meta("character_role", "arcade_host")
		t_anchor.set_meta("base_facing", Vector2.DOWN)
		t_anchor.set_meta("hd2d_y_offset", 0.30)
		entities_layer.add_child(t_anchor)
		npcs.append(t_anchor)
	if is_instance_valid(prize_desk_npc):
		var p_anchor := Node2D.new()
		p_anchor.name = "ArcadePrizeClerkAnchor"
		p_anchor.position = prize_desk_npc.position + Vector2(0.0, -18.0)
		p_anchor.set_meta("character_role", "marla")
		p_anchor.set_meta("base_facing", Vector2.DOWN)
		p_anchor.set_meta("hd2d_y_offset", 0.30)
		entities_layer.add_child(p_anchor)
		npcs.append(p_anchor)
	# Card Dealer Vance stationed cleanly right beside the Emerald-Felt Dino 21 Card Table (100% unobstructed!)
	var d_anchor := Node2D.new()
	d_anchor.name = "ArcadeCardDealerAnchor"
	d_anchor.position = Vector2(138.0, -20.0)
	d_anchor.set_meta("character_role", "arcade_host")
	d_anchor.set_meta("base_facing", Vector2.LEFT)
	entities_layer.add_child(d_anchor)
	npcs.append(d_anchor)
	for pat in arcade_patrons:
		if is_instance_valid(pat):
			npcs.append(pat)
	var critters: Array[Node] = []
	if is_instance_valid(arcade_mascot):
		critters.append(arcade_mascot)
	return { "assistants": npcs, "ambient_creatures": critters }


func open_token_desk(interacting_player: Node = null) -> ArcadeTokenDeskPopup:
	return open_station("token_desk", interacting_player) as ArcadeTokenDeskPopup


func open_prize_counter(interacting_player: Node = null) -> ArcadePrizePopup:
	return open_station("prize_desk", interacting_player) as ArcadePrizePopup


func open_cabinet(cabinet_id: String, interacting_player: Node = null) -> CanvasLayer:
	return open_station(cabinet_id, interacting_player)


func open_station(station_id: String, interacting_player: Node = null) -> CanvasLayer:
	if is_instance_valid(active_popup):
		return active_popup

	var clean_id := station_id.strip_edges().to_lower()
	var popup: CanvasLayer = null
	match clean_id:
		"token_desk":
			popup = ArcadeTokenDeskPopup.new(pixel_font)
		"prize_desk":
			popup = ArcadePrizePopup.new(0, pixel_font)
		"amber_flip":
			popup = AmberFlipPopup.new(pixel_font)
		"dino_cards":
			popup = DinoCardTablePopup.new(pixel_font)
		"conduit_slots":
			popup = ConduitSlotsPopup.new(pixel_font)
		"amber_rush":
			popup = AmberRushPopup.new(pixel_font)
		"thermal_wave":
			popup = ThermalWavePopup.new(pixel_font)
		"conduit_spinner":
			popup = ConduitSpinnerPopup.new(pixel_font)
		"amber_fabricator":
			popup = AmberFabricatorPopup.new(pixel_font)
		_:
			return null

	active_popup = popup
	active_station_id = clean_id
	if interacting_player is OverworldPlayer:
		_locked_player = interacting_player as OverworldPlayer
		_locked_player.set_movement_locked(true)
	elif is_instance_valid(player):
		_locked_player = player
		_locked_player.set_movement_locked(true)

	if AudioManager != null:
		AudioManager.play_sfx("pc_boot", 0.0, -2.0, "SFX_UI")

	if popup.has_signal("closed"):
		popup.connect("closed", _on_station_popup_closed.bind(clean_id), CONNECT_ONE_SHOT)
	add_child(popup)
	station_opened.emit(clean_id, popup)
	return popup


func _on_station_popup_closed(station_id: String) -> void:
	active_popup = null
	active_station_id = ""
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
		_locked_player = null
	_refresh_arcade_hud()
	station_closed.emit(station_id)


func _on_arcade_economy_changed(_val: int) -> void:
	_refresh_arcade_hud()


func _refresh_arcade_hud() -> void:
	if GameState == null:
		return
	if is_instance_valid(_hud_tokens_lbl):
		_hud_tokens_lbl.text = "◆ TOKENS: %d" % GameState.game_tokens
	if is_instance_valid(_hud_credits_lbl):
		_hud_credits_lbl.text = "WALLET: %s" % GameState.format_pokedollars(GameState.currency)


func _build_arcade_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ArcadeHUD"
	_hud_layer.layer = 20
	add_child(_hud_layer)

	var root := Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var pill := PanelContainer.new()
	pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pill.offset_left = -132.0
	pill.offset_top = 8.0
	pill.offset_right = -8.0
	pill.offset_bottom = 28.0
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 4.0, 9.0, 4.0))
	root.add_child(pill)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	pill.add_child(row)

	_hud_tokens_lbl = Label.new()
	_hud_tokens_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_tokens_lbl.add_theme_font_size_override("font_size", 6)
	_hud_tokens_lbl.add_theme_color_override("font_color", Color(1.0, 0.690, 0.125))
	if pixel_font != null:
		_hud_tokens_lbl.add_theme_font_override("font", pixel_font)
	row.add_child(_hud_tokens_lbl)

	_hud_credits_lbl = Label.new()
	_hud_credits_lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_credits_lbl.add_theme_font_size_override("font_size", 6)
	_hud_credits_lbl.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0))
	if pixel_font != null:
		_hud_credits_lbl.add_theme_font_override("font", pixel_font)
	row.add_child(_hud_credits_lbl)

	var hint_pill := InputPromptPill.new()
	hint_pill.visible = false # Unified bottom control bar already displays [E] Interact cleanly
	hint_pill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_pill.offset_left = 8.0
	hint_pill.offset_top = -22.0
	hint_pill.configure("interact", "PLAY CABINET / DESK", Color(1.0, 0.690, 0.125), "E", "A", true, pixel_font)
	root.add_child(hint_pill)


class _ArcadeNeonFloor extends Node2D:
	var room_size: Vector2 = Vector2(360.0, 232.0)
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta * 2.8
		queue_redraw()

	func _draw() -> void:
		var hw := room_size.x * 0.5 - 12.0
		var hh := room_size.y * 0.5 - 12.0
		var pulse := 0.55 + 0.35 * sin(_t)
		# Neon amber/cyan conduit runner strips along the arcade aisles
		draw_line(Vector2(-hw, -38.0), Vector2(hw, -38.0), Color(0.0, 0.898, 1.0, pulse * 0.72), 2.0)
		draw_line(Vector2(-hw, 18.0), Vector2(hw, 18.0), Color(1.0, 0.690, 0.125, pulse * 0.72), 2.0)
		draw_line(Vector2(-hw, 68.0), Vector2(hw, 68.0), Color(0.0, 0.898, 1.0, pulse * 0.65), 2.0)
		draw_line(Vector2(0.0, -hh + 18.0), Vector2(0.0, hh - 10.0), Color(1.0, 0.690, 0.125, pulse * 0.45), 1.5)


class _ArcadeCounterNPC extends StaticBody2D:
	var station_id: String = "token_desk"
	var desk_title: String = "TOKEN DESK"
	var accent: Color = Color(1.0, 0.690, 0.125)
	var owner_arcade: AmberArcadeInterior = null
	var pixel_font: Font
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(72.0, 20.0)
		col.shape = shape
		add_child(col)

	func _process(delta: float) -> void:
		_t += delta * 3.0
		queue_redraw()

	func interact(player_node: Node = null) -> void:
		if is_instance_valid(owner_arcade):
			owner_arcade.open_station(station_id, player_node)

	func _draw() -> void:
		var font := pixel_font if pixel_font != null else ThemeDB.fallback_font
		# Attendant mini-sprite behind counter
		draw_circle(Vector2(0, -16), 5.0, Color(0.95, 0.82, 0.70))
		draw_rect(Rect2(-6, -12, 12, 8), accent.darkened(0.2))
		# Obsidian storm-glass service counter
		draw_rect(Rect2(-36, -6, 72, 16), Color(0.07, 0.09, 0.13))
		draw_rect(Rect2(-36, -6, 72, 16), accent, false, 1.5)
		draw_line(Vector2(-34, -4), Vector2(34, -4), Color(accent.r, accent.g, accent.b, 0.65 + 0.3 * sin(_t)), 2.0)
		draw_string(font, Vector2(-34, 7), desk_title, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 6, accent)


class _ArcadeCabinetProp extends StaticBody2D:
	var cabinet_id: String = "amber_flip"
	var cabinet_label: String = "AMBER FLIP"
	var cabinet_sub: String = "5x5 LOGIC"
	var accent: Color = Color(1.0, 0.690, 0.125)
	var owner_arcade: AmberArcadeInterior = null
	var pixel_font: Font
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(38.0, 22.0)
		col.shape = shape
		add_child(col)

	func _process(delta: float) -> void:
		_t += delta * 4.2
		queue_redraw()

	func interact(player_node: Node = null) -> void:
		if is_instance_valid(owner_arcade):
			owner_arcade.open_cabinet(cabinet_id, player_node)

	func _draw() -> void:
		var font := pixel_font if pixel_font != null else ThemeDB.fallback_font
		# Cabinet Chassis
		draw_rect(Rect2(-19, -22, 38, 34), Color(0.06, 0.08, 0.12))
		draw_rect(Rect2(-19, -22, 38, 34), accent, false, 1.5)
		# Glowing Animated CRT / Holo Screen
		var glow := 0.72 + 0.28 * sin(_t)
		draw_rect(Rect2(-15, -18, 30, 16), Color(accent.r * 0.25, accent.g * 0.25, accent.b * 0.25, 0.95))
		draw_rect(Rect2(-15, -18, 30, 16), Color(accent.r, accent.g, accent.b, glow), false, 1.0)
		draw_string(font, Vector2(-17, -9), cabinet_sub, HORIZONTAL_ALIGNMENT_CENTER, 34.0, 5, Color.WHITE)
		# Control Deck + Joystick
		draw_rect(Rect2(-16, 0, 32, 8), Color(0.12, 0.15, 0.21))
		draw_circle(Vector2(-7, 4), 2.0, accent)
		draw_circle(Vector2(6, 4), 1.5, Color(0.0, 0.90, 1.0))
		draw_circle(Vector2(10, 4), 1.5, Color(1.0, 0.69, 0.125))
		# Floating Pixel Label Banner
		draw_string(font, Vector2(-24, -25), cabinet_label, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 5, accent)
