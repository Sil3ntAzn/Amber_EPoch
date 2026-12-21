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
var _halo_ring: MeshInstance3D = null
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
			_capsule_sprite.position.y = 0.86 + sin(_t * 3.1) * 0.08
		if is_instance_valid(_halo_ring):
			_halo_ring.rotation.y += delta * 1.9
			_halo_ring.position.y = 0.52 + sin(_t * 3.1 + 0.8) * 0.04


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
	if is_instance_valid(_halo_ring):
		_halo_ring.visible = not is_collected
	if is_instance_valid(_beacon_light):
		_beacon_light.light_energy = 0.25 if is_collected else 1.85


func _build_visuals() -> void:
	var entry := get_tm_entry()
	var mv := MoveDatabase.get_move(str(entry.get("move_id", "")))
	var elem_col := MoveDatabase.TYPE_COLORS.get(mv.element_type if mv != null else "Normal", Color("#F4A236")) as Color

	var basalt_mat := Pixel3DMaterials.get_material("slate_cracked_tiles", Color("#8490AC"), Vector3(2.0, 1.5, 1.0))
	var bronze_mat := Pixel3DMaterials.get_material("bronze_riveted_band", Color("#DFB880"), Vector3(2.5, 1.0, 1.0), true)

	# Octagonal Carved-Basalt & Aged-Bronze Relic Pedestal
	var base := MeshInstance3D.new()
	base.name = "CapsulePedestalBase"
	var bm := CylinderMesh.new()
	bm.top_radius = 0.44
	bm.bottom_radius = 0.54
	bm.height = 0.24
	bm.radial_segments = 8
	base.mesh = bm
	base.position = Vector3(0.0, 0.12, 0.0)
	base.material_override = basalt_mat
	add_child(base)

	var trim := MeshInstance3D.new()
	trim.name = "CapsuleBronzeTrim"
	var tm := CylinderMesh.new()
	tm.top_radius = 0.47
	tm.bottom_radius = 0.47
	tm.height = 0.06
	tm.radial_segments = 8
	trim.mesh = tm
	trim.position = Vector3(0.0, 0.24, 0.0)
	trim.material_override = bronze_mat
	add_child(trim)

	# Rotating Glowing Amber/Element Halo Ring
	_halo_ring = MeshInstance3D.new()
	_halo_ring.name = "CapsuleGlowRing"
	var hm := TorusMesh.new()
	hm.inner_radius = 0.34
	hm.outer_radius = 0.40
	hm.rings = 16
	hm.ring_segments = 8
	_halo_ring.mesh = hm
	_halo_ring.position = Vector3(0.0, 0.52, 0.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#F4A236").lerp(elem_col, 0.35)
	hmat.emission_enabled = true
	hmat.emission = Color("#FFAE36").lerp(elem_col, 0.40)
	hmat.emission_energy_multiplier = 1.9
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_ring.material_override = hmat
	add_child(_halo_ring)

	# Crisp TEXTURE_FILTER_NEAREST 32x32 Pixel-Art Amber-and-Bronze Relic Capsule Sprite3D
	_capsule_sprite = Sprite3D.new()
	_capsule_sprite.name = "TMCapsulePixelSprite"
	_capsule_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_capsule_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_capsule_sprite.pixel_size = 0.028
	_capsule_sprite.position = Vector3(0.0, 0.86, 0.0)
	_capsule_sprite.shaded = false
	_capsule_sprite.texture = _load_capsule_texture()
	add_child(_capsule_sprite)

	# Warm Amber OmniLight3D Relic Beacon
	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "CapsuleAmberBeacon"
	_beacon_light.position = Vector3(0.0, 0.92, 0.15)
	_beacon_light.light_color = Color("#FFBA48").lerp(elem_col, 0.25)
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
