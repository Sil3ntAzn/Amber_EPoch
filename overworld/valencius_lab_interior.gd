class_name ValenciusLabInterior
extends BuildingInterior

## Professor Von Valencius's Paleo-Research Lab (Gen 5 Paleo-Tech Starter Selection).
## Extends BuildingInterior with:
##  - Central research console with Professor Von Valencius & Rival Vex
##  - Three glowing basalt-and-titanium Bio-Containment Pedestals (Kindlony, Finnyx, Cycylo)
##  - StarterSelectionPopup inspection & cycling UI
##  - Full starter claim choreography, instant OverworldFollowerDinosaur spawn,
##    Rival Vex type-advantaged counter-pick, exit gating, and optional Lv.5 first battle hook

signal starter_popup_opened(species_id: String)
signal starter_claim_sequence_completed(player_starter: String, rival_starter: String)
signal exit_blocked_no_starter(reminder_text: String)
signal rival_first_battle_triggered(battle_context: Dictionary)

const RIVAL_LAB_TRAINER_ID: String = "rival_vex_lab_first"

const PEDESTAL_SPECS: Array[Dictionary] = [
	{
		"species_id": "kindlony",
		"label": "KINDLONY",
		"pos": Vector2(-56.0, -14.0),
		"accent": Color(1.0, 0.44, 0.16),
		"secondary": Color(1.0, 0.82, 0.28),
	},
	{
		"species_id": "finnyx",
		"label": "FINNYX",
		"pos": Vector2(0.0, -22.0),
		"accent": Color(0.16, 0.88, 1.0),
		"secondary": Color(0.68, 0.98, 1.0),
	},
	{
		"species_id": "cycylo",
		"label": "CYCYLO",
		"pos": Vector2(56.0, -14.0),
		"accent": Color(0.26, 0.92, 0.48),
		"secondary": Color(0.95, 0.86, 0.30),
	},
]

@export_group("Starter Selection & Rival Hook")
@export var trigger_immediate_rival_battle: bool = true
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var auto_save_on_choice: bool = true

@export_group("Custom Pixel-Art Texture Overrides")
@export var valencius_texture: Texture2D
@export var vex_texture: Texture2D
@export var pedestal_texture: Texture2D
@export var orb_texture: Texture2D
@export var starter_textures: Dictionary = {}

var valencius_npc: StoryNPC = null
var rival_vex_actor: _LabRivalActor = null
var pedestals: Dictionary = {} # species_id -> _BioContainmentPedestal
var active_starter_popup: StarterSelectionPopup = null
var hd2d_stage: HD2DInteriorStage = null

var _lab_hud_layer: CanvasLayer = null
var _banner_panel: PanelContainer = null
var _banner_speaker: Label = null
var _banner_text: Label = null
var _banner_tween: Tween = null
var _is_choreography_running: bool = false
var _rival_guarding_exit: bool = false


func _ready() -> void:
	interior_preset = "custom"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(320.0, 216.0)
	if accent_color.a <= 0.01:
		accent_color = Color(0.16, 0.92, 0.98)
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(0.98, 0.72, 0.24)
	override_follower_policy = true
	allow_follower = true

	super._ready()
	_build_lab_dialogue_banner()
	_sync_pedestal_and_rival_states()
	_setup_hd2d_lab_diorama()


func _setup_hd2d_lab_diorama() -> void:
	if is_instance_valid(_void_backdrop):
		_void_backdrop.visible = false
	if is_instance_valid(_room_visual):
		_room_visual.visible = false
	if is_instance_valid(_exit_pad_visual):
		_exit_pad_visual.visible = false
	if is_instance_valid(entities_layer):
		entities_layer.modulate.a = 0.0
	if is_instance_valid(active_camera):
		active_camera.enabled = false
	hd2d_stage = HD2DInteriorStage.new()
	hd2d_stage.name = "HD2DValenciusLabStage"
	add_child(hd2d_stage)
	hd2d_stage.setup_room("valencius_lab", player, null, {
		"follower": follower,
		"prof": valencius_npc,
		"rival": rival_vex_actor,
		"pedestals": pedestals,
	})


func _populate_preset_contents() -> void:
	var props_root := entities_layer.get_node_or_null("LabProps") as Node2D
	if props_root != null:
		return
	props_root = Node2D.new()
	props_root.name = "LabProps"
	props_root.y_sort_enabled = true
	props_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props_root)

	# 1. Central Research Console + Professor Von Valencius behind it
	var console := StaticBody2D.new()
	console.name = "CentralResearchConsole"
	console.position = Vector2(0.0, -48.0)
	_attach_box_collider(console, Vector2(96.0, 14.0))
	_attach_counter_visual(console, 96.0, 14.0, accent_color, secondary_accent, "PALEO-RESEARCH CONSOLE")
	props_root.add_child(console)

	valencius_npc = StoryNPC.new()
	valencius_npc.name = "ProfVonValencius"
	valencius_npc.cast_role = "prof_valencia"
	valencius_npc.display_name = "Prof. Von Valencius"
	valencius_npc.position = Vector2(0.0, -62.0)
	_attach_box_collider(valencius_npc, Vector2(18.0, 14.0))
	var prof_tex := valencius_texture if valencius_texture != null else BW2SpriteAtlas.load_tex("res://assets/characters/main_characters/trainers/professor_von_valencius.png")
	var prof_vis := _LabCharacterVisual.new()
	prof_vis.set_visual(prof_tex, Color(0.92, 0.94, 0.98), accent_color)
	valencius_npc.add_child(prof_vis)
	props_root.add_child(valencius_npc)

	# 2. Three Bio-Containment Pedestals (Kindlony, Finnyx, Cycylo)
	pedestals.clear()
	for spec in PEDESTAL_SPECS:
		var sp_id: String = str(spec["species_id"])
		var ped := _BioContainmentPedestal.new()
		ped.name = "Pedestal_%s" % sp_id.capitalize()
		ped.species_id = sp_id
		ped.accent = spec["accent"] as Color
		ped.secondary = spec["secondary"] as Color
		ped.position = spec["pos"] as Vector2
		ped.pedestal_tex = pedestal_texture
		ped.orb_tex = orb_texture
		ped.owner_lab = self
		props_root.add_child(ped)
		pedestals[sp_id] = ped

	# 3. Rival Vex standing beside the pedestals
	rival_vex_actor = _LabRivalActor.new()
	rival_vex_actor.name = "RivalVexActor"
	rival_vex_actor.position = Vector2(94.0, -14.0)
	rival_vex_actor.owner_lab = self
	var v_tex := vex_texture if vex_texture != null else BW2SpriteAtlas.load_tex("res://assets/characters/rival_kael.png")
	rival_vex_actor.set_visual_texture(v_tex)
	props_root.add_child(rival_vex_actor)

	# 4. Flanking Holographic Paleodex & Tactical Field Guide Info Terminals
	var dex_console := _PaleodexConsole.new()
	dex_console.name = "PaleodexConsole"
	dex_console.console_title = "PALEODEX ARCHIVE"
	dex_console.accent = accent_color
	dex_console.pixel_font = pixel_font
	dex_console.position = Vector2(-118.0, -46.0)
	props_root.add_child(dex_console)

	var guide_console := _BattleManualTerminal.new()
	guide_console.name = "BattleManualTerminal"
	guide_console.accent = secondary_accent
	guide_console.pixel_font = pixel_font
	guide_console.position = Vector2(118.0, -46.0)
	props_root.add_child(guide_console)

	# 5. Fossil Revival Matrix Chamber (west wing) & Von Valencius Research Board (east wing)
	var revival_matrix := RevivalMatrixTerminal.new()
	revival_matrix.name = "RevivalMatrixTerminal"
	revival_matrix.position = Vector2(-118.0, 22.0)
	props_root.add_child(revival_matrix)

	var research_board := _ResearchBoardTerminal.new()
	research_board.name = "ResearchBoardTerminal"
	research_board.accent = accent_color
	research_board.pixel_font = pixel_font
	research_board.position = Vector2(118.0, 22.0)
	props_root.add_child(research_board)


func _build_lab_dialogue_banner() -> void:
	_lab_hud_layer = CanvasLayer.new()
	_lab_hud_layer.name = "LabHUDLayer"
	_lab_hud_layer.layer = 60
	add_child(_lab_hud_layer)

	_banner_panel = PanelContainer.new()
	_banner_panel.name = "LabDialogueBanner"
	_banner_panel.visible = false
	_banner_panel.position = Vector2(12.0, 178.0)
	_banner_panel.size = Vector2(360.0, 52.0)
	_banner_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.15, 0.96)
	sb.border_color = Color(0.18, 0.92, 0.98)
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	_banner_panel.add_theme_stylebox_override("panel", sb)
	_lab_hud_layer.add_child(_banner_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_banner_panel.add_child(vbox)

	_banner_speaker = Label.new()
	_banner_speaker.add_theme_font_size_override("font_size", 8)
	_banner_speaker.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
	if pixel_font != null:
		_banner_speaker.add_theme_font_override("font", pixel_font)
	vbox.add_child(_banner_speaker)

	_banner_text = Label.new()
	_banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_text.add_theme_font_size_override("font_size", 8)
	_banner_text.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	if pixel_font != null:
		_banner_text.add_theme_font_override("font", pixel_font)
	vbox.add_child(_banner_text)


func _sync_pedestal_and_rival_states() -> void:
	var chosen := bool(GameState.get_flag("starter_chosen", false))
	var p_starter := GameState.player_starter_id
	var r_starter := GameState.rival_starter_id
	if chosen and p_starter.is_empty() and not GameState.party.is_empty():
		p_starter = str(GameState.party[0].get("species_id", "kindlony")).to_lower()
	if chosen and r_starter.is_empty():
		r_starter = str(GameState.get_flag("rival_vex_starter", GameState.get_rival_counter_starter(p_starter))).to_lower()

	for raw_key in pedestals.keys():
		var sp_id: String = str(raw_key)
		var ped: _BioContainmentPedestal = pedestals[sp_id] as _BioContainmentPedestal
		var claimed: bool = chosen and (sp_id == p_starter or sp_id == r_starter)
		ped.set_orb_claimed(claimed, false)

	_rival_guarding_exit = chosen and (not trigger_immediate_rival_battle) and (not GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID))
	if is_instance_valid(rival_vex_actor):
		if _rival_guarding_exit:
			rival_vex_actor.position = Vector2(28.0, get_room_rect().end.y - 30.0)
		elif chosen and GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID):
			rival_vex_actor.position = Vector2(102.0, -34.0)


func is_exit_unlocked() -> bool:
	return bool(GameState.get_flag("starter_chosen", false))


func show_lab_banner(speaker: String, message: String, border_col: Color = Color(0.18, 0.92, 0.98), auto_hide_sec: float = 2.6) -> void:
	if not is_instance_valid(_banner_panel):
		return
	if is_instance_valid(_banner_tween):
		_banner_tween.kill()
	var sb := _banner_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = border_col
	_banner_speaker.text = speaker.to_upper()
	_banner_text.text = message
	_banner_panel.visible = true
	_banner_panel.modulate.a = 1.0
	if auto_hide_sec > 0.0:
		_banner_tween = create_tween()
		_banner_tween.tween_interval(auto_hide_sec)
		_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.25)
		_banner_tween.tween_callback(func() -> void: _banner_panel.visible = false)


func trigger_exit(triggering_player: Node2D = null, perform_scene_change: bool = true) -> void:
	if _is_choreography_running:
		return

	# Gate exit until starter is chosen
	if not is_exit_unlocked():
		var reminder := "Don't leave without choosing your partner!"
		BattleSFX.play_cue("cancel", self)
		show_lab_banner("PROF. VON VALENCIUS", reminder, Color(1.0, 0.72, 0.22), 2.4)
		var actor := triggering_player if is_instance_valid(triggering_player) else player
		if is_instance_valid(actor):
			actor.global_position.y -= 16.0
			if actor.has_method("set_facing"):
				actor.call("set_facing", Vector2.UP)
		exit_blocked_no_starter.emit(reminder)
		return

	# Optional departure rival challenge when trigger_immediate_rival_battle == false
	if _rival_guarding_exit and not GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID):
		_rival_guarding_exit = false
		await _launch_rival_first_battle(triggering_player as OverworldPlayer)
		return

	await super.trigger_exit(triggering_player, perform_scene_change)


func open_starter_popup(species_id: String, interacting_player: OverworldPlayer = null) -> void:
	if _is_choreography_running or is_instance_valid(active_starter_popup):
		return

	if bool(GameState.get_flag("starter_chosen", false)):
		show_lab_banner(
			"PROF. VON VALENCIUS",
			"You've already bonded with %s! Take good care of your partner." % GameState.player_starter_id.capitalize(),
			accent_color,
			2.2
		)
		return

	var actor := interacting_player if is_instance_valid(interacting_player) else player
	if is_instance_valid(actor):
		actor.set_movement_locked(true)

	BattleSFX.play_cue("confirm", self)
	active_starter_popup = StarterSelectionPopup.new(species_id, pixel_font)
	active_starter_popup.starter_textures = starter_textures
	active_starter_popup.starter_confirmed.connect(_on_starter_confirmed)
	active_starter_popup.cancelled.connect(_on_starter_popup_cancelled)
	add_child(active_starter_popup)
	starter_popup_opened.emit(species_id)


func _on_starter_popup_cancelled() -> void:
	active_starter_popup = null
	if is_instance_valid(player):
		player.set_movement_locked(false)


func _on_starter_confirmed(species_id: String) -> void:
	active_starter_popup = null
	await _run_starter_claim_choreography(species_id)


func _run_starter_claim_choreography(species_id: String) -> void:
	if _is_choreography_running:
		return
	_is_choreography_running = true

	if is_instance_valid(player):
		player.set_movement_locked(true)

	# 1. Play orb-release flash ring + cry SFX at player's chosen pedestal & hide orb
	var chosen_ped: _BioContainmentPedestal = pedestals.get(species_id, null) as _BioContainmentPedestal
	if is_instance_valid(chosen_ped):
		chosen_ped.set_orb_claimed(true, true)
	BattleSFX.play_cue("orb_pop", self)
	BattleSFX.play_cue("creature_cry", self)

	# 2. Initialize Lv.5 starter in GameState, catch in Paleodex, emit party_changed -> spawns Follower!
	var starter: Dictionary = GameState.select_starter(species_id, false)
	GameState.set_flag("intro_complete", true, false)
	GameState.set_flag("prof_valencia_intro_done", true, false)
	var rival_sp: String = GameState.rival_starter_id

	if is_instance_valid(follower):
		follower.sync_with_lead_party_member()
		follower.teleport_to_player()

	show_lab_banner(
		"PALEO-LINK REGISTRY",
		"%s joined your party at Lv.5 and is now walking right beside you!" % str(starter.get("display_name", species_id.capitalize())),
		chosen_ped.accent if is_instance_valid(chosen_ped) else accent_color,
		0.0
	)
	await get_tree().create_timer(0.55).timeout

	# 3. Rival Vex walks to type-advantaged counter-pick pedestal & claims his orb
	var rival_ped: _BioContainmentPedestal = pedestals.get(rival_sp, null) as _BioContainmentPedestal
	if is_instance_valid(rival_vex_actor) and is_instance_valid(rival_ped):
		var target_pos := rival_ped.position + Vector2(0.0, 22.0)
		var walk_t := create_tween()
		walk_t.tween_property(rival_vex_actor, "position", target_pos, 0.42).set_trans(Tween.TRANS_SINE)
		await walk_t.finished

		rival_ped.set_orb_claimed(true, true)
		BattleSFX.play_cue("orb_pop", self)

	var p_name := species_id.capitalize()
	var r_name := rival_sp.capitalize()
	show_lab_banner(
		"RIVAL VEX",
		"Heh—you picked %s? Then %s is mine! Type advantage locked in." % [p_name, r_name],
		Color(1.0, 0.52, 0.24),
		0.0
	)
	await get_tree().create_timer(0.60).timeout

	if trigger_immediate_rival_battle:
		show_lab_banner(
			"RIVAL VEX",
			"Let's test our new partners right now—no holding back!",
			Color(1.0, 0.38, 0.26),
			0.0
		)
	else:
		show_lab_banner(
			"RIVAL VEX",
			"I'll wait by the lab door—let's battle before you head out!",
			Color(1.0, 0.56, 0.24),
			2.4
		)

	# 4. Persist progression flag & save
	GameState.set_flag("starter_chosen", true, false)
	if auto_save_on_choice:
		GameState.save_game()

	starter_claim_sequence_completed.emit(species_id, rival_sp)

	# 5. Optional first Rival Vex Lv.5 BattleArena hook
	if trigger_immediate_rival_battle:
		await get_tree().create_timer(0.45).timeout
		await _launch_rival_first_battle(player)
	else:
		_rival_guarding_exit = true
		if is_instance_valid(rival_vex_actor):
			var exit_pos := Vector2(28.0, get_room_rect().end.y - 30.0)
			var move_t := create_tween()
			move_t.tween_property(rival_vex_actor, "position", exit_pos, 0.45).set_trans(Tween.TRANS_SINE)
			await move_t.finished

	if is_instance_valid(player):
		player.set_movement_locked(false)
	_is_choreography_running = false


func build_rival_first_battle_context() -> Dictionary:
	var rival_sp := GameState.rival_starter_id
	if rival_sp.is_empty():
		rival_sp = GameState.get_rival_counter_starter(GameState.player_starter_id)
	var rival_mon := GameState.create_starter_instance(rival_sp, 5)
	return {
		"mode": "trainer",
		"trainer_id": RIVAL_LAB_TRAINER_ID,
		"trainer_name": "Rival Vex",
		"party_roster": [rival_mon],
		"prize_money": 350,
		"is_apex_trial": false,
		"trial_id": "",
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}


func _launch_rival_first_battle(actor: OverworldPlayer = null) -> void:
	var ctx := build_rival_first_battle_context()
	rival_first_battle_triggered.emit(ctx)
	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, actor if is_instance_valid(actor) else player, battle_scene_path)


# ==============================================================================
# Procedural Lab Props: Bio-Containment Pedestals & Rival Vex Actor
# ==============================================================================

class _BioContainmentPedestal extends StaticBody2D:
	var species_id: String = "kindlony"
	var accent: Color = Color(1.0, 0.44, 0.16)
	var secondary: Color = Color(1.0, 0.82, 0.28)
	var pedestal_tex: Texture2D = null
	var orb_tex: Texture2D = null
	var owner_lab: ValenciusLabInterior = null

	var _orb_claimed: bool = false
	var _flash_t: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		if not is_in_group("starter_pedestals"):
			add_to_group("starter_pedestals")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(24.0, 18.0)
		col.shape = shape
		add_child(col)

	func is_orb_claimed() -> bool:
		return _orb_claimed

	func set_orb_claimed(claimed: bool, play_flash: bool = false) -> void:
		_orb_claimed = claimed
		if play_flash:
			_flash_t = 1.0
		queue_redraw()

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_lab):
			owner_lab.open_starter_popup(species_id, player_node)

	func _process(delta: float) -> void:
		_t += delta
		if _flash_t > 0.0:
			_flash_t = maxf(0.0, _flash_t - delta * 2.4)
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.65 + 0.35 * sin(_t * 3.8)
		# Ground shadow
		draw_circle(Vector2(0.0, 6.0), 13.0, Color(0.02, 0.03, 0.06, 0.38))

		# Carved volcanic basalt + titanium pedestal base
		if pedestal_tex != null:
			draw_texture_rect(pedestal_tex, Rect2(-14.0, -18.0, 28.0, 28.0), false)
		else:
			draw_rect(Rect2(-12.0, -6.0, 24.0, 14.0), Color(0.22, 0.26, 0.34))
			draw_rect(Rect2(-10.0, -8.0, 20.0, 4.0), Color(0.52, 0.58, 0.68))
			draw_rect(Rect2(-9.0, -2.0, 18.0, 2.5), Color(accent.r, accent.g, accent.b, 0.85 * pulse if not _orb_claimed else 0.25))

		# Floating glowing Amber-Tech Orb inside glass containment field
		if not _orb_claimed:
			var bob := sin(_t * 3.4) * 2.4
			var orb_center := Vector2(0.0, -18.0 + bob)
			# Translucent containment tube glow
			draw_rect(Rect2(-9.0, -28.0, 18.0, 20.0), Color(accent.r, accent.g, accent.b, 0.14 * pulse))
			draw_rect(Rect2(-9.0, -28.0, 18.0, 20.0), Color(secondary.r, secondary.g, secondary.b, 0.45), false, 1.0)
			if orb_tex != null:
				draw_texture_rect(orb_tex, Rect2(orb_center - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), false)
			else:
				draw_circle(orb_center, 7.5, Color(accent.r, accent.g, accent.b, 0.30 * pulse))
				draw_circle(orb_center, 5.2, accent)
				draw_rect(Rect2(orb_center.x - 5.2, orb_center.y - 0.8, 10.4, 1.6), Color(0.08, 0.10, 0.16))
				draw_circle(orb_center, 2.0, Color.WHITE)

		# Orb-release expanding holographic flash ring
		if _flash_t > 0.0:
			var inv := 1.0 - _flash_t
			var r := lerpf(6.0, 38.0, inv)
			draw_circle(Vector2(0.0, -16.0), r * 0.5, Color(1.0, 0.96, 0.82, _flash_t * 0.45))
			draw_arc(Vector2(0.0, -16.0), r, 0.0, TAU, 28, Color(accent.r, accent.g, accent.b, _flash_t), 2.5)
			draw_arc(Vector2(0.0, -16.0), r * 0.72, 0.0, TAU, 24, Color(secondary.r, secondary.g, secondary.b, _flash_t), 1.5)


class _LabCharacterVisual extends Node2D:
	var _sprite: Sprite2D = null
	var _coat: Color = Color(0.9, 0.92, 0.96)
	var _trim: Color = Color(0.20, 0.92, 0.98)

	func set_visual(tex: Texture2D, coat_col: Color, trim_col: Color) -> void:
		_coat = coat_col
		_trim = trim_col
		if tex != null:
			if not is_instance_valid(_sprite):
				_sprite = Sprite2D.new()
				_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(_sprite)
			_sprite.texture = tex
			var sc := clampf(26.0 / maxf(1.0, tex.get_size().y), 0.18, 1.0)
			_sprite.scale = Vector2(sc, sc)
			_sprite.position = Vector2(0.0, -6.0)
			_sprite.visible = true
		elif is_instance_valid(_sprite):
			_sprite.visible = false
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2(0.0, 5.0), 6.5, Color(0.0, 0.0, 0.0, 0.34))
		if is_instance_valid(_sprite) and _sprite.visible:
			return
		draw_rect(Rect2(-6.0, -9.0, 12.0, 13.0), _coat)
		draw_rect(Rect2(-5.0, -3.0, 10.0, 2.0), _trim)
		draw_rect(Rect2(-4.5, -16.0, 9.0, 7.5), Color(0.94, 0.78, 0.64))
		draw_rect(Rect2(-5.0, -18.0, 10.0, 3.0), _coat.darkened(0.35))


class _LabRivalActor extends StaticBody2D:
	var owner_lab: ValenciusLabInterior = null
	var _vis: _LabCharacterVisual = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18.0, 14.0)
		col.shape = shape
		add_child(col)
		_ensure_vis()

	func _ensure_vis() -> void:
		if not is_instance_valid(_vis):
			_vis = _LabCharacterVisual.new()
			add_child(_vis)

	func set_visual_texture(tex: Texture2D) -> void:
		_ensure_vis()
		_vis.set_visual(tex, Color(0.18, 0.22, 0.32), Color(1.0, 0.44, 0.22))

	func interact(player_node: OverworldPlayer = null) -> void:
		if not is_instance_valid(owner_lab):
			return
		if not bool(GameState.get_flag("starter_chosen", false)):
			owner_lab.show_lab_banner("RIVAL VEX", "Go ahead and pick first—I'll claim whichever counters yours!", Color(1.0, 0.56, 0.24), 2.4)
		elif not GameState.is_trainer_defeated(RIVAL_LAB_TRAINER_ID):
			owner_lab.show_lab_banner("RIVAL VEX", "Ready for our first battle? Let's go!", Color(1.0, 0.38, 0.26), 1.8)
			owner_lab._launch_rival_first_battle(player_node)
		else:
			owner_lab.show_lab_banner("RIVAL VEX", "Not bad! Next time we clash, I'll have an Apex Emblem!", Color(0.24, 0.90, 1.0), 2.4)


class _BattleManualTerminal extends StaticBody2D:
	signal manual_opened

	var accent: Color = Color(0.98, 0.72, 0.24)
	var pixel_font: Font = null
	var _popup: BattleManualPopup = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26.0, 18.0)
		col.shape = shape
		add_child(col)

	func _draw() -> void:
		draw_rect(Rect2(-13.0, -14.0, 26.0, 20.0), Color(0.26, 0.30, 0.38))
		draw_rect(Rect2(-10.0, -11.0, 20.0, 10.0), Color(0.08, 0.16, 0.22).lerp(accent, 0.42))
		draw_line(Vector2(-7.0, -8.0), Vector2(7.0, -8.0), Color.WHITE, 1.0)
		draw_line(Vector2(-7.0, -5.0), Vector2(4.0, -5.0), Color(0.24, 0.94, 1.0), 1.0)
		draw_rect(Rect2(-10.0, 1.0, 20.0, 2.5), accent)

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(_popup):
			return
		_player = player_node
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		BattleSFX.play_cue("confirm", self)
		_popup = BattleManualPopup.new(0, pixel_font)
		_popup.closed.connect(_on_closed)
		add_child(_popup)
		manual_opened.emit()

	func _on_closed() -> void:
		_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null


class _ResearchBoardTerminal extends StaticBody2D:
	signal research_board_opened

	var accent: Color = Color(0.20, 0.94, 0.90)
	var pixel_font: Font = null
	var _popup: ResearchBoardPopup = null
	var _player: OverworldPlayer = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(28.0, 18.0)
		col.shape = shape
		add_child(col)

	func _draw() -> void:
		draw_rect(Rect2(-14.0, -15.0, 28.0, 21.0), Color(0.22, 0.27, 0.36))
		draw_rect(Rect2(-11.0, -12.0, 22.0, 11.0), Color(0.06, 0.16, 0.20).lerp(accent, 0.38))
		draw_rect(Rect2(-9.0, -9.0, 6.0, 5.0), Color(1.0, 0.84, 0.26))
		draw_line(Vector2(-1.0, -8.0), Vector2(8.0, -8.0), Color.WHITE, 1.0)
		draw_line(Vector2(-1.0, -5.0), Vector2(6.0, -5.0), Color(0.32, 0.96, 1.0), 1.0)
		draw_rect(Rect2(-11.0, 1.0, 22.0, 2.5), accent)

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(_popup):
			return
		_player = player_node
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		if AudioManager != null:
			AudioManager.play_sfx("pc_boot", 0.02, -3.0)
		_popup = ResearchBoardPopup.new()
		_popup.pixel_font = pixel_font
		_popup.closed.connect(_on_closed)
		add_child(_popup)
		research_board_opened.emit()

	func _on_closed() -> void:
		_popup = null
		if is_instance_valid(_player):
			_player.set_movement_locked(false)
			_player = null
