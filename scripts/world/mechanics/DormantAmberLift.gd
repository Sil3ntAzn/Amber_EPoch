class_name DormantAmberLift
extends Node3D

## Ancient Bronze Geothermal Elevator Mechanic (res://scripts/world/mechanics/DormantAmberLift.gd).
## Placed across 4 key Kindle Isles archipelago routes: jammed by a burrowing nest or unpowered
## relay. Clearing the nest or interacting with an Electric-type party creature permanently
## unlocks the geothermal lift as a fast-travel shortcut via QuestManager + FastTravelManager!

signal lift_unlocked(lift_id: String, destination_zone: String)
signal lift_ride_requested(lift_id: String, destination_scene: String)

@export var lift_id: String = "lift_basalt_sparkcrag"
@export var display_name: String = "Basalt–Galvona Thermal Lift"
@export var destination_zone_id: String = "sparkcrag_city"
@export_file("*.tscn") var destination_scene_path: String = "res://scenes/overworld/sparkcrag_city.tscn"

var is_unlocked: bool = false

var _nest_debris_node: Node3D = null
var _power_ring_mat: StandardMaterial3D = null
var _relay_light: OmniLight3D = null
var _gear_mesh: MeshInstance3D = null
var _t: float = 0.0


func _ready() -> void:
	# Landmark stations face back down the line. Use this platform's actual terminus.
	var scene := "res://scenes/overworld/%s.tscn" % destination_zone_id
	if ResourceLoader.exists(scene):
		destination_scene_path = scene
	is_unlocked = QuestManager != null and QuestManager.is_amber_lift_unlocked(lift_id)
	_build_visuals()
	_apply_visual_state()


func _process(delta: float) -> void:
	_t += delta
	if is_unlocked and is_instance_valid(_gear_mesh):
		_gear_mesh.rotation.y = _t * 1.1


func party_has_electric_power() -> bool:
	if GameState == null:
		return false
	for raw_mon in GameState.party:
		if not (raw_mon is Dictionary):
			continue
		var mon := raw_mon as Dictionary
		if int(mon.get("hp", 1)) <= 0:
			continue
		for raw_t in (mon.get("types", []) as Array):
			if str(raw_t).strip_edges().to_lower() == "electric":
				return true
		for raw_mv in (mon.get("moves", []) as Array):
			var mv := MoveDatabase.get_move(str(raw_mv)) if MoveDatabase != null else null
			if mv != null and str(mv.element_type).strip_edges().to_lower() == "electric":
				return true
	return false


func try_unlock_lift(via_nest_clear: bool = false) -> Dictionary:
	## Unlocks permanently if player's party brings Electric power OR after clearing the burrowing nest!
	if is_unlocked:
		return { "ok": true, "already_unlocked": true, "lift_id": lift_id, "destination_zone": destination_zone_id }
	var has_elec := party_has_electric_power()
	if not has_elec and not via_nest_clear:
		return {
			"ok": false,
			"reason": "needs_electric_or_nest_clear",
			"prompt": "The bronze geothermal relay is jammed! Power it with an Electric-type creature or clear the burrowing nest.",
		}
	is_unlocked = true
	var res := QuestManager.unlock_amber_lift(lift_id, true) if QuestManager != null else { "ok": true }
	if AudioManager != null:
		AudioManager.play_sfx("sfx_relic_pedestal", 0.05, -2.0)
	_apply_visual_state()
	lift_unlocked.emit(lift_id, destination_zone_id)
	res["method"] = "electric_relay" if has_elec else "nest_cleared"
	return res


func ride_lift(perform_scene_change: bool = true) -> Dictionary:
	if not is_unlocked:
		return try_unlock_lift(false)
	if AudioManager != null:
		AudioManager.play_sfx("conduit_arrive", 0.04, -2.0)
	lift_ride_requested.emit(lift_id, destination_scene_path)
	if perform_scene_change and GameState != null and not destination_scene_path.is_empty():
		GameState.transition_to_scene(destination_scene_path, "", 0.22)
	return {
		"ok": true,
		"lift_id": lift_id,
		"destination_zone": destination_zone_id,
		"destination_scene": destination_scene_path,
	}


func _apply_visual_state() -> void:
	if is_instance_valid(_nest_debris_node):
		_nest_debris_node.visible = not is_unlocked
	var col := Color("#52F4FF") if is_unlocked else Color("#6E5840")
	if _power_ring_mat != null:
		_power_ring_mat.albedo_color = col
		_power_ring_mat.emission = Color("#F4A236") if is_unlocked else Color("#282420")
		_power_ring_mat.emission_energy_multiplier = 2.0 if is_unlocked else 0.15
	if is_instance_valid(_relay_light):
		_relay_light.light_color = Color("#FFBE44") if is_unlocked else Color("#5C4A3A")
		_relay_light.light_energy = 2.1 if is_unlocked else 0.45


func _build_visuals() -> void:
	var bronze_mat := Pixel3DMaterials.get_material("bronze_riveted_band", Color("#DFB880"), Vector3(2.0, 1.0, 1.0), true)
	var basalt_mat := Pixel3DMaterials.get_material("slate_cracked_tiles", Color("#8890A4"), Vector3(2.0, 1.5, 1.0))

	# Circular Carved Basalt Lift Platform + Rotating Bronze Gear Ring
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 1.45
	pm.bottom_radius = 1.62
	pm.height = 0.26
	pm.radial_segments = 16
	pad.mesh = pm
	pad.position = Vector3(0.0, 0.13, 0.0)
	pad.material_override = basalt_mat
	add_child(pad)

	_gear_mesh = MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 1.54
	gm.bottom_radius = 1.54
	gm.height = 0.10
	gm.radial_segments = 12
	_gear_mesh.mesh = gm
	_gear_mesh.position = Vector3(0.0, 0.24, 0.0)
	_gear_mesh.material_override = bronze_mat
	add_child(_gear_mesh)

	_power_ring_mat = StandardMaterial3D.new()
	_power_ring_mat.albedo_color = Color("#6E5840")
	_power_ring_mat.emission_enabled = true
	_power_ring_mat.emission = Color("#282420")
	_power_ring_mat.emission_energy_multiplier = 0.2
	_power_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 1.12
	rtm.outer_radius = 1.24
	rtm.rings = 32
	ring.mesh = rtm
	ring.position = Vector3(0.0, 0.30, 0.0)
	ring.material_override = _power_ring_mat
	add_child(ring)

	# Side Electric Relay Pylon (sculpted octagonal bronze pillar, zero raw cubes)
	var pylon := MeshInstance3D.new()
	var pym := CylinderMesh.new()
	pym.top_radius = 0.18
	pym.bottom_radius = 0.25
	pym.height = 1.55
	pym.radial_segments = 8
	pylon.mesh = pym
	pylon.position = Vector3(1.55, 0.78, -0.55)
	pylon.material_override = bronze_mat
	add_child(pylon)

	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.20
	om.height = 0.40
	orb.mesh = om
	orb.position = Vector3(1.55, 1.72, -0.55)
	orb.material_override = _power_ring_mat
	add_child(orb)

	# Jammed Burrowing Nest Debris (organic faceted boulders — zero BoxMesh cubes!)
	_nest_debris_node = Node3D.new()
	_nest_debris_node.name = "JammedBurrowingNest"
	add_child(_nest_debris_node)
	var rock_mat := Pixel3DMaterials.get_material("boulder_magnetic_basalt", Color("#A48A6C"), Vector3(1.5, 1.5, 1.0))
	for off: Vector3 in [Vector3(-0.35, 0.34, 0.20), Vector3(0.32, 0.30, -0.18), Vector3(0.05, 0.44, 0.05)]:
		var clod := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.32
		cm.height = 0.50
		cm.radial_segments = 7
		cm.rings = 4
		clod.mesh = cm
		clod.scale = Vector3(1.12, 0.82, 0.96)
		clod.position = off
		clod.rotation_degrees = Vector3(12.0, off.x * 80.0, -8.0)
		clod.material_override = rock_mat
		_nest_debris_node.add_child(clod)

	_relay_light = OmniLight3D.new()
	_relay_light.position = Vector3(1.55, 1.95, -0.55)
	_relay_light.light_color = Color("#5C4A3A")
	_relay_light.light_energy = 0.45
	_relay_light.omni_range = 6.2
	add_child(_relay_light)
