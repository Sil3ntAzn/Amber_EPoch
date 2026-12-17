class_name HD2DInteriorStage
extends Node3D

## True 3D HD-2D Diorama Interior Renderer for Player's House 2F (Bedroom),
## 1F (Living Room), and Professor Von Valencius's Paleo-Research Lab.
## Syncs 1:1 with OverworldPlayer, Follower, Mom, Prof. Von Valencius, and Rival Vex,
## rendering Pokémon-iconic props (Amber-Orb Rug, glowing Dino Poster, Paleo-Switch
## handheld console, 3 glowing floating Starter Amber-Orbs, Glass Fossil Containment Tubes)
## with vibrant Gen 5 lighting, GPUParticles3D motes, and shaded Sprite3D avatars.

const PX_TO_M: float = 1.0 / 32.0
const ORIGIN_2D: Vector2 = Vector2(192.0, 144.0)

var room_kind: String = "bedroom" # "bedroom" | "house_f1" | "valencius_lab"
var camera: Camera3D = null
var player_billboard: HD2DSpriteBillboard = null
var follower_billboard: HD2DSpriteBillboard = null
var mom_billboard: HD2DSpriteBillboard = null
var prof_billboard: HD2DSpriteBillboard = null
var rival_billboard: HD2DSpriteBillboard = null

var _origin_2d: Vector2 = ORIGIN_2D
var _player_2d: OverworldPlayer = null
var _follower_2d: OverworldFollowerDinosaur = null
var _mom_2d: Node2D = null
var _prof_2d: Node2D = null
var _rival_2d: Node2D = null
var _lab_pedestals_2d: Dictionary = {} # species_id -> _BioContainmentPedestal
var _lab_orb_nodes: Dictionary = {} # species_id -> Node3D
var _lab_holo_rings: Array[MeshInstance3D] = []
var _lab_tube_cores: Array[MeshInstance3D] = []
var _amber_orb_mesh: MeshInstance3D = null
var _follower_species_loaded: String = ""
var _anim_t: float = 0.0


func setup_room(
	kind: String,
	player_node: OverworldPlayer,
	mom_node: Node2D = null,
	extra_refs: Dictionary = {}
) -> void:
	room_kind = kind
	_player_2d = player_node
	_mom_2d = mom_node
	_follower_2d = extra_refs.get("follower", null) as OverworldFollowerDinosaur
	_prof_2d = extra_refs.get("prof", null) as Node2D
	_rival_2d = extra_refs.get("rival", null) as Node2D
	_lab_pedestals_2d = extra_refs.get("pedestals", {}) as Dictionary
	_origin_2d = Vector2.ZERO if kind == "valencius_lab" else ORIGIN_2D

	var focus_d: float = 10.6 if kind == "valencius_lab" else 9.2
	HD2DEnvironment.build_world_env_and_sun(self, kind, focus_d)

	# Tilted HD-2D Diorama Camera (~38 deg pitch) framing the entire cozy or lab room
	camera = Camera3D.new()
	camera.name = "HD2DInteriorCamera"
	camera.fov = 38.0 if kind == "valencius_lab" else 36.0
	camera.position = Vector3(0.0, 6.2, 8.6) if kind == "valencius_lab" else Vector3(0.0, 5.4, 7.6)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.50, -0.15), Vector3.UP)
	camera.make_current()

	match kind:
		"bedroom":
			_build_bedroom_2f_diorama()
		"valencius_lab":
			_build_valencius_lab_diorama()
		_:
			_build_house_f1_diorama()

	# Crisp shaded Sprite3D Player synced 1:1 with OverworldPlayer
	player_billboard = HD2DSpriteBillboard.new()
	player_billboard.name = "HD2DPlayer"
	var p_style := GameState.trainer_style if GameState != null else "scout_a"
	var role := "player_female" if p_style == "scout_b" else "player_male"
	player_billboard.set_character_role(role, 1.22)
	add_child(player_billboard)

	# Follower Dinosaur Sprite3D (used in Valencius Lab & whenever party has a follower)
	if is_instance_valid(_follower_2d):
		follower_billboard = HD2DSpriteBillboard.new()
		follower_billboard.name = "HD2DFollower"
		follower_billboard.visible = false
		add_child(follower_billboard)

	if is_instance_valid(_mom_2d):
		mom_billboard = HD2DSpriteBillboard.new()
		mom_billboard.name = "HD2DMom"
		mom_billboard.set_character_role("mom", 1.22)
		mom_billboard.position = _map_2d_to_3d(_mom_2d.position)
		mom_billboard.set_facing_dir(Vector2.RIGHT)
		add_child(mom_billboard)

	if is_instance_valid(_prof_2d):
		prof_billboard = HD2DSpriteBillboard.new()
		prof_billboard.name = "HD2DProfValencius"
		if not prof_billboard.set_character_role("professor", 1.28):
			prof_billboard.set_character_role("scientist", 1.28)
		prof_billboard.position = _map_2d_to_3d(_prof_2d.position)
		prof_billboard.set_facing_dir(Vector2.DOWN)
		add_child(prof_billboard)

	if is_instance_valid(_rival_2d):
		rival_billboard = HD2DSpriteBillboard.new()
		rival_billboard.name = "HD2DRivalVex"
		if not rival_billboard.set_character_role("rival", 1.24):
			rival_billboard.set_character_role("ace_trainer", 1.24)
		rival_billboard.position = _map_2d_to_3d(_rival_2d.position)
		rival_billboard.set_facing_dir(Vector2.LEFT)
		add_child(rival_billboard)

	var mote_col := Color(0.28, 0.96, 1.0, 0.78) if kind == "valencius_lab" else Color(1.0, 0.90, 0.56, 0.78)
	HD2DEnvironment.spawn_ambient_motes(self, Vector3(0.3, 1.4, -0.4), Vector3(3.2, 1.2, 2.2), mote_col, 32)
	_sync_actors(0.0)


func _map_2d_to_3d(p2: Vector2) -> Vector3:
	return Vector3((p2.x - _origin_2d.x) * PX_TO_M, 0.0, (p2.y - _origin_2d.y) * PX_TO_M)


func _build_bedroom_2f_diorama() -> void:
	var floor_wood := HD2DEnvironment.make_interior_wood_mat(Color(0.72, 0.48, 0.26), Vector3(5.0, 3.5, 1.0))
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.80, 0.74, 0.62))
	var trim_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.50, 0.30, 0.16), Vector3(2.0, 2.0, 1.0))
	var dark_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.18, 0.10), Vector3(2.0, 2.0, 1.0))
	var rug_mat := HD2DEnvironment.make_amber_orb_rug_mat()
	var poster_mat := HD2DEnvironment.make_dino_poster_mat()
	var quilt_mat := HD2DEnvironment.make_quilt_mat(Color(0.90, 0.36, 0.16))
	var pillow_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.84, 0.82, 0.78))
	var cyan_screen := HD2DEnvironment.make_emissive_mat(Color(0.14, 0.76, 0.92), 1.05)
	var sun_win_mat := HD2DEnvironment.make_emissive_mat(Color(0.98, 0.84, 0.52), 1.00)
	var amber_orb_mat := HD2DEnvironment.make_emissive_mat(Color(0.98, 0.58, 0.12), 1.10)
	var slate_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.18, 0.22, 0.30), Vector3.ONE, 0.50, true)

	# 1. Warm Sunlit Timber Floor & Cutaway Walls
	HD2DEnvironment.add_box(self, Vector3(8.2, 0.24, 5.2), Vector3(0.0, -0.12, 0.0), floor_wood)
	HD2DEnvironment.add_box(self, Vector3(8.4, 2.85, 0.26), Vector3(0.0, 1.42, -2.55), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(8.4, 0.82, 0.30), Vector3(0.0, 0.41, -2.52), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(8.5, 0.18, 0.34), Vector3(0.0, 2.86, -2.55), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.26, 2.85, 5.2), Vector3(-4.12, 1.42, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.26, 2.85, 5.2), Vector3(4.12, 1.42, 0.0), wall_cream)
	for bx in [-3.9, -1.75, 1.75, 3.9]:
		HD2DEnvironment.add_box(self, Vector3(0.18, 2.85, 0.20), Vector3(bx, 1.42, -2.42), dark_oak)

	# Iconic Pokémon-Style Bright Amber-Orb Rug right in center of room!
	var rug := MeshInstance3D.new()
	var rpm := PlaneMesh.new()
	rpm.size = Vector2(2.68, 2.68)
	rug.mesh = rpm
	rug.position = Vector3(0.0, 0.025, 0.28)
	rug.material_override = rug_mat
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rug)

	# 2. Sunlit Window + Warm Golden Sunlight Pool
	HD2DEnvironment.add_box(self, Vector3(1.52, 1.28, 0.14), Vector3(2.45, 1.70, -2.40), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(1.30, 1.06, 0.16), Vector3(2.45, 1.70, -2.38), sun_win_mat, false)
	HD2DEnvironment.add_box(self, Vector3(0.08, 1.08, 0.18), Vector3(2.45, 1.70, -2.36), dark_oak, false)
	HD2DEnvironment.add_box(self, Vector3(1.32, 0.08, 0.18), Vector3(2.45, 1.70, -2.36), dark_oak, false)
	HD2DEnvironment.add_omni_glow(self, Vector3(2.15, 1.75, -1.25), Color(1.0, 0.86, 0.54), 0.85, 4.8, true)

	# 3. Glowing Fossil/Dino Poster on North Wall (Hero Pokémon Bedroom Focal Point!)
	HD2DEnvironment.add_box(self, Vector3(1.18, 1.18, 0.08), Vector3(1.02, 1.78, -2.40), slate_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.04, 1.04), Vector3(1.02, 1.78, -2.352), poster_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(1.02, 1.78, -2.05), Color(1.0, 0.72, 0.24), 0.75, 2.4)

	# 4. Paleo-PC Desk + Cyan Monitor + Handheld Console (Paleo-Switch) + Floating Amber Orb (Top-Left)
	HD2DEnvironment.add_box(self, Vector3(2.05, 0.12, 0.96), Vector3(-2.78, 0.72, -1.85), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.72, 0.88), Vector3(-3.72, 0.36, -1.85), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.46, 0.72, 0.88), Vector3(-2.02, 0.36, -1.85), dark_oak)
	# Monitor & PC Tower (crisp Paleo-Link OS screen)
	HD2DEnvironment.add_box(self, Vector3(0.76, 0.54, 0.10), Vector3(-2.96, 1.12, -2.00), slate_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.66, 0.44), Vector3(-2.96, 1.12, -1.942), HD2DEnvironment.make_pc_screen_mat())
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.58, 0.44), Vector3(-3.52, 1.06, -1.94), slate_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(-2.96, 1.24, -1.55), Color(0.22, 0.90, 1.0), 0.85, 3.2)
	# Handheld Paleo-Switch Console resting on desk front!
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.05, 0.18), Vector3(-2.66, 0.81, -1.56), slate_mat)
	HD2DEnvironment.add_box(self, Vector3(0.22, 0.055, 0.13), Vector3(-2.66, 0.815, -1.56), cyan_screen, false)
	HD2DEnvironment.add_box(self, Vector3(0.08, 0.055, 0.18), Vector3(-2.85, 0.812, -1.56), HD2DEnvironment.make_emissive_mat(Color(1.0, 0.36, 0.18), 1.4), false)
	HD2DEnvironment.add_box(self, Vector3(0.08, 0.055, 0.18), Vector3(-2.47, 0.812, -1.56), HD2DEnvironment.make_emissive_mat(Color(0.18, 0.86, 1.0), 1.4), false)
	# Glowing Floating Amber-Tech Orb on desk
	_amber_orb_mesh = MeshInstance3D.new()
	var orb_s := SphereMesh.new()
	orb_s.radius = 0.20
	orb_s.height = 0.40
	_amber_orb_mesh.mesh = orb_s
	_amber_orb_mesh.position = Vector3(-2.06, 1.06, -1.82)
	_amber_orb_mesh.material_override = amber_orb_mat
	add_child(_amber_orb_mesh)
	HD2DEnvironment.add_omni_glow(self, Vector3(-2.06, 1.08, -1.72), Color(1.0, 0.72, 0.18), 0.85, 3.0)

	# 5. Bookshelf + Retro TV Console + Framed Mesozoic World Map (North-Center)
	HD2DEnvironment.add_box(self, Vector3(1.10, 1.56, 0.52), Vector3(-1.26, 0.78, -2.08), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.94, 0.24, 0.42), Vector3(-1.26, 1.24, -2.02), quilt_mat)
	HD2DEnvironment.add_box(self, Vector3(0.94, 0.24, 0.42), Vector3(-1.26, 0.84, -2.02), HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.24, 0.74, 0.44), Vector3.ONE, 0.82))
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.46, 0.58), Vector3(-0.08, 0.23, -2.05), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.62, 0.10), Vector3(-0.08, 0.82, -2.08), slate_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.86, 0.52), Vector3(-0.08, 0.82, -2.022), HD2DEnvironment.make_tv_broadcast_mat())
	# Framed Mesozoic World Map above TV
	HD2DEnvironment.add_box(self, Vector3(1.22, 0.80, 0.08), Vector3(-0.12, 1.80, -2.40), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.08, 0.68), Vector3(-0.12, 1.80, -2.352), HD2DEnvironment.make_world_map_mat())

	# 6. Cozy Bed with Vibrant Amber-Crimson Quilt & Bedside Lamp (Bottom-Left)
	HD2DEnvironment.add_box(self, Vector3(1.78, 0.38, 1.18), Vector3(-2.88, 0.24, 1.05), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.92, 1.22), Vector3(-3.72, 0.46, 1.05), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.26, 1.10), Vector3(-2.62, 0.48, 1.05), quilt_mat)
	HD2DEnvironment.add_box(self, Vector3(0.44, 0.22, 0.86), Vector3(-3.40, 0.52, 1.05), pillow_mat)
	HD2DEnvironment.add_box(self, Vector3(0.56, 0.52, 0.56), Vector3(-3.55, 0.26, 0.02), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.28, 0.32), Vector3(-3.55, 0.74, 0.02), sun_win_mat, false)
	HD2DEnvironment.add_omni_glow(self, Vector3(-3.35, 0.96, 0.12), Color(1.0, 0.76, 0.36), 0.85, 3.4)

	# 7. 3D Wooden Staircase Descending to 1F + Potted Prehistoric Fern & Amber Crystal Display (Right)
	HD2DEnvironment.add_box(self, Vector3(1.65, 0.88, 0.14), Vector3(2.85, 0.44, 0.26), dark_oak)
	for si in range(5):
		var step_h := 0.16 * float(5 - si)
		HD2DEnvironment.add_box(self, Vector3(0.32, step_h, 0.95), Vector3(2.15 + float(si) * 0.30, step_h * 0.5 - 0.10, -0.35), trim_oak)
	_add_floating_marker("▼ 1F", Vector3(2.65, 1.35, -0.45), Color(1.0, 0.86, 0.30))
	# Potted Prehistoric Fern + Glowing Miniature Amber Fossil Display Stand (Bottom-Right)
	HD2DEnvironment.add_box(self, Vector3(0.58, 0.54, 0.58), Vector3(3.30, 0.27, 1.35), trim_oak)
	var mini_amber := HD2DEnvironment.build_amber_crystal_cluster(Vector3(3.30, 0.52, 1.35), 0.38, true)
	add_child(mini_amber)
	# Ceramic Terracotta Pot + Lush Prehistoric Fern
	var pot_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.76, 0.34, 0.18), Vector3.ONE)
	HD2DEnvironment.add_box(self, Vector3(0.52, 0.42, 0.52), Vector3(2.38, 0.21, 1.48), pot_mat)
	var fern := HD2DEnvironment.build_3d_fern_or_tree(Vector3(2.38, 0.38, 1.48), false, 0.68)
	add_child(fern)


func _build_house_f1_diorama() -> void:
	var floor_wood := HD2DEnvironment.make_interior_wood_mat(Color(0.70, 0.48, 0.28), Vector3(5.5, 4.0, 1.0))
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.80, 0.74, 0.62))
	var trim_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.48, 0.28, 0.16), Vector3(2.0, 2.0, 1.0))
	var dark_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.18, 0.10), Vector3(2.0, 2.0, 1.0))
	var kitchen_tile := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.76, 0.74, 0.70), Vector3(3.0, 2.0, 1.0), 0.76, true)
	var rug_mat := HD2DEnvironment.make_quilt_mat(Color(0.82, 0.34, 0.20))
	var sun_win_mat := HD2DEnvironment.make_emissive_mat(Color(0.98, 0.84, 0.52), 1.05)
	var pot_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.76, 0.34, 0.18), Vector3.ONE)

	HD2DEnvironment.add_box(self, Vector3(8.8, 0.24, 5.6), Vector3(0.0, -0.12, 0.0), floor_wood)
	HD2DEnvironment.add_box(self, Vector3(9.0, 2.90, 0.26), Vector3(0.0, 1.45, -2.75), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(9.0, 0.85, 0.30), Vector3(0.0, 0.42, -2.72), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.26, 2.90, 5.6), Vector3(-4.42, 1.45, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.26, 2.90, 5.6), Vector3(4.42, 1.45, 0.0), wall_cream)

	# Kitchen Counters & Dining Table
	HD2DEnvironment.add_box(self, Vector3(2.8, 0.78, 0.86), Vector3(-2.55, 0.39, -2.12), kitchen_tile)
	HD2DEnvironment.add_box(self, Vector3(1.65, 0.62, 1.05), Vector3(-2.35, 0.31, 0.15), trim_oak)
	# Framed Dino Poster & Cozy Living Room Rug + Welcome Mat (aligned to FrontDoorToBasaltHaven at z=+1.65)
	HD2DEnvironment.add_box(self, Vector3(1.12, 0.82, 0.08), Vector3(-0.35, 1.76, -2.58), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.98, 0.68), Vector3(-0.35, 1.76, -2.532), HD2DEnvironment.make_world_map_mat())
	HD2DEnvironment.add_box(self, Vector3(2.8, 0.04, 1.85), Vector3(0.25, 0.02, 0.20), rug_mat)
	HD2DEnvironment.add_box(self, Vector3(1.38, 0.05, 0.64), Vector3(0.0, 0.025, 1.65), HD2DEnvironment.make_emissive_mat(Color(0.96, 0.68, 0.20), 0.80), false)
	_add_floating_marker("▼ EXIT TO TOWN", Vector3(0.0, 0.88, 1.65), Color(1.0, 0.88, 0.36), true)
	# Potted Prehistoric Ferns flanking door
	for fx in [-1.55, 1.55]:
		HD2DEnvironment.add_box(self, Vector3(0.46, 0.38, 0.46), Vector3(fx, 0.19, 1.85), pot_mat)
		add_child(HD2DEnvironment.build_3d_fern_or_tree(Vector3(fx, 0.34, 1.85), false, 0.58))
	# Warm Window & Living Room Lamp
	HD2DEnvironment.add_box(self, Vector3(1.55, 1.20, 0.14), Vector3(1.45, 1.72, -2.58), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(1.32, 0.98, 0.16), Vector3(1.45, 1.72, -2.56), sun_win_mat, false)
	HD2DEnvironment.add_omni_glow(self, Vector3(1.35, 1.85, -1.2), Color(1.0, 0.86, 0.54), 1.10, 5.2, true)
	HD2DEnvironment.add_omni_glow(self, Vector3(-2.2, 1.65, 0.2), Color(1.0, 0.78, 0.44), 0.85, 4.4)
	# Stairs up to 2F
	for si in range(5):
		var sh := 0.22 * float(si + 1)
		HD2DEnvironment.add_box(self, Vector3(0.30, sh, 0.95), Vector3(2.45 + float(si) * 0.30, sh * 0.5, -1.10), trim_oak)
	_add_floating_marker("▲ 2F", Vector3(2.95, 1.55, -1.10), Color(0.28, 0.94, 1.0))


func _build_valencius_lab_diorama() -> void:
	# Iconic Professor Von Valencius's Paleo-Tech Lab:
	# Obsidian storm-glass deck + glowing cyan/amber conduits + central holographic pedestal
	# holding 3 floating Starter Amber-Orbs (Kindlony Red/Amber, Finnyx Cyan, Cycylo Emerald)
	# + 4 glowing glass Fossil Containment Tubes + cyan telemetry consoles!
	var floor_slate := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.18, 0.24, 0.34), Vector3(6.0, 4.0, 1.0), 0.42, true)
	var wall_dark := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.14, 0.19, 0.28), Vector3(4.0, 2.0, 1.0), 0.55, true)
	var metal_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.46, 0.54, 0.66), Vector3(2.0, 2.0, 1.0), 0.35, true)
	var cyan_glow := HD2DEnvironment.make_emissive_mat(Color(0.05, 0.62, 0.86), 0.72)
	var amber_glow := HD2DEnvironment.make_emissive_mat(Color(0.92, 0.56, 0.12), 0.78)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.14, 0.64, 0.84, 0.24)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.08, 0.58, 0.82)
	glass_mat.emission_energy_multiplier = 0.36
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.16
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 1. Lab Floor (10.2m x 7.0m) + Obsidian Storm-Glass Walls + Glowing Conduit Pathways
	HD2DEnvironment.add_box(self, Vector3(10.2, 0.26, 7.0), Vector3(0.0, -0.13, 0.0), floor_slate)
	HD2DEnvironment.add_box(self, Vector3(10.4, 3.2, 0.28), Vector3(0.0, 1.6, -3.45), wall_dark)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.2, 7.0), Vector3(-5.12, 1.6, 0.0), wall_dark)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.2, 7.0), Vector3(5.12, 1.6, 0.0), wall_dark)
	# Glowing horizontal cyan & amber conduits across back wall and floor runway
	HD2DEnvironment.add_box(self, Vector3(10.0, 0.10, 0.32), Vector3(0.0, 0.92, -3.32), cyan_glow, false)
	HD2DEnvironment.add_box(self, Vector3(10.0, 0.08, 0.32), Vector3(0.0, 2.72, -3.32), amber_glow, false)
	HD2DEnvironment.add_box(self, Vector3(0.16, 0.03, 5.2), Vector3(-0.75, 0.015, 0.65), cyan_glow, false)
	HD2DEnvironment.add_box(self, Vector3(0.16, 0.03, 5.2), Vector3(0.75, 0.015, 0.65), cyan_glow, false)
	# Illuminated Exit Pad at South Entrance (2D y = 104 -> 3D z = +3.25)
	HD2DEnvironment.add_box(self, Vector3(1.50, 0.05, 0.56), Vector3(0.0, 0.025, 3.20), amber_glow, false)
	_add_floating_marker("▼ EXIT LAB", Vector3(0.0, 0.85, 3.20), Color(1.0, 0.86, 0.30))

	# 2. Central Paleo-Research Console (dark obsidian deck with subtle cyan inlay so Finnyx's blue orb pops!)
	HD2DEnvironment.add_box(self, Vector3(3.15, 0.86, 0.64), Vector3(0.0, 0.43, -1.52), metal_trim)
	HD2DEnvironment.add_box(self, Vector3(3.18, 0.08, 0.68), Vector3(0.0, 0.88, -1.52), wall_dark)
	HD2DEnvironment.add_box(self, Vector3(2.86, 0.04, 0.08), Vector3(0.0, 0.91, -1.20), cyan_glow, false)
	# Giant Overhead Cyan Telemetry Wall Monitor behind Prof. Von Valencius
	HD2DEnvironment.add_box(self, Vector3(3.40, 1.48, 0.14), Vector3(0.0, 1.95, -3.26), metal_trim)
	HD2DEnvironment.add_quad_screen(self, Vector2(3.12, 1.24), Vector3(0.0, 1.95, -3.182), HD2DEnvironment.make_pc_screen_mat())
	HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 2.0, -2.4), Color(0.14, 0.72, 0.94), 0.72, 5.0)

	# 3. FOUR Glowing Glass Fossil Containment Tubes flanking the Lab Walls!
	var tube_positions: Array[Vector3] = [
		Vector3(-3.85, 0.0, -2.85),
		Vector3(-2.35, 0.0, -2.85),
		Vector3(2.35, 0.0, -2.85),
		Vector3(3.85, 0.0, -2.85),
	]
	_lab_tube_cores.clear()
	for ti in range(tube_positions.size()):
		var tp := tube_positions[ti]
		var is_amber := (ti % 2 == 0)
		var core_col := Color(1.0, 0.68, 0.14) if is_amber else Color(0.16, 0.94, 0.88)
		# Base & Top Caps
		HD2DEnvironment.add_box(self, Vector3(0.82, 0.36, 0.82), tp + Vector3(0.0, 0.18, 0.0), metal_trim)
		HD2DEnvironment.add_box(self, Vector3(0.82, 0.24, 0.82), tp + Vector3(0.0, 2.52, 0.0), metal_trim)
		# Translucent Containment Glass Cylinder
		var cyl_mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.34
		cm.bottom_radius = 0.34
		cm.height = 2.05
		cm.radial_segments = 12
		cyl_mi.mesh = cm
		cyl_mi.position = tp + Vector3(0.0, 1.38, 0.0)
		cyl_mi.material_override = glass_mat
		cyl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cyl_mi)
		# Suspended Glowing Amber/Fossil Core inside Tube
		var core_mi := MeshInstance3D.new()
		var core_m := PrismMesh.new()
		core_m.size = Vector3(0.28, 0.56, 0.28)
		core_mi.mesh = core_m
		core_mi.position = tp + Vector3(0.0, 1.38, 0.0)
		core_mi.material_override = HD2DEnvironment.make_emissive_mat(core_col, 0.82)
		add_child(core_mi)
		_lab_tube_cores.append(core_mi)
		HD2DEnvironment.add_omni_glow(self, tp + Vector3(0.0, 1.40, 0.45), core_col, 0.68, 3.2)

	# 4. CENTRAL HOLOGRAPHIC STARTER PEDESTAL + 3 GLOWING AMBER-ORBS (Kindlony, Finnyx, Cycylo)!
	# Curved dark-basalt holographic platform dais under the 3 starters
	var dais := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 2.45
	dm.bottom_radius = 2.65
	dm.height = 0.14
	dm.radial_segments = 24
	dais.mesh = dm
	dais.position = Vector3(0.0, 0.07, -0.52)
	dais.material_override = wall_dark
	add_child(dais)

	var dais_ring := MeshInstance3D.new()
	var drm := TorusMesh.new()
	drm.inner_radius = 2.38
	drm.outer_radius = 2.50
	dais_ring.mesh = drm
	dais_ring.position = Vector3(0.0, 0.15, -0.52)
	dais_ring.material_override = cyan_glow
	dais_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dais_ring)
	_lab_holo_rings.clear()
	_lab_holo_rings.append(dais_ring)

	var starter_specs: Array[Dictionary] = [
		{"id": "kindlony", "label": "KINDLONY", "pos2d": Vector2(-56.0, -14.0), "col": Color(0.98, 0.34, 0.08)},
		{"id": "finnyx",   "label": "FINNYX",   "pos2d": Vector2(0.0, -22.0),   "col": Color(0.04, 0.54, 0.98)},
		{"id": "cycylo",   "label": "CYCYLO",   "pos2d": Vector2(56.0, -14.0),  "col": Color(0.12, 0.76, 0.30)},
	]
	_lab_orb_nodes.clear()
	var black_band := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.08, 0.10, 0.14), Vector3.ONE, 0.4, true)
	for sp in starter_specs:
		var sp_id: String = str(sp["id"])
		var col: Color = sp["col"] as Color
		var em_mat := HD2DEnvironment.make_emissive_mat(col, 0.86)
		em_mat.roughness = 0.28
		var p3 := _map_2d_to_3d(sp["pos2d"] as Vector2)

		# Individual Basalt + Titanium Pedestal Column
		HD2DEnvironment.add_box(self, Vector3(0.76, 0.72, 0.76), p3 + Vector3(0.0, 0.36, 0.0), wall_dark)
		HD2DEnvironment.add_box(self, Vector3(0.82, 0.10, 0.82), p3 + Vector3(0.0, 0.74, 0.0), metal_trim)
		HD2DEnvironment.add_box(self, Vector3(0.68, 0.08, 0.84), p3 + Vector3(0.0, 0.48, 0.0), em_mat, false)

		# Floating Glowing Starter Amber-Orb Container (hidden automatically once claimed!)
		var orb_root := Node3D.new()
		orb_root.name = "StarterOrb3D_" + sp_id
		orb_root.position = p3 + Vector3(0.0, 1.24, 0.0)
		add_child(orb_root)

		var sphere_mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25
		sm.height = 0.50
		sphere_mi.mesh = sm
		sphere_mi.material_override = em_mat
		orb_root.add_child(sphere_mi)

		# Iconic Dark Equatorial Poké-Band + Bright White Core Button
		var band_mi := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.265
		bm.bottom_radius = 0.265
		bm.height = 0.06
		band_mi.mesh = bm
		band_mi.material_override = black_band
		orb_root.add_child(band_mi)

		var btn_mi := MeshInstance3D.new()
		var btn_m := SphereMesh.new()
		btn_m.radius = 0.07
		btn_m.height = 0.14
		btn_mi.mesh = btn_m
		btn_mi.position = Vector3(0.0, 0.0, 0.23)
		btn_mi.material_override = HD2DEnvironment.make_emissive_mat(Color(0.92, 0.96, 1.0), 1.10)
		orb_root.add_child(btn_mi)

		# Holographic Ring orbiting around the Orb
		var hring := MeshInstance3D.new()
		var hrm := TorusMesh.new()
		hrm.inner_radius = 0.34
		hrm.outer_radius = 0.38
		hring.mesh = hrm
		hring.material_override = em_mat
		hring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb_root.add_child(hring)
		_lab_holo_rings.append(hring)

		HD2DEnvironment.add_omni_glow(orb_root, Vector3(0.0, 0.1, 0.15), col, 0.95, 3.0)
		_add_floating_marker(str(sp["label"]), p3 + Vector3(0.0, 1.88, 0.22), col.lightened(0.32), true)
		_lab_orb_nodes[sp_id] = orb_root

	# 5. Four Corner Telemetry Terminals (Paleodex, Battle Guide, Revival Matrix, Research Board)
	var term_specs: Array[Dictionary] = [
		{"pos2d": Vector2(-118.0, -46.0), "col": Color(0.12, 0.72, 0.92), "lbl": "PALEODEX"},
		{"pos2d": Vector2(118.0, -46.0),  "col": Color(0.92, 0.64, 0.16), "lbl": "BATTLE GUIDE"},
		{"pos2d": Vector2(-118.0, 22.0),  "col": Color(0.90, 0.46, 0.14), "lbl": "FOSSIL REVIVAL"},
		{"pos2d": Vector2(118.0, 22.0),   "col": Color(0.16, 0.78, 0.56), "lbl": "RESEARCH"},
	]
	for ts in term_specs:
		var tp3 := _map_2d_to_3d(ts["pos2d"] as Vector2)
		var tcol: Color = ts["col"] as Color
		HD2DEnvironment.add_box(self, Vector3(0.95, 0.95, 0.65), tp3 + Vector3(0.0, 0.47, 0.0), metal_trim)
		HD2DEnvironment.add_box(self, Vector3(0.84, 0.60, 0.14), tp3 + Vector3(0.0, 1.15, -0.18), wall_dark)
		HD2DEnvironment.add_box(self, Vector3(0.74, 0.50, 0.16), tp3 + Vector3(0.0, 1.15, -0.16), HD2DEnvironment.make_emissive_mat(tcol, 0.62), false)
		HD2DEnvironment.add_omni_glow(self, tp3 + Vector3(0.0, 1.15, 0.25), tcol, 0.48, 2.4)


func _add_floating_marker(text: String, pos: Vector3, col: Color, with_backing: bool = false) -> void:
	if with_backing:
		var plate := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(maxf(0.86, float(text.length()) * 0.135 + 0.24), 0.30)
		plate.mesh = qm
		plate.position = pos + Vector3(0.0, 0.0, -0.02)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.03, 0.05, 0.10, 0.88)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pmat.no_depth_test = true
		pmat.render_priority = 8
		plate.material_override = pmat
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plate)

	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.font_size = 26
	lbl.pixel_size = 0.0088
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.modulate = col
	lbl.outline_modulate = Color(0.02, 0.03, 0.06, 1.0)
	lbl.outline_size = 14
	lbl.render_priority = 10
	lbl.outline_render_priority = 9
	lbl.no_depth_test = true
	add_child(lbl)


func _process(delta: float) -> void:
	_anim_t += delta
	if is_instance_valid(_amber_orb_mesh):
		_amber_orb_mesh.position.y = 1.06 + sin(_anim_t * 3.0) * 0.06
	# Animate Lab Starter Amber-Orbs, holographic rings & Fossil Containment cores
	if room_kind == "valencius_lab":
		var orb_idx := 0
		for sp_id in _lab_orb_nodes.keys():
			var orb_node := _lab_orb_nodes[sp_id] as Node3D
			if not is_instance_valid(orb_node):
				continue
			var ped2d: Variant = _lab_pedestals_2d.get(sp_id, null)
			var claimed: bool = false
			if ped2d != null and is_instance_valid(ped2d) and ped2d.has_method("is_orb_claimed"):
				claimed = bool(ped2d.call("is_orb_claimed"))
			orb_node.visible = not claimed
			if orb_node.visible:
				orb_node.position.y = 1.24 + sin(_anim_t * 3.2 + float(orb_idx) * 1.4) * 0.08
				orb_node.rotation.y = _anim_t * 1.3 + float(orb_idx)
			orb_idx += 1
		for ri in range(_lab_holo_rings.size()):
			var hr := _lab_holo_rings[ri]
			if is_instance_valid(hr):
				hr.rotation.y = _anim_t * (0.6 if ri == 0 else -1.8)
				if ri > 0:
					hr.rotation.x = sin(_anim_t * 1.6 + float(ri)) * 0.35
		for ci in range(_lab_tube_cores.size()):
			var core := _lab_tube_cores[ci]
			if is_instance_valid(core):
				core.position.y = 1.38 + sin(_anim_t * 2.2 + float(ci) * 1.2) * 0.14
				core.rotation.y = _anim_t * 0.9 + float(ci)
	_sync_actors(delta)


func _sync_actors(delta: float) -> void:
	if is_instance_valid(_player_2d) and is_instance_valid(player_billboard):
		var p3 := _map_2d_to_3d(_player_2d.position)
		player_billboard.position = p3
		var is_moving := _player_2d.velocity.length() > 4.0
		var is_running := is_moving and _player_2d.velocity.length() > _player_2d.move_speed * 1.15
		player_billboard.update_walk(_player_2d.facing_dir, is_moving, is_running, delta)
		if is_instance_valid(camera):
			var base_y := 6.1 if room_kind == "valencius_lab" else 5.3
			var base_z := 8.5 if room_kind == "valencius_lab" else 7.45
			var target_cam := Vector3(clampf(p3.x * 0.35, -1.6, 1.6), base_y, base_z + clampf(p3.z * 0.26, -0.7, 0.8))
			camera.position = camera.position.lerp(target_cam, clampf(delta * 5.0, 0.0, 1.0)) if delta > 0.0 else target_cam
			camera.look_at(Vector3(p3.x * 0.30, 0.50, p3.z * 0.22 - 0.15), Vector3.UP)

	if is_instance_valid(_follower_2d) and is_instance_valid(follower_billboard):
		var has_lead := (GameState != null and not GameState.party.is_empty())
		follower_billboard.visible = has_lead and _follower_2d.visible
		if follower_billboard.visible:
			var lead_sp := str(GameState.party[0].get("species_id", "kindlony")).to_lower()
			if lead_sp != _follower_species_loaded:
				_follower_species_loaded = lead_sp
				var tex := BW2SpriteAtlas.get_species_texture(lead_sp)
				if tex != null:
					follower_billboard.set_creature_texture(tex, 1.08, false, true)
			var f3 := _map_2d_to_3d(_follower_2d.position)
			var hop := absf(sin(_anim_t * 6.5)) * 0.08 if (_player_2d != null and _player_2d.velocity.length() > 6.0) else 0.0
			follower_billboard.position = Vector3(f3.x, hop, f3.z)

	if is_instance_valid(_mom_2d) and is_instance_valid(mom_billboard):
		mom_billboard.position = _map_2d_to_3d(_mom_2d.position)
		if is_instance_valid(_player_2d):
			var d := (_player_2d.position - _mom_2d.position)
			if d.length_squared() > 1.0:
				mom_billboard.set_facing_dir(d.normalized())

	if is_instance_valid(_prof_2d) and is_instance_valid(prof_billboard):
		prof_billboard.position = _map_2d_to_3d(_prof_2d.position)
		if is_instance_valid(_player_2d):
			var dp := (_player_2d.position - _prof_2d.position)
			if dp.length_squared() > 1.0:
				prof_billboard.set_facing_dir(dp.normalized())

	if is_instance_valid(_rival_2d) and is_instance_valid(rival_billboard):
		var r3 := _map_2d_to_3d(_rival_2d.position)
		rival_billboard.position = r3
		if is_instance_valid(_player_2d):
			var dr := (_player_2d.position - _rival_2d.position)
			if dr.length_squared() > 1.0:
				rival_billboard.set_facing_dir(dr.normalized())
