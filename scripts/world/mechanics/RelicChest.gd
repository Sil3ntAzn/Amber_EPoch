class_name RelicChest
extends Node3D

## Carved Aged-Bronze & Amber Overworld Held Relic Chest Prop
## (res://scenes/world/mechanics/RelicChest.tscn & res://scripts/world/mechanics/RelicChest.gd)
##
## - Enforces TEXTURE_FILTER_NEAREST pixel-art rendering with zero blurry DOF
## - Persists pickup flags in GameState.collected_relics (serialized in save/load)
## - Displays carved bronze-and-amber closed chest with glowing aura, opening cleanly when looted
## - Triggers a crisp Carved Aged-Bronze & Dark-Basalt 9-slice pickup toast:
##   "OBTAINED HELD RELIC — <RELIC NAME>" with 24x24 nearest-neighbor relic icon + chime SFX

signal relic_collected(relic_id: String, display_name: String, chest_id: String)

const CHEST_CLOSED_PATH: String = "res://assets/sprites/props/relic_chest_closed.png"
const CHEST_OPEN_PATH: String = "res://assets/sprites/props/relic_chest_open.png"

@export var relic_id: String = "eviolite"
@export var chest_id: String = ""

var is_collected: bool = false

var _chest_sprite: Sprite3D = null
var _sparkle_sprites: Array[Sprite3D] = []
var _beacon_light: OmniLight3D = null
var _toast_layer: CanvasLayer = null
var _closed_tex: Texture2D = null
var _open_tex: Texture2D = null
var _t: float = 0.0


func _ready() -> void:
	add_to_group("relic_chests")
	var clean_cid := chest_id.strip_edges().to_lower()
	if clean_cid.is_empty():
		var de := RelicDistributionDB.get_entry(relic_id)
		clean_cid = str(de.get("chest_id", "chest_%s" % relic_id.strip_edges().to_lower()))
		chest_id = clean_cid
	is_collected = GameState != null and GameState.is_relic_chest_collected(chest_id)
	_build_visuals()
	_apply_visual_state()


func _exit_tree() -> void:
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null


func _process(delta: float) -> void:
	_t += delta
	if not is_collected:
		for si in range(_sparkle_sprites.size()):
			var sp := _sparkle_sprites[si]
			if is_instance_valid(sp):
				var ph := _t * 2.6 + float(si) * 2.1
				sp.position.y = 0.88 + fmod(ph * 0.22, 0.56)
				sp.modulate.a = clampf(sin(fmod(ph * 0.22, 0.56) / 0.56 * PI) * 0.95, 0.0, 1.0)
		if is_instance_valid(_beacon_light):
			_beacon_light.light_energy = 1.65 + sin(_t * 3.4) * 0.25


func get_relic_entry() -> Dictionary:
	return RelicDistributionDB.get_entry(relic_id)


func interact(show_toast: bool = true, pin_toast: bool = false) -> Dictionary:
	return collect(show_toast, pin_toast)


func collect(show_toast: bool = true, pin_toast: bool = false) -> Dictionary:
	## Opens the carved bronze-and-amber Relic Chest, persists to GameState.collected_relics,
	## plays chime SFX, and displays the "OBTAINED HELD RELIC — <RELIC NAME>" toast!
	var entry := get_relic_entry()
	var dname := str(entry.get("display_name", relic_id.replace("_", " ").capitalize()))
	if is_collected:
		return {
			"ok": true,
			"already_collected": true,
			"relic_id": relic_id,
			"chest_id": chest_id,
			"display_name": dname,
		}

	var grant_res: Dictionary = {}
	if GameState != null:
		grant_res = GameState.grant_held_relic(relic_id, "overworld_chest", chest_id, true)
	is_collected = true
	_apply_visual_state()

	if AudioManager != null:
		AudioManager.play_jingle("item_get")
		AudioManager.play_sfx("item_pickup", 0.02, -2.0)

	var final_name := str(grant_res.get("display_name", dname))
	var category := str(entry.get("category", "competitive"))

	if show_toast:
		show_pickup_toast(relic_id, final_name, category, pin_toast)

	relic_collected.emit(relic_id, final_name, chest_id)
	return {
		"ok": true,
		"already_collected": false,
		"relic_id": relic_id,
		"chest_id": chest_id,
		"display_name": final_name,
		"category": category,
		"banner_text": "OBTAINED HELD RELIC — %s" % final_name.to_upper(),
	}


func show_pickup_toast(
	picked_relic_id: String,
	display_name: String,
	category: String = "competitive",
	pinned: bool = false
) -> CanvasLayer:
	## Displays a crisp Carved Aged-Bronze & Dark-Basalt 9-slice Relic Pickup Toast
	## ("OBTAINED HELD RELIC — <RELIC NAME>") with 24x24 nearest-neighbor icon (0 StyleBoxFlat).
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null

	var rdata := RelicManager.get_relic_data(picked_relic_id)
	var accent_col: Color = rdata.get("color", Color("#F4A236")) as Color
	var cat_label := RelicDistributionDB.format_category_badge(category)
	var fnt := MesozoicUIStyle.get_pixel_font()

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "RelicChestPickupToastLayer"
	_toast_layer.layer = 88
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_layer.add_child(root)

	var card := PanelContainer.new()
	card.name = "RelicChestPickupToastCard"
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(262.0, 36.0)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.0
	card.anchor_bottom = 0.0
	card.offset_left = -131.0
	card.offset_right = 131.0
	card.offset_top = 34.0
	card.offset_bottom = 72.0
	card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 5.0, 9.0, 5.0)
	)
	root.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)

	var bezel := PanelContainer.new()
	bezel.custom_minimum_size = Vector2(24.0, 24.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 2.0, 2.0, 2.0, 2.0)
	)
	hb.add_child(bezel)

	var ico := TextureRect.new()
	ico.name = "RelicToastIcon"
	var relic_tex := RelicManager.get_relic_icon_texture(picked_relic_id)
	if relic_tex == null:
		relic_tex = HD2DMenuIcons.get_item_preview_icon(picked_relic_id, "RELICS", accent_col)
	ico.texture = relic_tex
	ico.custom_minimum_size = Vector2(18.0, 18.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_child(ico)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	var title_lbl := Label.new()
	title_lbl.name = "RelicToastTitleLabel"
	title_lbl.text = "OBTAINED HELD RELIC — %s" % display_name.to_upper()
	title_lbl.add_theme_font_override("font", fnt)
	title_lbl.add_theme_font_size_override("font_size", 6)
	title_lbl.add_theme_color_override("font_color", Color("#FFE688"))
	title_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(title_lbl)

	var desc_short := str(rdata.get("desc", "Equippable Held Relic stored in Bag."))
	if desc_short.length() > 78:
		desc_short = desc_short.left(76) + "…"
	var sub_lbl := Label.new()
	sub_lbl.name = "RelicToastSubLabel"
	sub_lbl.text = "%s · %s" % [cat_label, desc_short]
	sub_lbl.add_theme_font_override("font", fnt)
	sub_lbl.add_theme_font_size_override("font_size", 4)
	sub_lbl.add_theme_color_override("font_color", accent_col.lerp(Color("#F6EFE2"), 0.55))
	vb.add_child(sub_lbl)

	if not pinned and is_inside_tree():
		card.modulate.a = 0.0
		card.offset_top = 24.0
		card.offset_bottom = 62.0
		var toast_ref := _toast_layer
		var close_toast := func() -> void:
			if is_instance_valid(toast_ref):
				toast_ref.queue_free()
			if _toast_layer == toast_ref:
				_toast_layer = null
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(card, "modulate:a", 1.0, 0.16)
		tw.tween_property(card, "offset_top", 34.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "offset_bottom", 72.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_interval(2.8)
		tw.chain().tween_property(card, "modulate:a", 0.0, 0.28)
		tw.chain().tween_callback(close_toast)
		HD2DDialogueBox.attach_dismiss_on_confirm(toast_ref, tw, close_toast)
	return _toast_layer


func _apply_visual_state() -> void:
	if is_instance_valid(_chest_sprite):
		_chest_sprite.texture = _open_tex if is_collected else _closed_tex
		_chest_sprite.modulate = Color(0.84, 0.80, 0.76, 1.0) if is_collected else Color.WHITE
	for sp in _sparkle_sprites:
		if is_instance_valid(sp):
			sp.visible = not is_collected
	if is_instance_valid(_beacon_light):
		_beacon_light.light_energy = 0.32 if is_collected else 1.75


func _load_sprite_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var loaded := ResourceLoader.load(path)
		if loaded is Texture2D:
			return loaded as Texture2D
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			return ImageTexture.create_from_image(img)
	return null


func _build_visuals() -> void:
	## Pure HD-2D pixel-art Carved Bronze & Walnut Relic Chest Sprite3D with grounded
	## pixel contact shadow & rising pixel sparkles (ZERO 3D BoxMesh/TorusMesh geometry!).
	var rdata := RelicManager.get_relic_data(relic_id)
	var accent_col: Color = rdata.get("color", Color("#F4A236")) as Color

	# Grounded HD-2D oval contact shadow under the carved plinth
	var sh_img := Image.create(24, 16, false, Image.FORMAT_RGBA8)
	sh_img.fill(Color(0, 0, 0, 0))
	for y in range(16):
		for x in range(24):
			var dx := (float(x) - 11.5) / 10.5
			var dy := (float(y) - 7.5) / 6.5
			var d := dx * dx + dy * dy
			if d <= 0.65:
				sh_img.set_pixel(x, y, Color(0.04, 0.03, 0.06, 0.56))
			elif d <= 0.98:
				sh_img.set_pixel(x, y, Color(0.04, 0.03, 0.06, 0.28))
	var shadow_sp := Sprite3D.new()
	shadow_sp.name = "RelicChestContactShadow"
	shadow_sp.texture = ImageTexture.create_from_image(sh_img)
	shadow_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow_sp.axis = Vector3.AXIS_Y
	shadow_sp.shaded = false
	shadow_sp.pixel_size = 0.052
	shadow_sp.position = Vector3(0.0, 0.025, 0.0)
	shadow_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow_sp)

	# Nearest-Neighbor 48x48 Carved Bronze-and-Amber Pixel Chest Sprite3D (includes carved plinth!)
	_closed_tex = _load_sprite_tex(CHEST_CLOSED_PATH)
	_open_tex = _load_sprite_tex(CHEST_OPEN_PATH)
	_chest_sprite = Sprite3D.new()
	_chest_sprite.name = "RelicChestPixelSprite"
	_chest_sprite.set_meta("no_contact_shadow", true)
	_chest_sprite.texture = _closed_tex
	_chest_sprite.pixel_size = 0.027
	_chest_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_chest_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_chest_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_chest_sprite.alpha_scissor_threshold = 0.45
	_chest_sprite.shaded = false
	_chest_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_chest_sprite.position = Vector3(0.0, 0.64, 0.0)
	add_child(_chest_sprite)

	# Crisp 4-point HD-2D pixel sparkle motes rising gently above unopened Relic Chests
	_sparkle_sprites.clear()
	var sp_img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	sp_img.fill(Color(0, 0, 0, 0))
	var star_hi := Color("#FFF8D2")
	var star_mid := accent_col.lerp(Color("#FFD266"), 0.55)
	sp_img.set_pixel(2, 2, star_hi)
	for pt: Vector2i in [Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(2, 3)]:
		sp_img.set_pixel(pt.x, pt.y, star_mid)
	var sp_tex := ImageTexture.create_from_image(sp_img)
	for off: Vector3 in [Vector3(-0.34, 0.92, 0.14), Vector3(0.32, 1.06, 0.12), Vector3(0.02, 1.18, 0.18)]:
		var mot := Sprite3D.new()
		mot.texture = sp_tex
		mot.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mot.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mot.shaded = false
		mot.pixel_size = 0.032
		mot.position = off
		mot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mot)
		_sparkle_sprites.append(mot)

	# Warm Amber Beacon Light
	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "RelicChestBeaconLight"
	_beacon_light.position = Vector3(0.0, 1.02, 0.24)
	_beacon_light.light_color = accent_col.lerp(Color("#FFCC66"), 0.55)
	_beacon_light.light_energy = 1.75
	_beacon_light.omni_range = 4.6
	add_child(_beacon_light)
