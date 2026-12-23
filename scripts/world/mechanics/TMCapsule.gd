class_name TMCapsule
extends Node3D

## Glowing Amber-and-Bronze Overworld TM Relic Capsule Prop
## (res://scenes/world/mechanics/TMCapsule.tscn & res://scripts/world/mechanics/TMCapsule.gd)
##
## - Enforces TEXTURE_FILTER_NEAREST pixel-art rendering with zero blurry DOF
## - Persists pickup flags in GameState.collected_tms (reusable modern Pokémon TMs)
## - Triggers a crisp Carved Aged-Bronze & Dark-Basalt 9-slice pickup toast
##   ("OBTAINED TMXX — <MOVE NAME>") with elemental 24x24 TM disc icon + chime SFX

signal tm_collected(tm_id: String, code: String, move_name: String)

const CAPSULE_SPRITE_PATH: String = "res://assets/sprites/props/tm_capsule_relic.png"

@export var tm_id: String = "tm_flash_cannon"
@export var capsule_id: String = ""

var is_collected: bool = false

var _capsule_sprite: Sprite3D = null
var _sparkle_sprites: Array[Sprite3D] = []
var _beacon_light: OmniLight3D = null
var _toast_layer: CanvasLayer = null
var _t: float = 0.0


func _ready() -> void:
	add_to_group("tm_capsules")
	var clean_cid := capsule_id.strip_edges().to_lower()
	if clean_cid.is_empty():
		clean_cid = tm_id.strip_edges().to_lower()
		capsule_id = clean_cid
	is_collected = GameState != null and (GameState.is_tm_capsule_collected(capsule_id) or GameState.has_tm(tm_id))
	_build_visuals()
	_apply_visual_state()


func _exit_tree() -> void:
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null


func _process(delta: float) -> void:
	_t += delta
	if not is_collected:
		if is_instance_valid(_capsule_sprite):
			_capsule_sprite.position.y = 0.68 + sin(_t * 2.8) * 0.05
		for si in range(_sparkle_sprites.size()):
			var sp := _sparkle_sprites[si]
			if is_instance_valid(sp):
				var ph := _t * 2.8 + float(si) * 2.0
				sp.position.y = 0.78 + fmod(ph * 0.24, 0.52)
				sp.modulate.a = clampf(sin(fmod(ph * 0.24, 0.52) / 0.52 * PI) * 0.95, 0.0, 1.0)
		if is_instance_valid(_beacon_light):
			_beacon_light.light_energy = 1.75 + sin(_t * 3.4) * 0.24


func get_tm_entry() -> Dictionary:
	return TMDistributionDB.get_entry(tm_id)


func interact(show_toast: bool = true, pin_toast: bool = false) -> Dictionary:
	return collect(show_toast, pin_toast)


func collect(show_toast: bool = true, pin_toast: bool = false) -> Dictionary:
	## Collects the TM Capsule, persists to GameState.collected_tms, plays chime SFX,
	## and pops the carved-bronze "OBTAINED TMXX — <MOVE NAME>" pickup toast!
	var entry := get_tm_entry()
	if is_collected:
		return {
			"ok": true,
			"already_collected": true,
			"tm_id": tm_id,
			"code": str(entry.get("code", "TM")),
		}

	var grant_res: Dictionary = {}
	if GameState != null:
		grant_res = GameState.grant_tm(tm_id, "overworld_capsule", capsule_id, true)
	is_collected = true
	_apply_visual_state()

	if AudioManager != null:
		AudioManager.play_jingle("item_get")
		AudioManager.play_sfx("item_pickup", 0.02, -2.0)

	var code := str(grant_res.get("code", entry.get("code", "TM"))).to_upper()
	var move_name := str(grant_res.get("move_name", str(entry.get("move_id", "")).replace("_", " ").capitalize()))
	var move_id := str(grant_res.get("move_id", entry.get("move_id", ""))).strip_edges().to_lower()

	if show_toast:
		show_pickup_toast(tm_id, code, move_name, move_id, pin_toast)

	tm_collected.emit(tm_id, code, move_name)
	return {
		"ok": true,
		"already_collected": false,
		"tm_id": tm_id,
		"code": code,
		"move_id": move_id,
		"move_name": move_name,
		"banner_text": "OBTAINED %s — %s" % [code, move_name.to_upper()],
	}


func show_pickup_toast(
	picked_tm_id: String,
	code: String,
	move_name: String,
	move_id: String = "",
	pinned: bool = false
) -> CanvasLayer:
	## Displays a crisp Carved Aged-Bronze & Dark-Basalt 9-slice TM Pickup Toast
	## ("OBTAINED TMXX — <MOVE NAME>") with elemental 24x24 TM disc icon (0 StyleBoxFlat).
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null

	var mv := MoveDatabase.get_move(move_id) if not move_id.is_empty() else null
	var elem := mv.element_type if mv != null else "Normal"
	var elem_col := MoveDatabase.TYPE_COLORS.get(elem, Color("#F4A236")) as Color
	var fnt := MesozoicUIStyle.get_pixel_font()

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "TMCapsulePickupToastLayer"
	_toast_layer.layer = 88
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast_layer.add_child(root)

	var card := PanelContainer.new()
	card.name = "TMCapsulePickupToastCard"
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(236.0, 34.0)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.0
	card.anchor_bottom = 0.0
	card.offset_left = -118.0
	card.offset_right = 118.0
	card.offset_top = 34.0
	card.offset_bottom = 70.0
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
	ico.name = "TMToastIcon"
	ico.texture = HD2DMenuIcons.get_item_preview_icon(picked_tm_id, "TM DISC", elem_col)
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
	title_lbl.name = "TMToastTitleLabel"
	title_lbl.text = "OBTAINED %s — %s" % [code, move_name.to_upper()]
	title_lbl.add_theme_font_override("font", fnt)
	title_lbl.add_theme_font_size_override("font_size", 6)
	title_lbl.add_theme_color_override("font_color", Color("#FFE688"))
	title_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.name = "TMToastSubLabel"
	sub_lbl.text = "%s TYPE · REUSABLE MOVE MANUAL (∞) STORED IN BAG" % elem.to_upper()
	sub_lbl.add_theme_font_override("font", fnt)
	sub_lbl.add_theme_font_size_override("font_size", 4)
	sub_lbl.add_theme_color_override("font_color", elem_col.lerp(Color("#F6EFE2"), 0.55))
	vb.add_child(sub_lbl)

	if not pinned and is_inside_tree():
		card.modulate.a = 0.0
		card.offset_top = 24.0
		card.offset_bottom = 60.0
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
		tw.tween_property(card, "offset_bottom", 70.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain().tween_interval(2.8)
		tw.chain().tween_property(card, "modulate:a", 0.0, 0.28)
		tw.chain().tween_callback(close_toast)
		HD2DDialogueBox.attach_dismiss_on_confirm(toast_ref, tw, close_toast)
	return _toast_layer


func _apply_visual_state() -> void:
	if is_instance_valid(_capsule_sprite):
		_capsule_sprite.visible = not is_collected
	for sp in _sparkle_sprites:
		if is_instance_valid(sp):
			sp.visible = not is_collected
	if is_instance_valid(_beacon_light):
		_beacon_light.light_energy = 0.25 if is_collected else 1.85


func _build_visuals() -> void:
	## Pure HD-2D 48x48 pixel-art Floating Holo-TM Disc & Carved Shrine Cradle Sprite3D
	## with grounded pixel contact shadow & sparkles (ZERO 3D CylinderMesh/TorusMesh geometry!).
	var entry := get_tm_entry()
	var mv := MoveDatabase.get_move(str(entry.get("move_id", "")))
	var elem_col := MoveDatabase.TYPE_COLORS.get(mv.element_type if mv != null else "Normal", Color("#F4A236")) as Color

	# Grounded HD-2D oval contact shadow under the carved shrine cradle
	var sh_img := Image.create(24, 16, false, Image.FORMAT_RGBA8)
	sh_img.fill(Color(0, 0, 0, 0))
	for y in range(16):
		for x in range(24):
			var dx := (float(x) - 11.5) / 10.5
			var dy := (float(y) - 7.5) / 6.5
			var d := dx * dx + dy * dy
			if d <= 0.65:
				sh_img.set_pixel(x, y, Color(0.04, 0.03, 0.06, 0.54))
			elif d <= 0.98:
				sh_img.set_pixel(x, y, Color(0.04, 0.03, 0.06, 0.26))
	var shadow_sp := Sprite3D.new()
	shadow_sp.name = "TMCapsuleContactShadow"
	shadow_sp.texture = ImageTexture.create_from_image(sh_img)
	shadow_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow_sp.axis = Vector3.AXIS_Y
	shadow_sp.shaded = false
	shadow_sp.pixel_size = 0.046
	shadow_sp.position = Vector3(0.0, 0.025, 0.0)
	shadow_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow_sp)

	# Crisp TEXTURE_FILTER_NEAREST 48x48 Pixel-Art Holo-TM Disc & Cradle Sprite3D
	_capsule_sprite = Sprite3D.new()
	_capsule_sprite.name = "TMCapsulePixelSprite"
	_capsule_sprite.set_meta("no_contact_shadow", true)
	_capsule_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_capsule_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_capsule_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_capsule_sprite.alpha_scissor_threshold = 0.45
	_capsule_sprite.pixel_size = 0.027
	_capsule_sprite.position = Vector3(0.0, 0.68, 0.0)
	_capsule_sprite.shaded = false
	_capsule_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_capsule_sprite.texture = _load_capsule_texture()
	add_child(_capsule_sprite)

	# Crisp 4-point HD-2D elemental pixel sparkles rising around the floating TM Disc
	_sparkle_sprites.clear()
	var sp_img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	sp_img.fill(Color(0, 0, 0, 0))
	var star_hi := Color("#FFFFFF")
	var star_mid := elem_col.lerp(Color("#78F4FF"), 0.45)
	sp_img.set_pixel(2, 2, star_hi)
	for pt: Vector2i in [Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(2, 3)]:
		sp_img.set_pixel(pt.x, pt.y, star_mid)
	var sp_tex := ImageTexture.create_from_image(sp_img)
	for off: Vector3 in [Vector3(-0.30, 0.85, 0.14), Vector3(0.30, 0.98, 0.12), Vector3(0.0, 1.12, 0.18)]:
		var mot := Sprite3D.new()
		mot.texture = sp_tex
		mot.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mot.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mot.shaded = false
		mot.pixel_size = 0.030
		mot.position = off
		mot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mot)
		_sparkle_sprites.append(mot)

	# Warm Elemental Amber OmniLight3D Relic Beacon
	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "CapsuleAmberBeacon"
	_beacon_light.position = Vector3(0.0, 0.92, 0.20)
	_beacon_light.light_color = Color("#FFBA48").lerp(elem_col, 0.35)
	_beacon_light.light_energy = 1.85
	_beacon_light.omni_range = 4.6
	add_child(_beacon_light)


func _load_capsule_texture() -> Texture2D:
	if ResourceLoader.exists(CAPSULE_SPRITE_PATH):
		var t := ResourceLoader.load(CAPSULE_SPRITE_PATH)
		if t is Texture2D:
			return t as Texture2D
	var abs_p := ProjectSettings.globalize_path(CAPSULE_SPRITE_PATH)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			return ImageTexture.create_from_image(img)
	return HD2DMenuIcons.get_item_preview_icon(tm_id, "TM DISC", Color("#F4A236"))
