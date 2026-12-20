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

var _meteor_pivot: Node3D = null
var _crystal_glow_light: OmniLight3D = null
var _halo_ring: MeshInstance3D = null
var _t: float = 0.0
var _active_modal: DeoxysFormModal = null


func _ready() -> void:
	if name.is_empty():
		name = "MeteoritePedestal"
	if not is_in_group("interactables"):
		add_to_group("interactables")
	_build_pedestal_meshes()


func _build_pedestal_meshes() -> void:
	var stone_mat := Pixel3DMaterials.get_material("slate_cracked_tiles", Color("#8694B8"), Vector3(2.0, 2.0, 1.0))
	var bronze_mat := Pixel3DMaterials.get_material("astrolabe_bronze_engraved", Color("#E6C486"), Vector3(2.0, 1.0, 1.0), true)
	var rock_mat := Pixel3DMaterials.get_material("meteorite_cosmic_rock", Color("#C4B6DF"), Vector3(2.0, 2.0, 1.0))

	var vein_mag := Pixel3DMaterials.get_material("crystal_faceted_amber", Color("#FF74F6"), Vector3(1.5, 1.5, 1.0), false, Color("#F846EE"), 1.35)
	vein_mag.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var vein_cyan := Pixel3DMaterials.get_material("crystal_faceted_cyan", Color("#86F6FF"), Vector3(1.5, 1.5, 1.0), false, Color("#3CE4FF"), 1.30)
	vein_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1. Carved-Basalt Stepped Base & Aged-Bronze Collar
	var base_plinth := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.52
	bm.bottom_radius = 0.66
	bm.height = 0.24
	bm.radial_segments = 12
	base_plinth.mesh = bm
	base_plinth.position = Vector3(0.0, 0.12, 0.0)
	base_plinth.material_override = stone_mat
	add_child(base_plinth)

	var col_shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34
	cm.bottom_radius = 0.44
	cm.height = 0.78
	cm.radial_segments = 10
	col_shaft.mesh = cm
	col_shaft.position = Vector3(0.0, 0.62, 0.0)
	col_shaft.material_override = stone_mat
	add_child(col_shaft)

	var bronze_cap := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.44
	bcm.bottom_radius = 0.38
	bcm.height = 0.12
	bcm.radial_segments = 12
	bronze_cap.mesh = bcm
	bronze_cap.position = Vector3(0.0, 1.04, 0.0)
	bronze_cap.material_override = bronze_mat
	add_child(bronze_cap)

	# 2. Orbiting Resonance Ring Halo
	_halo_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.46
	tm.outer_radius = 0.51
	tm.rings = 24
	_halo_ring.mesh = tm
	_halo_ring.position = Vector3(0.0, 1.54, 0.0)
	_halo_ring.rotation_degrees = Vector3(24.0, 0.0, -18.0)
	_halo_ring.material_override = vein_cyan
	add_child(_halo_ring)

	# 3. Hovering Faceted Cosmic Meteorite Rock + Glowing DNA Crystal Shards
	_meteor_pivot = Node3D.new()
	_meteor_pivot.name = "CosmicMeteoriteRock"
	_meteor_pivot.position = Vector3(0.0, 1.56, 0.0)
	add_child(_meteor_pivot)

	var core_rock := MeshInstance3D.new()
	var crm := SphereMesh.new()
	crm.radius = 0.30
	crm.height = 0.54
	crm.radial_segments = 7
	crm.rings = 5
	core_rock.mesh = crm
	core_rock.scale = Vector3(1.06, 0.92, 0.98)
	core_rock.material_override = rock_mat
	_meteor_pivot.add_child(core_rock)

	# Protruding crystalline magenta & cyan meteorite shards
	var shard_specs: Array[Dictionary] = [
		{ "pos": Vector3(0.14, 0.16, 0.16),  "rot": Vector3(28, 35, -22), "sz": Vector3(0.11, 0.24, 0.11), "mat": vein_mag },
		{ "pos": Vector3(-0.18, 0.10, 0.12), "rot": Vector3(-18, 22, 42), "sz": Vector3(0.10, 0.22, 0.10), "mat": vein_cyan },
		{ "pos": Vector3(0.04, -0.14, 0.22), "rot": Vector3(52, -16, 15), "sz": Vector3(0.12, 0.20, 0.12), "mat": vein_mag },
		{ "pos": Vector3(-0.08, 0.22, -0.14),"rot": Vector3(-36, 48, 24), "sz": Vector3(0.09, 0.20, 0.09), "mat": vein_cyan },
	]
	for sp in shard_specs:
		var sh := MeshInstance3D.new()
		var bm_s := BoxMesh.new()
		bm_s.size = sp["sz"] as Vector3
		sh.mesh = bm_s
		sh.position = sp["pos"] as Vector3
		sh.rotation_degrees = sp["rot"] as Vector3
		sh.material_override = sp["mat"] as StandardMaterial3D
		_meteor_pivot.add_child(sh)

	# 4. Pulsing Cosmic Magenta-Cyan Point Light
	_crystal_glow_light = OmniLight3D.new()
	_crystal_glow_light.name = "MeteoriteResonanceLight"
	_crystal_glow_light.position = Vector3(0.0, 1.62, 0.0)
	_crystal_glow_light.light_color = Color("#F06CFF")
	_crystal_glow_light.light_energy = 1.95
	_crystal_glow_light.omni_range = 4.6
	add_child(_crystal_glow_light)

	# 5. Nearest-Neighbor Rising Cosmic Starlight Motes
	var gp := GPUParticles3D.new()
	gp.name = "MeteoriteCosmicParticles"
	gp.position = Vector3(0.0, 1.56, 0.0)
	gp.amount = 18
	gp.lifetime = 1.6
	gp.preprocess = 0.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.42
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.gravity = Vector3(0.0, 0.18, 0.0)
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.65
	pm.color = Color("#FF86F8")
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = ShinyVisuals.get_star_particle_texture()
	qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	gp.draw_pass_1 = qm
	add_child(gp)


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_meteor_pivot):
		_meteor_pivot.position.y = 1.56 + sin(_t * 2.6) * 0.07
		_meteor_pivot.rotation.y += delta * 0.85
		_meteor_pivot.rotation.z = sin(_t * 1.4) * 0.12
	if is_instance_valid(_halo_ring):
		_halo_ring.rotation.y -= delta * 1.35
	if is_instance_valid(_crystal_glow_light):
		_crystal_glow_light.light_energy = 1.85 + sin(_t * 4.2) * 0.35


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
