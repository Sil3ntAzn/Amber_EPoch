class_name FossilDigSpot
extends StaticBody2D

## Overworld Fossil Excavation Node for volcanic basalt veins, dig sites, and ruins.
## Renders a cracked basalt outcrop with a procedural pulsing amber glint star.
## Checks GameState.collected_pickups on _ready() (auto-hides unless repeatable in Post-Game).
## On interact(), plays chipping/scanner SFX + particle burst, awards fossil_item_id,
## and shows a Gen 5 item-found banner pointing to Prof. von Valencius's Revival Matrix.

signal fossil_excavated(dig_spot_id: String, fossil_item_id: String)

@export var dig_spot_id: String = ""
@export var fossil_item_id: String = "amber_claw_fossil"
@export var is_repeatable_postgame: bool = false
@export var is_preserve_vein: bool = false
@export var use_underground_minigame: bool = false
@export var dig_wall_site_id: String = "amber_spine_pass"
@export var glint_color: Color = Color(1.0, 0.72, 0.22)
@export var rock_texture: Texture2D
@export var auto_save_on_dig: bool = true
@export var pixel_font: Font

var _col: CollisionShape2D = null
var _sprite: Sprite2D = null
var _banner_layer: CanvasLayer = null
var _t: float = 0.0
var _excavated_this_visit: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Layer 2: Solid world props
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("fossil_dig_spots"):
		add_to_group("fossil_dig_spots")

	_ensure_structure()
	refresh_spot_state()


func _ensure_structure() -> void:
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _col == null:
		_col = CollisionShape2D.new()
		_col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(12.0, 10.0)
		_col.shape = shape
		add_child(_col)

	if rock_texture != null:
		_sprite = get_node_or_null("RockSprite") as Sprite2D
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.name = "RockSprite"
			_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(_sprite)
		_sprite.texture = rock_texture


func can_excavate() -> bool:
	if _excavated_this_visit:
		return false
	if is_preserve_vein:
		return true
	var already_dug := GameState.is_pickup_collected(dig_spot_id)
	if already_dug:
		if is_repeatable_postgame and GameState.get_current_story_act() >= 4:
			return true
		return false
	return true


func refresh_spot_state() -> void:
	var avail := can_excavate()
	visible = avail
	if is_instance_valid(_col):
		_col.set_deferred("disabled", not avail)
		_col.disabled = not avail


var _active_dig_ui: FossilDigMiniGame = null


func interact(_player: OverworldPlayer = null) -> void:
	if not can_excavate() or is_instance_valid(_active_dig_ui):
		return

	if use_underground_minigame and is_inside_tree():
		if is_instance_valid(_player):
			_player.set_movement_locked(true)
		var dig_scene: PackedScene = load("res://ui/fossil_dig.tscn") as PackedScene
		var dig_ui: FossilDigMiniGame = (dig_scene.instantiate() as FossilDigMiniGame) if dig_scene != null else FossilDigMiniGame.new()
		_active_dig_ui = dig_ui
		dig_ui.generate_wall(dig_wall_site_id if not dig_wall_site_id.is_empty() else "amber_spine_pass")
		var host_parent: Node = get_tree().current_scene if (get_tree() != null and is_instance_valid(get_tree().current_scene)) else get_tree().root
		host_parent.add_child(dig_ui)
		dig_ui.closed.connect(func() -> void:
			_active_dig_ui = null
			if is_instance_valid(_player):
				_player.set_movement_locked(false)
		, CONNECT_ONE_SHOT)
		dig_ui.dig_completed.connect(func(outcome: String, loot: Array[String]) -> void:
			var regional := not FossilExcavation.specimen_for(dig_wall_site_id).is_empty()
			if regional and fossil_item_id not in loot:
				# Leaving with just a shard must never spend the local specimen.
				if auto_save_on_dig and not loot.is_empty():
					GameState.save_game()
				return
			if outcome == "exited_early" and loot.is_empty():
				return
			_excavated_this_visit = true
			if is_preserve_vein:
				for fid in loot:
					if not str(fid).strip_edges().is_empty():
						GameState.record_preserve_fossil(str(fid).strip_edges().to_lower())
			elif not dig_spot_id.strip_edges().is_empty():
				GameState.collected_pickups[dig_spot_id.strip_edges().to_lower()] = true
			if auto_save_on_dig:
				GameState.save_game()
			var first_id: String = fossil_item_id if regional or loot.is_empty() else loot[0]
			fossil_excavated.emit(dig_spot_id, first_id)
			refresh_spot_state()
		, CONNECT_ONE_SHOT)
		return

	_excavated_this_visit = true
	var f_key := fossil_item_id.strip_edges().to_lower()
	GameState.bag[f_key] = int(GameState.bag.get(f_key, 0)) + 1
	GameState.bag["amber_shard"] = int(GameState.bag.get("amber_shard", 0)) + 1
	GameState.fossil_walls_excavated += 1
	if is_preserve_vein:
		GameState.record_preserve_fossil(f_key)
	else:
		if not dig_spot_id.strip_edges().is_empty():
			GameState.collected_pickups[dig_spot_id.strip_edges().to_lower()] = true
			GameState.pickup_collected.emit(dig_spot_id.strip_edges().to_lower(), f_key, 1)
		if auto_save_on_dig:
			GameState.save_game()

	# Crisp rock-chipping / scanner chime + amber shard burst
	BattleSFX.play_cue("parry", self)
	BattleSFX.play_cue("buy", self)
	_spawn_excavation_particles()

	var f_meta: Dictionary = GameState.FOSSIL_CATALOG.get(f_key, {}) as Dictionary
	var f_name := str(f_meta.get("display_name", f_key.replace("_", " ").capitalize())).to_upper()
	_show_unearthed_banner("UNEARTHED %s + 1 AMBER SHARD! Bring Fossils to Prof. von Valencius's Amber-Extraction Vat." % f_name)

	fossil_excavated.emit(dig_spot_id, f_key)
	refresh_spot_state()


func _spawn_excavation_particles() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var p := CPUParticles2D.new()
	p.global_position = global_position
	p.z_index = 12
	p.one_shot = true
	p.explosiveness = 0.90
	p.amount = 18
	p.lifetime = 0.55
	p.direction = Vector2(0.0, -1.0)
	p.spread = 85.0
	p.gravity = Vector2(0.0, 120.0)
	p.initial_velocity_min = 28.0
	p.initial_velocity_max = 72.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.5
	p.color = glint_color
	get_parent().add_child(p)
	p.emitting = true
	if get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _show_unearthed_banner(message: String) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 78
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(18.0, 180.0)
	panel.size = Vector2(348.0, 48.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.15, 0.96)
	sb.border_color = glint_color
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_banner_layer.add_child(panel)

	var lbl := Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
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


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_sprite):
		# Cracked volcanic basalt rock formation
		draw_circle(Vector2(0.0, 5.0), 11.0, Color(0.02, 0.03, 0.05, 0.36))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-10.0, 5.0), Vector2(-11.0, -2.0), Vector2(-5.0, -8.0),
			Vector2(5.0, -9.0), Vector2(11.0, -2.0), Vector2(9.0, 5.0),
		]), Color(0.20, 0.22, 0.28))
		draw_line(Vector2(-4.0, -6.0), Vector2(2.0, 2.0), Color(0.08, 0.09, 0.13), 1.5)
		draw_line(Vector2(5.0, -5.0), Vector2(0.0, 0.0), Color(glint_color.r, glint_color.g, glint_color.b, 0.65), 1.5)

	# Procedural pulsing 4-point amber glint star
	var pulse := 0.35 + 0.65 * absf(sin(_t * 4.2))
	var sp := Vector2(2.0, -4.0)
	var arm := 4.0 + pulse * 4.0
	var col := Color(glint_color.r, glint_color.g, glint_color.b, 0.92 * pulse)
	draw_line(sp - Vector2(arm, 0.0), sp + Vector2(arm, 0.0), col, 1.5)
	draw_line(sp - Vector2(0.0, arm), sp + Vector2(0.0, arm), col, 1.5)
	draw_circle(sp, 1.6, Color(1.0, 1.0, 1.0, pulse))
