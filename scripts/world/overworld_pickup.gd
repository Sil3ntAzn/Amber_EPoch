class_name OverworldPickup
extends StaticBody2D

## One-time persistent overworld item ball / pickup. Removes itself immediately
## on _ready() if pickup_id is already recorded in GameState.collected_pickups.

signal picked_up(pickup_id: String, item_id: String, quantity: int)

@export var pickup_id: String = ""
@export var item_id: String = "potion"
@export var quantity: int = 1
@export var callout_font: Font


func _ready() -> void:
	if GameState.is_pickup_collected(pickup_id):
		queue_free()
		return
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("overworld_pickups"):
		add_to_group("overworld_pickups")


func interact(_player: OverworldPlayer = null) -> void:
	if GameState.is_pickup_collected(pickup_id):
		queue_free()
		return

	if not GameState.collect_pickup(pickup_id, item_id, quantity, true):
		return

	if AudioManager != null:
		AudioManager.play_jingle("item_get")
	else:
		BattleSFX.play_cue("buy", self)
	_spawn_pokemon_pickup_banner()
	picked_up.emit(pickup_id, item_id, quantity)
	queue_free()


func _spawn_pokemon_pickup_banner() -> void:
	## Authentic Pokémon Item-Found carved-bronze banner (non-blocking & dismissible, 0 StyleBoxFlat!)
	var host := get_tree().current_scene if (is_inside_tree() and get_tree() != null and get_tree().current_scene != null) else get_parent()
	if host == null or not is_inside_tree():
		return
	var trainer_nm := GameState.trainer_name.strip_edges().to_upper() if (GameState != null and not GameState.trainer_name.strip_edges().is_empty()) else "SCOUT"
	var disp_name := PokeBallDatabase.get_display_name(item_id).to_upper() if PokeBallDatabase.is_ball_item(item_id) else item_id.replace("_", " ").to_upper()
	var pocket_nm := GameState.get_item_bag_pocket_name(item_id) if GameState != null else "BAG"

	# Clean any previous pickup banner so rapid pickups stay crisp and never stack
	var old_layer := host.get_node_or_null("PokemonItemPickupBannerLayer")
	if is_instance_valid(old_layer):
		old_layer.queue_free()

	var cl := CanvasLayer.new()
	cl.name = "PokemonItemPickupBannerLayer"
	cl.layer = 74
	host.add_child(cl)

	var panel := PanelContainer.new()
	panel.name = "PokemonItemPickupBanner"
	panel.position = Vector2(44.0, 166.0)
	panel.size = Vector2(296.0, 44.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 6.0, 9.0, 6.0))
	cl.add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)

	var ico_wrap := PanelContainer.new()
	ico_wrap.custom_minimum_size = Vector2(26.0, 26.0)
	ico_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico_wrap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico_wrap.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 3.0, 3.0, 3.0))
	hb.add_child(ico_wrap)

	var ico := TextureRect.new()
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.custom_minimum_size = Vector2(18.0, 18.0)
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = HD2DMenuIcons.get_item_preview_icon(item_id, pocket_nm, MesozoicUIStyle.COL_AMBER_GOLD)
	ico_wrap.add_child(ico)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	var fnt: Font = callout_font if callout_font != null else MesozoicUIStyle.get_pixel_font()
	var l1 := Label.new()
	l1.name = "ItemPickupHeadline"
	l1.text = "%s found %dx %s!" % [trainer_nm, quantity, disp_name]
	l1.clip_text = true
	if fnt != null:
		l1.add_theme_font_override("font", fnt)
	l1.add_theme_font_size_override("font_size", 6)
	l1.add_theme_color_override("font_color", Color("#FFE47C"))
	l1.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.95))
	l1.add_theme_constant_override("shadow_offset_x", 1)
	l1.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(l1)

	var l2 := Label.new()
	l2.name = "ItemPickupPocketLine"
	l2.text = "Put %s in the %s pocket." % [disp_name, pocket_nm]
	l2.clip_text = true
	if fnt != null:
		l2.add_theme_font_override("font", fnt)
	l2.add_theme_font_size_override("font_size", 5)
	l2.add_theme_color_override("font_color", Color("#EFE6D2"))
	l2.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.95))
	l2.add_theme_constant_override("shadow_offset_x", 1)
	l2.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(l2)

	var close_banner := func() -> void:
		if is_instance_valid(cl):
			cl.queue_free()
	var tw := cl.create_tween()
	panel.modulate.a = 0.0
	tw.tween_property(panel, "modulate:a", 1.0, 0.14)
	tw.tween_interval(2.15)
	tw.tween_property(panel, "modulate:a", 0.0, 0.28)
	tw.tween_callback(close_banner)
	HD2DDialogueBox.attach_dismiss_on_confirm(cl, tw, close_banner)
