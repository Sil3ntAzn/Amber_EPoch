class_name BerrySoilPatch
extends StaticBody2D

## Gen 3/4 Berry Planting & Watering Soil Plot + Gen 8 Shake-Risk Canopy Ambush Tree.
## Cycles cleanly across 5 visual stages tracked in GameState.berry_plots[plot_id]:
##   0: Empty Loamy Soil (walkable, dark damp tint when watered)
##   1: Planted Seed Mound (walkable buried mound)
##   2: Sprout (tight solid trunk StaticBody2D; small prehistoric fern shoot)
##   3: Flowering Sapling (tight solid trunk; taller stem with colored berry buds)
##   4: Full Ripe Tree (tight solid trunk; lush canopy with colored berries, wind sway & Gen 8 Shake Loop)

signal tree_harvested(plot_id: String, berry_id: String, quantity: int)
signal tree_shaken(is_ripe_harvest: bool, intensity: float)
signal visual_state_changed(is_ripe: bool)
signal plot_stage_changed(stage: int, is_watered: bool)
signal plot_watered(plot_id: String)
signal shake_warning_cue(plot_id: String, shake_count: int)
signal canopy_ambush_triggered(plot_id: String, species_id: String, shaken_pile: int)

const SPRITE_DIR: String = "res://assets/props/berry_trees"
const HARVESTED_SPRITE_PATH: String = "res://assets/props/berry_trees/berry_tree_harvested.png"
const BATTLE_SCENE_PATH: String = "res://scenes/arena_battle.tscn"

static var _tex_cache: Dictionary = {}

@export var tree_id: String = ""
@export var plot_id: String = ""
@export_enum("oran_sap_berry", "amber_sitrus_berry", "cinder_pecha_berry", "frost_cheri_berry", "lum_amber_berry", "swift_salac_berry") var berry_id: String = "oran_sap_berry"
@export_enum("EMPTY", "SEED", "SPROUT", "SAPLING", "RIPE") var initial_stage: int = 0
@export var era_theme: String = "Triassic"
@export var ripe_texture: Texture2D
@export var harvested_texture: Texture2D
@export var auto_save_on_harvest: bool = true
@export var launch_battle_on_ambush: bool = true
@export var pixel_font: Font

var _col: CollisionShape2D = null
var _soil_interact_area: Area2D = null
var _sprite: Sprite2D = null
var _ui_layer: CanvasLayer = null
var _banner_layer: CanvasLayer = null

var _anim_t: float = 0.0
var _shake_timer: float = 0.0
var _shake_intensity: float = 1.0
var _sway_phase: float = 0.0

var _stage: int = 0
var _is_watered: bool = false
var _is_mulched: bool = false
var _active_berry_id: String = ""

# Active Gen 8 Shake-Risk session fields
var _shake_session_active: bool = false
var _shake_count: int = 0
var _shaken_pile: int = 0
var _active_player: OverworldPlayer = null
var _last_ambush_context: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("berry_trees"):
		add_to_group("berry_trees")
	if not is_in_group("berry_plots"):
		add_to_group("berry_plots")

	if plot_id.strip_edges().is_empty():
		if not tree_id.strip_edges().is_empty():
			plot_id = tree_id.strip_edges().to_lower()
		else:
			var parent_nm: String = str(get_parent().name) if get_parent() != null else "zone"
			plot_id = ("plot_%s_%s" % [parent_nm, str(name)]).to_lower()
	else:
		plot_id = plot_id.strip_edges().to_lower()
	if tree_id.strip_edges().is_empty():
		tree_id = plot_id

	_sway_phase = float(absi(plot_id.hash() % 100)) * 0.063
	_ensure_structure()

	if GameState != null:
		GameState.ensure_berry_plot(plot_id, berry_id, initial_stage)
		if not GameState.berry_plot_changed.is_connected(_on_game_state_plot_changed):
			GameState.berry_plot_changed.connect(_on_game_state_plot_changed)
		if not GameState.berry_tree_changed.is_connected(_on_game_state_berry_tree_changed):
			GameState.berry_tree_changed.connect(_on_game_state_berry_tree_changed)

	refresh_plot_state()


func _exit_tree() -> void:
	if GameState != null:
		if GameState.berry_plot_changed.is_connected(_on_game_state_plot_changed):
			GameState.berry_plot_changed.disconnect(_on_game_state_plot_changed)
		if GameState.berry_tree_changed.is_connected(_on_game_state_berry_tree_changed):
			GameState.berry_tree_changed.disconnect(_on_game_state_berry_tree_changed)
	_close_modal_ui(true)


func _ensure_structure() -> void:
	# Tight solid trunk collider (active ONLY for Sprout / Sapling / Full Ripe Tree!)
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(14.0, 10.0)
		_col.shape = shape
		_col.position = Vector2(0.0, 3.0)
		add_child(_col)

	# Walkable Area2D interact proxy for Empty Loamy Soil & Seed Mound (detectable by [E] ray/overlap without blocking!)
	_soil_interact_area = get_node_or_null("SoilInteractProxy") as Area2D
	if _soil_interact_area == null:
		var proxy := _SoilInteractProxy.new()
		proxy.name = "SoilInteractProxy"
		proxy.owner_patch = self
		var acol := CollisionShape2D.new()
		var ashape := RectangleShape2D.new()
		ashape.size = Vector2(20.0, 16.0)
		acol.shape = ashape
		proxy.add_child(acol)
		add_child(proxy)
		_soil_interact_area = proxy

	_sprite = get_node_or_null("TreeSprite") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "TreeSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.centered = true
		_sprite.offset = Vector2(0.0, -11.0)
		add_child(_sprite)


func get_plot_stage() -> int:
	if GameState == null:
		return _stage
	var p := GameState.ensure_berry_plot(plot_id, berry_id, initial_stage)
	return int(p.get("stage", initial_stage))


func is_plot_watered() -> bool:
	if GameState == null:
		return _is_watered
	var p := GameState.ensure_berry_plot(plot_id, berry_id, initial_stage)
	return bool(p.get("is_watered", false))


func is_plot_mulched() -> bool:
	if GameState == null:
		return _is_mulched
	var p := GameState.ensure_berry_plot(plot_id, berry_id, initial_stage)
	return bool(p.get("mulched", false))


func get_active_berry_id() -> String:
	if GameState == null:
		return _active_berry_id if not _active_berry_id.is_empty() else berry_id
	var p := GameState.ensure_berry_plot(plot_id, berry_id, initial_stage)
	var bid := str(p.get("berry_id", "")).strip_edges().to_lower()
	return bid if not bid.is_empty() else berry_id


func is_ripe() -> bool:
	return get_plot_stage() == GameState.BerryPlotStage.RIPE


func get_berry_color() -> Color:
	var bid := get_active_berry_id()
	var meta: Dictionary = GameState.get_berry_data(bid) if GameState != null else {}
	return meta.get("berry_color", Color(0.24, 0.64, 0.98)) as Color


func get_stage_sprite_height_m() -> float:
	match _stage:
		GameState.BerryPlotStage.EMPTY:
			return 0.42
		GameState.BerryPlotStage.SEED:
			return 0.54
		GameState.BerryPlotStage.SPROUT:
			return 0.92
		GameState.BerryPlotStage.SAPLING:
			return 1.56
		_:
			return 2.30


func get_current_stage_texture() -> Texture2D:
	var bid := get_active_berry_id()
	if _stage == GameState.BerryPlotStage.RIPE and ripe_texture != null:
		return ripe_texture
	return resolve_stage_texture(bid, _stage, _is_watered, _is_mulched)


func get_state_texture(ripe: bool) -> Texture2D:
	if ripe:
		return ripe_texture if ripe_texture != null else resolve_stage_texture(get_active_berry_id(), GameState.BerryPlotStage.RIPE, _is_watered, _is_mulched)
	return get_current_stage_texture()


static func resolve_stage_texture(b_id: String, stage: int, is_watered: bool, is_mulched: bool = false) -> Texture2D:
	var clean_id := b_id.strip_edges().to_lower()
	var key := "%s|%d|%d|%d" % [clean_id if stage >= 3 else "soil", stage, 1 if is_watered else 0, 1 if is_mulched else 0]
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D

	# Stage 0 (Empty Loamy Soil): prefer handcrafted cedar-framed Berry-Planting Plot PNGs on disk!
	if stage == GameState.BerryPlotStage.EMPTY:
		var empty_path := "%s/berry_plot_empty_%s.png" % [SPRITE_DIR, "wet" if is_watered else ("mulched" if is_mulched else "dry")]
		if ResourceLoader.exists(empty_path):
			var loaded_e := ResourceLoader.load(empty_path) as Texture2D
			if loaded_e != null:
				_tex_cache[key] = loaded_e
				return loaded_e

	# Stage 4 (Full Ripe Tree): prefer custom hand-crafted pixel-art tree PNGs on disk
	if stage == GameState.BerryPlotStage.RIPE:
		var res_path := "%s/berry_tree_%s.png" % [SPRITE_DIR, clean_id]
		if ResourceLoader.exists(res_path):
			var loaded := ResourceLoader.load(res_path) as Texture2D
			if loaded != null:
				_tex_cache[key] = loaded
				return loaded

	var tex := _build_stage_pixel_texture(clean_id, stage, is_watered, is_mulched)
	_tex_cache[key] = tex
	return tex


static func _build_stage_pixel_texture(b_id: String, stage: int, is_watered: bool, is_mulched: bool = false) -> ImageTexture:
	## Crisp 32x40 TEXTURE_FILTER_NEAREST Octopath × BW2 pixel-art sprites for all 5 Berry Growth Stages!
	var img := Image.create(32, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.11, 0.08, 0.06, 1.0)
	var soil_main := Color(0.20, 0.12, 0.08, 1.0) if is_watered else Color(0.42, 0.29, 0.19, 1.0)
	var soil_hi := Color(0.28, 0.18, 0.12, 1.0) if is_watered else Color(0.54, 0.39, 0.26, 1.0)
	var soil_dk := Color(0.13, 0.07, 0.05, 1.0) if is_watered else Color(0.28, 0.19, 0.12, 1.0)
	var bark := Color(0.44, 0.28, 0.17, 1.0)
	var bark_hi := Color(0.56, 0.38, 0.24, 1.0)
	var leaf_dk := Color(0.16, 0.38, 0.18, 1.0)
	var leaf := Color(0.26, 0.56, 0.24, 1.0)
	var leaf_hi := Color(0.42, 0.72, 0.32, 1.0)
	var bcol := Color(0.24, 0.64, 0.98, 1.0)
	if GameState != null and GameState.BERRIES.has(b_id):
		bcol = (GameState.BERRIES[b_id] as Dictionary).get("berry_color", bcol) as Color
	var bcol_hi := bcol.lightened(0.35)

	# Grounded loamy volcanic soil bed (present on all stages, darker & damp when watered!)
	for y in range(31, 39):
		for x in range(4, 28):
			var dx := (float(x) - 15.5) / 11.2
			var dy := (float(y) - 35.0) / 3.6
			var d := dx * dx + dy * dy
			if d <= 1.0:
				if d > 0.78:
					img.set_pixel(x, y, ink)
				elif ((x + y) % 5 == 0):
					img.set_pixel(x, y, soil_hi)
				elif ((x * 3 + y) % 7 == 0):
					img.set_pixel(x, y, soil_dk)
				else:
					img.set_pixel(x, y, soil_main)
	if is_watered:
		# Subtle damp water sheen speckles on wet soil
		for sp in [Vector2i(10, 34), Vector2i(16, 36), Vector2i(21, 34)]:
			img.set_pixel(sp.x, sp.y, Color(0.46, 0.78, 0.92, 0.85))
	if is_mulched:
		# Rich volcanic ash-amber mineral flecks indicating active Rich Volcanic Mulch!
		for mp in [Vector2i(8, 35), Vector2i(13, 33), Vector2i(18, 35), Vector2i(23, 35), Vector2i(15, 37)]:
			img.set_pixel(mp.x, mp.y, Color(0.96, 0.68, 0.24, 0.95))

	match stage:
		GameState.BerryPlotStage.EMPTY:
			# Soft loamy furrows ready for planting
			for fx in [9, 13, 17, 21]:
				img.set_pixel(fx, 34, soil_dk)
				img.set_pixel(fx + 1, 35, soil_dk)

		GameState.BerryPlotStage.SEED:
			# Buried volcanic seed mound with tiny amber sprout tip
			for y in range(27, 35):
				for x in range(10, 22):
					var dx := (float(x) - 15.5) / 5.4
					var dy := (float(y) - 32.2) / 4.2
					var d := dx * dx + dy * dy
					if d <= 1.0:
						img.set_pixel(x, y, ink if d > 0.72 else (soil_hi if y < 31 else soil_main))
			img.set_pixel(15, 27, leaf_hi)
			img.set_pixel(16, 27, leaf)
			img.set_pixel(15, 26, bcol_hi)

		GameState.BerryPlotStage.SPROUT:
			# Prehistoric twin fern shoot emerging from soil!
			for y in range(24, 34):
				img.set_pixel(15, y, leaf_dk)
				img.set_pixel(16, y, leaf)
			# Left & right unfurling fern fronds
			for dx in range(1, 7):
				var ly := 25 - int(dx / 2)
				img.set_pixel(15 - dx, ly, leaf)
				img.set_pixel(15 - dx, ly - 1, leaf_hi)
				img.set_pixel(15 - dx, ly + 1, leaf_dk)
				img.set_pixel(16 + dx, ly, leaf)
				img.set_pixel(16 + dx, ly - 1, leaf_hi)
				img.set_pixel(16 + dx, ly + 1, leaf_dk)
			# Crisp dark ink tips
			img.set_pixel(8, 22, ink)
			img.set_pixel(23, 22, ink)
			img.set_pixel(15, 21, leaf_hi)
			img.set_pixel(16, 21, leaf_hi)

		GameState.BerryPlotStage.SAPLING:
			# Taller woody stem + leafy prehistoric mid-canopy + colored berry blossom buds!
			for y in range(19, 34):
				img.set_pixel(14, y, ink)
				img.set_pixel(15, y, bark)
				img.set_pixel(16, y, bark_hi)
				img.set_pixel(17, y, ink)
			for y in range(9, 23):
				for x in range(7, 25):
					var dx := (float(x) - 15.5) / 8.2
					var dy := (float(y) - 16.0) / 6.6
					var d := dx * dx + dy * dy
					if d <= 1.0:
						img.set_pixel(x, y, ink if d > 0.80 else (leaf_hi if y < 14 else (leaf if y < 19 else leaf_dk)))
			# Colored berry buds blooming on the sapling!
			for bp in [Vector2i(11, 14), Vector2i(16, 11), Vector2i(20, 15), Vector2i(14, 18)]:
				img.set_pixel(bp.x, bp.y, bcol)
				img.set_pixel(bp.x + 1, bp.y, bcol_hi)
				img.set_pixel(bp.x, bp.y + 1, bcol)

		_: # Full Ripe Tree fallback
			for y in range(19, 34):
				for x in range(13, 19):
					img.set_pixel(x, y, ink if (x == 13 or x == 18) else (bark_hi if x == 16 else bark))
			for y in range(3, 23):
				for x in range(4, 28):
					var dx := (float(x) - 15.5) / 11.4
					var dy := (float(y) - 13.0) / 9.4
					var d := dx * dx + dy * dy
					if d <= 1.0:
						img.set_pixel(x, y, ink if d > 0.84 else (leaf_hi if y < 10 else (leaf if y < 17 else leaf_dk)))
			for bp in [Vector2i(10, 13), Vector2i(16, 8), Vector2i(22, 13), Vector2i(13, 18), Vector2i(19, 17)]:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						img.set_pixel(bp.x + dx, bp.y + dy, bcol_hi if (dx == 0 and dy == -1) else bcol)

	return ImageTexture.create_from_image(img)


static func clear_cache() -> void:
	_tex_cache.clear()


func refresh_plot_state() -> void:
	var prev_stage := _stage
	var prev_wet := _is_watered
	var prev_mulch := _is_mulched
	_stage = get_plot_stage()
	_is_watered = is_plot_watered()
	_is_mulched = is_plot_mulched()
	_active_berry_id = get_active_berry_id()

	# Clean collision rule: Empty Soil (0) & Seed Mound (1) are WALKABLE; Sprout/Sapling/Tree (2/3/4) have solid trunk!
	var has_trunk := _stage >= GameState.BerryPlotStage.SPROUT
	collision_layer = 2 if has_trunk else 0
	if is_instance_valid(_col):
		_col.disabled = not has_trunk
	if is_instance_valid(_soil_interact_area):
		_soil_interact_area.set_deferred("monitorable", not has_trunk)

	if is_instance_valid(_sprite):
		_sprite.texture = get_current_stage_texture()

	if prev_stage != _stage or prev_wet != _is_watered or prev_mulch != _is_mulched:
		plot_stage_changed.emit(_stage, _is_watered)
	visual_state_changed.emit(_stage == GameState.BerryPlotStage.RIPE)
	queue_redraw()


func refresh_tree_state() -> void:
	refresh_plot_state()


func _on_game_state_plot_changed(changed_pid: String, _new_stage: int, _now_wet: bool) -> void:
	if changed_pid.strip_edges().to_lower() == plot_id:
		refresh_plot_state()


func _on_game_state_berry_tree_changed(changed_tid: String, _now_ripe: bool) -> void:
	if changed_tid.strip_edges().to_lower() == plot_id:
		refresh_plot_state()


func _process(delta: float) -> void:
	_anim_t += delta
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if is_instance_valid(_sprite):
			var decay := _shake_timer / 0.42
			_sprite.position.x = sin(_anim_t * 54.0) * (2.6 * _shake_intensity) * decay
			_sprite.rotation = sin(_anim_t * 48.0) * (0.09 * _shake_intensity) * decay
	elif is_instance_valid(_sprite):
		_sprite.position.x = 0.0
		var sway_amp := 0.028 if _stage == GameState.BerryPlotStage.RIPE else (0.018 if _stage >= GameState.BerryPlotStage.SPROUT else 0.0)
		_sprite.rotation = sin(_anim_t * 2.1 + _sway_phase) * sway_amp


# ==============================================================================
# Unified [E] Interaction Router (Plant -> Water -> Gen 8 Shake-Risk Harvest!)
# ==============================================================================

func interact(player: OverworldPlayer = null) -> void:
	if _shake_session_active:
		return
	refresh_plot_state()
	_active_player = player

	match _stage:
		GameState.BerryPlotStage.EMPTY:
			_open_plant_berry_modal(player)
		GameState.BerryPlotStage.SEED, GameState.BerryPlotStage.SPROUT, GameState.BerryPlotStage.SAPLING:
			_open_water_soil_modal(player)
		GameState.BerryPlotStage.RIPE:
			_begin_gen8_shake_session(player)


# --- 1. Gen 3/4 Planting Flow ---

func apply_mulch_direct() -> Dictionary:
	## Applies Rich Volcanic Mulch onto empty loamy soil (+2 yield & 50% faster growth).
	var res := GameState.apply_mulch_to_plot(plot_id, auto_save_on_harvest)
	if bool(res.get("ok", false)):
		refresh_plot_state()
		if AudioManager != null:
			AudioManager.play_world_sfx("berry_plant")
		_show_berry_banner("Spread Rich Volcanic Mulch! Next Berry planted here gets +2 yield & 50% faster growth!", Color(0.96, 0.68, 0.24))
	return res


func plant_berry_direct(chosen_berry_id: String, use_mulch: bool = false) -> Dictionary:
	## Programmatic / UI-confirmed berry planting into empty loamy soil (optionally applying Rich Volcanic Mulch).
	var res := GameState.plant_berry_in_plot(plot_id, chosen_berry_id, auto_save_on_harvest, use_mulch)
	if bool(res.get("ok", false)):
		refresh_plot_state()
		if AudioManager != null:
			AudioManager.play_world_sfx("berry_plant")
		var b_name := str(GameState.get_berry_data(chosen_berry_id).get("display_name", chosen_berry_id))
		var mulch_tag := " in Rich Volcanic Mulch!" if bool(res.get("mulched", false)) else " in the soft volcanic soil!"
		_show_berry_banner("Planted a %s%s" % [b_name, mulch_tag], get_berry_color())
	return res


func _open_plant_berry_modal(player: OverworldPlayer) -> void:
	var owned_berries: Array[Dictionary] = []
	var mulch_qty: int = int(GameState.bag.get("rich_volcanic_mulch", 0)) if GameState != null else 0
	var already_mulched: bool = is_plot_mulched()
	if GameState != null:
		for raw_bid in GameState.BERRIES.keys():
			var bid := str(raw_bid)
			var cnt := int(GameState.bag.get(bid, 0))
			if cnt > 0:
				var meta := GameState.BERRIES[bid] as Dictionary
				owned_berries.append({
					"id": bid,
					"name": str(meta.get("display_name", bid)),
					"count": cnt,
					"color": meta.get("berry_color", Color(0.9, 0.75, 0.3)) as Color,
				})

	if owned_berries.is_empty() and (mulch_qty <= 0 or already_mulched):
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor")
		_show_berry_banner("The volcanic soil is rich and soft. Bring any Berry in your Bag to plant here!", Color(0.76, 0.58, 0.36))
		return

	if is_instance_valid(player):
		player.set_movement_locked(true)
	var mulch_note := " [MULCHED: +2 YIELD, 50% FASTER]" if already_mulched else ""
	var vbox := _build_modal_shell("VOLCANIC SOIL PLOT%s" % mulch_note, "The volcanic soil is rich and soft. Plant a Berry?", Color(0.76, 0.58, 0.32))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0.0, 52.0)
	vbox.add_child(sc)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 3)
	sc.add_child(list_vb)
	var btns: Array[Button] = []
	if not already_mulched and mulch_qty > 0:
		var mulch_btn := _make_modal_btn("APPLY RICH VOLCANIC MULCH (x%d) [+2 YIELD]" % mulch_qty, Color(0.96, 0.68, 0.24))
		mulch_btn.pressed.connect(func() -> void:
			_close_modal_ui(true)
			apply_mulch_direct()
		)
		list_vb.add_child(mulch_btn)
		btns.append(mulch_btn)
	for entry in owned_berries:
		var bid: String = str(entry["id"])
		var btn := _make_modal_btn("PLANT %s  (x%d)" % [str(entry["name"]).to_upper(), int(entry["count"])], entry["color"] as Color)
		btn.pressed.connect(func() -> void:
			_close_modal_ui(true)
			plant_berry_direct(bid, false)
		)
		list_vb.add_child(btn)
		btns.append(btn)
	var cancel_btn := _make_modal_btn("CANCEL", Color(0.54, 0.62, 0.72))
	cancel_btn.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		_close_modal_ui(true)
	)
	vbox.add_child(cancel_btn)
	btns.append(cancel_btn)
	if not btns.is_empty():
		btns[0].call_deferred("grab_focus")


# --- 2. Gen 3/4 Watering Flow (Amber-Gourd Pail) ---

func water_plot_direct() -> Dictionary:
	## Programmatic / UI-confirmed watering with the Amber-Gourd Pail.
	var res := GameState.water_berry_plot(plot_id, auto_save_on_harvest)
	if bool(res.get("ok", false)):
		refresh_plot_state()
		if AudioManager != null:
			AudioManager.play_world_sfx("water_pour")
		_spawn_water_droplets_2d()
		plot_watered.emit(plot_id)
		_show_berry_banner("Watered the soil with the Amber-Gourd Pail! Growth doubled & bonus yield boosted!", Color(0.28, 0.84, 0.98))
	return res


func _open_water_soil_modal(player: OverworldPlayer) -> void:
	var stg_names: Array[String] = ["Loamy Soil", "Seed Mound", "Sprout", "Flowering Sapling", "Ripe Tree"]
	var stg_lbl: String = stg_names[clampi(_stage, 0, stg_names.size() - 1)]
	var b_name := str(GameState.get_berry_data(get_active_berry_id()).get("display_name", "Berry"))

	if GameState == null or not GameState.has_amber_gourd_pail():
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor")
		_show_berry_banner("A young %s %s is growing here. Ask Tala in Fernhollow or Ochre Town for the Amber-Gourd Pail." % [b_name, stg_lbl], Color(0.52, 0.86, 0.50))
		return

	if _is_watered:
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor")
		_show_berry_banner("The %s %s is soaking in damp volcanic soil! It's growing at 2x speed." % [b_name, stg_lbl], Color(0.32, 0.86, 0.98))
		return

	if is_instance_valid(player):
		player.set_movement_locked(true)
	var vbox := _build_modal_shell(
		"%s (%s)" % [b_name.to_upper(), stg_lbl.to_upper()],
		"Water the soil with the Amber-Gourd Pail? (Doubles growth speed & boosts berry yield!)",
		Color(0.28, 0.82, 0.96)
	)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vbox.add_child(row)

	var water_btn := _make_modal_btn("WATER SOIL", Color(0.24, 0.86, 0.98))
	water_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	water_btn.pressed.connect(func() -> void:
		_close_modal_ui(true)
		water_plot_direct()
	)
	row.add_child(water_btn)

	var leave_btn := _make_modal_btn("LEAVE IT", Color(0.56, 0.64, 0.72))
	leave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_btn.pressed.connect(func() -> void:
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		_close_modal_ui(true)
	)
	row.add_child(leave_btn)
	water_btn.call_deferred("grab_focus")


# --- 3. Gen 8 Shake-Risk Harvesting & Canopy Ambushes ---

static func get_ambush_chance_for_shake(shake_number: int) -> float:
	if shake_number <= 1:
		return 0.0
	if shake_number == 2:
		return 0.25
	if shake_number == 3:
		return 0.55
	return 0.85


static func _has_usable_party_pokemon() -> bool:
	if GameState == null or GameState.party.is_empty():
		return false
	for mon in GameState.party:
		if mon is Dictionary and not bool((mon as Dictionary).get("is_egg", false)) and int((mon as Dictionary).get("hp", 0)) > 0:
			return true
	return false


func _begin_gen8_shake_session(player: OverworldPlayer) -> void:
	if not _has_usable_party_pokemon():
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		_show_berry_banner("It's unsafe to shake Berry Trees without a partner Pokémon—wild creatures lurk in the canopy! Visit Prof. von Valencius's Lab first.", Color(0.96, 0.54, 0.24))
		if is_instance_valid(player):
			player.set_movement_locked(false)
		return
	_shake_session_active = true
	_shake_count = 0
	_shaken_pile = 0
	if is_instance_valid(player):
		player.set_movement_locked(true)
	var step_res := perform_shake_step(0) # First shake is ALWAYS safe (1-2 berries)!
	_open_shake_continue_modal(step_res)


func perform_shake_step(force_ambush: int = -1) -> Dictionary:
	## Executes one Gen 8 shake step. `force_ambush`: -1 = roll real odds, 0 = force safe, 1 = force canopy ambush!
	if not _has_usable_party_pokemon():
		_shake_session_active = false
		return { "ok": false, "ambushed": false, "reason": "no_pokemon", "shake_count": 0, "shaken_pile": 0 }
	_shake_count += 1
	var risk := get_ambush_chance_for_shake(_shake_count)
	var intensity := 1.0 if _shake_count == 1 else (1.45 if _shake_count == 2 else 1.95)
	_shake_intensity = intensity
	_shake_timer = 0.42 if _shake_count == 1 else 0.52

	if AudioManager != null:
		AudioManager.play_world_sfx("berry_shake")
	_spawn_harvest_particles()
	tree_shaken.emit(true, intensity)

	if _shake_count >= 2:
		shake_warning_cue.emit(plot_id, _shake_count)

	var triggered_ambush := false
	if force_ambush == 1:
		triggered_ambush = true
	elif force_ambush == 0:
		triggered_ambush = false
	else:
		triggered_ambush = (risk > 0.0 and randf() < risk)

	if triggered_ambush:
		var ambush_res := _trigger_canopy_ambush()
		return {
			"ambushed": true,
			"shake_count": _shake_count,
			"shaken_pile": _shaken_pile,
			"ambush": ambush_res,
		}

	var dropped: int = 2 if _shake_count == 3 else randi_range(1, 2)
	_shaken_pile += dropped
	return {
		"ambushed": false,
		"shake_count": _shake_count,
		"dropped": dropped,
		"shaken_pile": _shaken_pile,
		"next_risk": get_ambush_chance_for_shake(_shake_count + 1),
	}


func finish_harvest_stop() -> Dictionary:
	## Stops shaking safely, awards all shaken berries + watering/mulch bonus + 15% Fossilized Sap Chunk drop,
	## and transitions tree -> Empty Loamy Soil!
	var active_bid := get_active_berry_id()
	var was_watered_tree := false
	if GameState != null:
		var plot_snap := GameState.get_berry_plot(plot_id)
		was_watered_tree = bool(plot_snap.get("is_watered", false)) or int(plot_snap.get("watered_stages", 0)) > 0
	var bonus_yield: int = GameState.get_berry_plot_bonus_yield(plot_id) if GameState != null else 0
	var total_qty: int = maxi(1, _shaken_pile) + bonus_yield
	var sap_dropped := false
	if GameState != null:
		GameState.bag[active_bid] = int(GameState.bag.get(active_bid, 0)) + total_qty
		sap_dropped = GameState.roll_rare_tree_sap_drop(plot_id)
		# Save the cleared plot, berries and Guild credit in the same snapshot.
		GameState.clear_berry_plot_after_harvest(plot_id, berry_id, false)
		GameState.berry_harvested.emit(plot_id, active_bid, total_qty, was_watered_tree)
		if auto_save_on_harvest:
			GameState.save_game()

	_shake_session_active = false
	_close_modal_ui(true)
	refresh_plot_state()

	if AudioManager != null:
		AudioManager.play_world_sfx("sap_drop" if sap_dropped else "item_get")
	tree_harvested.emit(plot_id, active_bid, total_qty)

	var b_name := str(GameState.get_berry_data(active_bid).get("display_name", "Berry")) if GameState != null else "Berry"
	var bonus_tag := " (+%d soil bonus!)" % bonus_yield if bonus_yield > 0 else ""
	var sap_tag := " + Found a rare FOSSILIZED SAP CHUNK!" if sap_dropped else ""
	_show_berry_banner("Collected %d %s%s!%s" % [total_qty, b_name, bonus_tag, sap_tag], get_berry_color())
	return { "ok": true, "berry_id": active_bid, "quantity": total_qty, "water_bonus": bonus_yield, "sap_chunk_dropped": sap_dropped }


func _open_shake_continue_modal(step_res: Dictionary) -> void:
	if bool(step_res.get("ambushed", false)):
		return
	var b_name := str(GameState.get_berry_data(get_active_berry_id()).get("display_name", "Berry"))
	var dropped := int(step_res.get("dropped", 1))
	var next_risk_pct := int(round(float(step_res.get("next_risk", 0.25)) * 100.0))
	var tremor_note := ""
	if _shake_count == 2:
		tremor_note = " The canopy rustles nervously..."
	elif _shake_count >= 3:
		tremor_note = " (!) Something is rustling violently up in the branches!"

	var body := "Dropped %d %s (Pile: %d). More berries are still clinging to the branches! Shake the tree again?%s" % [
		dropped, b_name, _shaken_pile, tremor_note
	]
	var vbox := _build_modal_shell("BERRY TREE HARVEST (SHAKE #%d)" % _shake_count, body, get_berry_color())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	vbox.add_child(row)

	var shake_btn := _make_modal_btn("SHAKE AGAIN (%d%% RISK)" % next_risk_pct, Color(0.98, 0.64, 0.22) if next_risk_pct >= 50 else Color(0.94, 0.78, 0.30))
	shake_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shake_btn.pressed.connect(func() -> void:
		_close_modal_ui(false)
		var next_res := perform_shake_step(-1)
		if not bool(next_res.get("ambushed", false)):
			_open_shake_continue_modal(next_res)
	)
	row.add_child(shake_btn)

	var stop_btn := _make_modal_btn("STOP & COLLECT (%d)" % _shaken_pile, Color(0.32, 0.88, 0.56))
	stop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stop_btn.pressed.connect(func() -> void:
		finish_harvest_stop()
	)
	row.add_child(stop_btn)
	stop_btn.call_deferred("grab_focus")


func _pick_ambush_encounter() -> Dictionary:
	var z_id: String = GameState.current_zone_id if GameState != null else "route_1"
	return TreeEncounterTables.roll_canopy_ambush_encounter(z_id, era_theme)


func _trigger_canopy_ambush() -> Dictionary:
	_shake_session_active = false
	_close_modal_ui(false)

	var roll := _pick_ambush_encounter()
	var ambush_sp := str(roll.get("species_id", "microrapt"))
	var enc: Dictionary = roll.get("encounter", {}) as Dictionary
	var sp_name := str(enc.get("display_name", ambush_sp.capitalize()))
	var active_bid := get_active_berry_id()
	var total_pile := maxi(1, _shaken_pile) + (GameState.get_berry_plot_bonus_yield(plot_id) if GameState != null else 0)

	if AudioManager != null:
		AudioManager.play_world_sfx("exclamation_alert")
		AudioManager.play_cry(ambush_sp, 1.0)

	var ctx := {
		"mode": "wild",
		"is_berry_ambush": true,
		"ambush_plot_id": plot_id,
		"ambush_berry_id": active_bid,
		"ambush_native_berry_id": berry_id,
		"shaken_berries": total_pile,
		"zone_id": GameState.current_zone_id if GameState != null else "route_1",
		"habitat_id": GameState.current_habitat_id if GameState != null else "cycad_trail",
		"encounter": enc,
		"is_boss": false,
	}
	_last_ambush_context = ctx
	canopy_ambush_triggered.emit(plot_id, ambush_sp, total_pile)

	_show_berry_banner("(!) A wild %s dropped out of the canopy to defend its berries!" % sp_name, Color(1.0, 0.36, 0.24))

	if launch_battle_on_ambush and is_inside_tree() and GameState != null:
		var cur_scene_path := get_tree().current_scene.scene_file_path if get_tree().current_scene != null else "res://scenes/overworld/route_1.tscn"
		var ret_pos := _active_player.global_position if is_instance_valid(_active_player) else global_position + Vector2(0.0, 18.0)
		var ret_dir := _active_player.facing_dir if is_instance_valid(_active_player) else Vector2.DOWN
		GameState.snapshot_overworld_return_state(cur_scene_path, ret_pos, ret_dir)
		GameState.pending_battle_context = ctx
		var ambush_tw := create_tween()
		ambush_tw.tween_interval(0.65)
		ambush_tw.tween_callback(func() -> void:
			if is_instance_valid(_active_player):
				_active_player.set_movement_locked(false)
			GameState.transition_to_scene(BATTLE_SCENE_PATH, "", 0.24)
		)
	else:
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)

	return ctx


func get_last_ambush_context() -> Dictionary:
	return _last_ambush_context


# ==============================================================================
# Clean Obsidian & Antique-Gold Modal & VFX Helpers
# ==============================================================================

func _build_modal_shell(title_txt: String, body_txt: String, _accent: Color) -> VBoxContainer:
	_close_modal_ui(false)
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "BerryPlotModalLayer"
	_ui_layer.layer = 82
	add_child(_ui_layer)
	MesozoicUIStyle.push_modal_overlay(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
		root.theme = load("res://ui/amber_hd2d_theme.tres") as Theme
	_ui_layer.add_child(root)

	var panel := PanelContainer.new()
	panel.position = Vector2(36.0, 118.0)
	panel.size = Vector2(312.0, 108.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 7, true))
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var hdr := Label.new()
	hdr.text = title_txt
	hdr.add_theme_font_size_override("font_size", 7)
	hdr.add_theme_color_override("font_color", Color(0.96, 0.80, 0.36))
	vbox.add_child(hdr)

	var body := Label.new()
	body.text = body_txt
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 7)
	body.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	vbox.add_child(body)
	return vbox


func _make_modal_btn(label_txt: String, border_col: Color) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.custom_minimum_size = Vector2(0.0, 18.0)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
	var is_accent := (border_col.r > 0.80 and border_col.g > 0.55) or (border_col.g > 0.78)
	MesozoicUIStyle.style_bronze_button(b, fnt, 6, is_accent, false)
	return b


func _close_modal_ui(unlock_player: bool) -> void:
	if is_instance_valid(_ui_layer):
		MesozoicUIStyle.pop_modal_overlay(_ui_layer)
		_ui_layer.queue_free()
		_ui_layer = null
	if unlock_player and is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_ui_layer):
		return
	var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	if event.is_action_pressed("ui_cancel") or is_joy_b:
		get_viewport().set_input_as_handled()
		if _shake_session_active:
			finish_harvest_stop()
		else:
			_close_modal_ui(true)


func _spawn_harvest_particles() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var p := CPUParticles2D.new()
	p.global_position = global_position + Vector2(0.0, -14.0)
	p.z_index = 14
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 14
	p.lifetime = 0.55
	p.direction = Vector2(0.0, -1.0)
	p.spread = 95.0
	p.gravity = Vector2(0.0, 145.0)
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 62.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.2
	p.color = get_berry_color()
	get_parent().add_child(p)
	p.emitting = true
	if get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _spawn_water_droplets_2d() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var p := CPUParticles2D.new()
	p.global_position = global_position + Vector2(0.0, -10.0)
	p.z_index = 14
	p.one_shot = true
	p.explosiveness = 0.75
	p.amount = 18
	p.lifetime = 0.50
	p.direction = Vector2(0.0, 1.0)
	p.spread = 65.0
	p.gravity = Vector2(0.0, 180.0)
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 46.0
	p.scale_amount_min = 1.6
	p.scale_amount_max = 2.6
	p.color = Color(0.32, 0.86, 1.0, 0.92)
	get_parent().add_child(p)
	p.emitting = true
	if get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _show_berry_banner(message: String, accent: Color) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 78
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(22.0, 184.0)
	panel.size = Vector2(340.0, 44.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 6.0, 10.0, 6.0))
	_banner_layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	panel.add_child(lbl)

	var banner_ref := _banner_layer
	var close_banner := func() -> void:
		if is_instance_valid(banner_ref):
			banner_ref.queue_free()
		if _banner_layer == banner_ref:
			_banner_layer = null
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(close_banner)
	HD2DDialogueBox.attach_dismiss_on_confirm(banner_ref, tw, close_banner)


class _SoilInteractProxy extends Area2D:
	var owner_patch: BerrySoilPatch = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		monitoring = false
		monitorable = true
		if not is_in_group("interactables"):
			add_to_group("interactables")

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_patch):
			owner_patch.interact(player_node)
