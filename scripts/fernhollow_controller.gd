class_name FernhollowSceneController
extends Node3D

## Wires Fernhollow Camp & Route 19 (Cycad Trail) 2.5D world systems:
##  - Roaming visible Mesozoic + sprinkled IF2 sprites animated with PrimalSpriteAnimator
##  - Let's Go Overworld Shiny Cue (11.5 tile radius, 4.6s ambient re-ping, curated 4-color palette repaint)
##  - North Cliff Hidden Grotto (strict mutually exclusive Shiny XOR Hidden Ability XOR Rare Item)
##  - B2W2 Shaking Tall Grass Phenomenon (8-14s interval) & encounter transition to realtime_battle.tscn

@export var player_path: NodePath
@export var spawner_path: NodePath
@export var shiny_mgr_path: NodePath
@export var sprite_loader_path: NodePath
@export var grotto_marker_path: NodePath

var _player: CharacterBody3D
var _spawner: OverworldEcosystemSpawner
var _shiny_mgr: ShinyGrottoManager
var _loader: IF2SpriteLoader
var _grotto_node: Node3D
var _animator: PrimalSpriteAnimator
var _wilds: Array[Dictionary] = []
var _sim_time: float = 0.0
var _grass_tiles: Array[Vector2i] = []
var _active_shake_marker: MeshInstance3D
var _pause_menu: OverworldPauseMenu
var _healing_hub: HealingHub
var _hud_layer: CanvasLayer
var _hud_prompt_label: Label
var _hud_toast_label: Label
var _hud_wallet_label: Label
var _toast_timer: float = 0.0
var _near_healing_hub: bool = false

const HUB_WORLD_POS := Vector3(-1.5, 0.0, -1.5)
const BATTLE_SCENE_PATH := "res://scenes/arena_battle.tscn"

const WILD_SPAWN_SLOTS := [
	Vector3(-5.5, 0.55, -2.5),
	Vector3(-8.0, 0.55, 3.5),
	Vector3(1.5, 0.55, 5.2),
	Vector3(18.5, 0.55, -1.5),
	Vector3(21.0, 0.55, 4.0),
	Vector3(-2.5, 0.55, -7.2),
]

const ROSTER_FALLBACK := [
	{"id": "triceroot", "name": "Triceroot", "gait": "stomp"},
	{"id": "pyroraptor", "name": "Pyroraptor", "gait": "hop"},
	{"id": "spinosurge", "name": "Spinosurge", "gait": "walk"},
	{"id": "voltraptor", "name": "Voltraptor", "gait": "hop"},
	{"id": "ambershell", "name": "Ambershell", "gait": "stomp"},
	{"id": "ankylosteel", "name": "Ankylosteel", "gait": "stomp"},
]

func _ready() -> void:
	_player = get_node_or_null(player_path)
	_spawner = get_node_or_null(spawner_path)
	_shiny_mgr = get_node_or_null(shiny_mgr_path)
	_loader = get_node_or_null(sprite_loader_path)
	_grotto_node = get_node_or_null(grotto_marker_path)
	_animator = PrimalSpriteAnimator.new()

	for gx in range(-9, 3):
		for gz in range(2, 8):
			_grass_tiles.append(Vector2i(gx, gz))

	if _shiny_mgr:
		_shiny_mgr.shiny_seen.connect(_on_shiny_seen)
		_shiny_mgr.shiny_ambient_ping.connect(_on_shiny_ping)
		_shiny_mgr.shaking_grass_spawned.connect(_on_shaking_grass_spawned)

	_spawn_initial_wildlife()
	_spawn_bw2_camp_landmarks()
	_setup_overworld_systems()


func _spawn_bw2_camp_landmarks() -> void:
	# Place transparent BW2 Poké Center, Paleo Lab, Nurse Joy, Prof. Von Valencius, Rival Rowan & Item Balls
	var props := [
		{ "path": "res://assets/buildings/bw2_pokecenter.png", "pos": Vector3(-1.5, 1.45, -5.2), "px": 0.011, "billboard": BaseMaterial3D.BILLBOARD_FIXED_Y },
		{ "path": "res://assets/buildings/bw2_paleo_lab.png", "pos": Vector3(-10.8, 1.55, -5.6), "px": 0.011, "billboard": BaseMaterial3D.BILLBOARD_FIXED_Y },
		{ "path": "res://assets/characters/main_characters/overworld/nurse_joy_down.png", "pos": Vector3(-1.5, 0.56, -2.5), "px": 0.012, "billboard": BaseMaterial3D.BILLBOARD_ENABLED },
		{ "path": "res://assets/characters/main_characters/overworld/professor_down.png", "pos": Vector3(-5.8, 0.56, -2.2), "px": 0.012, "billboard": BaseMaterial3D.BILLBOARD_ENABLED },
		{ "path": "res://assets/characters/main_characters/overworld/rowan_down.png", "pos": Vector3(3.6, 0.56, -1.8), "px": 0.012, "billboard": BaseMaterial3D.BILLBOARD_ENABLED },
		{ "path": "res://assets/buildings/bw2_itemball.png", "pos": Vector3(5.8, 0.30, 3.2), "px": 0.008, "billboard": BaseMaterial3D.BILLBOARD_ENABLED },
		{ "path": "res://assets/buildings/bw2_itemball.png", "pos": Vector3(-6.2, 0.30, 4.6), "px": 0.008, "billboard": BaseMaterial3D.BILLBOARD_ENABLED },
	]
	for entry in props:
		var tex := BW2SpriteAtlas.load_tex(str(entry["path"]))
		if tex == null:
			continue
		var spr := Sprite3D.new()
		spr.texture = tex
		spr.position = entry["pos"]
		spr.pixel_size = float(entry["px"])
		spr.billboard = int(entry["billboard"])
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		add_child(spr)


func _setup_overworld_systems() -> void:
	# 1. Pause Menu (Esc) with live party & Nature Mint popup
	_pause_menu = OverworldPauseMenu.new()
	add_child(_pause_menu)

	# 2. Healing Hub (Fernhollow Camp Plaza) with Storage Box & Shop popups
	_healing_hub = HealingHub.new()
	_healing_hub.hub_name = "FERNHOLLOW CAMP"
	_healing_hub.global_position = Vector2(HUB_WORLD_POS.x, HUB_WORLD_POS.z)
	_healing_hub.respawn_offset = Vector2(0.0, 2.3)
	_healing_hub.allow_storage_box = true
	_healing_hub.allow_shop = true
	add_child(_healing_hub)

	# 3. Compact overworld HUD & interaction prompt
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 20
	add_child(_hud_layer)

	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 18
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.06, 0.07, 0.11, 0.86)
	top_sb.border_color = Color(0.88, 0.66, 0.20, 0.9)
	top_sb.border_width_bottom = 1
	top_sb.anti_aliasing = false
	top_sb.content_margin_left = 6
	top_sb.content_margin_right = 6
	top_bar.add_theme_stylebox_override("panel", top_sb)
	_hud_layer.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_bar.add_child(top_hbox)

	var controls_lbl := Label.new()
	controls_lbl.text = "WASD Move | ESC Party/Mints | B Battle | C Catch"
	controls_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_lbl.add_theme_font_size_override("font_size", 7)
	controls_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
	top_hbox.add_child(controls_lbl)

	_hud_wallet_label = Label.new()
	_hud_wallet_label.text = "%dG" % GameState.wallet
	_hud_wallet_label.add_theme_font_size_override("font_size", 7)
	_hud_wallet_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	top_hbox.add_child(_hud_wallet_label)

	_hud_prompt_label = Label.new()
	_hud_prompt_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hud_prompt_label.offset_top = -22
	_hud_prompt_label.offset_bottom = -4
	_hud_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_prompt_label.add_theme_font_size_override("font_size", 8)
	_hud_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.48))
	_hud_prompt_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_hud_prompt_label.add_theme_constant_override("outline_size", 2)
	_hud_prompt_label.visible = false
	_hud_layer.add_child(_hud_prompt_label)

	_hud_toast_label = Label.new()
	_hud_toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hud_toast_label.offset_top = 22
	_hud_toast_label.offset_bottom = 38
	_hud_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_toast_label.add_theme_font_size_override("font_size", 8)
	_hud_toast_label.add_theme_color_override("font_color", Color(0.55, 0.98, 0.78))
	_hud_toast_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_hud_toast_label.add_theme_constant_override("outline_size", 2)
	_hud_toast_label.visible = false
	_hud_layer.add_child(_hud_toast_label)

	if not GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.connect(_on_wallet_changed)


func _exit_tree() -> void:
	if GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.disconnect(_on_wallet_changed)


func _on_wallet_changed(new_balance: int) -> void:
	if _hud_wallet_label != null:
		_hud_wallet_label.text = "%dG" % new_balance


func _show_toast(msg: String, duration: float = 2.6) -> void:
	if _hud_toast_label == null:
		return
	_hud_toast_label.text = msg
	_hud_toast_label.visible = true
	_toast_timer = duration

func _spawn_initial_wildlife() -> void:
	for i in range(WILD_SPAWN_SLOTS.size()):
		var slot: Vector3 = WILD_SPAWN_SLOTS[i]
		var rolled: Dictionary = _spawner.roll_wild_encounter() if _spawner else {}
		var fallback: Dictionary = ROSTER_FALLBACK[i % ROSTER_FALLBACK.size()]
		var species_id: String = str(rolled.get("head_id", fallback["id"]))
		var traits: Dictionary = _shiny_mgr.roll_wild_traits(false, true) if _shiny_mgr else {"shiny": false, "hidden": false, "shiny_scheme": "aurora"}

		var spr := Sprite3D.new()
		spr.name = "Wild_%d_%s" % [i, species_id]
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.pixel_size = 0.022
		spr.position = slot

		var tex: Texture2D = null
		if not species_id.is_valid_int():
			tex = BW2SpriteAtlas.get_species_texture(species_id)
		if tex == null:
			tex = rolled.get("texture", null)
		if tex == null:
			tex = PrimalSpriteAnimator.load_species_texture(species_id, "idle", false)
		if tex == null:
			tex = PrimalSpriteAnimator.load_species_texture(str(fallback["id"]), "idle", false)

		if tex != null and traits.get("shiny", false) and _shiny_mgr:
			var img := tex.get_image()
			if img != null:
				var repainted := _shiny_mgr.repaint_shiny_image(img, str(traits.get("shiny_scheme", "aurora")))
				tex = ImageTexture.create_from_image(repainted)

		spr.texture = tex
		add_child(spr)

		if traits.get("shiny", false):
			var glint := OmniLight3D.new()
			glint.light_color = Color(1.0, 0.88, 0.35)
			glint.light_energy = 1.6
			glint.omni_range = 3.2
			spr.add_child(glint)

		_wilds.append({
			"node": spr,
			"id": species_id,
			"name": str(rolled.get("name", fallback["name"])),
			"gait": str(fallback["gait"]),
			"home": slot,
			"pos": slot,
			"bob_offset": float(i) * 1.13,
			"shiny": bool(traits.get("shiny", false)),
			"hidden": bool(traits.get("hidden", false)),
			"shiny_scheme": str(traits.get("shiny_scheme", "aurora")),
			"shiny_heard": false,
			"shiny_ping_t": 0.0,
		})

func _process(delta: float) -> void:
	_sim_time += delta
	if _shiny_mgr:
		_shiny_mgr.step_shaking_grass(delta, _grass_tiles)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _hud_toast_label != null:
			_hud_toast_label.visible = false

	if _player != null and _hud_prompt_label != null:
		var hub_dist := Vector2(_player.global_position.x - HUB_WORLD_POS.x, _player.global_position.z - HUB_WORLD_POS.z).length()
		_near_healing_hub = hub_dist < 3.6
		var grotto_near := _grotto_node != null and _player.global_position.distance_to(_grotto_node.global_position) < 2.6
		if _healing_hub != null and _healing_hub._has_open_popup():
			_hud_prompt_label.visible = false
		elif _near_healing_hub:
			_hud_prompt_label.text = "[ENTER / E] REST AT FERNHOLLOW HUB (HEAL • STORAGE BOX • SHOP)"
			_hud_prompt_label.visible = true
		elif grotto_near:
			_hud_prompt_label.text = "[ENTER / E] INSPECT HIDDEN GROTTO"
			_hud_prompt_label.visible = true
		else:
			_hud_prompt_label.visible = false

	for w in _wilds:
		var node: Sprite3D = w["node"]
		if node == null:
			continue
		var home: Vector3 = w["home"]
		var offset := Vector3(sin(_sim_time * 0.7 + w["bob_offset"]) * 1.1, 0.0, cos(_sim_time * 0.5 + w["bob_offset"]) * 0.9)
		var pos := home + offset
		w["pos"] = pos
		var pose := _animator.compute_pose(w["gait"], _sim_time, w["bob_offset"], 1.0, {"moving": true}, true)
		node.position = Vector3(pos.x, pos.y - pose["bob"] * 0.008, pos.z)
		node.scale = Vector3(absf(pose["scale"].x), pose["scale"].y, 1.0)
		if _player and _shiny_mgr:
			_shiny_mgr.update_shiny_cue(delta, _player.global_position, w)

func _unhandled_input(event: InputEvent) -> void:
	if _healing_hub != null and _healing_hub._has_open_popup():
		return
	var interact_pressed: bool = event.is_action_pressed("ui_accept") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if interact_pressed and _player != null:
		if _near_healing_hub and _healing_hub != null:
			get_viewport().set_input_as_handled()
			_healing_hub.interact()
			return
		if _grotto_node != null and _player.global_position.distance_to(_grotto_node.global_position) < 2.6:
			get_viewport().set_input_as_handled()
			var outcome := _shiny_mgr.roll_hidden_grotto_outcome() if _shiny_mgr else {"kind": "item", "label": "Amber Shard!"}
			_show_toast(str(outcome.get("label", "Hidden Grotto!")))
			if outcome.get("kind") == "battle":
				get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
			return

	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_B:
			get_viewport().set_input_as_handled()
			get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
		elif key == KEY_C:
			get_viewport().set_input_as_handled()
			var species_pool := ["kindlony", "finnyx", "cycylo"]
			var pick: String = species_pool[randi() % species_pool.size()]
			var lv := randi_range(4, 15)
			var caught := GameState.add_caught_creature(GameState.create_creature(pick, lv), true)
			var dest := "PARTY" if str(caught.get("destination", "")) == "party" else "STORAGE BOX"
			_show_toast("Caught Lv.%d %s -> Sent to %s!" % [lv, pick.capitalize(), dest])
			BattleSFX.play_cue("confirm", self)

func _on_shiny_seen(spawn_data: Dictionary) -> void:
	print("[LET'S GO SHINY CHIME] Wild Shiny %s (%s palette) spotted nearby!" % [spawn_data.get("name", "?"), spawn_data.get("shiny_scheme", "aurora")])

func _on_shiny_ping(world_pos: Vector3) -> void:
	print("[SHINY AMBIENT PING] Golden sparkle glint at %s" % str(world_pos))

func _on_shaking_grass_spawned(tile_pos: Vector2i) -> void:
	if _active_shake_marker == null:
		_active_shake_marker = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.85, 0.55, 0.85)
		_active_shake_marker.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.82, 0.96, 0.32, 0.85)
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.84, 0.22)
		mat.emission_energy_multiplier = 0.8
		_active_shake_marker.material_override = mat
		add_child(_active_shake_marker)
	_active_shake_marker.position = Vector3(float(tile_pos.x), 0.35, float(tile_pos.y))
	print("[B2W2 SHAKING GRASS] Tall ferns rustling violently at tile %s!" % str(tile_pos))
