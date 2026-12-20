class_name MeteoritePedestal
extends Node3D

## Interactive Cosmic Meteorite Pedestal placed inside WorldhearthObservatory.tscn.
## Hovering, rotating obsidian-iron meteorite veined with glowing magenta-cyan DNA crystals.
## When interacted with while Deoxys is in GameState.party, opens the carved-bronze
## DeoxysFormModal (Normal / Attack / Defense / Speed) and flares magenta-white on form shift!

signal modal_opened(modal: DeoxysFormModal)
signal form_shifted(party_index: int, old_form_id: String, new_form_id: String)
signal interaction_notice(message: String)

const MODAL_SCENE_PATH: String = "res://ui/DeoxysFormModal.tscn"
const PEDESTAL_SPRITE_PATH: String = "res://assets/tiles/legendary_domains/prop_meteorite_pedestal.png"

var _meteor_pivot: Node3D = null
var _pedestal_sprite: Sprite3D = null
var _crystal_glow_light: OmniLight3D = null
var _halo_ring: MeshInstance3D = null
var _t: float = 0.0
var _active_modal: DeoxysFormModal = null
static var _diamond_mote_tex: ImageTexture = null


func _ready() -> void:
	if name.is_empty():
		name = "MeteoritePedestal"
	if not is_in_group("interactables"):
		add_to_group("interactables")
	_build_pedestal_meshes()


static func _get_diamond_mote_tex() -> ImageTexture:
	if _diamond_mote_tex != null:
		return _diamond_mote_tex
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p: Vector2i in [
		Vector2i(2, 0), Vector2i(2, 4), Vector2i(0, 2), Vector2i(4, 2),
		Vector2i(2, 1), Vector2i(2, 3), Vector2i(1, 2), Vector2i(3, 2),
		Vector2i(2, 2),
	]:
		var a := 1.0 if p == Vector2i(2, 2) else (0.78 if (absi(p.x - 2) + absi(p.y - 2) == 1) else 0.40)
		img.set_pixelv(p, Color(1.0, 1.0, 1.0, a))
	_diamond_mote_tex = ImageTexture.create_from_image(img)
	return _diamond_mote_tex


func _build_pedestal_meshes() -> void:
	# 1. Subtle Grounded Contact Shadow
	var shadow := MeshInstance3D.new()
	shadow.name = "MeteoritePedestalShadow"
	var scm := CylinderMesh.new()
	scm.top_radius = 1.0
	scm.bottom_radius = 1.0
	scm.height = 0.01
	scm.radial_segments = 24
	shadow.mesh = scm
	shadow.scale = Vector3(0.62, 1.0, 0.42)
	shadow.position = Vector3(0.0, 0.015, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.02, 0.02, 0.06, 0.56)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow.material_override = smat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

	# 2. Handcrafted 16-bit HD-2D Carved Slate & Brass DNA-Meteorite Pedestal Sprite3D
	_meteor_pivot = Node3D.new()
	_meteor_pivot.name = "CosmicMeteoriteRock"
	_meteor_pivot.position = Vector3(0.0, 1.48, 0.0)
	add_child(_meteor_pivot)

	if ResourceLoader.exists(PEDESTAL_SPRITE_PATH):
		var tex := ResourceLoader.load(PEDESTAL_SPRITE_PATH) as Texture2D
		if tex != null:
			_pedestal_sprite = Sprite3D.new()
			_pedestal_sprite.name = "MeteoritePedestalSprite3D"
			_pedestal_sprite.set_meta("no_contact_shadow", true)
			_pedestal_sprite.texture = tex
			_pedestal_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_pedestal_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			_pedestal_sprite.shaded = false
			_pedestal_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			var h_world := 1.92
			_pedestal_sprite.pixel_size = h_world / maxf(1.0, float(tex.get_height()))
			_pedestal_sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
			_pedestal_sprite.position = Vector3(0.0, 0.01, 0.0)
			_pedestal_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_pedestal_sprite)

	# 3. Soft Pulsing Cosmic Magenta-Cyan Point Light
	_crystal_glow_light = OmniLight3D.new()
	_crystal_glow_light.name = "MeteoriteResonanceLight"
	_crystal_glow_light.position = Vector3(0.0, 1.56, 0.22)
	_crystal_glow_light.light_color = Color("#E878FF")
	_crystal_glow_light.light_energy = 1.45
	_crystal_glow_light.omni_range = 3.8
	add_child(_crystal_glow_light)

	# 4. Delicate 5x5 Pixel Diamond Cosmic Starlight Motes (billboard_keep_scale = true)
	var gp := GPUParticles3D.new()
	gp.name = "MeteoriteCosmicParticles"
	gp.position = Vector3(0.0, 1.52, 0.12)
	gp.amount = 12
	gp.lifetime = 1.8
	gp.preprocess = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 0.44
	pm.emission_ring_inner_radius = 0.24
	pm.emission_ring_height = 0.28
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 22.0
	pm.gravity = Vector3(0.0, 0.14, 0.0)
	pm.initial_velocity_min = 0.18
	pm.initial_velocity_max = 0.42
	pm.color = Color("#F496FF", 0.85)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.085, 0.085)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = _get_diamond_mote_tex()
	qmat.albedo_color = Color("#F496FF", 0.90)
	qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.billboard_keep_scale = true
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.disable_fog = true
	qm.material = qmat
	gp.draw_pass_1 = qm
	add_child(gp)


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_meteor_pivot):
		_meteor_pivot.position.y = 1.48 + sin(_t * 2.4) * 0.05
	if is_instance_valid(_crystal_glow_light):
		_crystal_glow_light.light_energy = 1.35 + sin(_t * 3.6) * 0.25


func interact(host_node: Node = null, auto_save: bool = true) -> Dictionary:
	## Interacts with the Observatory Meteorite Pedestal:
	## Opens the carved-bronze DeoxysFormModal if Deoxys is in GameState.party!
	if is_instance_valid(_active_modal):
		return { "ok": true, "opened_modal": true, "modal": _active_modal }

	var deoxys_idx := GameState.find_party_deoxys_index() if GameState != null else -1
	if deoxys_idx < 0:
		var msg := "The Cosmic Meteorite hums quietly... Bring Deoxys in your active party to resonate with its DNA frequencies."
		if AudioManager != null:
			AudioManager.play_sfx("ui_select", -0.08, -4.0)
		interaction_notice.emit(msg)
		return { "ok": false, "opened_modal": false, "reason": "no_deoxys_in_party", "message": msg }

	var modal_ps := load(MODAL_SCENE_PATH) as PackedScene
	if modal_ps == null:
		return { "ok": false, "opened_modal": false, "reason": "missing_modal_scene" }

	var modal := modal_ps.instantiate() as DeoxysFormModal
	modal.configure(deoxys_idx, "WORLDHEARTH OBSERVATORY", auto_save)
	var mount_target: Node = host_node
	if mount_target == null:
		mount_target = get_tree().current_scene if get_tree() != null else self
	mount_target.add_child(modal)
	_active_modal = modal

	if AudioManager != null:
		AudioManager.play_sfx("menu_open", 0.08, -2.0)

	modal.form_changed.connect(func(p_idx: int, old_f: String, new_f: String) -> void:
		_trigger_pedestal_flare()
		form_shifted.emit(p_idx, old_f, new_f)
	)
	modal.closed.connect(func() -> void:
		_active_modal = null
	)
	modal_opened.emit(modal)
	return {
		"ok": true,
		"opened_modal": true,
		"party_index": deoxys_idx,
		"modal": modal,
	}


func _trigger_pedestal_flare() -> void:
	if not is_instance_valid(_crystal_glow_light):
		return
	var orig_col := _crystal_glow_light.light_color
	_crystal_glow_light.light_color = Color("#FFF0FF")
	_crystal_glow_light.light_energy = 5.4
	var tw := create_tween()
	tw.tween_property(_crystal_glow_light, "light_energy", 1.95, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_crystal_glow_light, "light_color", orig_col, 0.42)
