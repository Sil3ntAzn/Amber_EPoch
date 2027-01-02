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
const TownCraft = preload("res://scripts/hd2d/town_craft.gd")
const ServicePlan = preload("res://scripts/hd2d/service_plan.gd")
const ResidencePlan = preload("res://scripts/hd2d/residence_plan.gd")
const ExtendedRooms = preload("res://scripts/hd2d/hd2d_extended_rooms.gd")
const GymArenas = preload("res://scripts/hd2d/hd2d_gym_arenas.gd")

var room_kind: String = "bedroom" # "bedroom" | "house_f1" | "valencius_lab" | "trial_arena" | "med_bay" | "residence_workshop"
var camera: Camera3D = null
var player_billboard: HD2DSpriteBillboard = null
var follower_billboard: HD2DSpriteBillboard = null
var mom_billboard: HD2DSpriteBillboard = null
var prof_billboard: HD2DSpriteBillboard = null
var rival_billboard: HD2DSpriteBillboard = null
var warden_billboard: HD2DSpriteBillboard = null
var nurse_billboard: HD2DSpriteBillboard = null
var clerk_billboard: HD2DSpriteBillboard = null
var specialist_billboard: HD2DSpriteBillboard = null

var _origin_2d: Vector2 = ORIGIN_2D
var _player_2d: OverworldPlayer = null
var _follower_2d: OverworldFollowerDinosaur = null
var _mom_2d: Node2D = null
var _prof_2d: Node2D = null
var _rival_2d: Node2D = null
var _warden_2d: Node2D = null
var _clerk_2d: Node2D = null
var _specialist_2d: Node2D = null
var _house_partner_2d: Node2D = null
var _house_partner_bb: HD2DSpriteBillboard = null
var _extra_creatures: Array[Dictionary] = [] # { "node2d", "billboard", "phase" }
const Residents = preload("res://scripts/expedition/cast.gd")
var _gallery_bias := 0.0
var _residence_id := ""
var _residence_theme: String = "trainer_home"
var _medbay_heal_slots: Array[MeshInstance3D] = []
var _medbay_heal_mats: Array[StandardMaterial3D] = []
var _medbay_heal_light: OmniLight3D = null
var _medbay_heal_seq_t: float = -1.0
var medbay_healing_tray: HealingTray = null
var _medbay_wall_monitor_mat: StandardMaterial3D = null
var _nurse_bow_tween: Tween = null
var _nurse_base_y: float = 0.44
var nurse_bow_count: int = 0
var _amberbox_pc_mat: StandardMaterial3D = null
var _sparring_ring_mat: StandardMaterial3D = null
var _sparring_ring_light: OmniLight3D = null
var _poster_path_override: String = ""
var _lab_pedestals_2d: Dictionary = {} # species_id -> _BioContainmentPedestal
var _lab_orb_nodes: Dictionary = {} # species_id -> Node3D
var _lab_inspect_overlays: Dictionary = {} # species_id -> Node3D (shown ONLY when inspecting an orb!)
var _lab_ref: Node = null
var _assistant_pairs: Array[Dictionary] = [] # { "node2d", "billboard" }
var _aquarium_swimmers: Array[Dictionary] = [] # { "sprite": Sprite3D, "center": Vector3, "rx": float, "ry": float, "rz": float, "speed": float, "phase": float }
var _aquarium_ferns: Array[Dictionary] = [] # { "node": Sprite3D, "phase": float }
var _e_keycap_3d: Sprite3D = null
var _lab_holo_rings: Array[MeshInstance3D] = []
var _lab_tube_cores: Array[Node3D] = []
var _amber_orb_mesh: Node3D = null
var _follower_species_loaded: String = ""
var _anim_t: float = 0.0
var _gym_ref: Node = null
var _gym_boulder_pairs: Array[Dictionary] = [] # { "node2d": Node2D, "node3d": Node3D, "crack_mat": StandardMaterial3D }
var _gym_bridge_nodes: Dictionary = {} # bridge_id -> { "node": Node3D, "raised": bool, "target_y": float }
var _gym_plate_mats: Dictionary = {} # plate_id -> StandardMaterial3D
var _gym_conduit_mats: Dictionary = {} # plate_id -> StandardMaterial3D
var _gym_torch_lights: Array[OmniLight3D] = []
var _extended_anims: Array[Dictionary] = []
var _extended_cam_spec: Dictionary = {}
var _active_trial_id: String = ""
var _is_elemental_gym: bool = false
var _warden_dais_y: float = 0.74
var _elemental_switch_3d: Dictionary = {} # sid -> { "mat", "light", "accent" }
var _elemental_subgates_3d: Dictionary = {} # gid -> { "node", "kind" }
var _elemental_barrier_3d: Node3D = null

static var _aquarium_shader: Shader = null


static func clear_shader_cache() -> void:
	_aquarium_shader = null


static func get_trial_arena_elevation_y(pos_2d: Vector2) -> float:
	## Continuous 3-Tier Tectonic Quarry elevation mapping (matches ApexTrial1Interior 360x448):
	##  - Tier 3 Warden Taro's Elevated Sanctum (y <= -136): +0.74m (flush atop step_stone deck!)
	##  - Tier 3 Open Recessed Stone Staircase (y from -108 up to -136): smooth ramp 0.0m -> +0.74m
	##  - Tier 2 Quarry Floor, Raised Bridges & Tier 1 Entrance Lobby: 0.0m
	if pos_2d.y <= -136.0:
		return 0.74
	if pos_2d.y < -108.0:
		var t: float = clampf((-108.0 - pos_2d.y) / 28.0, 0.0, 1.0)
		return t * 0.74
	return 0.0


static func get_lab_elevation_y(pos_2d: Vector2) -> float:
	## Continuous 2-story elevation mapping matching the expanded 528x368 Paleo-Research Institute:
	##  - 2F Observation Mezzanine Gallery (y <= -104): +2.602m (flush atop steel/slate gallery deck)
	##  - Far-Left & Far-Right Recessed Steel Staircases (|x| >= 210, y from +16 up to -76): smooth ramp 0.0m -> +2.602m
	##  - 2F Corner Landings (|x| >= 210, y <= -76): +2.602m
	##  - 1F Raised Center Research Dais (|x| <= 114, y: -56..+84): +0.077m (top of LabCenterStoneDais!)
	##  - 1F Polished Laboratory Tile Floor: 0.002m
	if pos_2d.y <= -104.0:
		return 2.602
	if absf(pos_2d.x) >= 210.0:
		if pos_2d.y <= -76.0:
			return 2.602
		if pos_2d.y >= 16.0:
			return 0.002
		var t: float = clampf((16.0 - pos_2d.y) / 92.0, 0.0, 1.0)
		return 0.002 + t * 2.60
	if absf(pos_2d.x) <= 114.0 and pos_2d.y >= -56.0 and pos_2d.y <= 84.0:
		return 0.077
	return 0.002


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
	_warden_2d = extra_refs.get("warden", null) as Node2D
	_clerk_2d = extra_refs.get("clerk", null) as Node2D
	_specialist_2d = extra_refs.get("specialist", null) as Node2D
	_house_partner_2d = extra_refs.get("house_partner", null) as Node2D
	_residence_id = str(extra_refs.get("residence_id", ""))
	_residence_theme = str(extra_refs.get("residence_theme", "trainer_home")).strip_edges().to_lower()
	_poster_path_override = str(extra_refs.get("poster_path", ""))
	_lab_pedestals_2d = extra_refs.get("pedestals", {}) as Dictionary
	_lab_ref = extra_refs.get("lab_ref", null) as Node
	_gym_ref = extra_refs.get("gym_ref", null) as Node
	_active_trial_id = str(extra_refs.get("trial_id", "")).strip_edges().to_lower()
	_is_elemental_gym = (kind == "trial_arena" and (bool(extra_refs.get("elemental_gym_mode", false)) or (_gym_ref == null and GymArenas.is_custom_elemental_gym(_active_trial_id))))
	_elemental_switch_3d.clear()
	_elemental_subgates_3d.clear()
	_elemental_barrier_3d = null
	_warden_dais_y = 0.74
	var env_preset := kind
	if _is_elemental_gym:
		var tprof := GymArenas.get_trial_profile(_active_trial_id)
		env_preset = str(tprof.get("env_preset", "trial_arena"))
		_warden_dais_y = float(tprof.get("dais_y", 0.44))
	elif kind == "epoch_council_chamber":
		var cid := str(extra_refs.get("councilor_id", "kaelen")).strip_edges().to_lower()
		env_preset = "epoch_council_" + cid
	var gym_boulders_raw: Array = extra_refs.get("gym_boulders", []) as Array
	var assistants_raw: Array = extra_refs.get("assistants", []) as Array
	var ambient_creatures_raw: Array = extra_refs.get("ambient_creatures", []) as Array
	var is_ext_room: bool = ExtendedRooms.is_extended_room(kind)
	_origin_2d = Vector2.ZERO if (is_ext_room or kind in ["valencius_lab", "trial_arena", "med_bay", "med_bay_2f", "tech_mart", "battle_dojo", "residence_workshop"]) else ORIGIN_2D
	if is_ext_room:
		_extended_cam_spec = ExtendedRooms.get_camera_spec(kind)
	else:
		_extended_cam_spec = {}

	var focus_d: float = float(_extended_cam_spec.get("focus_d", 10.8)) if not _extended_cam_spec.is_empty() else (11.8 if kind in ["med_bay_2f", "battle_dojo"] else (11.4 if kind in ["trial_arena", "valencius_lab"] else (10.2 if kind in ["med_bay", "tech_mart"] else 9.2)))
	var room_light := HD2DEnvironment.build_world_env_and_sun(self, env_preset, focus_d)
	if kind in ["med_bay","med_bay_2f","tech_mart","battle_dojo","residence_workshop","valencius_lab"]:
		var ambient := (room_light.world_env as WorldEnvironment).environment
		ambient.tonemap_exposure *= .86
		ambient.glow_intensity *= .78
		var district := _residence_id.get_slice("_",0)
		if kind == "valencius_lab" or district in ["amberlink","sparkcrag","splice","fusion","frosthearth"]:
			ambient.adjustment_color_correction = LightingManager.get_color_grading_lut("glacial_frost")
			ambient.ambient_light_color = ambient.ambient_light_color.lerp(Color("a0d5ea"),.41)
		elif district in ["bogstilt","cycad","fernhollow","tideglass"]:
			ambient.ambient_light_color = ambient.ambient_light_color.lerp(Color("a0c6a3"),.42)

	# Tilted HD-2D Diorama Camera framing the warm 2-story lab / Med-Bay / 2F Lounge / Dojo / Trading Post!
	camera = Camera3D.new()
	camera.name = "HD2DInteriorCamera"
	camera.fov = float(_extended_cam_spec.get("fov", 37.0)) if not _extended_cam_spec.is_empty() else (39.5 if kind == "valencius_lab" else (37.0 if kind in ["med_bay_2f", "battle_dojo"] else (36.0 if kind in ["house_f1", "tech_mart"] else 34.0)))
	var cam_init_pos := Vector3(0.0, 5.4, 7.6)
	if not _extended_cam_spec.is_empty():
		cam_init_pos = Vector3(0.0, float(_extended_cam_spec.get("base_y", 6.0)), float(_extended_cam_spec.get("base_z", 9.2)))
	elif kind == "house_f1":
		cam_init_pos = Vector3(0.0, 5.85, 8.75)
	elif kind == "trial_arena":
		cam_init_pos = Vector3(0.0, 6.8, 9.2)
	elif kind == "valencius_lab":
		cam_init_pos = Vector3(0.0, 6.35, 11.45)
	elif kind == "med_bay":
		cam_init_pos = Vector3(0.0, 5.6, 8.8)
	elif kind in ["med_bay_2f", "battle_dojo"]:
		cam_init_pos = Vector3(0.0, 6.3, 9.8)
	elif kind == "tech_mart":
		cam_init_pos = Vector3(0.0, 5.4, 8.2)
	elif kind == "residence_workshop":
		cam_init_pos = Vector3(0.0, 5.2, 7.8)
	camera.position = cam_init_pos
	add_child(camera)
	if PixelArtEnforcer != null:
		PixelArtEnforcer.attach_landscape_pass(self, 0.5)
	var init_look := Vector3(0.0, 0.50, -0.15)
	if not _extended_cam_spec.is_empty():
		init_look = Vector3(0.0, float(_extended_cam_spec.get("look_y", 0.72)), -0.35)
	elif kind == "valencius_lab":
		init_look = Vector3(0.0, 1.38, -0.85)
	elif kind == "med_bay":
		init_look = Vector3(0.0, 0.72, -0.35)
	elif kind in ["med_bay_2f", "battle_dojo"]:
		init_look = Vector3(0.0, 0.68, -0.25)
	elif kind == "tech_mart":
		init_look = Vector3(0.0, 0.64, -0.25)
	camera.look_at(init_look, Vector3.UP)
	camera.make_current()

	_extended_anims.clear()
	if is_ext_room:
		_extended_anims = ExtendedRooms.build_room(self, kind, extra_refs)
	else:
		match kind:
			"bedroom":
				_build_bedroom_2f_diorama()
			"valencius_lab":
				_build_valencius_lab_diorama()
			"trial_arena":
				if _is_elemental_gym:
					var sw_s: Array = extra_refs.get("gym_switch_specs", []) as Array
					var sg_s: Array = extra_refs.get("gym_subgate_specs", []) as Array
					_extended_anims = GymArenas.build_elemental_gym(self, _active_trial_id, sw_s, sg_s)
				else:
					_build_trial_arena_diorama(gym_boulders_raw)
			"med_bay":
				_build_med_bay_diorama()
			"med_bay_2f":
				_build_med_bay_2f_diorama()
			"battle_dojo":
				_build_battle_dojo_diorama()
			"tech_mart":
				_build_tech_mart_diorama()
			"residence_workshop":
				_build_residence_diorama()
			_:
				_build_house_f1_diorama()

	if kind in ["epoch_citadel_hub","valencius_lab"]:
		preload("res://scripts/hd2d/branch_exhibits.gd").draw_cases(self, _residence_id)
	var finish = preload("res://scripts/hd2d/epoch_joinery.gd")
	if kind == "trial_arena":
		finish.trial(self, _active_trial_id)
	else:
		_shell_floor = finish.install(self, kind, _residence_id)
		var gallery = extra_refs.get("gallery")
		if gallery:
			gallery.build_stage(self)
			_gallery_bias = float(gallery.lot[0])/64.0
			camera.fov += absf(_gallery_bias)*5.6
	if TownCraft.PLACES.has(_residence_id) and kind in ["med_bay", "med_bay_2f", "tech_mart", "battle_dojo", "valencius_lab"]:
		var decor := TownCraft.new()
		add_child(decor)
		decor.inside(_residence_id, kind)
	# Crisp shaded Sprite3D Player synced 1:1 with active GameState / TrainerSettings avatar!
	player_billboard = HD2DSpriteBillboard.new()
	player_billboard.name = "HD2DPlayer"
	var role := OverworldPlayer.resolve_active_player_role(false)
	player_billboard.set_character_role(role, 1.22)
	player_billboard.set_contact_shadow_style(Vector2(1.06, 0.94), 0.94, 0.0)
	player_billboard.set_meta("active_avatar_role", role)
	add_child(player_billboard)

	_e_keycap_3d = HD2DEnvironment.make_floating_e_keycap_indicator()
	# Interior cameras sit closer than overworld cameras; normalize [E] scale to match crisp overworld proportions
	_e_keycap_3d.pixel_size = 0.020
	add_child(_e_keycap_3d)
	if is_instance_valid(_player_2d):
		_player_2d.use_3d_interact_prompt = true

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

	if is_instance_valid(_house_partner_2d):
		var sp_id := str(_house_partner_2d.get("species_id")) if _house_partner_2d.get("species_id") != null else "sapshell"
		var hp_tex := BW2SpriteAtlas.get_species_texture(sp_id)
		if hp_tex != null:
			_house_partner_bb = HD2DSpriteBillboard.new()
			_house_partner_bb.name = "HD2DHousePartner"
			var hp_h: float = float(_house_partner_2d.get("sprite_height_m")) if _house_partner_2d.get("sprite_height_m") != null else 0.88
			_house_partner_bb.set_creature_texture(hp_tex, hp_h, false, true, sp_id)
			_house_partner_bb.position = _map_2d_to_3d(_house_partner_2d.position)
			add_child(_house_partner_bb)

	_extra_creatures.clear()
	for ci in range(ambient_creatures_raw.size()):
		var c_nd := ambient_creatures_raw[ci] as Node2D
		if not is_instance_valid(c_nd):
			continue
		var c_sp := str(c_nd.get("species_id")) if c_nd.get("species_id") != null else "trilobug"
		var c_tex := BW2SpriteAtlas.get_species_texture(c_sp)
		if c_tex == null:
			continue
		var c_bb := HD2DSpriteBillboard.new()
		c_bb.name = "HD2DAmbient_" + str(c_nd.name)
		var c_h: float = float(c_nd.get("sprite_height_m")) if c_nd.get("sprite_height_m") != null else 0.86
		var c_flip: bool = bool(c_nd.get("facing_flip_h")) if c_nd.get("facing_flip_h") != null else false
		c_bb.set_creature_texture(c_tex, c_h, c_flip, true, c_sp)
		c_bb.set_contact_shadow_style(Vector2(1.12, 0.96), 0.98, 0.0)
		c_bb.position = _map_2d_to_3d(c_nd.position)
		add_child(c_bb)
		_extra_creatures.append({ "node2d": c_nd, "billboard": c_bb, "phase": float(ci) * 1.9 })

	if is_instance_valid(_prof_2d):
		prof_billboard = HD2DSpriteBillboard.new()
		prof_billboard.name = "HD2DProfValencius"
		var prof_h: float = 1.42 if kind == "valencius_lab" else 1.28
		if not prof_billboard.set_character_role("professor", prof_h):
			prof_billboard.set_character_role("scientist", prof_h)
		var pp3 := _map_2d_to_3d(_prof_2d.position)
		pp3.y = 0.142 if kind == "valencius_lab" else 0.002
		prof_billboard.position = pp3
		prof_billboard.visible = _prof_2d.visible
		prof_billboard.set_contact_shadow_style(Vector2(1.06, 0.94), 0.94, 0.0)
		prof_billboard.set_facing_dir(Vector2.DOWN)
		add_child(prof_billboard)

	if is_instance_valid(_rival_2d):
		rival_billboard = HD2DSpriteBillboard.new()
		rival_billboard.name = "HD2DRivalVex"
		if not rival_billboard.set_character_role("rival", 1.24):
			rival_billboard.set_character_role("ace_trainer", 1.24)
		var rp3 := _map_2d_to_3d(_rival_2d.position)
		if kind == "valencius_lab":
			rp3.y = get_lab_elevation_y(_rival_2d.position)
		rival_billboard.position = rp3
		rival_billboard.visible = _rival_2d.visible
		rival_billboard.set_contact_shadow_style(Vector2(1.06, 0.94), 0.94, 0.0)
		rival_billboard.set_facing_dir(Vector2.LEFT)
		add_child(rival_billboard)

	if is_instance_valid(_warden_2d):
		warden_billboard = HD2DSpriteBillboard.new()
		warden_billboard.name = "HD2DTrialWarden"
		var w_role := str(_warden_2d.get_meta("character_role", "warden_taro")).strip_edges().to_lower()
		if w_role.is_empty():
			w_role = "warden_taro"
		if not warden_billboard.set_character_role(w_role, 1.32):
			warden_billboard.set_character_role("ace_trainer", 1.32)
		var wp := _map_2d_to_3d(_warden_2d.position)
		warden_billboard.position = Vector3(wp.x, _warden_dais_y if kind == "trial_arena" else 0.0, wp.z)
		warden_billboard.set_facing_dir(Vector2.DOWN)
		add_child(warden_billboard)

	var address := _residence_id if _residence_id else kind + ":" + str(GameState.current_gym_trial_id)
	if kind == "med_bay":
		nurse_billboard = HD2DSpriteBillboard.new()
		nurse_billboard.name = "HD2DMedBayNurse"
		if not nurse_billboard.set_character_role("nurse", 1.44):
			if not nurse_billboard.set_character_role("lab_assistant_f", 1.44):
				nurse_billboard.set_character_role("mom", 1.44)
		nurse_billboard.dress_as(address + ":nurse")
		nurse_billboard.position = Vector3(0.0, 0.44, -1.48) + _map_2d_to_3d(ServicePlan.clinic(_residence_id).shift)
		nurse_billboard.set_facing_dir(Vector2.DOWN)
		add_child(nurse_billboard)

	if is_instance_valid(_clerk_2d):
		clerk_billboard = HD2DSpriteBillboard.new()
		var desired_clerk_role := str(_clerk_2d.get_meta("character_role", "mart_clerk"))
		if kind == "med_bay":
			clerk_billboard.name = "HD2DMedBaySpecialist"
			if desired_clerk_role == "mart_clerk":
				desired_clerk_role = "relic_appraiser"
			if not clerk_billboard.set_character_role(desired_clerk_role, 1.40):
				clerk_billboard.set_character_role("scientist", 1.40)
		else:
			clerk_billboard.name = "HD2DTechMartClerk"
			if not clerk_billboard.set_character_role(desired_clerk_role, 1.40):
				clerk_billboard.set_character_role("lab_assistant_m", 1.40)
		clerk_billboard.dress_as(address + ":clerk")
		var cp := _map_2d_to_3d(_clerk_2d.position)
		if kind == "med_bay":
			# The tutor stands behind the desk, facing the aisle.
			clerk_billboard.position = Vector3(cp.x + signf(cp.x)*0.68, 0.36, cp.z - 0.04)
			clerk_billboard.set_facing_dir(Vector2.RIGHT if cp.x<0 else Vector2.LEFT)
		elif kind == "tech_mart":
			clerk_billboard.position = Vector3(cp.x, 0.24, cp.z - 0.44)
			clerk_billboard.set_facing_dir(Vector2.DOWN)
		else:
			clerk_billboard.position = Vector3(cp.x + 0.68, 0.24, cp.z - 0.04)
			clerk_billboard.set_facing_dir(Vector2.LEFT)
		add_child(clerk_billboard)

	if is_instance_valid(_specialist_2d):
		specialist_billboard = HD2DSpriteBillboard.new()
		specialist_billboard.name = "HD2DWorkshopSpecialist"
		var spec_prop_role: Variant = _specialist_2d.get("character_role_hint")
		var spec_role: String = str(spec_prop_role).strip_edges() if spec_prop_role != null else ""
		if spec_role.is_empty():
			spec_role = str(_specialist_2d.get_meta("character_role", "relic_appraiser"))
		if not specialist_billboard.set_character_role(spec_role, 1.24):
			if not specialist_billboard.set_character_role("relic_appraiser", 1.24):
				specialist_billboard.set_character_role("lab_assistant_m", 1.24)
		specialist_billboard.dress_as(Residents.identity(_specialist_2d, address))
		specialist_billboard.position = _map_2d_to_3d(_specialist_2d.position)
		var spec_facing_v: Variant = _specialist_2d.get_meta("base_facing", Vector2.DOWN)
		specialist_billboard.set_facing_dir(spec_facing_v as Vector2 if spec_facing_v is Vector2 else Vector2.DOWN)
		add_child(specialist_billboard)

	# Lively Scientific Assistants & 2F Med-Bay Lounge NPCs with crisp Gen 5 walk sheets & real shadows!
	_assistant_pairs.clear()
	for a_node in assistants_raw:
		if not is_instance_valid(a_node):
			continue
		var abb := HD2DSpriteBillboard.new()
		abb.name = "HD2D_" + str(a_node.name)
		var prop_role: Variant = a_node.get("character_role")
		var role_s: String = str(prop_role) if prop_role != null else str(a_node.get_meta("character_role", "lab_assistant_m"))
		var is_counter_npc: bool = kind == "med_bay_2f" and str(a_node.name) in ["KindleGuildClerk", "SparringRingAttendant"]
		var is_fg_tea_master: bool = kind == "med_bay_2f" and str(a_node.name) == "TeaMasterNPC"
		var is_dojo_master: bool = kind == "battle_dojo" and str(a_node.name) == "DojoMasterKenji"
		var npc_h: float = 1.12 if is_fg_tea_master else (1.36 if (is_counter_npc or is_dojo_master) else 1.24)
		if not abb.set_character_role(role_s, npc_h):
			abb.set_character_role("scientist", npc_h)
		abb.dress_as(Residents.identity(a_node, address))
		var ap2: Vector2 = (a_node as Node2D).position
		var ap3 := _map_2d_to_3d(ap2)
		ap3.y = get_lab_elevation_y(ap2) if kind == "valencius_lab" else (0.34 if is_fg_tea_master else (0.24 if is_counter_npc else (0.18 if is_dojo_master else 0.002)))
		abb.position = ap3
		abb.set_contact_shadow_style(Vector2(1.06, 0.94), 0.94, 0.0)
		var bf: Variant = a_node.get("base_facing")
		if bf == null:
			bf = a_node.get_meta("base_facing", Vector2.DOWN)
		if bf is Vector2:
			abb.set_facing_dir(bf as Vector2)
		add_child(abb)
		if a_node is GuildClerkNPC:
			(a_node as GuildClerkNPC).attach_3d_alert_bubble(abb)
		_assistant_pairs.append({ "node2d": a_node, "billboard": abb })

	var mote_col := Color(1.0, 0.92, 0.68, 0.68) if kind == "valencius_lab" else Color(1.0, 0.90, 0.56, 0.72)
	HD2DEnvironment.spawn_ambient_motes(self, Vector3(0.0, 2.1, -0.4), Vector3(4.2, 1.8, 2.8), mote_col, 26)
	if kind in ["residence_workshop", "valencius_lab"]:
		apply_time_of_day_phase(TimeOfDayManager.get_phase_for_hour(TimeOfDayManager.get_world_time_hours()), false)
		if not TimeOfDayManager.phase_changed.is_connected(apply_time_of_day_phase):
			TimeOfDayManager.phase_changed.connect(apply_time_of_day_phase)
	else:
		_sync_interior_sprite_lighting("day")
	_sync_actors(0.0)


func _sync_interior_sprite_lighting(phase: String = "day") -> void:
	## Grounds every indoor HD2DSpriteBillboard into the warm cozy lamp-lit diorama via Phase 2 rim shaders!
	var amb_tint := Color("#FFE8C8")
	var amb_mix := 0.10
	var rim_col := Color("#FFD088")
	var rim_str := 0.24
	var lamp_col := Color("#FFBE64")
	var lamp_str := 0.22
	var sh_tint := Color(0.16, 0.11, 0.08, 1.0)
	match phase:
		"dusk":
			amb_tint = Color("#FFD4A8")
			amb_mix = 0.14
			rim_col = Color("#FFB060")
			rim_str = 0.30
			lamp_str = 0.30
		"night":
			amb_tint = Color("#C8D0F0")
			amb_mix = 0.16
			rim_col = Color("#FFC66C")
			rim_str = 0.32
			lamp_str = 0.38
			sh_tint = Color(0.08, 0.09, 0.18, 1.0)
		_:
			if room_kind == "valencius_lab":
				amb_tint = Color("#EEF6FF")
				amb_mix = 0.08
				rim_col = Color("#B8E6FF")
				rim_str = 0.22
				lamp_col = Color("#FFD482")
				lamp_str = 0.16
				sh_tint = Color(0.11, 0.14, 0.20, 1.0)
			elif room_kind in ["med_bay", "med_bay_2f"]:
				amb_tint = Color("#FFF0DC")
				rim_col = Color("#FFCE7A")
				rim_str = 0.26
				lamp_col = Color("#FFA864")
			elif room_kind == "tech_mart":
				amb_tint = Color("#F8ECDC")
				rim_col = Color("#C4E8FF")
				rim_str = 0.24
				lamp_col = Color("#FFD27C")
	if not is_inside_tree():
		for ch in get_children():
			if ch is HD2DSpriteBillboard:
				(ch as HD2DSpriteBillboard).apply_environment_lighting(amb_tint, amb_mix, rim_col, rim_str, Vector2(0.45, -0.85), lamp_col, lamp_str, Vector2(0.0, -1.0), sh_tint)
		return
	for nd in get_tree().get_nodes_in_group("hd2d_sprite_billboards"):
		if nd is HD2DSpriteBillboard and is_instance_valid(nd):
			(nd as HD2DSpriteBillboard).apply_environment_lighting(amb_tint, amb_mix, rim_col, rim_str, Vector2(0.45, -0.85), lamp_col, lamp_str, Vector2(0.0, -1.0), sh_tint)


var _tod_tween: Tween = null
var _shell_floor: ShaderMaterial


func apply_time_of_day_phase(phase: String, smooth: bool = true) -> void:
	## Crossfades the 3D HD-2D indoor WorldEnvironment & DirectionalLight3D for Morning / Day / Dusk / Night
	## so resting in bed visibly shifts the 3D diorama from sunlit golden morning to cozy moonlit night!
	var env_node: WorldEnvironment = null
	var sun_node: DirectionalLight3D = null
	for ch in get_children():
		if ch is WorldEnvironment:
			env_node = ch as WorldEnvironment
		elif ch is DirectionalLight3D:
			sun_node = ch as DirectionalLight3D

	var amb_col := Color("#D8CBB8")
	var amb_energy := 0.88
	var sun_col := Color("#FFE8C2")
	var sun_energy := 1.24
	var lamp_scale := 1.0
	match phase:
		"morning", "dawn":
			amb_col = Color("#F5DFC2")
			amb_energy = 0.80
			sun_col = Color("#FFE0A2")
			sun_energy = 1.06
			lamp_scale = 0.82
		"day":
			amb_col = Color("#DFD3C2")
			amb_energy = 0.78
			sun_col = Color("#FFECD0")
			sun_energy = 1.00
			lamp_scale = 0.78
		"dusk":
			amb_col = Color("#D89E74")
			amb_energy = 0.74
			sun_col = Color("#FF9A52")
			sun_energy = 0.96
			lamp_scale = 1.25
		"night":
			amb_col = Color("#4C5E8E")
			amb_energy = 0.50
			sun_col = Color("#7DA4F0")
			sun_energy = 0.42
			lamp_scale = 1.75

	# Pale walls and floorboards reflect the window lights as well as daylight.
	if room_kind in ["bedroom", "house_f1", "valencius_lab", "residence_workshop"]:
		amb_energy *= 0.78
		sun_energy *= 0.40 if phase != "night" else 0.60
		lamp_scale *= 0.42 if phase != "night" else 0.63

	if _shell_floor != null:
		_shell_floor.set_shader_parameter("light", 0.0 if phase == "night" else 1.0)
	if _tod_tween != null and _tod_tween.is_valid():
		_tod_tween.kill()
		_tod_tween = null

	if smooth and is_inside_tree():
		_tod_tween = create_tween()
		_tod_tween.set_parallel(true)
		if env_node != null and env_node.environment != null:
			_tod_tween.tween_property(env_node.environment, "ambient_light_color", amb_col, 0.50).set_trans(Tween.TRANS_SINE)
			_tod_tween.tween_property(env_node.environment, "ambient_light_energy", amb_energy, 0.50).set_trans(Tween.TRANS_SINE)
		if sun_node != null:
			_tod_tween.tween_property(sun_node, "light_color", sun_col, 0.50).set_trans(Tween.TRANS_SINE)
			_tod_tween.tween_property(sun_node, "light_energy", sun_energy, 0.50).set_trans(Tween.TRANS_SINE)
	else:
		if env_node != null and env_node.environment != null:
			env_node.environment.ambient_light_color = amb_col
			env_node.environment.ambient_light_energy = amb_energy
		if sun_node != null:
			sun_node.light_color = sun_col
			sun_node.light_energy = sun_energy

	# Lamps mounted inside furniture are nested under their own pivot nodes.
	for ch in find_children("*", "OmniLight3D", true, false):
		if ch is OmniLight3D:
			var ol := ch as OmniLight3D
			if not ol.has_meta("base_energy"):
				ol.set_meta("base_energy", ol.light_energy)
			var base_e: float = float(ol.get_meta("base_energy", ol.light_energy))
			var target_e := base_e * lamp_scale
			if smooth and is_inside_tree() and _tod_tween != null:
				_tod_tween.tween_property(ol, "light_energy", target_e, 0.50)
			else:
				ol.light_energy = target_e
	_sync_interior_sprite_lighting(phase)


func _map_2d_to_3d(p2: Vector2) -> Vector3:
	return Vector3((p2.x - _origin_2d.x) * PX_TO_M, 0.0, (p2.y - _origin_2d.y) * PX_TO_M)


func _build_bedroom_2f_diorama() -> void:
	## Cozy Pokémon Scarlet & Violet × Octopath 2F Player Bedroom:
	## Softened honey-oak floor planks (~20% lower dark-line contrast), curtained golden-hour window
	## casting a soft sunlight shaft, study desk with amber desk lamp & Paleo-PC, starter dino plushies
	## shelf (Kindlony, Finnyx & Cycylo!), quilted bed, wall posters, Amber-Orb rug & oak side stairs.
	var floor_wood := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color(0.95, 0.90, 0.84), Vector3(4.2, 2.8, 1.0), 0.88, true)
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.69, 0.71, 0.63))
	var trim_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.50, 0.30, 0.16), Vector3(2.0, 2.0, 1.0))
	var dark_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.18, 0.10), Vector3(2.0, 2.0, 1.0))
	var rug_mat := HD2DEnvironment.make_amber_orb_rug_mat()
	var poster_mat := HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/posters/poster_bedroom_league.png")
	var quilt_mat := HD2DEnvironment.make_quilt_mat(Color(0.90, 0.36, 0.16))
	var pillow_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.90, 0.88, 0.82))
	var cyan_screen := HD2DEnvironment.make_emissive_mat(Color(0.14, 0.76, 0.92), 1.05)
	var lamp_amber := HD2DEnvironment.make_emissive_mat(Color("#FFC85E"), 1.22)
	var slate_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.18, 0.22, 0.30), Vector3.ONE, 0.50, true)
	var curt_win_mat := _make_curtained_sunset_window_mat()

	# 1. Softened Honey-Oak Timber Floor & Cutaway Wainscoted Walls
	HD2DEnvironment.add_box(self, Vector3(8.2, 0.24, 5.2), Vector3(0.0, -0.12, 0.0), floor_wood)
	HD2DEnvironment.add_box(self, Vector3(8.4, 2.85, 0.26), Vector3(0.0, 1.42, -2.55), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(8.4, 0.82, 0.30), Vector3(0.0, 0.41, -2.52), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(8.5, 0.18, 0.34), Vector3(0.0, 2.86, -2.55), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.26, 2.85, 5.2), Vector3(-4.12, 1.42, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.26, 2.85, 5.2), Vector3(4.12, 1.42, 0.0), wall_cream)
	for bx in [-3.9, -1.75, 1.75, 3.9]:
		HD2DEnvironment.add_box(self, Vector3(0.18, 2.85, 0.20), Vector3(bx, 1.42, -2.42), dark_oak)

	# Iconic Pokémon-Style High-Detail Woven Pokéball Medallion Rug right in center of room!
	HD2DFurnitureKit.make_hd2d_flat_rug(self, "rug_pokeball_woven.png", Vector3(0.0, 0.025, 0.28), Vector2(2.74, 2.74), "BedroomPokeballRugHD2D")

	# 2. Curtained Golden-Hour Window (never flat white!) + Soft Volumetric Window Light Shaft!
	HD2DEnvironment.add_quad_screen(self, Vector2(1.54, 1.16), Vector3(2.68, 1.82, -2.38), curt_win_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(2.35, 1.80, -1.25), Color("#FFD68A"), 0.78, 4.8, true)
	add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(2.58, 2.24, -2.05), 1.45, 4.1, Vector3(24.0, -18.0, 22.0), Color("#FFE2A4"), 0.16))

	# 3. Framed PB Ranked League / Epoch Citadel Skyline Poster on North Wall
	HD2DEnvironment.add_box(self, Vector3(1.06, 1.06, 0.08), Vector3(1.36, 1.84, -2.40), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.94, 0.94), Vector3(1.36, 1.84, -2.352), poster_mat)

	# 4. Flush-Aligned North Wall Furniture Line (z = -2.06): Study Desk + Centered Chair, Bookshelf + Plushies, TV, Armchair, Trophy Dresser & Lamp!
	HD2DFurnitureKit.build_bedroom_pc_desk(self, Vector3(-2.86, 0.0, -2.06), 1.66, 0.78)
	HD2DFurnitureKit.build_wooden_chair(self, Vector3(-2.86, 0.0, -1.44), 180.0, dark_oak, trim_oak, quilt_mat)
	_amber_orb_mesh = null

	ExtendedRooms._add_framed_art(self, Vector3(-2.75, 2.02, -2.35), Vector2(1.36, 0.86), "res://assets/interiors/posters/poster_lab_fossils.png", ExtendedRooms._palette())
	# 5. Sculpted Bookshelf + Starter Dino Plushies Wall Shelf (100% clear of top-left HUD!) + Retro CRT TV Console + World Map
	HD2DFurnitureKit.build_bookshelf_3d(self, Vector3(-1.32, 0.0, -2.06), 0.96, 1.44, 0.46, trim_oak, dark_oak, 1, 0.0)
	HD2DFurnitureKit.make_hd2d_wall_prop(self, "bedroom_plushies_shelf.png", Vector3(-1.15, 2.08, -2.32), 1.18, 0.0, "BedroomDinoPlushiesShelf")

	HD2DFurnitureKit.build_tv_console(self, Vector3(-0.04, 0.0, -2.06), 1.10, 0.50, 0.44, trim_oak, dark_oak, slate_mat, HD2DEnvironment.make_tv_broadcast_mat())
	HD2DEnvironment.add_box(self, Vector3(1.12, 0.72, 0.08), Vector3(0.24, 1.90, -2.40), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.98, 0.60), Vector3(0.24, 1.90, -2.352), HD2DEnvironment.make_world_map_mat())

	# Warm NE Furnishing under the Epoch Citadel Poster & Curtained Sunset Window (100% visible above Descending Stairs!)
	HD2DFurnitureKit.build_plush_sofa(self, Vector3(1.22, 0.0, -1.96), 0.78, 0.64, 0.0, dark_oak, quilt_mat, pillow_mat, 1)
	HD2DFurnitureKit.build_wardrobe_dresser(self, Vector3(2.44, 0.0, -2.08), 1.24, 1.18)
	HD2DFurnitureKit.build_floor_lamp(self, Vector3(3.48, 0.0, -2.00), 0.96, true)

	# 6. Strictly Straight Vertical Pokémon Quilted Bed & Bedside Nightstand with generous walkway clear of Desk Chair!
	HD2DFurnitureKit.build_bed(self, Vector3(-2.78, 0.0, 1.26), 1.44, 1.10, dark_oak, trim_oak, quilt_mat, pillow_mat, -1.0)
	HD2DFurnitureKit.build_nightstand(self, Vector3(-3.66, 0.0, 0.44), 0.50, 0.48, 0.48, trim_oak, dark_oak)

	# 7. Hand-Crafted HD-2D Carved Oak Descending Stairwell (compact height so Trophy Dresser & Lamp shine cleanly behind!) + Potted Plants!
	HD2DFurnitureKit.build_bedroom_stairs_down(self, Vector3(3.04, 0.0, 0.06), 1.72, 1.22)
	HD2DFurnitureKit.build_potted_plant(self, Vector3(2.36, 0.0, 1.48), 0, 1.04)
	HD2DFurnitureKit.build_potted_plant(self, Vector3(3.30, 0.0, 1.38), 2, 1.06)


func _build_house_f1_diorama() -> void:
	## Authentic Pokémon Scarlet & Violet × Octopath HD-2D Multi-Zone Home Interior (1F):
	##  1. West Kitchen & Dining Nook: terracotta checkerboard floor, low oak half-wall divider,
	##     cream pantry fridge, simmering hearth stew pot (GPUParticles3D cooking steam!), prep counter
	##     with cutting board/berry basket/plates, and oak dining table with 4 chairs & fruit bowl.
	##  2. Center-East Cozy Living Room: softened honey-oak planks, large woven crimson-amber rug,
	##     plush sofa + reading armchair + coffee table with mugs & magazines, brick hearth + retro TV,
	##     packed family bookshelf, potted houseplants, and lounging Family Sapshell partner!
	##  3. South-Center Entry Foyer: woven welcome mat (ZERO floating Label3D!), shoe rack, coat hooks
	##     & umbrella stand, potted ferns, and framed Kindle Isles Regional Map!
	##  4. East Warm Side Staircase: handcrafted oak stairs with walnut banister leading up to 2F!
	var floor_wood := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color(0.95, 0.90, 0.84), Vector3(4.5, 3.0, 1.0), 0.88, true)
	var kitchen_tile := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_kitchen_tile.png", Color(0.97, 0.94, 0.90), Vector3(1.9, 2.6, 1.0), 0.86, true)
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.78, 0.69, 0.56))
	var trim_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.52, 0.34, 0.19), Vector3(2.4, 1.8, 1.0))
	var dark_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.19, 0.11), Vector3(2.0, 2.0, 1.0))
	var dining_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.56, 0.37, 0.21), Vector3(2.0, 2.0, 1.0))
	var dining_honey := HD2DEnvironment.make_interior_wood_mat(Color(0.68, 0.48, 0.29), Vector3(2.0, 2.0, 1.0))
	var counter_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.86, 0.81, 0.72), Vector3(2.2, 1.2, 1.0), 0.84, true)
	var brick_hearth := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.66, 0.36, 0.28), Vector3(2.0, 2.0, 1.0), 0.90, true)
	var rug_crimson := HD2DEnvironment.make_quilt_mat(Color(0.82, 0.30, 0.22))
	var sofa_red := HD2DEnvironment.make_velvet_mat(false)
	var chair_teal := HD2DEnvironment.make_velvet_mat(true)
	var fridge_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.92, 0.89, 0.80))
	var brass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.30), Vector3.ONE, 0.44, true)
	brass_mat.metallic = 0.36
	var pot_terra := HD2DEnvironment.make_interior_wood_mat(Color(0.74, 0.34, 0.20), Vector3.ONE)
	var hearth_glow := HD2DEnvironment.make_emissive_mat(Color("#FF9E38"), 1.30)
	var slate_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.20, 0.23, 0.29), Vector3.ONE, 0.72, true)
	var curt_win_mat := _make_curtained_sunset_window_mat()

	# --------------------------------------------------------------------------
	# 1. FLOORING ZONES (Softened Honey-Oak Living Floor + Terracotta Kitchen Tile) & WAINSCOTED WALLS
	# --------------------------------------------------------------------------
	HD2DEnvironment.add_box(self, Vector3(9.4, 0.24, 5.8), Vector3(0.0, -0.12, 0.0), floor_wood)
	# West Kitchen & Dining checkerboard tile inlay + brass transition threshold
	HD2DEnvironment.add_box(self, Vector3(3.45, 0.022, 5.45), Vector3(-2.88, 0.012, 0.0), kitchen_tile, false)
	HD2DEnvironment.add_box(self, Vector3(0.08, 0.026, 5.45), Vector3(-1.14, 0.014, 0.0), brass_mat, false)

	# Perimeter Cream Plaster Walls, Oak Wainscoting, Ceiling Beams & Corner Timber Posts
	HD2DEnvironment.add_box(self, Vector3(9.6, 3.15, 0.28), Vector3(0.0, 1.58, -2.80), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(9.6, 0.90, 0.32), Vector3(0.0, 0.45, -2.76), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(9.65, 0.08, 0.36), Vector3(0.0, 0.93, -2.74), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(9.6, 0.16, 0.34), Vector3(0.0, 3.10, -2.76), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.15, 5.9), Vector3(-4.68, 1.58, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.15, 5.9), Vector3(4.68, 1.58, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.90, 5.7), Vector3(-4.62, 0.45, 0.0), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.90, 5.7), Vector3(4.62, 0.45, 0.0), trim_oak)
	for beam_x in [-4.45, -1.16, 2.38, 4.45]:
		HD2DEnvironment.add_box(self, Vector3(0.18, 3.12, 0.20), Vector3(beam_x, 1.56, -2.66), dark_oak)

	# --------------------------------------------------------------------------
	# 2. ZONE 1: WEST KITCHEN & DINING NOOK (Fridge, Simmering Stove Pot + Steam, Prep Counter, Half-Wall & Dining Set!)
	# --------------------------------------------------------------------------
	# Low Oak Half-Wall Divider with brass cap rail cleanly zoning Kitchen from Living Room (1:1 collider at x=-1.16, z=-1.5..-0.95!)
	HD2DEnvironment.add_box(self, Vector3(0.18, 0.88, 1.12), Vector3(-1.16, 0.44, -1.42), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.24, 0.08, 1.18), Vector3(-1.16, 0.92, -1.42), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.26, 1.02, 0.26), Vector3(-1.16, 0.51, -0.84), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.06, 0.28), Vector3(-1.16, 1.05, -0.84), brass_mat)

	# Sculpted Rounded Retro Cream Pantry Fridge (Far NW corner: x=-3.78, z=-2.20)
	HD2DFurnitureKit.build_retro_fridge(self, Vector3(-3.78, 0.0, -2.20), fridge_cream, dark_oak)

	# HD-2D Cottage Kitchen Hearth Stove & Prep Counter + Rising Steam + Wall Herb Shelf!
	HD2DFurnitureKit.build_kitchen_hearth_stove(self, Vector3(-2.32, 0.0, -2.08), 2.15, true)
	HD2DFurnitureKit.make_hd2d_wall_prop(self, "herb_wall_shelf.png", Vector3(-2.22, 1.94, -2.56), 1.34, 0.0, "HouseKitchenHerbShelf")

	# Sculpted Warm Honey-Chestnut Dining Table (4 turned legs, recessed apron, runner & tableware) + 4 Slatted Wooden Chairs!
	var dt := Vector3(-2.60, 0.0, 0.22)
	var dining_root := HD2DFurnitureKit.build_dining_table(self, dt, Vector2(1.42, 0.92), 0.62, dining_oak, dark_oak, rug_crimson, "HouseDiningTableTop")
	# Soft warm overhead kitchen/dining fill light so the west dining set reads cleanly & warmly
	HD2DEnvironment.add_omni_glow(self, Vector3(dt.x, 2.08, dt.z), Color("#FFE2A8"), 0.46, 3.8)
	# Lathe-turned wooden fruit bowl with spherical berries + ceramic plates & mugs!
	HD2DFurnitureKit.add_dining_tableware(dining_root, 0.66, pot_terra, sofa_red, brass_mat, chair_teal)
	# 4 Open-Legged Slatted Wooden Dining Chairs tucked snugly around the table!
	for ch_spec in [
		[Vector3(-0.42, 0.0, -0.52), 0.0],
		[Vector3(0.42, 0.0, -0.52), 0.0],
		[Vector3(-0.42, 0.0, 0.52), 180.0],
		[Vector3(0.42, 0.0, 0.52), 180.0],
	]:
		HD2DFurnitureKit.build_wooden_chair(self, dt + (ch_spec[0] as Vector3), float(ch_spec[1]), dark_oak, dining_honey, rug_crimson)

	# --------------------------------------------------------------------------
	# 3. ZONE 2: CENTER-EAST COZY LIVING ROOM (Area Rug, Plush Sofa, Armchair, Coffee Table, TV Hearth & Bookshelf!)
	# --------------------------------------------------------------------------
	# High-Detail Ornate Woven Tapestry Area Rug anchoring the Living Room!
	HD2DFurnitureKit.make_hd2d_flat_rug(self, "rug_tapestry_ornate.png", Vector3(1.36, 0.022, 0.34), Vector2(3.45, 2.45), "HouseLivingTapestryRug")

	# Framed Kindle Isles Regional Map on North-Center Wall (-0.72, 1.78, -2.58)
	HD2DEnvironment.add_box(self, Vector3(1.14, 0.82, 0.08), Vector3(-0.72, 1.78, -2.60), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.00, 0.68), Vector3(-0.72, 1.78, -2.552), _make_kindle_isles_map_poster_mat())

	# Sculpted Retro CRT TV Console & Packed 3D Family Bookshelf!
	HD2DFurnitureKit.build_tv_console(self, Vector3(0.58, 0.0, -2.20), 1.20, 0.56, 0.48, trim_oak, dark_oak, slate_mat, HD2DEnvironment.make_tv_broadcast_mat())
	HD2DFurnitureKit.build_bookshelf_3d(self, Vector3(1.88, 0.0, -2.22), 1.06, 1.54, 0.50, trim_oak, dark_oak, 4, 0.0)

	# Golden-Hour Curtained Living Room Windows (unshaded warm sunset gradient, NEVER flat white!) + Sunlight Shaft!
	HD2DEnvironment.add_quad_screen(self, Vector2(1.42, 1.08), Vector3(0.58, 1.88, -2.58), curt_win_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(0.68, 1.92, -1.25), Color("#FFD890"), 0.86, 5.4, true)
	add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(0.58, 2.20, -2.15), 1.48, 4.2, Vector3(24.0, -18.0, 20.0), Color("#FFE2A4"), 0.16))

	# HD-2D Carved Walnut Coffee Table with Lacy Runner, Steaming Teapot, Teacups & Journal!
	var ct := Vector3(1.30, 0.0, 0.26)
	HD2DFurnitureKit.build_coffee_table(self, ct, Vector2(0.88, 0.50), 0.34, dining_oak, dark_oak)

	# Sculpted Plush Crimson Living Room Sofa facing North toward the TV (rolled arms, separated cushions & throw pillow!)
	var sf := Vector3(1.30, 0.0, 0.92)
	HD2DFurnitureKit.build_plush_sofa(self, sf, 1.40, 0.58, 180.0, dark_oak, sofa_red, brass_mat, 2)

	# Sculpted Cozy Teal Reading Armchair facing West on the East edge of the area rug!
	var ac := Vector3(2.62, 0.0, 0.34)
	HD2DFurnitureKit.build_plush_sofa(self, ac, 0.68, 0.62, -90.0, dark_oak, chair_teal, fridge_cream, 1)

	# --------------------------------------------------------------------------
	# 4. ZONE 3: SOUTH-CENTER ENTRY FOYER (Welcome Mat, Slatted Shoe Rack, Coat Hooks & Potted Ferns!)
	# --------------------------------------------------------------------------
	var mat_mi := MeshInstance3D.new()
	var mat_qm := QuadMesh.new()
	mat_qm.size = Vector2(1.48, 0.78)
	mat_mi.mesh = mat_qm
	mat_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mat_mi.position = Vector3(0.0, 0.026, 1.72)
	mat_mi.material_override = _make_woven_welcome_mat()
	mat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mat_mi)

	# Sculpted Slatted Entry Foyer Shoe Rack holding pairs of miniature shoes!
	HD2DFurnitureKit.build_shoe_rack(self, Vector3(-1.12, 0.0, 1.92), dark_oak)
	var coat_sp := Sprite3D.new()
	coat_sp.name = "EntryFoyerCoatAndUmbrella"
	coat_sp.texture = HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_entry_foyer_props.png")
	coat_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	coat_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	coat_sp.alpha_scissor_threshold = 0.50
	coat_sp.shaded = true
	coat_sp.pixel_size = 0.96 / 48.0
	coat_sp.offset = Vector2(0.0, 24.0)
	coat_sp.position = Vector3(4.44, 0.22, 0.92)
	coat_sp.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	add_child(coat_sp)

	# 3 Distinct Hand-Painted HD-2D Potted Indoor Plants across the Foreground!
	HD2DFurnitureKit.build_potted_plant(self, Vector3(-2.45, 0.0, 1.92), 1, 0.92)
	HD2DFurnitureKit.build_potted_plant(self, Vector3(2.26, 0.0, 1.88), 0, 0.90)
	HD2DFurnitureKit.build_potted_plant(self, Vector3(3.88, 0.0, 1.48), 1, 1.02)

	# --------------------------------------------------------------------------
	# 5. ZONE 4: EAST WARM SIDE STAIRCASE UP TO 2F BEDROOM (Clean Wood Handrails, ZERO Floating Label3D!)
	# --------------------------------------------------------------------------
	for si in range(6):
		var sh := 0.20 * float(si + 1)
		HD2DEnvironment.add_box(self, Vector3(0.32, sh, 1.04), Vector3(2.62 + float(si) * 0.30, sh * 0.5, -1.10), trim_oak)
	# Dark-walnut stairwell balustrade & brass finial newel post
	HD2DEnvironment.add_box(self, Vector3(1.88, 0.12, 0.10), Vector3(3.38, 1.12, -0.56), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.96, 0.14), Vector3(2.50, 0.48, -0.56), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.18, 0.10, 0.18), Vector3(2.50, 1.00, -0.56), brass_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(3.25, 1.95, -0.95), Color("#FFD278"), 0.58, 3.8)
	# HD-2D Tall Turned-Brass & Walnut Floor Lamp beside the Emerald Reading Armchair!
	HD2DFurnitureKit.make_hd2d_wall_prop(self, "wall_clock_pendulum.png", Vector3(3.35, 1.92, -2.55), 0.72, 0.0, "FamilyClock")
	HD2DFurnitureKit.make_hd2d_wall_prop(self, "bedroom_plushies_shelf.png", Vector3(1.76, 2.04, -2.54), 1.06, 0.0, "FamilyStarterShelf")
	HD2DFurnitureKit.build_floor_lamp(self, Vector3(3.40, 0.0, 0.48), 1.04, true)


static func _make_lab_sunset_window_mat() -> StandardMaterial3D:
	## Warm golden-hour sunset conservatory window (NEVER flat white!).
	var mat := StandardMaterial3D.new()
	var tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_sunset_window.png")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tex != null:
		mat.albedo_texture = tex
		mat.albedo_color = Color(0.98, 0.88, 0.72)
	else:
		mat.albedo_color = Color("#F4B668")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _make_plaque_emblem_mat(tex_path: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := HD2DEnvironment.load_pixel_tex(tex_path)
	if tex != null:
		mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.roughness = 0.72
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _make_curtained_sunset_window_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := HD2DEnvironment.load_pixel_tex("res://assets/sprites/furniture_hd2d/window_curtained_hd2d.png")
	if tex == null:
		tex = HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_curtained_window.png")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tex != null:
		mat.albedo_texture = tex
		mat.albedo_color = Color(1.0, 0.96, 0.88)
	else:
		mat.albedo_color = Color("#F5B971")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _get_aquarium_water_shader() -> Shader:
	if _aquarium_shader != null:
		return _aquarium_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 deep_teal : source_color = vec3(0.06, 0.30, 0.42);
uniform vec3 bright_aqua : source_color = vec3(0.18, 0.64, 0.74);
uniform float emission_strength = 0.50;

void fragment() {
	float v = clamp(1.0 - UV.y, 0.0, 1.0);
	float w1 = sin(UV.x * 16.0 + TIME * 1.3 + sin(UV.y * 8.0 - TIME * 0.7));
	float w2 = cos(UV.x * 24.0 - TIME * 1.1 + UV.y * 12.0);
	float caustic = smoothstep(0.45, 0.98, 0.5 + 0.25 * w1 + 0.25 * w2) * (0.28 + 0.72 * v);
	float rays = pow(max(0.0, sin((UV.x + UV.y * 0.35) * 14.0 + TIME * 0.4)), 4.0) * v * 0.32;
	vec3 col = mix(deep_teal, bright_aqua, clamp(v * 0.68 + caustic * 0.34 + rays, 0.0, 1.0));
	ALBEDO = col;
	EMISSION = col * emission_strength;
	ROUGHNESS = 0.25;
}
"""
	_aquarium_shader = sh
	return sh


static func _make_woven_welcome_mat() -> StandardMaterial3D:
	## High-detail 256px HD-2D crimson & antique-gold embroidered woven welcome doormat with cream fringe!
	var hd_tex := HD2DEnvironment.load_pixel_tex("res://assets/sprites/furniture_hd2d/rug_welcome_doormat.png")
	if hd_tex != null:
		var hd_mat := StandardMaterial3D.new()
		hd_mat.albedo_texture = hd_tex
		hd_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		hd_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		hd_mat.alpha_scissor_threshold = 0.50
		hd_mat.roughness = 0.94
		hd_mat.metallic = 0.0
		return hd_mat
	var img := Image.create(32, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_crim := Color(0.68, 0.20, 0.16, 1.0)
	var c_crim_dk := Color(0.50, 0.14, 0.12, 1.0)
	var c_amber := Color(0.86, 0.62, 0.24, 1.0)
	var c_cream := Color(0.86, 0.80, 0.66, 1.0)
	for y in range(2, 18):
		for x in range(1, 31):
			if x == 1 or x == 30:
				if y % 2 == 0:
					img.set_pixel(x, y, c_cream)
				continue
			var is_outer := (x == 2 or x == 29 or y == 2 or y == 17)
			var is_trim := (x == 4 or x == 27 or y == 4 or y == 15)
			var col := c_crim_dk if is_outer else (c_amber if is_trim else (c_crim if ((x + y) % 2 == 0) else c_crim.darkened(0.08)))
			# Subtle center diamond weave motif
			var dx := absf(float(x) - 15.5)
			var dy := absf(float(y) - 9.5)
			if absf(dx * 0.6 + dy - 3.6) < 0.65:
				col = c_amber
			img.set_pixel(x, y, col)
	var mat := StandardMaterial3D.new()
	var tex := ImageTexture.create_from_image(img)
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.94
	mat.metallic = 0.0
	return mat


static func _make_prehistoric_fish_texture() -> ImageTexture:
	## Crisp 24x16 16-bit armored prehistoric reef fish (coelacanth / Devonian dart) for the Aquarium!
	var img := Image.create(24, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.08, 0.14, 0.20, 1.0)
	var body_hi := Color(0.96, 0.68, 0.26, 1.0)
	var body_mid := Color(0.86, 0.44, 0.16, 1.0)
	var fin_col := Color(0.36, 0.86, 0.88, 1.0)
	var belly := Color(0.96, 0.88, 0.68, 1.0)
	for y in range(16):
		for x in range(24):
			var dx := (float(x) - 13.0) / 7.2
			var dy := (float(y) - 8.0) / 4.2
			var d := dx * dx + dy * dy
			if d <= 1.0:
				var c := body_hi if dy < -0.15 else (belly if dy > 0.42 else body_mid)
				if d > 0.76:
					c = ink
				img.set_pixel(x, y, c)
			elif x >= 2 and x <= 6:
				var ty := absf(float(y) - 8.0)
				var span := float(7 - x) * 1.15
				if ty <= span:
					img.set_pixel(x, y, ink if (x == 2 or absf(ty - span) < 0.8) else fin_col)
			elif x >= 10 and x <= 15 and y >= 2 and y <= 4:
				img.set_pixel(x, y, fin_col if y > 2 else ink)
	# Crisp dark eye + white glint
	img.set_pixel(17, 7, ink)
	img.set_pixel(18, 7, Color.WHITE)
	return ImageTexture.create_from_image(img)


static var _tinted_amber_orb_cache: Dictionary = {}
static var _elemental_rim_halo_cache: Dictionary = {}
static var _starter_particle_tex_cache: Dictionary = {}


static func _make_tinted_amber_swirl_orb_tex(accent_col: Color) -> Texture2D:
	## Preserves the signature golden Amber Swirl pixel-art orb (starter_amber_orb.png) while
	## layering a subtle elemental core rim-glow along the outer glass edge & inner spiral core!
	var key := accent_col.to_html(false)
	if _tinted_amber_orb_cache.has(key):
		return _tinted_amber_orb_cache[key] as Texture2D
	var base_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/starter_amber_orb.png")
	if base_tex == null:
		return null
	var src := base_tex.get_image()
	if src == null:
		return base_tex
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var cx := float(w) * 0.5
	var cy := float(h) * 0.52
	var max_r := float(mini(w, h)) * 0.405
	var rim_tint := accent_col.lightened(0.18)
	var core_tint := accent_col.lightened(0.32)
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a < 0.20:
				continue
			var luma := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			# Preserve crisp 1px dark outline and iconic dark ammonite spiral untouched
			if luma < 0.26:
				continue
			var d := Vector2(float(x) - cx, float(y) - cy).length() / maxf(1.0, max_r)
			var out_c := c
			# Subtle elemental rim-glow along the curved outer amber glass rim (keeps golden amber body rich!)
			if d >= 0.66 and d <= 1.04:
				var rim_w := clampf((d - 0.66) / 0.30, 0.0, 1.0) * 0.44
				out_c = out_c.lerp(rim_tint, rim_w)
			# Delicate elemental specular tint at the luminous inner core
			elif d < 0.44 and luma > 0.68:
				out_c = out_c.lerp(core_tint, 0.22)
			out_c.a = c.a
			img.set_pixel(x, y, out_c)
	var tex := ImageTexture.create_from_image(img)
	_tinted_amber_orb_cache[key] = tex
	return tex


static func _make_elemental_rim_halo_tex(accent_col: Color) -> ImageTexture:
	## Soft stepped pixel-art elemental rim-glow halo behind each Lab Starter Amber Orb.
	var key := accent_col.to_html(false)
	if _elemental_rim_halo_cache.has(key):
		return _elemental_rim_halo_cache[key] as ImageTexture
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(sz - 1) * 0.5
	var cy := float(sz - 1) * 0.5
	var bright := accent_col.lightened(0.24)
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - cx, float(y) - cy).length() / (float(sz) * 0.48)
			if d > 1.0 or d < 0.48:
				continue
			var a := 0.0
			if d <= 0.72:
				a = 0.48
			elif d <= 0.86:
				a = 0.28
			else:
				a = 0.12
			img.set_pixel(x, y, Color(bright.r, bright.g, bright.b, a))
	var tex := ImageTexture.create_from_image(img)
	_elemental_rim_halo_cache[key] = tex
	return tex


static func _get_starter_element_particle_tex(sp_id: String) -> ImageTexture:
	## Crisp 8x8 TEXTURE_FILTER_NEAREST pixel-art rising elemental particles above each Lab starter Poké Ball:
	##   - kindlony (Fire):  warm glowing ember diamond
	##   - cycylo   (Grass): drifting emerald leaf mote
	##   - finnyx   (Water): sparkling cyan water star/droplet
	var key := sp_id.strip_edges().to_lower()
	if _starter_particle_tex_cache.has(key):
		return _starter_particle_tex_cache[key] as ImageTexture
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray
	var pal: Dictionary
	match key:
		"kindlony":
			rows = PackedStringArray([
				"........",
				"...1....",
				"..121...",
				".12321..",
				"..121...",
				"...1....",
				"........",
				"........",
			])
			pal = {
				"1": Color("#E8531E"),
				"2": Color("#FFA732"),
				"3": Color("#FFF5B4"),
			}
		"cycylo":
			rows = PackedStringArray([
				"........",
				"....11..",
				"...1321.",
				"..12321.",
				".12321..",
				".1221...",
				"..11....",
				"........",
			])
			pal = {
				"1": Color("#216834"),
				"2": Color("#4CD264"),
				"3": Color("#BDF894"),
			}
		_:
			rows = PackedStringArray([
				"........",
				"...1....",
				"...2....",
				".12321..",
				"...2....",
				"...1....",
				"........",
				"........",
			])
			pal = {
				"1": Color("#2DA8E6"),
				"2": Color("#7EE8FF"),
				"3": Color("#F4FEFF"),
			}
	for y in range(mini(8, rows.size())):
		for x in range(mini(8, rows[y].length())):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	var ptex := ImageTexture.create_from_image(img)
	_starter_particle_tex_cache[key] = ptex
	return ptex


static func _make_pokeball_sphere_mat() -> StandardMaterial3D:
	## Crisp 64x32 TEXTURE_FILTER_NEAREST equirectangular classic Poké Ball skin:
	## Crimson red top hemisphere, dark charcoal center band, clean white bottom hemisphere.
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	var c_red_hi := Color(0.94, 0.22, 0.20, 1.0)
	var c_red := Color(0.84, 0.12, 0.15, 1.0)
	var c_red_dk := Color(0.68, 0.08, 0.12, 1.0)
	var c_band := Color(0.07, 0.08, 0.10, 1.0)
	var c_white := Color(0.96, 0.96, 0.95, 1.0)
	var c_white_sh := Color(0.84, 0.86, 0.88, 1.0)
	for y in range(32):
		for x in range(64):
			var col: Color
			if y < 14:
				col = c_red_hi if y <= 6 else (c_red if y <= 11 else c_red_dk)
			elif y <= 17:
				col = c_band
			else:
				col = c_white if y <= 24 else c_white_sh
			img.set_pixel(x, y, col)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.26
	mat.metallic = 0.06
	return mat


static func _make_bookshelf_front_mat(seed_idx: int = 0) -> StandardMaterial3D:
	## Crisp 32x32 pixel-art oak bookcase packed with colorful leather-bound paleontology volumes!
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var wood_dk := Color(0.28, 0.18, 0.10, 1.0)
	var wood_sh := Color(0.42, 0.28, 0.16, 1.0)
	var back_dk := Color(0.16, 0.11, 0.08, 1.0)
	var book_cols: Array[Color] = [
		Color(0.68, 0.24, 0.20), Color(0.22, 0.48, 0.56), Color(0.76, 0.58, 0.24),
		Color(0.28, 0.48, 0.28), Color(0.56, 0.34, 0.46), Color(0.74, 0.68, 0.54),
	]
	img.fill(back_dk)
	for row in range(3):
		var y0 := 2 + row * 10
		var y1 := y0 + 7
		var bx := 2
		var bi := row * 5 + seed_idx
		while bx < 29:
			var bw := 2 + ((bi * 7 + row) % 3)
			var bh := 5 + ((bi * 3) % 3)
			var col: Color = book_cols[bi % book_cols.size()]
			for yy in range(y1 - bh, y1):
				for xx in range(bx, mini(29, bx + bw)):
					var c := col.lightened(0.10) if xx == bx else col.darkened(0.12)
					if yy == y1 - bh + 1:
						c = Color(0.88, 0.76, 0.36) # Gold spine band
					img.set_pixel(xx, yy, c)
			bx += bw + 1
			bi += 1
		for xx in range(1, 31):
			img.set_pixel(xx, y1, wood_sh)
			if y1 + 1 < 32:
				img.set_pixel(xx, y1 + 1, wood_dk)
	for y in range(32):
		img.set_pixel(0, y, wood_dk)
		img.set_pixel(31, y, wood_dk)
	for x in range(32):
		img.set_pixel(x, 0, wood_dk)
		img.set_pixel(x, 31, wood_dk)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.90
	mat.metallic = 0.0
	return mat


func _make_lab_panel_mat(base_col: Color, seam_col: Color, hl_col: Color, metallic: float = 0.38, roughness: float = 0.48, uv_scale: Vector3 = Vector3(2.0, 2.0, 1.0)) -> StandardMaterial3D:
	## Crisp 32x32 pixel-art machined laboratory panel material (brushed steel / architectural cladding — zero masonry bricks!).
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var c := base_col
			if (y % 4) == 0:
				c = c.lightened(0.035)
			elif (y % 4) == 2:
				c = c.darkened(0.03)
			if ((x + y) % 11) == 0:
				c = c.lightened(0.02)
			img.set_pixel(x, y, c)
	# Crisp recessed panel seams (2x2 machined tiles with chamfered top-left highlight & subtle corner rivets)
	for i in range(32):
		img.set_pixel(i, 0, seam_col)
		img.set_pixel(i, 16, seam_col)
		img.set_pixel(0, i, seam_col)
		img.set_pixel(16, i, seam_col)
		if i != 0 and i != 16:
			img.set_pixel(i, 1, hl_col)
			img.set_pixel(i, 17, hl_col)
			img.set_pixel(1, i, hl_col)
			img.set_pixel(17, i, hl_col)
	for rx in [3, 13, 19, 29]:
		for ry in [3, 13, 19, 29]:
			img.set_pixel(rx, ry, seam_col)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true
	mat.uv1_scale = uv_scale
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


func _make_lab_sky_window_mat() -> StandardMaterial3D:
	## Crisp pixel-art daylight sky-blue laboratory skylight pane (clean sky gradient + subtle sun clouds — zero blown-out white!).
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	var sky_top := Color("#5EAAD8")
	var sky_mid := Color("#8CD0EE")
	var sky_bot := Color("#CBEAF6")
	var cloud := Color("#EEF8FD")
	for y in range(24):
		var t := float(y) / 23.0
		var col := sky_top.lerp(sky_mid, minf(t * 1.6, 1.0)) if t < 0.6 else sky_mid.lerp(sky_bot, (t - 0.6) / 0.4)
		for x in range(32):
			var px := col
			# Soft pixel-art daylight cloud wisps + diagonal glass reflection glint
			if (y >= 6 and y <= 9 and x >= 5 and x <= 14) or (y >= 11 and y <= 13 and x >= 18 and x <= 27):
				px = px.lerp(cloud, 0.72)
			elif abs((x - y) - 4) <= 1 or abs((x - y) - 18) == 0:
				px = px.lightened(0.14)
			img.set_pixel(x, y, px)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color(0.95, 0.98, 1.0)
	mat.emission_enabled = true
	mat.emission = Color("#A8DCF6")
	mat.emission_energy_multiplier = 0.50
	mat.roughness = 0.16
	return mat


func _build_valencius_lab_diorama() -> void:
	## Spacious, High-Ceilinged HD-2D Paleo-Research Institute (Professor Von Valencius's Lab — 528x368 / 16.5m x 11.5m):
	##  - Clean Bright Laboratory Architecture: Polished alabaster-ivory tile floor, cool slate-blue tech wing floors,
	##    inlaid brushed-steel & glowing cyan/amber conduit floor tracks, cool alabaster architectural walls,
	##    machined slate-navy dado paneling, brushed steel pilasters & high ceiling trusses with daylight LED bars!
	##  - Center Grand Atrium: Elevated Slate & Brushed-Bronze Starter Research Dais (LabCenterStoneDais),
	##    sleek Brushed-Titanium Starter Containment Console (3 illuminated elemental Poké Ball pedestals) & Chief Researcher Podium.
	##  - North Observation Wall: Colossal 6.0m Backlit Prehistoric Marine Bio-Tank framed in brushed steel bulkheads,
	##    flanked by Twin Glowing Amber-DNA Cryo-Containment Cylinders & framed Paleo-Tech wall schematics.
	##  - West Genetics Wing: Fossil Revival Matrix Machine with holographic scanner & compound microscope,
	##    Twin Glowing Amber-DNA Extraction Vats, X-Ray Fossil Prep Workbench, Tactical Data Kiosk & Glass Fossil Vitrine.
	##  - East Mainframe Wing: Tall Amber-Grid Server Racks & Paleodex Supercomputer, Operation Synapse Biomass Synthesizer,
	##    Kindle Isles Holographic Cartography Table, 6-Orb Lab Recovery Machine Pod, Chief Research Desk & Lab Trilobug.
	##  - Upper 2F Steel & Glass Observation Mezzanine (y=+2.60m) with recessed corner steel staircases, Archive Mainframes,
	##    Central Rex Skull Pedestal & 4 Tall Daylight Laboratory Skylight Windows!
	var floor_lab_tile := HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", Color(0.84, 0.88, 0.92), Vector3(8.5, 6.0, 1.0), 0.78, true)
	var floor_dais_tile := HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", Color(0.78, 0.84, 0.90), Vector3(4.2, 3.0, 1.0), 0.76, true)
	var floor_tech_deck := HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", Color(0.56, 0.64, 0.72), Vector3(5.0, 6.2, 1.0), 0.76, true)
	var wall_lab_white := HD2DEnvironment.make_interior_plaster_mat(Color(0.76, 0.81, 0.87))
	var wall_dado_slate := _make_lab_panel_mat(Color("#2B3B4B"), Color("#1A2633"), Color("#3E5266"), 0.24, 0.68, Vector3(0.9, 0.9, 0.9))
	var steel_dark := _make_lab_panel_mat(Color("#2D3744"), Color("#19212A"), Color("#455364"), 0.44, 0.48, Vector3(1.1, 1.1, 1.1))
	var steel_light := _make_lab_panel_mat(Color("#8D9AA8"), Color("#5C6978"), Color("#B4C0CC"), 0.46, 0.40, Vector3(1.1, 1.1, 1.1))
	var stair_slate := _make_lab_panel_mat(Color("#4E5D6E"), Color("#2E3A47"), Color("#6E7E90"), 0.34, 0.56, Vector3(1.0, 1.0, 1.0))
	var brass_mat := _make_lab_panel_mat(Color("#B8914B"), Color("#785C2A"), Color("#D6B26C"), 0.46, 0.38, Vector3(1.4, 1.4, 1.4))
	var console_teal := _make_lab_panel_mat(Color("#21495A"), Color("#132F3B"), Color("#346A80"), 0.26, 0.52, Vector3(1.2, 1.2, 1.2))
	var velvet_crimson := HD2DEnvironment.make_velvet_mat(false)
	var cyan_strip_mat := HD2DEnvironment.make_emissive_mat(Color("#38D6F0"), 1.05)
	var amber_strip_mat := HD2DEnvironment.make_emissive_mat(Color("#F6A832"), 1.05)
	var emerald_led_mat := HD2DEnvironment.make_emissive_mat(Color("#3AE68A"), 1.15)
	var led_ceiling_mat := HD2DEnvironment.make_emissive_mat(Color("#D8F0FF"), 0.85)
	var glass_rail_mat := StandardMaterial3D.new()
	glass_rail_mat.albedo_color = Color(0.60, 0.86, 0.96, 0.30)
	glass_rail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_rail_mat.roughness = 0.12
	glass_rail_mat.metallic = 0.14
	glass_rail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass_rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Crisp pixel-art daylight sky-blue laboratory skylight windows (zero blown-out white rectangles!)
	var lab_day_win := _make_lab_sky_window_mat()
	if TownCraft.PLACES.has(_residence_id):
		var hue := Color(TownCraft.PLACES[_residence_id][2])
		var botanical := _residence_id == "fernhollow_ginkgo_lab"
		if botanical:
			floor_lab_tile = HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color("c4965f"),Vector3(8.,6.,1.),.84,true)
			steel_dark = HD2DEnvironment.make_interior_wood_mat(Color("613921"),Vector3(3.,2.,1.))
		elif _residence_id != "basalt_valencius_lab":
			floor_lab_tile.albedo_color = hue.lightened(.27)
		wall_lab_white = HD2DEnvironment.make_interior_plaster_mat(hue.lightened(.44))
		wall_dado_slate.albedo_color = hue.lightened(.23)

	# --------------------------------------------------------------------------
	# 1. GRAND 1F LABORATORY FLOOR (16.5m x 11.5m), RESEARCH WINGS & FLOOR CONDUITS
	# --------------------------------------------------------------------------
	# Main polished bright ivory-slate laboratory floor slab
	HD2DEnvironment.add_box(self, Vector3(16.8, 0.28, 11.8), Vector3(0.0, -0.14, 0.0), floor_lab_tile)
	# Dark obsidian-slate equipment bay strips framing West Genetics Wing & East Mainframe Wing
	HD2DEnvironment.add_box(self, Vector3(3.65, 0.024, 8.6), Vector3(-5.15, 0.012, 0.55), floor_tech_deck, false)
	HD2DEnvironment.add_box(self, Vector3(3.65, 0.024, 8.6), Vector3(5.15, 0.012, 0.55), floor_tech_deck, false)
	# Inlaid brushed-steel border rails & subtle cyan/amber scientific power channels across the floor!
	for sx_ch in [-3.32, 3.32]:
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.028, 8.65), Vector3(sx_ch, 0.015, 0.55), steel_light, false)
	# Glowing power conduits running from North Bio-Tank & Wings directly into the Central Starter Platform
	HD2DEnvironment.add_box(self, Vector3(0.09, 0.022, 1.55), Vector3(-1.35, 0.014, -2.35), cyan_strip_mat, false)
	HD2DEnvironment.add_box(self, Vector3(0.09, 0.022, 1.55), Vector3(1.35, 0.014, -2.35), cyan_strip_mat, false)
	HD2DEnvironment.add_box(self, Vector3(1.75, 0.022, 0.08), Vector3(-4.25, 0.014, -0.44), amber_strip_mat, false)
	HD2DEnvironment.add_box(self, Vector3(1.75, 0.022, 0.08), Vector3(4.25, 0.014, -0.44), cyan_strip_mat, false)

	# Raised Center Starter Research Dais (LabCenterStoneDais — crisp slate tile + brushed bronze/steel bevel!)
	HD2DEnvironment.add_box(self, Vector3(7.44, 0.052, 4.92), Vector3(0.0, 0.026, 0.44), steel_dark, false)
	HD2DEnvironment.add_box(self, Vector3(7.32, 0.062, 4.80), Vector3(0.0, 0.032, 0.44), brass_mat, false)
	var dais_nd := HD2DEnvironment.add_box(self, Vector3(7.14, 0.075, 4.62), Vector3(0.0, 0.038, 0.44), floor_dais_tile, false)
	dais_nd.name = "LabCenterStoneDais"
	# Clean central overhead research illumination (bright neutral daylight + subtle warm accent)
	HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 3.85, 0.45), Color("#F0F7FF"), 1.05, 8.8)
	HD2DEnvironment.add_omni_glow(self, Vector3(-5.0, 3.45, 0.35), Color("#E6F4FF"), 0.80, 7.0)
	HD2DEnvironment.add_omni_glow(self, Vector3(5.0, 3.45, 0.35), Color("#E6F4FF"), 0.80, 7.0)

	# South Entry Foyer — Inlaid Paleo-Research Institute Floor Emblem + Modern Sliding Glass Entrance Mat!
	var emb_ring := MeshInstance3D.new()
	var em_c := CylinderMesh.new()
	em_c.top_radius = 1.18
	em_c.bottom_radius = 1.22
	em_c.height = 0.022
	em_c.radial_segments = 24
	emb_ring.mesh = em_c
	emb_ring.position = Vector3(0.0, 0.012, 4.05)
	emb_ring.material_override = steel_dark
	emb_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emb_ring)
	var emb_in := MeshInstance3D.new()
	var em_i := CylinderMesh.new()
	em_i.top_radius = 0.96
	em_i.bottom_radius = 0.96
	em_i.height = 0.026
	em_i.radial_segments = 24
	emb_in.mesh = em_i
	emb_in.position = Vector3(0.0, 0.014, 4.05)
	emb_in.material_override = console_teal
	emb_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emb_in)
	var emb_torus := MeshInstance3D.new()
	var em_t := TorusMesh.new()
	em_t.inner_radius = 0.94
	em_t.outer_radius = 1.04
	em_t.rings = 24
	em_t.ring_segments = 6
	emb_torus.mesh = em_t
	emb_torus.position = Vector3(0.0, 0.025, 4.05)
	emb_torus.material_override = brass_mat
	emb_torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emb_torus)
	# Crisp Entrance Sensor Threshold Strip at South Doorway (z = +5.38m)
	HD2DEnvironment.add_box(self, Vector3(2.24, 0.03, 0.68), Vector3(0.0, 0.016, 5.38), steel_dark, false)
	HD2DEnvironment.add_box(self, Vector3(1.96, 0.036, 0.10), Vector3(0.0, 0.020, 5.10), cyan_strip_mat, false)

	# High-Ceilinged Architectural Laboratory Perimeter Walls (height = 5.95m — clears all skylights cleanly!)
	HD2DEnvironment.add_box(self, Vector3(17.0, 5.95, 0.34), Vector3(0.0, 2.975, -5.85), wall_lab_white)
	HD2DEnvironment.add_box(self, Vector3(0.34, 5.95, 12.0), Vector3(-8.36, 2.975, 0.0), wall_lab_white)
	HD2DEnvironment.add_box(self, Vector3(0.34, 5.95, 12.0), Vector3(8.36, 2.975, 0.0), wall_lab_white)
	# Architectural Slate-Teal Laboratory Dado, Brushed-Steel Baseboards & Vertical Structural Pilasters
	HD2DEnvironment.add_box(self, Vector3(0.40, 1.08, 11.7), Vector3(-8.28, 0.54, 0.0), wall_dado_slate)
	HD2DEnvironment.add_box(self, Vector3(0.40, 1.08, 11.7), Vector3(8.28, 0.54, 0.0), wall_dado_slate)
	HD2DEnvironment.add_box(self, Vector3(0.42, 0.08, 11.7), Vector3(-8.26, 1.10, 0.0), steel_light, false)
	HD2DEnvironment.add_box(self, Vector3(0.42, 0.08, 11.7), Vector3(8.26, 1.10, 0.0), steel_light, false)
	HD2DEnvironment.add_box(self, Vector3(16.8, 0.98, 0.38), Vector3(0.0, 3.09, -5.76), wall_dado_slate)
	HD2DEnvironment.add_box(self, Vector3(16.8, 0.08, 0.42), Vector3(0.0, 3.60, -5.74), steel_light, false)
	HD2DEnvironment.add_box(self, Vector3(17.0, 0.22, 0.44), Vector3(0.0, 5.88, -5.80), steel_dark)
	# Brushed-Steel Structural Wall Pilasters & High Overhead Ceiling Crown Truss (strictly above skylight sightlines!)
	for px_col in [-8.18, -3.35, 0.0, 3.35, 8.18]:
		HD2DEnvironment.add_box(self, Vector3(0.24, 5.88, 0.26), Vector3(px_col, 2.94, -5.68), steel_dark)
	for pz_col in [-3.35, -0.45, 2.65, 5.20]:
		HD2DEnvironment.add_box(self, Vector3(0.26, 5.88, 0.24), Vector3(-8.18, 2.94, pz_col), steel_dark)
		HD2DEnvironment.add_box(self, Vector3(0.26, 5.88, 0.24), Vector3(8.18, 2.94, pz_col), steel_dark)
	# High Overhead Architectural Steel Crown Beam & Daylight LED Light Strip (clears north skylight windows!)
	HD2DEnvironment.add_box(self, Vector3(16.6, 0.16, 0.22), Vector3(0.0, 5.82, -4.45), steel_dark, false)
	HD2DEnvironment.add_box(self, Vector3(7.4, 0.06, 0.16), Vector3(0.0, 5.70, -4.45), led_ceiling_mat, false)

	# --------------------------------------------------------------------------
	# 2. COLOSSAL NORTH PREHISTORIC MARINE BIO-TANK + TWIN AMBER-DNA CRYO-CYLINDERS!
	# --------------------------------------------------------------------------
	# Left & Right 1F Back Wall Research Bulkheads framing the 6.0m Marine Bio-Tank (z = -3.15m)
	for side_s in [-1.0, 1.0]:
		HD2DEnvironment.add_box(self, Vector3(3.45, 2.58, 0.34), Vector3(side_s * 4.82, 1.29, -3.22), wall_lab_white)
		HD2DEnvironment.add_box(self, Vector3(3.48, 1.04, 0.38), Vector3(side_s * 4.82, 0.52, -3.20), wall_dado_slate)
		HD2DEnvironment.add_box(self, Vector3(3.50, 0.07, 0.42), Vector3(side_s * 4.82, 1.06, -3.18), steel_light, false)
		# Heavy Brushed-Steel Tank Bulkhead Columns framing the recessed 6.0m Bio-Tank!
		HD2DEnvironment.add_box(self, Vector3(0.34, 2.60, 0.48), Vector3(side_s * 3.12, 1.30, -3.16), steel_dark)
		HD2DEnvironment.add_box(self, Vector3(0.12, 2.48, 0.52), Vector3(side_s * 2.98, 1.30, -3.14), steel_light, false)
		# Framed Evolutionary Paleodex Wall Chart (left bulkhead) & Fossil Anatomy Schematic (right bulkhead)
		HD2DEnvironment.add_box(self, Vector3(1.42, 0.98, 0.09), Vector3(side_s * 4.44, 1.76, -3.02), steel_dark)
		HD2DEnvironment.add_box(self, Vector3(1.46, 0.04, 0.11), Vector3(side_s * 4.44, 2.26, -3.01), cyan_strip_mat, false)
		HD2DEnvironment.add_quad_screen(
			self,
			Vector2(1.26, 0.84),
			Vector3(side_s * 4.44, 1.76, -2.968),
			HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/lab_paleo_chart.png") if side_s < 0.0 else HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/posters/poster_lab_fossils.png")
		)

		# TWIN TALL HD-2D GLOWING AMBER-DNA & CYAN CRYO-CONTAINMENT SPECIMEN CYLINDERS flanking the Bio-Tank!
		var cryo_pos := Vector3(side_s * 3.25, 0.0, -2.625)
		if _residence_id != "fernhollow_ginkgo_lab":
			HD2DFurnitureKit.build_lab_cryo_cylinder(self, cryo_pos, side_s > 0.0, 2.34)

	# Recessed 6.0m Wide Prehistoric Marine Bio-Tank Basin & Brushed-Steel Bulkhead Frame (x: -2.96..+2.96, z: -3.14..-4.45)
	HD2DEnvironment.add_box(self, Vector3(6.10, 0.38, 1.46), Vector3(0.0, 0.19, -3.76), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(6.14, 0.08, 0.24), Vector3(0.0, 0.40, -3.12), steel_light)
	HD2DEnvironment.add_box(self, Vector3(6.14, 0.14, 0.26), Vector3(0.0, 2.44, -3.12), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(6.04, 0.05, 0.28), Vector3(0.0, 2.36, -3.10), cyan_strip_mat, false)
	var gravel_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.50, 0.56, 0.50), Vector3(4.2, 1.2, 1.0), 0.94, true)
	HD2DEnvironment.add_box(self, Vector3(5.86, 0.14, 1.24), Vector3(0.0, 0.40, -3.82), gravel_mat)
	HD2DEnvironment.add_box(self, Vector3(0.16, 2.06, 1.28), Vector3(-2.96, 1.40, -3.82), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(0.16, 2.06, 1.28), Vector3(2.96, 1.40, -3.82), steel_dark)

	# Backlit Teal-Cyan Caustic Marine Bio-Tank Backdrop
	var water_back := MeshInstance3D.new()
	var wqm := QuadMesh.new()
	wqm.size = Vector2(5.82, 2.04)
	water_back.mesh = wqm
	water_back.position = Vector3(0.0, 1.40, -4.38)
	var aq_mat := ShaderMaterial.new()
	aq_mat.shader = _get_aquarium_water_shader()
	water_back.material_override = aq_mat
	water_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_back)

	# Translucent Front Glass Pane with crisp pixel-art reflection sheen
	var glass_front := MeshInstance3D.new()
	glass_front.name = "AquariumGlassSheenOverlay"
	var gqm := QuadMesh.new()
	gqm.size = Vector2(5.82, 1.96)
	glass_front.mesh = gqm
	glass_front.position = Vector3(0.0, 1.40, -3.128)
	var gf_mat := StandardMaterial3D.new()
	var sheen_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_aquarium_glass_sheen.png")
	if sheen_tex != null:
		gf_mat.albedo_texture = sheen_tex
		gf_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
		gf_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	else:
		gf_mat.albedo_color = Color(0.56, 0.88, 0.94, 0.18)
	gf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gf_mat.roughness = 0.08
	gf_mat.metallic = 0.10
	gf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gf_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	gf_mat.render_priority = 4
	glass_front.material_override = gf_mat
	glass_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass_front)
	HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.40, -2.58), Color(0.28, 0.84, 0.94), 0.95, 6.2)
	var aq_spill := HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.18, -1.05), Color("#46DCF4"), 0.65, 4.4)
	aq_spill.name = "AquariumCoolSpillLight"
	aq_spill.omni_attenuation = 1.35

	# Inside the Bio-Tank: Aquatic Ferns, Mossy Rocks, Ammonite & Trilobite Shells, Glowing Amber Pebbles & Bubbles!
	var pebble_mat := HD2DEnvironment.make_emissive_mat(Color(0.96, 0.64, 0.18), 0.95)
	for peb_pos in [
		Vector3(-2.15, 0.49, -3.55), Vector3(-1.05, 0.48, -3.72), Vector3(0.15, 0.49, -3.64),
		Vector3(1.15, 0.48, -3.74), Vector3(2.20, 0.49, -3.56),
	]:
		HD2DEnvironment.add_box(self, Vector3(0.16, 0.10, 0.14), peb_pos, pebble_mat, false, Vector3(8.0, peb_pos.x * 30.0, 6.0))
	add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(-2.05, 0.44, -3.88), 1, 0.72, Color(0.30, 0.46, 0.44)))
	add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(1.98, 0.44, -3.86), 4, 0.76, Color(0.30, 0.46, 0.44)))
	add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(-0.15, 0.44, -4.02), 7, 0.64, Color(0.32, 0.48, 0.46)))

	_aquarium_ferns.clear()
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/mesozoic_fern.png")
	if fern_tex != null:
		var f_specs: Array[Array] = [
			[Vector3(-2.45, 0.46, -3.98), 1.24, false],
			[Vector3(-1.42, 0.46, -4.06), 0.98, true],
			[Vector3(0.55, 0.46, -4.08), 1.12, false],
			[Vector3(1.55, 0.46, -3.96), 0.94, true],
			[Vector3(2.45, 0.46, -4.02), 1.26, true],
		]
		for fi in range(f_specs.size()):
			var fsp := Sprite3D.new()
			fsp.texture = fern_tex
			fsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			fsp.shaded = false
			fsp.double_sided = true
			fsp.flip_h = bool(f_specs[fi][2])
			fsp.modulate = Color(0.36, 0.80, 0.70)
			fsp.pixel_size = float(f_specs[fi][1]) / maxf(1.0, float(fern_tex.get_height()))
			fsp.offset = Vector2(0.0, float(fern_tex.get_height()) * 0.48)
			fsp.position = f_specs[fi][0] as Vector3
			add_child(fsp)
			_aquarium_ferns.append({ "node": fsp, "phase": float(fi) * 1.3 })

	for sh_spec in [
		["res://assets/props/fossil_ammonite_px.png", Vector3(-1.12, 0.60, -3.66), 0.40],
		["res://assets/props/fossil_trilobite_px.png", Vector3(1.08, 0.58, -3.62), 0.36],
	]:
		var stex := HD2DEnvironment.load_pixel_tex(str(sh_spec[0]))
		if stex != null:
			var sh_sp := Sprite3D.new()
			sh_sp.texture = stex
			sh_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sh_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sh_sp.shaded = false
			sh_sp.modulate = Color(0.84, 0.90, 0.82)
			sh_sp.pixel_size = float(sh_spec[2]) / maxf(1.0, float(stex.get_height()))
			sh_sp.position = sh_spec[1] as Vector3
			add_child(sh_sp)

	var bubbles := CPUParticles3D.new()
	bubbles.name = "AquariumBubbles"
	bubbles.position = Vector3(0.0, 0.52, -3.74)
	bubbles.amount = 28
	bubbles.lifetime = 2.6
	bubbles.preprocess = 1.5
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bubbles.emission_box_extents = Vector3(2.4, 0.08, 0.35)
	bubbles.direction = Vector3(0.0, 1.0, 0.0)
	bubbles.spread = 10.0
	bubbles.gravity = Vector3(0.0, 0.12, 0.0)
	bubbles.initial_velocity_min = 0.45
	bubbles.initial_velocity_max = 0.72
	var bqm := QuadMesh.new()
	bqm.size = Vector2(0.06, 0.06)
	var bmat := StandardMaterial3D.new()
	bmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.78, 0.96, 1.0, 0.65)
	bqm.material = bmat
	bubbles.mesh = bqm
	add_child(bubbles)

	# Sleek Modern Steel & Slate Bio-Tank Viewing Bench at (74, -62) -> (2.3125, 0, -1.9375)
	var b_pos := _map_2d_to_3d(Vector2(74.0, -62.0))
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.08, 0.38), b_pos + Vector3(0.0, 0.36, 0.0), steel_light)
	HD2DEnvironment.add_box(self, Vector3(0.88, 0.04, 0.30), b_pos + Vector3(0.0, 0.41, 0.0), console_teal, false)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.34, 0.30), b_pos + Vector3(-0.36, 0.17, 0.0), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.34, 0.30), b_pos + Vector3(0.36, 0.17, 0.0), steel_dark)

	_aquarium_swimmers.clear()
	var finnyx_tex := HD2DEnvironment.load_pixel_tex("res://assets/sprites/cutouts/finnyx.png")
	var ammo_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/fossil_ammonite_px.png")
	var fish_tex := _make_prehistoric_fish_texture()
	var swim_specs: Array[Dictionary] = [
		{"tex": finnyx_tex, "h": 0.68, "center": Vector3(0.0, 1.48, -3.62), "rx": 1.85, "ry": 0.26, "rz": 0.16, "spd": 0.52, "phase": 0.2},
		{"tex": ammo_tex,   "h": 0.42, "center": Vector3(-1.35, 1.16, -3.82), "rx": 0.78, "ry": 0.18, "rz": 0.12, "spd": 0.38, "phase": 2.4},
		{"tex": fish_tex,   "h": 0.44, "center": Vector3(1.25, 1.66, -3.70), "rx": 0.92, "ry": 0.16, "rz": 0.12, "spd": 0.64, "phase": 4.1},
	]
	for sw in swim_specs:
		var t_sw := sw["tex"] as Texture2D
		if t_sw == null:
			continue
		var sp := Sprite3D.new()
		sp.name = "AquariumSwimmer"
		sp.set_meta("no_contact_shadow", true)
		sp.texture = t_sw
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = false
		sp.double_sided = true
		sp.pixel_size = float(sw["h"]) / maxf(1.0, float(t_sw.get_height()))
		sp.position = sw["center"] as Vector3
		add_child(sp)
		_aquarium_swimmers.append({
			"sprite": sp,
			"center": sw["center"] as Vector3,
			"rx": float(sw["rx"]),
			"ry": float(sw["ry"]),
			"rz": float(sw["rz"]),
			"speed": float(sw["spd"]),
			"phase": float(sw["phase"]),
		})

	# --------------------------------------------------------------------------
	# 3. UPPER 2F STEEL & GLASS OBSERVATION MEZZANINE (y=+2.60m) + RECESSED CORNER STEEL STAIRS!
	# --------------------------------------------------------------------------
	# Back 2F Observation Deck (z: -5.75 .. -3.14, cleanly perched above the Bio-Tank!)
	HD2DEnvironment.add_box(self, Vector3(16.6, 0.22, 2.66), Vector3(0.0, 2.49, -4.44), floor_lab_tile)
	HD2DEnvironment.add_box(self, Vector3(16.6, 0.14, 0.22), Vector3(0.0, 2.54, -3.14), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(16.6, 0.04, 0.24), Vector3(0.0, 2.62, -3.14), steel_light, false)

	# Far-Left & Far-Right Recessed Corner Steel Staircases (|x| = 7.45m -> tucked cleanly at the outer walls!)
	for side_x in [-1.0, 1.0]:
		var wing_x: float = side_x * 7.46
		# Side 2F Observation Landing (z: -3.14 .. -2.36)
		HD2DEnvironment.add_box(self, Vector3(1.52, 0.22, 0.88), Vector3(wing_x, 2.49, -2.75), floor_lab_tile)
		HD2DEnvironment.add_box(self, Vector3(0.18, 2.54, 0.18), Vector3(side_x * 6.66, 1.27, -3.14), steel_dark)
		HD2DEnvironment.add_box(self, Vector3(0.18, 2.54, 0.18), Vector3(side_x * 6.66, 1.27, -2.36), steel_dark)
		# Glass & Brushed-Steel Side Landing Railing
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.07, 0.86), Vector3(side_x * 6.66, 3.30, -2.75), steel_light)
		HD2DEnvironment.add_box(self, Vector3(0.04, 0.62, 0.80), Vector3(side_x * 6.66, 2.94, -2.75), glass_rail_mat, false)

		# Sleek 11-Step Slate & Brushed-Steel Staircase climbing smoothly from 1F (z=+0.50, y=0.0) UP to 2F (z=-2.36, y=2.60)!
		var step_cnt := 11
		var z_bot := 0.50
		var z_top := -2.36
		var step_d := (z_bot - z_top) / float(step_cnt)
		for si in range(step_cnt):
			var sh: float = (float(si + 1) / float(step_cnt)) * 2.60
			var sz: float = z_bot - (float(si) + 0.5) * step_d
			HD2DEnvironment.add_box(self, Vector3(1.42, sh, step_d + 0.04), Vector3(wing_x, sh * 0.5, sz), stair_slate)
			HD2DEnvironment.add_box(self, Vector3(1.44, 0.035, 0.045), Vector3(wing_x, sh + 0.01, sz + step_d * 0.46), steel_light, false)
			if si % 2 == 0 or si == step_cnt - 1:
				HD2DEnvironment.add_box(self, Vector3(0.06, 0.68, 0.06), Vector3(side_x * 6.66, sh + 0.34, sz), steel_light)
		# Sloped Brushed-Steel Stair Handrail & Bottom Newel Post
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.08, 3.86), Vector3(side_x * 6.66, 2.00, -0.93), steel_dark, true, Vector3(42.2, 0.0, 0.0))
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.90, 0.14), Vector3(side_x * 6.66, 0.45, z_bot + 0.06), steel_dark)
		HD2DEnvironment.add_box(self, Vector3(0.18, 0.07, 0.18), Vector3(side_x * 6.66, 0.92, z_bot + 0.06), brass_mat)

	# Back Mezzanine Architectural Glass & Brushed-Steel Observation Railing (spanning cleanly above the 6m Bio-Tank!)
	HD2DEnvironment.add_box(self, Vector3(13.42, 0.08, 0.10), Vector3(0.0, 3.30, -3.14), steel_light)
	HD2DEnvironment.add_box(self, Vector3(13.30, 0.64, 0.04), Vector3(0.0, 2.94, -3.14), glass_rail_mat, false)
	for bi in range(13):
		var bx: float = lerpf(-6.60, 6.60, float(bi) / 12.0)
		var is_major := (bi == 0 or bi == 3 or bi == 6 or bi == 9 or bi == 12)
		HD2DEnvironment.add_box(
			self,
			Vector3(0.12 if is_major else 0.055, 0.72, 0.12 if is_major else 0.055),
			Vector3(bx, 2.96, -3.14),
			steel_dark if is_major else steel_light
		)

	# 2F Upper Research Archives: HD-2D Paleodex Server Mainframes, Grand Bookshelves & Central Rex Skull Museum Vitrine!
	var pc_screen := HD2DEnvironment.make_pc_screen_mat()
	var sx_list := [-5.45, -3.85, 3.85, 5.45]
	for sh_i in range(4):
		var bs_x: float = sx_list[sh_i]
		if sh_i == 0 or sh_i == 3:
			HD2DFurnitureKit.build_lab_server_rack(self, Vector3(bs_x, 2.60, -5.28), 1.92)
		else:
			HD2DFurnitureKit.build_bookshelf_3d(self, Vector3(bs_x, 2.60, -5.28), 1.28, 1.72, 0.50, steel_dark, steel_light, sh_i, 0.0)

	# Center 2F Illuminated HD-2D Museum Fossil Rex Skull Display Vitrine (BalconySkullStand preserved!)
	HD2DFurnitureKit.build_fossil_vitrine(self, Vector3(0.0, 2.60, -5.26), 1.88, "BalconySkullStand")

	# 4 Tall Panoramic Daylight Laboratory Skylight Windows along North 2F Wall + Side Research Clerestory Windows!
	for wx in [-4.95, -1.75, 1.75, 4.95]:
		HD2DEnvironment.add_box(self, Vector3(2.26, 1.56, 0.14), Vector3(wx, 4.62, -5.66), steel_dark)
		HD2DEnvironment.add_quad_screen(self, Vector2(2.10, 1.40), Vector3(wx, 4.62, -5.58), lab_day_win)
		# Crisp brushed-steel vertical window mullions
		HD2DEnvironment.add_box(self, Vector3(0.06, 1.44, 0.06), Vector3(wx - 0.68, 4.62, -5.56), steel_dark, false)
		HD2DEnvironment.add_box(self, Vector3(0.06, 1.44, 0.06), Vector3(wx + 0.68, 4.62, -5.56), steel_dark, false)
		HD2DEnvironment.add_box(self, Vector3(2.14, 0.06, 0.06), Vector3(wx, 4.62, -5.56), steel_dark, false)
		# Crisp daylight shafts streaming down across the wide laboratory tiles!
		if absf(wx) < 3.0:
			add_child(HD2DEnvironment.build_volumetric_light_shaft(
				Vector3(wx, 4.75, -4.65), 1.95, 7.2, Vector3(28.0, -14.0, -16.0), Color("#D8F0FF"), 0.11
			))
	for sx_w in [-8.18, 8.18]:
		var inward: float = 0.09 if sx_w < 0.0 else -0.09
		var mul_in: float = 0.11 if sx_w < 0.0 else -0.11
		var rot_y: float = 90.0 if sx_w < 0.0 else -90.0
		for wz_side in [-2.65, 1.15]:
			HD2DEnvironment.add_box(self, Vector3(0.14, 1.44, 2.08), Vector3(sx_w, 4.32, wz_side), steel_dark)
			HD2DEnvironment.add_quad_screen(self, Vector2(1.92, 1.28), Vector3(sx_w + inward, 4.32, wz_side), lab_day_win, Vector3(0.0, rot_y, 0.0))
			# Matching brushed-steel architectural mullions on side clerestory windows!
			HD2DEnvironment.add_box(self, Vector3(0.05, 1.32, 0.06), Vector3(sx_w + mul_in, 4.32, wz_side - 0.56), steel_dark, false)
			HD2DEnvironment.add_box(self, Vector3(0.05, 1.32, 0.06), Vector3(sx_w + mul_in, 4.32, wz_side + 0.56), steel_dark, false)
			HD2DEnvironment.add_box(self, Vector3(0.05, 0.06, 1.96), Vector3(sx_w + mul_in, 4.32, wz_side), steel_dark, false)

	# --------------------------------------------------------------------------
	# 4. CENTER STARTER CONTAINMENT MACHINE (Brushed-Titanium, Slate & Glowing Telemetry!)
	# --------------------------------------------------------------------------
	var tbl_z := 0.125
	# Sleek Brushed-Steel & Slate Chief Researcher Podium behind the Starter Console
	HD2DEnvironment.add_box(self, Vector3(1.88, 0.12, 0.92), Vector3(0.0, 0.06, -1.375), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(1.94, 0.03, 0.98), Vector3(0.0, 0.125, -1.375), steel_light, false)
	HD2DEnvironment.add_box(self, Vector3(1.60, 0.025, 0.05), Vector3(0.0, 0.128, -0.90), cyan_strip_mat, false)

	# Sleek Scientific Starter Containment Machine Console (replaces wooden dining table!)
	HD2DEnvironment.add_box(self, Vector3(3.16, 0.12, 0.88), Vector3(0.0, 0.78, tbl_z), steel_light)
	HD2DEnvironment.add_box(self, Vector3(3.22, 0.06, 0.92), Vector3(0.0, 0.71, tbl_z), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(2.86, 0.024, 0.62), Vector3(0.0, 0.848, tbl_z), console_teal, false)
	# Illuminated front diagnostic telemetry strip + sculpted metallic laboratory pedestal legs!
	HD2DEnvironment.add_box(self, Vector3(2.68, 0.05, 0.04), Vector3(0.0, 0.71, tbl_z + 0.46), cyan_strip_mat, false)
	HD2DEnvironment.add_box(self, Vector3(2.84, 0.44, 0.52), Vector3(0.0, 0.44, tbl_z), steel_dark)
	for lx_t in [-1.36, 1.36]:
		HD2DEnvironment.add_box(self, Vector3(0.24, 0.72, 0.68), Vector3(lx_t, 0.36, tbl_z), steel_light)
		HD2DEnvironment.add_box(self, Vector3(0.28, 0.08, 0.74), Vector3(lx_t, 0.04, tbl_z), brass_mat)

	var starter_specs: Array[Dictionary] = [
		{"id": "kindlony", "label": "KINDLONY", "pos2d": Vector2(-32.0, 4.0), "col": Color("#E85D2A")},
		{"id": "cycylo",   "label": "CYCYLO",   "pos2d": Vector2(0.0, 4.0),   "col": Color("#4CAF50")},
		{"id": "finnyx",   "label": "FINNYX",   "pos2d": Vector2(32.0, 4.0),  "col": Color("#4FC3F7")},
	]
	_lab_orb_nodes.clear()
	_lab_inspect_overlays.clear()
	_lab_holo_rings.clear()
	_lab_tube_cores.clear()
	var basalt_pad_mat := StandardMaterial3D.new()
	basalt_pad_mat.albedo_color = Color("#1A1B20")
	basalt_pad_mat.roughness = 0.72
	for sp in starter_specs:
		var sp_id: String = str(sp["id"])
		var col: Color = sp["col"] as Color
		var p3 := _map_2d_to_3d(sp["pos2d"] as Vector2)

		var coaster_wood := MeshInstance3D.new()
		var cwm := CylinderMesh.new()
		cwm.top_radius = 0.24
		cwm.bottom_radius = 0.27
		cwm.height = 0.044
		cwm.radial_segments = 18
		coaster_wood.mesh = cwm
		coaster_wood.position = p3 + Vector3(0.0, 0.875, 0.0)
		coaster_wood.material_override = brass_mat
		add_child(coaster_wood)

		var coaster_pad := MeshInstance3D.new()
		var cbm := CylinderMesh.new()
		cbm.top_radius = 0.195
		cbm.bottom_radius = 0.205
		cbm.height = 0.022
		cbm.radial_segments = 18
		coaster_pad.mesh = cbm
		coaster_pad.position = p3 + Vector3(0.0, 0.902, 0.0)
		coaster_pad.material_override = basalt_pad_mat
		add_child(coaster_pad)

		var ped_ring := MeshInstance3D.new()
		ped_ring.name = "ElementalPedestalRing_" + sp_id
		var pr_tm := TorusMesh.new()
		pr_tm.inner_radius = 0.175
		pr_tm.outer_radius = 0.232
		pr_tm.rings = 20
		pr_tm.ring_segments = 8
		ped_ring.mesh = pr_tm
		ped_ring.position = p3 + Vector3(0.0, 0.908, 0.0)
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = col.lightened(0.18)
		ring_mat.roughness = 0.30
		ring_mat.emission_enabled = true
		ring_mat.emission = col
		ring_mat.emission_energy_multiplier = 1.55
		ped_ring.material_override = ring_mat
		ped_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ped_ring)
		_lab_holo_rings.append(ped_ring)

		var stud_mi := MeshInstance3D.new()
		var stud_m := SphereMesh.new()
		stud_m.radius = 0.028
		stud_m.height = 0.056
		stud_mi.mesh = stud_m
		stud_mi.position = p3 + Vector3(0.0, 0.882, 0.235)
		stud_mi.material_override = HD2DEnvironment.make_emissive_mat(col, 1.15)
		add_child(stud_mi)

		var orb_root := Node3D.new()
		orb_root.name = "StarterOrb3D_" + sp_id
		orb_root.position = p3 + Vector3(0.0, 1.058, 0.0)
		add_child(orb_root)

		var orb_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_starter_pokeball.png")
		if orb_tex == null:
			orb_tex = _make_tinted_amber_swirl_orb_tex(col)
		var orb_sp := Sprite3D.new()
		orb_sp.name = "StarterAmberOrbSprite3D"
		orb_sp.texture = orb_tex
		orb_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		orb_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		orb_sp.alpha_scissor_threshold = 0.35
		orb_sp.shaded = false
		orb_sp.double_sided = true
		orb_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		orb_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		orb_sp.pixel_size = 0.348 / maxf(1.0, float(orb_tex.get_height()) if orb_tex != null else 48.0)
		orb_sp.position = Vector3(0.0, 0.0, 0.0)
		orb_root.add_child(orb_sp)

		var rim_halo := Sprite3D.new()
		rim_halo.name = "ElementalCoreRimGlow_" + sp_id
		rim_halo.texture = _make_elemental_rim_halo_tex(col)
		rim_halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		rim_halo.shaded = false
		rim_halo.double_sided = true
		rim_halo.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		rim_halo.pixel_size = 0.46 / 48.0
		rim_halo.modulate = Color(1.0, 1.0, 1.0, 0.78)
		rim_halo.position = Vector3(0.0, 0.0, -0.025)
		rim_halo.render_priority = 0
		rim_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb_root.add_child(rim_halo)

		var elem_pt := CPUParticles3D.new()
		elem_pt.name = "StarterElementalParticles_" + sp_id
		elem_pt.position = Vector3(0.0, 0.08, 0.04)
		elem_pt.amount = 11
		elem_pt.lifetime = 1.45 if sp_id != "cycylo" else 1.65
		elem_pt.preprocess = 1.35
		elem_pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		elem_pt.emission_box_extents = Vector3(0.16, 0.05, 0.08)
		elem_pt.direction = Vector3(0.0, 1.0, 0.0)
		elem_pt.spread = 22.0 if sp_id == "cycylo" else 14.0
		elem_pt.gravity = Vector3(0.0, 0.06, 0.0)
		elem_pt.initial_velocity_min = 0.16
		elem_pt.initial_velocity_max = 0.30
		elem_pt.scale_amount_min = 0.75
		elem_pt.scale_amount_max = 1.15
		var p_grad := Gradient.new()
		p_grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
		p_grad.colors = PackedColorArray([
			Color(1.0, 1.0, 1.0, 0.0),
			Color(1.0, 1.0, 1.0, 0.95),
			Color(1.0, 1.0, 1.0, 0.80),
			Color(1.0, 1.0, 1.0, 0.0),
		])
		elem_pt.color_ramp = p_grad
		var pqm := QuadMesh.new()
		pqm.size = Vector2(0.085, 0.085) if sp_id == "cycylo" else Vector2(0.075, 0.075)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_texture = _get_starter_element_particle_tex(sp_id)
		pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.vertex_color_use_as_albedo = true
		pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		pmat.render_priority = 5
		pqm.material = pmat
		elem_pt.mesh = pqm
		elem_pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb_root.add_child(elem_pt)

		var orb_light := HD2DEnvironment.add_omni_glow(orb_root, Vector3(0.0, -0.02, 0.14), col, 0.55, 1.10)
		orb_light.name = "ElementalOrbLight_" + sp_id

		var inspect_root := Node3D.new()
		inspect_root.name = "StarterInspectOverlay_" + sp_id
		inspect_root.position = p3 + Vector3(0.0, 1.32, 0.18)
		inspect_root.visible = false
		add_child(inspect_root)

		var sp_tex := HD2DEnvironment.load_pixel_tex("res://assets/sprites/cutouts/%s.png" % sp_id)
		if sp_tex != null:
			var holo_sp := Sprite3D.new()
			holo_sp.texture = sp_tex
			holo_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			holo_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			holo_sp.shaded = false
			holo_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			holo_sp.pixel_size = 0.54 / maxf(1.0, float(sp_tex.get_height()))
			holo_sp.position = Vector3(0.0, 0.14, 0.0)
			holo_sp.modulate = Color(1.0, 1.0, 1.0, 0.94)
			inspect_root.add_child(holo_sp)
		var halo_mi := MeshInstance3D.new()
		var halo_tm := TorusMesh.new()
		halo_tm.inner_radius = 0.15
		halo_tm.outer_radius = 0.19
		halo_tm.rings = 16
		halo_tm.ring_segments = 6
		halo_mi.mesh = halo_tm
		halo_mi.position = Vector3(0.0, -0.10, 0.0)
		halo_mi.material_override = HD2DEnvironment.make_emissive_mat(col, 1.25)
		halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inspect_root.add_child(halo_mi)

		_lab_orb_nodes[sp_id] = orb_root
		_lab_inspect_overlays[sp_id] = inspect_root

	# --------------------------------------------------------------------------
	# 5. WEST GENETICS WING & EAST MAINFRAME WING — TRUE SCIENTIFIC LAB STATIONS!
	# --------------------------------------------------------------------------
	var parchment_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.92, 0.90, 0.84))
	var leather_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.46, 0.20, 0.14), Vector3.ONE)

	# 5A. WEST WING — HD-2D Paleo-Tech Fossil Revival & Genetics Analysis Console at (-180, -10)
	var ld_p := _map_2d_to_3d(Vector2(-180.0, -10.0))
	HD2DFurnitureKit.build_lab_revival_console(self, ld_p, 2.04)

	# 5B. EAST WING — HD-2D Paleodex Supercomputer Mainframe Server Bank at (+184, -8) (clean sightline clear of Biomass Synthesizer!)
	var rd_p := _map_2d_to_3d(Vector2(184.0, -8.0))
	HD2DFurnitureKit.build_lab_server_rack(self, rd_p + Vector3(-0.36, 0.0, 0.08), 1.66)
	HD2DFurnitureKit.build_lab_server_rack(self, rd_p + Vector3(0.42, 0.0, 0.08), 1.66)

	# 5C. EAST WING NORTH — Operation Synapse Rift Biomass Synthesizer Terminal at (+134, -68) (unobstructed!)
	var bm_p := _map_2d_to_3d(Vector2(134.0, -68.0))
	HD2DEnvironment.add_box(self, Vector3(1.18, 1.06, 0.72), bm_p + Vector3(0.0, 0.53, 0.0), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.08, 0.78), bm_p + Vector3(0.0, 1.08, 0.0), brass_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.86, 0.48), bm_p + Vector3(0.0, 1.40, -0.16), pc_screen)
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.58, 0.14), bm_p + Vector3(0.0, 1.40, -0.24), steel_dark)
	var syn_glow := HD2DEnvironment.make_emissive_mat(Color("#B668FF"), 1.25)
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.05, 0.05), bm_p + Vector3(0.0, 0.76, 0.37), syn_glow, false)
	HD2DEnvironment.add_omni_glow(self, bm_p + Vector3(0.0, 1.32, 0.30), Color("#B888FF"), 0.55, 3.2)

	# 5D. CLASSIC POKÉMON LAB PARTY RECOVERY MACHINE POD at (+112, -38) -> cleanly clear of Cyan Cryo Cylinder!
	var heal_p := _map_2d_to_3d(Vector2(112.0, -38.0))
	HD2DEnvironment.add_box(self, Vector3(0.92, 0.86, 0.68), heal_p + Vector3(0.0, 0.43, 0.0), steel_light)
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.10, 0.72), heal_p + Vector3(0.0, 0.88, 0.0), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(0.76, 0.05, 0.05), heal_p + Vector3(0.0, 0.62, 0.35), emerald_led_mat, false)
	# 6 Glowing Emerald Healing Pod Sockets atop the Recovery Machine
	for hr in range(2):
		for hc in range(3):
			HD2DEnvironment.add_box(self, Vector3(0.11, 0.04, 0.11), heal_p + Vector3(-0.22 + float(hc) * 0.22, 0.95, -0.12 + float(hr) * 0.22), emerald_led_mat, false)
	HD2DEnvironment.add_omni_glow(self, heal_p + Vector3(0.0, 1.18, 0.22), Color("#58F0A4"), 0.62, 3.0)

	# 5E. WEST & EAST MID-WING SCIENTIFIC KIOSKS at (-176, 48) & (+176, 48)
	for st_x in [-176.0, 176.0]:
		var sp3 := _map_2d_to_3d(Vector2(st_x, 48.0))
		HD2DEnvironment.add_box(self, Vector3(1.24, 0.84, 0.72), sp3 + Vector3(0.0, 0.42, 0.0), steel_dark)
		HD2DEnvironment.add_box(self, Vector3(1.30, 0.08, 0.78), sp3 + Vector3(0.0, 0.86, 0.0), steel_light)
		HD2DEnvironment.add_box(self, Vector3(1.04, 0.04, 0.04), sp3 + Vector3(0.0, 0.56, 0.37), cyan_strip_mat, false)
		if st_x < 0.0:
			# Angled Tactical Battle Manual Console + Field Guide
			HD2DEnvironment.add_box(self, Vector3(0.76, 0.08, 0.48), sp3 + Vector3(0.0, 0.96, 0.0), leather_mat, true, Vector3(16.0, 0.0, 0.0))
			HD2DEnvironment.add_box(self, Vector3(0.32, 0.06, 0.40), sp3 + Vector3(-0.17, 1.00, 0.0), parchment_mat, false, Vector3(16.0, 0.0, -4.0))
			HD2DEnvironment.add_box(self, Vector3(0.32, 0.06, 0.40), sp3 + Vector3(0.17, 1.00, 0.0), parchment_mat, false, Vector3(16.0, 0.0, 4.0))
		else:
			# Backlit Holographic Kindle Isles Cartography Table
			HD2DEnvironment.add_box(self, Vector3(0.96, 0.56, 0.10), sp3 + Vector3(0.0, 1.16, -0.08), steel_dark, true, Vector3(-22.0, 0.0, 0.0))
			HD2DEnvironment.add_quad_screen(self, Vector2(0.84, 0.46), sp3 + Vector3(0.0, 1.17, -0.02), HD2DEnvironment.make_world_map_mat(), Vector3(-22.0, 0.0, 0.0))

	# 5F. HD-2D Potted Prehistoric Ferns flanking the Wide South Foyer at (±66, 158) — 100% clear of SW Fossil Case & SE Snoozing Trilobug!
	var sw_fern := HD2DFurnitureKit.build_potted_plant(self, _map_2d_to_3d(Vector2(-66.0, 158.0)), 0, 1.04)
	sw_fern.name = "LabPottedFern_SW"
	var se_fern := HD2DFurnitureKit.build_potted_plant(self, _map_2d_to_3d(Vector2(66.0, 158.0)), 1, 1.04)
	se_fern.name = "LabPottedFern_SE"

	# --------------------------------------------------------------------------
	# 6. SPECIALIZED PALEO-RESEARCH ZONES:
	#    (a) Glass Museum Amber-Fossil Vitrine (LabLowFossilDisplayCase at (-106, 118))
	#    (b) Twin Glowing Amber-DNA Extraction Vats with Rising Bubbles (West North Bay: (-156, -68))
	#    (c) X-Ray Fossil Prep & Analysis Workbench (SW Wing: (-172, 110))
	#    (d) Professor's Chief Research Workstation & Snoozing Trilobug (SE Wing: (168, 110) & (106, 118))
	# --------------------------------------------------------------------------
	# (a) Brushed-Steel & Bronze Waist-Height Glass Fossil Display Case at (-106, 118)
	var sc_p := _map_2d_to_3d(Vector2(-106.0, 118.0))
	var case_root := Node3D.new()
	case_root.name = "LabLowFossilDisplayCase"
	case_root.position = sc_p
	add_child(case_root)
	HD2DEnvironment.add_box(case_root, Vector3(0.92, 0.46, 0.62), Vector3(0.0, 0.23, 0.0), steel_dark)
	HD2DEnvironment.add_box(case_root, Vector3(0.98, 0.06, 0.68), Vector3(0.0, 0.47, 0.0), steel_light)
	HD2DEnvironment.add_box(case_root, Vector3(1.00, 0.03, 0.70), Vector3(0.0, 0.505, 0.0), brass_mat, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.76, 0.04, 0.48), Vector3(0.0, 0.53, 0.0), velvet_crimson, false)
	var spec_sp := Sprite3D.new()
	spec_sp.name = "LabAmberSpecimenSprite"
	spec_sp.texture = HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_amber_specimen_case.png")
	spec_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spec_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spec_sp.alpha_scissor_threshold = 0.50
	spec_sp.shaded = false
	spec_sp.pixel_size = 0.36 / 48.0
	spec_sp.offset = Vector2(0.0, 21.0)
	spec_sp.position = Vector3(0.0, 0.56, 0.0)
	case_root.add_child(spec_sp)
	var case_glass := StandardMaterial3D.new()
	case_glass.albedo_color = Color(0.84, 0.95, 0.98, 0.16)
	case_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	case_glass.roughness = 0.10
	case_glass.metallic = 0.10
	case_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	HD2DEnvironment.add_box(case_root, Vector3(0.86, 0.36, 0.54), Vector3(0.0, 0.70, 0.0), case_glass, false)
	for gcx in [-0.43, 0.43]:
		for gcz in [-0.27, 0.27]:
			HD2DEnvironment.add_box(case_root, Vector3(0.03, 0.37, 0.03), Vector3(gcx, 0.70, gcz), steel_light, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.90, 0.03, 0.035), Vector3(0.0, 0.885, -0.27), steel_light, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.90, 0.03, 0.035), Vector3(0.0, 0.885, 0.27), steel_light, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.035, 0.03, 0.57), Vector3(-0.43, 0.885, 0.0), steel_light, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.035, 0.03, 0.57), Vector3(0.43, 0.885, 0.0), steel_light, false)
	HD2DEnvironment.add_omni_glow(case_root, Vector3(0.0, 0.74, 0.12), Color("#FFB042"), 0.48, 2.6)

	# Relocated Amber Emblem Wall Banner on Far-West Wall
	var wall_emb := HD2DEnvironment.make_swaying_prop_quad(
		"res://assets/interiors/lab_amber_showcase_fossil.png",
		Vector2(0.92, 1.38),
		Vector3(-8.12, 2.25, 2.55),
		false,
		0.0,
		0.0
	)
	wall_emb.name = "LabWestWallAmberEmblem"
	wall_emb.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	add_child(wall_emb)

	# (b) Twin Glowing Amber-DNA Extraction Vats with Rising Bubble GPUParticles3D at (-134, -68) — cleanly clear of Revival Console!
	var vat_p := _map_2d_to_3d(Vector2(-134.0, -68.0))
	HD2DEnvironment.add_box(self, Vector3(1.28, 0.40, 0.72), vat_p + Vector3(0.0, 0.20, 0.0), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(1.34, 0.06, 0.78), vat_p + Vector3(0.0, 0.42, 0.0), steel_light)
	var vat_glass := StandardMaterial3D.new()
	vat_glass.albedo_color = Color(0.98, 0.72, 0.24, 0.56)
	vat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vat_glass.emission_enabled = true
	vat_glass.emission = Color("#FFA828")
	vat_glass.emission_energy_multiplier = 0.88
	vat_glass.roughness = 0.18
	for vx_off in [-0.32, 0.32]:
		var vat_cyl := MeshInstance3D.new()
		var vc := CylinderMesh.new()
		vc.top_radius = 0.22
		vc.bottom_radius = 0.22
		vc.height = 1.06
		vc.radial_segments = 14
		vat_cyl.mesh = vc
		vat_cyl.position = vat_p + Vector3(vx_off, 0.96, 0.0)
		vat_cyl.material_override = vat_glass
		add_child(vat_cyl)
		HD2DEnvironment.add_box(self, Vector3(0.52, 0.08, 0.52), vat_p + Vector3(vx_off, 1.52, 0.0), steel_dark)
		HD2DEnvironment.add_box(self, Vector3(0.56, 0.04, 0.56), vat_p + Vector3(vx_off, 1.47, 0.0), brass_mat, false)
	var vat_gpu := HD2DEnvironment.build_chimney_smoke_gpu(vat_p + Vector3(0.0, 0.62, 0.0), 0.44, true)
	vat_gpu.name = "AmberVatBubblesGPU"
	add_child(vat_gpu)
	HD2DEnvironment.add_omni_glow(self, vat_p + Vector3(0.0, 1.02, 0.32), Color("#FFB844"), 0.82, 3.8)

	# (c) X-Ray Fossil Prep & Analysis Workbench at (-172, 110)
	var ft_p := _map_2d_to_3d(Vector2(-172.0, 110.0))
	HD2DEnvironment.add_box(self, Vector3(1.52, 0.76, 0.80), ft_p + Vector3(0.0, 0.38, 0.0), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(1.60, 0.08, 0.86), ft_p + Vector3(0.0, 0.80, 0.0), steel_light)
	# Backlit glowing cyan X-ray examination plate + fossil nodule + brass precision calipers!
	HD2DEnvironment.add_box(self, Vector3(0.54, 0.04, 0.42), ft_p + Vector3(-0.34, 0.86, 0.0), cyan_strip_mat, false)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.14, 0.26), ft_p + Vector3(0.30, 0.90, -0.04), stair_slate)
	HD2DEnvironment.add_box(self, Vector3(0.30, 0.04, 0.07), ft_p + Vector3(0.28, 0.86, 0.22), brass_mat, false, Vector3(0.0, 22.0, 0.0))

	# (d) Professor's Chief Research Workstation at (168, 110) & Lab Trilobug Cushion at (106, 118)
	var sd_p := _map_2d_to_3d(Vector2(168.0, 110.0))
	HD2DEnvironment.add_box(self, Vector3(1.52, 0.78, 0.82), sd_p + Vector3(0.0, 0.39, 0.0), steel_dark)
	HD2DEnvironment.add_box(self, Vector3(1.60, 0.08, 0.88), sd_p + Vector3(0.0, 0.81, 0.0), steel_light)
	HD2DEnvironment.add_box(self, Vector3(0.64, 0.44, 0.10), sd_p + Vector3(-0.28, 1.08, -0.22), steel_dark)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.54, 0.34), sd_p + Vector3(-0.28, 1.08, -0.164), pc_screen)
	var banker_green := HD2DEnvironment.make_emissive_mat(Color("#2E9A62"), 0.85)
	HD2DEnvironment.add_box(self, Vector3(0.09, 0.28, 0.09), sd_p + Vector3(0.50, 0.98, -0.14), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.15, 0.18), sd_p + Vector3(0.50, 1.14, -0.14), banker_green, false)
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.04, 0.28), sd_p + Vector3(0.10, 0.88, 0.12), parchment_mat, false)
	HD2DEnvironment.add_omni_glow(self, sd_p + Vector3(0.42, 1.28, 0.14), Color("#FFCF70"), 0.75, 3.8)
	var cush_p := _map_2d_to_3d(Vector2(106.0, 118.0))
	var cush_mi := MeshInstance3D.new()
	var c_cyl := CylinderMesh.new()
	c_cyl.top_radius = 0.38
	c_cyl.bottom_radius = 0.42
	c_cyl.height = 0.10
	c_cyl.radial_segments = 14
	cush_mi.mesh = c_cyl
	cush_mi.position = cush_p + Vector3(0.0, 0.05, 0.0)
	cush_mi.material_override = velvet_crimson
	add_child(cush_mi)


func set_gym_bridge_visual_raised(bridge_id: String, raised: bool) -> void:
	if not _gym_bridge_nodes.has(bridge_id):
		return
	var rec: Dictionary = _gym_bridge_nodes[bridge_id] as Dictionary
	rec["raised"] = raised
	rec["target_y"] = -0.15 if raised else -0.64


func set_gym_plate_lit(plate_id: String, lit: bool) -> void:
	var key := plate_id.strip_edges().to_lower()
	if _gym_plate_mats.has(key):
		var pm := _gym_plate_mats[key] as StandardMaterial3D
		if pm != null:
			pm.albedo_color = Color("#D88824") if lit else Color("#8C5A24")
			pm.emission = Color("#E8962A") if lit else Color("#8A541C")
			pm.emission_energy_multiplier = 0.66 if lit else 0.28
	if _gym_conduit_mats.has(key):
		var cm := _gym_conduit_mats[key] as StandardMaterial3D
		if cm != null:
			cm.albedo_color = Color("#C47D26") if lit else Color("#7A552C")
			cm.emission = Color("#D88824") if lit else Color("#5E3A16")
			cm.emission_energy_multiplier = 0.52 if lit else 0.16


func _make_carved_bronze_inlay_mat(lit: bool = false) -> StandardMaterial3D:
	## Warm hammered-bronze & amber-gold stone inlay material — ZERO stark white emission blowout!
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#C47D26") if lit else Color("#7A552C")
	m.metallic = 0.42
	m.roughness = 0.48
	m.emission_enabled = true
	m.emission = Color("#D88824") if lit else Color("#5E3A16")
	m.emission_energy_multiplier = 0.52 if lit else 0.16
	return m


func _make_recessed_amber_socket_mat(lit: bool = false) -> StandardMaterial3D:
	## Warm recessed amber-gold stone pressure socket — blends naturally into warm torchlight!
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#D88824") if lit else Color("#8C5A24")
	m.metallic = 0.22
	m.roughness = 0.40
	m.emission_enabled = true
	m.emission = Color("#E8962A") if lit else Color("#8A541C")
	m.emission_energy_multiplier = 0.66 if lit else 0.28
	return m


func _add_quarry_torch_brazier(pos: Vector3) -> void:
	## Hand-crafted HD-2D Carved Basalt Torch Brazier (replaces stacked brown boxes!) + flickering firelight!
	add_child(HD2DEnvironment.build_3d_stone_brazier(pos, 1.06, false))
	var omni := OmniLight3D.new()
	omni.position = pos + Vector3(0.0, 0.98, 0.0)
	omni.light_color = Color("#FFB458")
	omni.light_energy = 1.18
	omni.omni_range = 5.0
	omni.omni_attenuation = 1.40
	add_child(omni)
	_gym_torch_lights.append(omni)


func _build_trial_arena_diorama(gym_boulders_raw: Array = []) -> void:
	## 3-Tier Pokémon-Style HD-2D Tectonic Quarry Gym (Warden Taro — Rock / Ground):
	##  - Tier 1 (Entrance Lobby, Z: +2.9..+6.9m): Twin Trial Statues, Trial Guide Clyde,
	##    [R] Reset Pedestal, Tutorial Boulder & Recessed Amber Socket -> Rising Stone Bridge 1.
	##  - Tier 2 (Quarry Chasm, Z: -2.4..+2.0m): Sunken basalt quarry with recessed carved-bronze
	##    & amber-gold stone inlays (zero stark white strips!), flanking stepped ledges with Rock/Ground
	##    Trial Trainers, 2 pushable cracked boulders & recessed amber sockets -> Dual-Slab Bridge 2.
	##  - Tier 3 (Warden Taro's Sanctum, Z: -6.9..-3.5m): Wide stone stairs climbing to elevated (+0.68m)
	##    torchlit summit dais with 4 basalt columns, warm braziers, skylight shafts & Basalt Emblem crest!
	_gym_boulder_pairs.clear()
	_gym_bridge_nodes.clear()
	_gym_plate_mats.clear()
	_gym_conduit_mats.clear()
	_gym_torch_lights.clear()

	var pit_dirt := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#c7b197"), Vector3.ONE * 0.71, 0.94, true, Color.BLACK, 0.0, true, 0.38)
	var chasm_void := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.16, 0.14, 0.15), Vector3(3.0, 1.5, 1.0), 0.96, true)
	var cliff_rock := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.36, 0.34, 0.33), Vector3.ONE * 0.82, 0.94, true)
	var masonry := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.52, 0.47, 0.41), Vector3.ONE * 0.88, 0.92, true)
	var step_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.60, 0.55, 0.48), Vector3.ONE * 0.86, 0.92, true)
	var basalt_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.24, 0.22, 0.21), Vector3.ONE, 0.90, true)
	var skylight_mat := HD2DEnvironment.make_emissive_mat(Color("#E8B464"), 0.56)
	var bronze_static := _make_carved_bronze_inlay_mat(false)

	var p_center_on := _gym_ref != null and _gym_ref.has_method("is_puzzle_switch_solved") and bool(_gym_ref.call("is_puzzle_switch_solved", "plate_center"))
	var p_west_on := _gym_ref != null and _gym_ref.has_method("is_puzzle_switch_solved") and bool(_gym_ref.call("is_puzzle_switch_solved", "plate_west"))
	var p_east_on := _gym_ref != null and _gym_ref.has_method("is_puzzle_switch_solved") and bool(_gym_ref.call("is_puzzle_switch_solved", "plate_east"))

	# 1. Deep Volcanic Cavern Perimeter Walls & Chasm Void Sub-Floor
	HD2DEnvironment.add_box(self, Vector3(12.2, 0.30, 14.8), Vector3(0.0, -1.05, 0.0), chasm_void)
	HD2DEnvironment.add_box(self, Vector3(12.2, 4.2, 0.40), Vector3(0.0, 2.05, -7.12), cliff_rock)
	HD2DEnvironment.add_box(self, Vector3(0.42, 4.2, 14.6), Vector3(-5.82, 2.05, 0.0), cliff_rock)
	HD2DEnvironment.add_box(self, Vector3(0.42, 4.2, 14.6), Vector3(5.82, 2.05, 0.0), cliff_rock)

	# ==========================================================================
	# TIER 1: Classic Gym Entrance Lobby (Z: +2.92m .. +7.00m, Y = 0.0m)
	# ==========================================================================
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.90, 4.12), Vector3(0.0, -0.45, 4.98), pit_dirt)
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.14, 0.18), Vector3(0.0, -0.05, 2.94), masonry)
	# Subtle recessed bronze border framing Tier 1 Lobby floor
	HD2DEnvironment.add_box(self, Vector3(7.6, 0.025, 0.10), Vector3(0.0, 0.012, 3.06), bronze_static, false)
	HD2DEnvironment.add_box(self, Vector3(7.6, 0.025, 0.10), Vector3(0.0, 0.012, 6.22), bronze_static, false)

	# Woven Crimson & Amber Welcome Mat at South Entrance (Z = +6.44m)
	var t_mat := MeshInstance3D.new()
	var t_qm := QuadMesh.new()
	t_qm.size = Vector2(1.65, 0.86)
	t_mat.mesh = t_qm
	t_mat.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	t_mat.position = Vector3(0.0, 0.025, 6.44)
	t_mat.material_override = _make_woven_welcome_mat()
	t_mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(t_mat)

	# Twin Heroic HD-2D Carved Obsidian & Gold Prehistoric Guardian Statues flanking the Lobby Entrance!
	for sx in [-2.125, 2.125]:
		HD2DFurnitureKit.build_gym_guardian_statue(self, Vector3(sx, 0.0, 5.56), sx > 0.0, 1.78)

	# [R] Reset Puzzle Carved Pedestal on Lobby East (X = +3.375m, Z = +4.75m)
	HD2DFurnitureKit.build_gym_reset_pedestal(self, Vector3(3.375, 0.0, 4.75), 1.12)

	# ==========================================================================
	# CHASM 1 (Z: +2.00m .. +2.92m) & RISING STONE BRIDGE 1 (bridge_tier1)
	# ==========================================================================
	# Subtle warm molten-amber fissure strip deep inside Chasm 1
	var chasm_ember := _make_recessed_amber_socket_mat(false)
	HD2DEnvironment.add_box(self, Vector3(9.6, 0.04, 0.24), Vector3(0.0, -0.88, 2.46), chasm_ember, false)
	var b1_root := Node3D.new()
	b1_root.name = "GymBridge3D_bridge_tier1"
	b1_root.position = Vector3(0.0, -0.15 if p_center_on else -0.64, 2.46)
	HD2DEnvironment.add_box(b1_root, Vector3(2.18, 0.30, 0.98), Vector3.ZERO, step_stone)
	HD2DEnvironment.add_box(b1_root, Vector3(0.12, 0.34, 0.98), Vector3(-1.06, 0.03, 0.0), bronze_static)
	HD2DEnvironment.add_box(b1_root, Vector3(0.12, 0.34, 0.98), Vector3(1.06, 0.03, 0.0), bronze_static)
	add_child(b1_root)
	_gym_bridge_nodes["bridge_tier1"] = { "node": b1_root, "raised": p_center_on, "target_y": -0.15 if p_center_on else -0.64 }

	# ==========================================================================
	# TIER 2: Sunken Tectonic Quarry Floor & Flanking Ledges (Z: -2.38m .. +2.00m)
	# ==========================================================================
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.90, 4.38), Vector3(0.0, -0.45, -0.19), pit_dirt)
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.14, 0.18), Vector3(0.0, -0.05, 1.98), masonry)
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.14, 0.18), Vector3(0.0, -0.05, -2.36), masonry)

	# Stepped Quarry Gallery Ledges flanking West & East (X = ±4.92m, Y = +0.62m)
	for lx in [-4.92, 4.92]:
		HD2DEnvironment.add_box(self, Vector3(1.55, 0.62, 4.42), Vector3(lx, 0.31, -0.19), cliff_rock)
		HD2DEnvironment.add_box(self, Vector3(1.62, 0.12, 4.48), Vector3(lx, 0.64, -0.19), step_stone)
		_add_quarry_torch_brazier(Vector3(lx * 0.92, 0.70, 1.25))
		_add_quarry_torch_brazier(Vector3(lx * 0.92, 0.70, -1.55))

	# Recessed Carved-Bronze & Warm Amber-Gold Quarry Floor Inlays (REPLACES old stark solid-white strips!)
	# Framed inside dark basalt floor channels so they blend naturally into the warm torchlight!
	HD2DEnvironment.add_box(self, Vector3(7.40, 0.02, 0.18), Vector3(0.0, 0.008, 1.56), basalt_trim, false)
	HD2DEnvironment.add_box(self, Vector3(7.24, 0.025, 0.08), Vector3(0.0, 0.012, 1.56), bronze_static, false)
	HD2DEnvironment.add_box(self, Vector3(7.40, 0.02, 0.18), Vector3(0.0, 0.008, -1.96), basalt_trim, false)
	HD2DEnvironment.add_box(self, Vector3(7.24, 0.025, 0.08), Vector3(0.0, 0.012, -1.96), bronze_static, false)
	for fx in [-3.62, 3.62]:
		HD2DEnvironment.add_box(self, Vector3(0.18, 0.02, 3.68), Vector3(fx, 0.008, -0.20), basalt_trim, false)
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.025, 3.52), Vector3(fx, 0.012, -0.20), bronze_static, false)
	# Recessed carved-bronze corner medallions (replacing stark solid-white corner squares!)
	for cm_pos: Vector3 in [
		Vector3(-3.62, 0.014, 1.56), Vector3(3.62, 0.014, 1.56),
		Vector3(-3.62, 0.014, -1.96), Vector3(3.62, 0.014, -1.96),
	]:
		HD2DEnvironment.add_box(self, Vector3(0.42, 0.028, 0.42), cm_pos, basalt_trim, false)
		HD2DEnvironment.add_box(self, Vector3(0.28, 0.032, 0.28), cm_pos, bronze_static, false)
		HD2DEnvironment.add_box(self, Vector3(0.12, 0.036, 0.12), cm_pos, _make_recessed_amber_socket_mat(false), false)

	# ==========================================================================
	# RECESSED AMBER PRESSURE SOCKETS + CARVED-BRONZE CONDUIT CHANNELS
	# ==========================================================================
	var plate_visuals: Array[Dictionary] = [
		{ "id": "plate_center", "pos": Vector3(0.0, 0.02, 3.5625),      "lit": p_center_on, "track_pos": Vector3(0.0, 0.012, 3.24),      "track_sz": Vector3(0.12, 0.026, 0.62), "jog_pos": Vector3.ZERO, "jog_sz": Vector3.ZERO },
		{ "id": "plate_west",   "pos": Vector3(-1.4375, 0.02, -0.5625), "lit": p_west_on,   "track_pos": Vector3(-1.4375, 0.012, -1.44), "track_sz": Vector3(0.12, 0.026, 1.18), "jog_pos": Vector3(-1.05, 0.012, -1.96), "jog_sz": Vector3(0.86, 0.026, 0.12) },
		{ "id": "plate_east",   "pos": Vector3(1.4375, 0.02, -0.5625),  "lit": p_east_on,   "track_pos": Vector3(1.4375, 0.012, -1.44),  "track_sz": Vector3(0.12, 0.026, 1.18), "jog_pos": Vector3(1.05, 0.012, -1.96),  "jog_sz": Vector3(0.86, 0.026, 0.12) },
	]
	for pv in plate_visuals:
		var pid: String = str(pv["id"])
		var is_lit: bool = bool(pv["lit"])
		var ppos: Vector3 = pv["pos"] as Vector3
		var p_mat := _make_recessed_amber_socket_mat(is_lit)
		var c_mat := _make_carved_bronze_inlay_mat(is_lit)
		_gym_plate_mats[pid] = p_mat
		_gym_conduit_mats[pid] = c_mat
		# Recessed bronze socket frame + warm amber rune core
		HD2DEnvironment.add_box(self, Vector3(0.76, 0.04, 0.76), ppos, basalt_trim)
		HD2DEnvironment.add_box(self, Vector3(0.62, 0.05, 0.62), ppos, c_mat, false)
		HD2DEnvironment.add_box(self, Vector3(0.38, 0.058, 0.38), ppos, p_mat, false)
		HD2DEnvironment.add_box(self, pv["track_sz"] as Vector3, pv["track_pos"] as Vector3, c_mat, false)
		var jog_sz: Vector3 = pv["jog_sz"] as Vector3
		if jog_sz.length_squared() > 0.001:
			HD2DEnvironment.add_box(self, jog_sz, pv["jog_pos"] as Vector3, c_mat, false)
			var bridge_stub_x: float = -0.66 if pid == "plate_west" else 0.66
			HD2DEnvironment.add_box(self, Vector3(0.12, 0.026, 0.44), Vector3(bridge_stub_x, 0.012, -2.14), c_mat, false)

	# ==========================================================================
	# CHASM 2 (Z: -3.50m .. -2.38m) & CENTRAL DUAL-SLAB BRIDGE 2
	# ==========================================================================
	HD2DEnvironment.add_box(self, Vector3(9.6, 0.04, 0.28), Vector3(0.0, -0.92, -2.94), chasm_ember, false)
	for b2_spec in [
		{ "id": "bridge_tier2_west", "x": -0.66, "lit": p_west_on },
		{ "id": "bridge_tier2_east", "x": 0.66,  "lit": p_east_on },
	]:
		var bid: String = str(b2_spec["id"])
		var bx: float = float(b2_spec["x"])
		var is_up: bool = bool(b2_spec["lit"])
		var slab := Node3D.new()
		slab.name = "GymBridge3D_" + bid
		slab.position = Vector3(bx, -0.15 if is_up else -0.66, -2.94)
		HD2DEnvironment.add_box(slab, Vector3(1.26, 0.30, 1.18), Vector3.ZERO, step_stone)
		var trim_x: float = -0.58 if bx < 0.0 else 0.58
		HD2DEnvironment.add_box(slab, Vector3(0.11, 0.34, 1.18), Vector3(trim_x, 0.03, 0.0), bronze_static)
		add_child(slab)
		_gym_bridge_nodes[bid] = { "node": slab, "raised": is_up, "target_y": -0.15 if is_up else -0.66 }

	# ==========================================================================
	# TIER 3: Warden Taro's Elevated Torchlit Summit Sanctum (Z: -6.95m .. -3.50m)
	# ==========================================================================
	# Main elevated Sanctum deck sits strictly behind the top stair edge (Z: -7.05m .. -4.25m),
	# while flanking left/right shoulders extend to Z = -3.50m, leaving an open 2.70m central
	# staircase bay (X: -1.35m .. +1.35m) so climbing steps NEVER clip into the dais slab!
	HD2DEnvironment.add_box(self, Vector3(11.4, 1.48, 2.82), Vector3(0.0, -0.06, -5.66), masonry)
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.12, 2.84), Vector3(0.0, 0.68, -5.66), step_stone)
	for sh_x in [-3.525, 3.525]:
		HD2DEnvironment.add_box(self, Vector3(4.35, 1.48, 0.76), Vector3(sh_x, -0.06, -3.88), masonry)
		HD2DEnvironment.add_box(self, Vector3(4.35, 0.12, 0.78), Vector3(sh_x, 0.68, -3.88), step_stone)
	# Carved basalt & bronze stair side-curbs framing the recessed central stone staircase
	for curb_x in [-1.42, 1.42]:
		HD2DEnvironment.add_box(self, Vector3(0.16, 0.86, 0.80), Vector3(curb_x, 0.43, -3.88), basalt_trim)
		HD2DEnvironment.add_box(self, Vector3(0.10, 0.04, 0.82), Vector3(curb_x, 0.87, -3.88), bronze_static, false)
	# Solid masonry sub-floor beneath the recessed stairs + 4 carved-stone steps (0.0m -> +0.74m)
	HD2DEnvironment.add_box(self, Vector3(2.74, 0.90, 0.80), Vector3(0.0, -0.45, -3.88), pit_dirt)
	var stair_specs: Array[Dictionary] = [
		{ "h": 0.66, "z": -4.16 },
		{ "h": 0.50, "z": -3.97 },
		{ "h": 0.34, "z": -3.78 },
		{ "h": 0.18, "z": -3.59 },
	]
	for st in stair_specs:
		var sh: float = float(st["h"])
		var sz: float = float(st["z"])
		HD2DEnvironment.add_box(self, Vector3(2.68, sh, 0.21), Vector3(0.0, sh * 0.5, sz), step_stone)
		HD2DEnvironment.add_box(self, Vector3(2.64, 0.02, 0.03), Vector3(0.0, sh + 0.006, sz + 0.095), bronze_static, false)
	# Recessed bronze ceremonial battle ring around Warden Taro's Sanctum dais
	HD2DEnvironment.add_box(self, Vector3(5.6, 0.025, 0.10), Vector3(0.0, 0.75, -4.55), bronze_static, false)
	HD2DEnvironment.add_box(self, Vector3(5.6, 0.025, 0.10), Vector3(0.0, 0.75, -6.45), bronze_static, false)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.025, 1.92), Vector3(-2.8, 0.75, -5.50), bronze_static, false)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.025, 1.92), Vector3(2.8, 0.75, -5.50), bronze_static, false)

	# 4 Towering Fluted Basalt Columns + 4 Warm Torchlit Braziers framing Warden Taro!
	add_child(HD2DEnvironment.build_ruined_column(Vector3(-3.6, 0.74, -6.20), 2.5, false))
	add_child(HD2DEnvironment.build_ruined_column(Vector3(3.6, 0.74, -6.20), 2.5, false))
	add_child(HD2DEnvironment.build_ruined_column(Vector3(-3.6, 0.74, -4.40), 2.2, false))
	add_child(HD2DEnvironment.build_ruined_column(Vector3(3.6, 0.74, -4.40), 2.2, false))
	_add_quarry_torch_brazier(Vector3(-2.35, 0.74, -5.95))
	_add_quarry_torch_brazier(Vector3(2.35, 0.74, -5.95))
	_add_quarry_torch_brazier(Vector3(-2.35, 0.74, -4.45))
	_add_quarry_torch_brazier(Vector3(2.35, 0.74, -4.45))

	# High Arched Temple Lancets (carved basalt mullions + warm golden sunset glass!) & Volumetric God-Rays
	for wx in [-3.4, -1.15, 1.15, 3.4]:
		HD2DEnvironment.add_box(self, Vector3(1.16, 0.70, 0.14), Vector3(wx, 3.25, -6.94), basalt_trim)
		HD2DEnvironment.add_box(self, Vector3(0.98, 0.54, 0.16), Vector3(wx, 3.25, -6.92), skylight_mat, false)
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.56, 0.18), Vector3(wx, 3.25, -6.90), basalt_trim)
		add_child(HD2DEnvironment.build_volumetric_light_shaft(
			Vector3(wx, 3.45, -6.55), 1.45, 5.8, Vector3(24.0, -18.0, -22.0), Color(1.0, 0.88, 0.64), 0.13
		))

	# Carved Tectonic Emblem Plaque + Flanking Swaying Honor Banners on the North Sanctum Wall behind Warden Taro!
	HD2DEnvironment.add_quad_screen(self, Vector2(1.56, 1.00), Vector3(0.0, 2.30, -6.86), _make_plaque_emblem_mat("res://assets/interiors/dojo_wall_emblem.png"))
	for bx_g1 in [-1.72, 1.72]:
		var ban_g1 := HD2DEnvironment.make_swaying_prop_quad(
			"res://assets/interiors/dojo_honor_banner.png",
			Vector2(0.84, 1.66),
			Vector3(bx_g1, 2.24, -6.82),
			true,
			bx_g1,
			0.022
		)
		add_child(ban_g1)

	# Scattered Pixel-Textured Quarry Rock Debris breaking up straight cliff walls
	var debris_spots: Array[Vector3] = [
		Vector3(-3.85, 0.0, 4.10), Vector3(3.85, 0.0, 4.10),
		Vector3(-3.65, 0.0, 0.95), Vector3(3.65, 0.0, 0.95),
		Vector3(-3.65, 0.0, -1.55), Vector3(3.65, 0.0, -1.55),
		Vector3(-4.75, 0.70, 0.20), Vector3(4.75, 0.70, 0.20),
		Vector3(-4.45, 0.74, -5.20), Vector3(4.45, 0.74, -5.20),
	]
	for bi in range(debris_spots.size()):
		add_child(HD2DEnvironment.build_pixel_rock_debris(debris_spots[bi], bi + 5, 0.78, Color(0.42, 0.39, 0.36)))

	# Live 3D Pushable Classic Pokémon Rounded Strength Boulders synced 1:1 with ApexTrial1Interior.push_boulders!
	var b_tex_loose := HD2DEnvironment.load_pixel_tex("res://assets/sprites/furniture_hd2d/gym_strength_boulder.png")
	var b_tex_locked := HD2DEnvironment.load_pixel_tex("res://assets/sprites/furniture_hd2d/gym_strength_boulder_locked.png")
	for b_node in gym_boulders_raw:
		if not is_instance_valid(b_node) or not (b_node is Node2D):
			continue
		var b2d := b_node as Node2D
		var b3_root := Node3D.new()
		b3_root.name = "HD2DBoulder_" + str(b2d.name)
		var is_lk: bool = bool(b2d.get("is_locked")) if b2d.get("is_locked") != null else false
		var sp := Sprite3D.new()
		sp.name = "PokemonStrengthBoulderSprite"
		var active_tex := b_tex_locked if (is_lk and b_tex_locked != null) else b_tex_loose
		if active_tex != null:
			var tw := maxi(1, active_tex.get_width())
			var th := maxi(1, active_tex.get_height())
			sp.texture = active_tex
			sp.centered = false
			sp.offset = Vector2(-float(tw) * 0.5, 0.0)
			sp.pixel_size = minf(0.96 / float(tw), 0.96 / float(th))
		sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		sp.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.alpha_scissor_threshold = 0.50
		sp.shaded = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.position = Vector3(0.0, 0.02, 0.0)
		b3_root.add_child(sp)
		HD2DEnvironment.add_ground_shadow_decal(b3_root, Vector3(0.0, 0.012, 0.04), Vector2(0.92, 0.66), 0.52)
		var lock_lt := OmniLight3D.new()
		lock_lt.light_color = Color("#FFAE34")
		lock_lt.light_energy = 0.95 if is_lk else 0.0
		lock_lt.omni_range = 2.6
		lock_lt.position = Vector3(0.0, 0.52, 0.24)
		b3_root.add_child(lock_lt)
		var bp3 := _map_2d_to_3d(b2d.position)
		b3_root.position = Vector3(bp3.x, -0.10 if is_lk else 0.0, bp3.z)
		add_child(b3_root)
		_gym_boulder_pairs.append({
			"node2d": b2d,
			"node3d": b3_root,
			"sprite": sp,
			"tex_loose": b_tex_loose,
			"tex_locked": b_tex_locked,
			"lock_light": lock_lt,
			"was_locked": is_lk,
		})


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
		_amber_orb_mesh.position.y = 0.96 + sin(_anim_t * 2.2) * 0.015
		_amber_orb_mesh.rotation.y = sin(_anim_t * 1.1) * 0.15
	# Animate Lab Starter Poké Balls (inspection-only holo overlays!), Prehistoric Aquarium Swimmers & Ferns!
	if room_kind == "valencius_lab":
		var inspected_id: String = ""
		if is_instance_valid(_lab_ref) and _lab_ref.has_method("get_inspected_starter_id"):
			inspected_id = str(_lab_ref.call("get_inspected_starter_id"))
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
				# Seated cleanly on its elemental bronze pedestal ring with subtle breathing float when inspected!
				orb_node.position.y = 1.058 + (absf(sin(_anim_t * 2.4 + float(orb_idx) * 1.4)) * 0.016 if sp_id == inspected_id else sin(_anim_t * 1.8 + float(orb_idx) * 1.3) * 0.004)
				orb_node.rotation.z = sin(_anim_t * 3.8 + float(orb_idx)) * (0.045 if sp_id == inspected_id else 0.0)
			if orb_idx < _lab_holo_rings.size() and is_instance_valid(_lab_holo_rings[orb_idx]):
				var ring_nd := _lab_holo_rings[orb_idx]
				ring_nd.visible = not claimed
				var rmat := ring_nd.material_override as StandardMaterial3D
				if rmat != null:
					var base_e := 1.95 if sp_id == inspected_id else 1.45
					rmat.emission_energy_multiplier = base_e + sin(_anim_t * 2.6 + float(orb_idx) * 1.5) * 0.22
			var ov := _lab_inspect_overlays.get(sp_id, null) as Node3D
			if is_instance_valid(ov):
				ov.visible = (not claimed) and (sp_id == inspected_id)
				if ov.visible:
					ov.position.y = 1.46 + sin(_anim_t * 3.4) * 0.05
			orb_idx += 1

		# Animate figure-eight prehistoric aquatic creatures inside the recessed Aquarium!
		for sw in _aquarium_swimmers:
			var sp := sw["sprite"] as Sprite3D
			if not is_instance_valid(sp):
				continue
			var c: Vector3 = sw["center"] as Vector3
			var ang: float = _anim_t * float(sw["speed"]) + float(sw["phase"])
			var new_x: float = c.x + sin(ang) * float(sw["rx"])
			var new_y: float = c.y + sin(ang * 2.0) * float(sw["ry"])
			var new_z: float = c.z + cos(ang) * float(sw["rz"])
			var vx: float = cos(ang) * float(sw["rx"])
			sp.flip_h = vx < 0.0
			sp.position = Vector3(new_x, new_y, new_z)
		for af in _aquarium_ferns:
			var fsp := af["node"] as Sprite3D
			if is_instance_valid(fsp):
				fsp.rotation_degrees.z = sin(_anim_t * 1.5 + float(af["phase"])) * 4.5
	if room_kind == "med_bay":
		_update_medbay_heal_machine(delta)
	elif room_kind == "med_bay_2f":
		if is_instance_valid(_sparring_ring_mat):
			var sp_pulse := 0.5 + 0.5 * sin(_anim_t * 2.6)
			_sparring_ring_mat.emission_energy_multiplier = 1.02 + sp_pulse * 0.28
		if is_instance_valid(_sparring_ring_light):
			_sparring_ring_light.light_energy = 0.65 + 0.16 * sin(_anim_t * 2.6)
	elif room_kind == "trial_arena":
		# Smoothly animate rising stone bridges, synced pushable cracked basalt boulders & warm torch flicker!
		for bk in _gym_bridge_nodes.keys():
			var rec: Dictionary = _gym_bridge_nodes[bk] as Dictionary
			var bnode := rec.get("node") as Node3D
			var tgt_y: float = float(rec.get("target_y", -0.64))
			if is_instance_valid(bnode):
				bnode.position.y = lerpf(bnode.position.y, tgt_y, clampf(delta * 7.5, 0.0, 1.0)) if delta > 0.0 else tgt_y
		for bp in _gym_boulder_pairs:
			var b2 := bp.get("node2d") as Node2D
			var b3 := bp.get("node3d") as Node3D
			var bsp := bp.get("sprite") as Sprite3D
			var lock_lt := bp.get("lock_light") as OmniLight3D
			if is_instance_valid(b2) and is_instance_valid(b3):
				var bpos := _map_2d_to_3d(b2.position)
				var is_lk: bool = bool(b2.get("is_locked")) if b2.get("is_locked") != null else false
				var want_y: float = -0.10 if is_lk else 0.0
				b3.position = Vector3(bpos.x, lerpf(b3.position.y, want_y, clampf(delta * 10.0, 0.0, 1.0)) if delta > 0.0 else want_y, bpos.z)
				if is_lk != bool(bp.get("was_locked", false)):
					bp["was_locked"] = is_lk
					if is_instance_valid(bsp):
						var t_use: Texture2D = (bp.get("tex_locked") if is_lk else bp.get("tex_loose")) as Texture2D
						if t_use != null:
							bsp.texture = t_use
				if is_instance_valid(lock_lt):
					lock_lt.light_energy = (0.95 + 0.14 * sin(_anim_t * 4.5)) if is_lk else 0.0
		for ti in range(_gym_torch_lights.size()):
			var tl := _gym_torch_lights[ti]
			if is_instance_valid(tl):
				tl.light_energy = 1.12 + 0.14 * sin(_anim_t * 5.8 + float(ti) * 1.7)
	for ea in _extended_anims:
		var ekind := str(ea.get("kind", ""))
		match ekind:
			"bob_node":
				var nd := ea.get("node") as Node3D
				if is_instance_valid(nd):
					nd.position.y = float(ea.get("base_y", 0.5)) + sin(_anim_t * float(ea.get("speed", 3.0)) + float(ea.get("phase", 0.0))) * float(ea.get("amp", 0.04))
			"spin_bob":
				var nd := ea.get("node") as Node3D
				if is_instance_valid(nd):
					nd.position.y = float(ea.get("base_y", 1.0)) + sin(_anim_t * float(ea.get("speed", 2.4))) * float(ea.get("amp", 0.05))
					nd.rotation.y += delta * 1.1
			"flicker_light":
				var lt := ea.get("light") as OmniLight3D
				if is_instance_valid(lt):
					lt.light_energy = float(ea.get("base", 1.2)) + sin(_anim_t * float(ea.get("speed", 6.0)) + float(ea.get("phase", 0.0))) * float(ea.get("amp", 0.18))
			"pulse_emissive":
				var mat := ea.get("mat") as StandardMaterial3D
				if is_instance_valid(mat):
					mat.emission_energy_multiplier = float(ea.get("base", 1.1)) + sin(_anim_t * float(ea.get("speed", 3.0)) + float(ea.get("phase", 0.0))) * float(ea.get("amp", 0.25))
			"sync_visible_bob":
				var nd := ea.get("node") as Node3D
				var src := ea.get("source") as Node
				if is_instance_valid(nd):
					nd.visible = is_instance_valid(src) and ((not (src is CanvasItem)) or (src as CanvasItem).visible)
					if nd.visible:
						nd.position.y = float(ea.get("base_y", 0.26)) + sin(_anim_t * float(ea.get("speed", 3.0))) * float(ea.get("amp", 0.05))
	_sync_actors(delta)


func _sync_actors(delta: float) -> void:
	if is_instance_valid(_player_2d) and is_instance_valid(player_billboard):
		var p3 := _map_2d_to_3d(_player_2d.position)
		if room_kind == "valencius_lab":
			p3.y = get_lab_elevation_y(_player_2d.position)
		elif room_kind == "trial_arena":
			if _is_elemental_gym:
				p3.y = _get_elemental_gym_elevation_y(_player_2d.position)
			else:
				p3.y = get_trial_arena_elevation_y(_player_2d.position)
		if _player_2d.is_sleeping:
			p3.y += 0.28
		elif _player_2d.is_sitting:
			p3.y += 0.23
			p3.z += 0.27 if _player_2d.facing_dir.y >= -0.5 else 0.0
		var want_in_role := _player_2d.field_role()
		if str(player_billboard.get_meta("active_avatar_role", "")) != want_in_role:
			player_billboard.set_character_role(want_in_role, 1.22)
			player_billboard.set_contact_shadow_style(Vector2(1.06, 0.94), 0.94, 0.0)
			player_billboard.set_meta("active_avatar_role", want_in_role)
		player_billboard.position = p3
		var is_moving := (not _player_2d.is_sitting) and (not _player_2d.is_sleeping) and (_player_2d.velocity.length() > 4.0 or bool(_player_2d.get_meta("cutscene_walking", false)))
		var is_running := is_moving and _player_2d.velocity.length() > _player_2d.move_speed * 1.15
		player_billboard.update_walk(_player_2d.facing_dir, is_moving, is_running, delta)

		# Floating [E] Keycap indicator directly above nearby indoor interactable!
		if is_instance_valid(_e_keycap_3d):
			var target_obj := _player_2d.get_current_interactable()
			var show_e := (
				not _player_2d.is_sitting
				and not _player_2d.is_sleeping
				and not _player_2d.movement_locked
				and not MesozoicUIStyle.is_any_dialogue_open()
				and (GameState == null or not GameState.is_pause_menu_open)
				and target_obj != null
				and is_instance_valid(target_obj)
				and target_obj is Node2D
				and target_obj.has_method("interact")
			)
			_e_keycap_3d.visible = show_e
			if show_e:
				var t2 := (target_obj as Node2D).global_position
				var t3 := _map_2d_to_3d(t2)
				var base_y := get_lab_elevation_y(t2) if room_kind == "valencius_lab" else (_get_elemental_gym_elevation_y(t2) if (room_kind == "trial_arena" and _is_elemental_gym) else (get_trial_arena_elevation_y(t2) if room_kind == "trial_arena" else (1.02 if room_kind == "hidden_grotto" else 0.0)))
				var is_critter_target := (target_obj is OverworldFollowerDinosaur) or (target_obj is AmbientTownCreature)
				var lift_y := 1.25 if is_critter_target else 1.65
				_e_keycap_3d.position = Vector3(t3.x, base_y + lift_y + sin(_anim_t * 5.0) * 0.06, t3.z)

		if is_instance_valid(camera):
			var bz := _player_2d.bench_camera_zoom_offset
			if room_kind == "valencius_lab":
				var target_cam := Vector3(clampf(p3.x * 0.48, -3.4, 3.4), 6.25 + p3.y * 0.44 + bz * 0.35, clampf(p3.z * 0.44 + 10.85, 7.6, 13.6) + bz)
				camera.position = camera.position.lerp(target_cam, clampf(delta * 5.0, 0.0, 1.0)) if delta > 0.0 else target_cam
				camera.look_at(Vector3(clampf(p3.x * 0.44, -3.1, 3.1), 1.38 + p3.y * 0.38, clampf(p3.z * 0.38 - 1.15, -3.9, 2.2)), Vector3.UP)
			elif room_kind == "hidden_grotto":
				var focus := Vector3(p3.x * 0.49, 0, p3.z * 0.55)
				var distance := Vector3(0, 7.25, 8.9)
				camera.position = camera.position.lerp(focus + distance, clampf(delta * 8.0, 0.0, 1.0)) if delta > 0.0 else focus + distance
				camera.look_at(camera.position - distance + Vector3(0, 0.49, -0.42), Vector3.UP)
			elif room_kind == "epoch_citadel_hub":
				# Track both axes together so the camera never pans ahead of a gate.
				var pivot := Vector3(clampf(p3.x * 0.66, -4.6, 4.6), 0.0, clampf(p3.z * 0.68, -3.7, 4.2))
				var offset := Vector3(0, 8.2 + bz * 0.35, 11.1 + bz)
				camera.position = camera.position.lerp(pivot + offset, clampf(delta * 6.5, 0.0, 1.0)) if delta > 0.0 else pivot + offset
				camera.look_at(camera.position - offset + Vector3(0, 0.78, -0.64), Vector3.UP)
			elif room_kind == "trial_arena":
				var x_lim := 3.10 if _is_elemental_gym else 1.65
				var z_min := -0.45 if _is_elemental_gym else 0.35
				var z_max := 13.85 if _is_elemental_gym else 11.95
				var look_z_min := -7.25 if _is_elemental_gym else -5.85
				var look_z_max := 6.45 if _is_elemental_gym else 4.75
				var cam_x := clampf(p3.x * 0.42, -x_lim, x_lim) if _is_elemental_gym else clampf(p3.x * 0.26, -x_lim, x_lim)
				var cam_y := (6.45 if _is_elemental_gym else 5.85) + p3.y * 0.55 + bz * 0.35
				var cam_z := clampf(p3.z + (7.25 if _is_elemental_gym else 6.75), z_min, z_max) + bz
				var target_cam := Vector3(cam_x, cam_y, cam_z)
				camera.position = camera.position.lerp(target_cam, clampf(delta * 5.5, 0.0, 1.0)) if delta > 0.0 else target_cam
				camera.look_at(Vector3(p3.x * (0.34 if _is_elemental_gym else 0.22), 0.56 + p3.y * 0.62, clampf(p3.z - 1.55, look_z_min, look_z_max)), Vector3.UP)
			else:
				var base_y := float(_extended_cam_spec.get("base_y", 5.85)) if not _extended_cam_spec.is_empty() else (6.7 if room_kind == "trial_arena" else (6.25 if room_kind in ["med_bay_2f", "battle_dojo"] else (5.85 if room_kind == "house_f1" else (5.55 if room_kind in ["med_bay", "tech_mart"] else 5.25))))
				var base_z := float(_extended_cam_spec.get("base_z", 8.95)) if not _extended_cam_spec.is_empty() else (9.1 if room_kind == "trial_arena" else (9.75 if room_kind in ["med_bay_2f", "battle_dojo"] else (8.75 if room_kind in ["med_bay", "house_f1", "tech_mart"] else 7.65)))
				var look_y := float(_extended_cam_spec.get("look_y", 0.72)) if not _extended_cam_spec.is_empty() else (0.70 if room_kind in ["med_bay", "med_bay_2f", "battle_dojo"] else (0.62 if room_kind in ["house_f1", "tech_mart"] else 0.50))
				var clamp_x := float(_extended_cam_spec.get("clamp_x", 2.0)) if not _extended_cam_spec.is_empty() else (1.8 if room_kind in ["med_bay_2f", "battle_dojo"] else (1.6 if room_kind == "house_f1" else 1.5))
				var focus_x := 0.0
				if _gallery_bias != 0.0:
					focus_x = _gallery_bias + (p3.x-_gallery_bias)*0.16
				var target_cam := Vector3(focus_x + clampf(p3.x * 0.30, -clamp_x, clamp_x), base_y + bz * 0.35, base_z + clampf(p3.z * 0.22, -0.7, 0.8) + bz)
				camera.position = camera.position.lerp(target_cam, clampf(delta * 5.0, 0.0, 1.0)) if delta > 0.0 else target_cam
				camera.look_at(Vector3(focus_x + p3.x * 0.26, look_y, p3.z * 0.18 - 0.25), Vector3.UP)

	if is_instance_valid(_follower_2d) and is_instance_valid(follower_billboard):
		var lead_m := GameState.get_first_non_egg_party_member(false) if GameState != null else {}
		var has_lead := not lead_m.is_empty()
		follower_billboard.visible = has_lead and _follower_2d.visible
		if follower_billboard.visible:
			var lead_sp := str(lead_m.get("species_id", "kindlony")).to_lower()
			var lead_sh := bool(lead_m.get("is_shiny", false))
			if lead_sp != _follower_species_loaded:
				_follower_species_loaded = lead_sp
				var tex := BW2SpriteAtlas.get_species_texture(lead_sp)
				if tex != null:
					follower_billboard.set_creature_texture(tex, 1.08, false, true, lead_sp)
					if follower_billboard.sprite != null:
						ShinyVisuals.apply_to_sprite_3d(follower_billboard.sprite, lead_sp, lead_sh, false)
			var f3 := _map_2d_to_3d(_follower_2d.position)
			var elev := get_lab_elevation_y(_follower_2d.position) if room_kind == "valencius_lab" else (_get_elemental_gym_elevation_y(_follower_2d.position) if (room_kind == "trial_arena" and _is_elemental_gym) else (get_trial_arena_elevation_y(_follower_2d.position) if room_kind == "trial_arena" else 0.002))
			var hop := absf(sin(_anim_t * 6.5)) * 0.08 if (_player_2d != null and _player_2d.velocity.length() > 6.0) else 0.0
			follower_billboard.position = Vector3(f3.x, elev, f3.z)
			follower_billboard.set_vertical_hop(hop)

	if is_instance_valid(_mom_2d) and is_instance_valid(mom_billboard):
		mom_billboard.position = _map_2d_to_3d(_mom_2d.position)
		if is_instance_valid(_player_2d):
			var d := (_player_2d.position - _mom_2d.position)
			if d.length_squared() > 1.0:
				mom_billboard.set_facing_dir(d.normalized())

	if is_instance_valid(_house_partner_2d) and is_instance_valid(_house_partner_bb):
		var hp3 := _map_2d_to_3d(_house_partner_2d.position)
		var breath := sin(_anim_t * 2.2)
		var base_h: float = 0.08 if room_kind == "valencius_lab" else 0.0
		_house_partner_bb.position = Vector3(hp3.x, base_h + maxf(0.0, breath * 0.025), hp3.z)
		_house_partner_bb.scale = Vector3(1.0 + breath * 0.025, 1.0 - breath * 0.025, 1.0)

	for ec in _extra_creatures:
		var c2 := ec["node2d"] as Node2D
		var cbb := ec["billboard"] as HD2DSpriteBillboard
		if not is_instance_valid(c2) or not is_instance_valid(cbb):
			continue
		var c3 := _map_2d_to_3d(c2.position)
		var ph: float = float(ec["phase"])
		var hop := maxf(0.0, sin(_anim_t * 4.2 + ph)) * 0.08
		cbb.position = Vector3(c3.x, hop, c3.z)

	if is_instance_valid(_prof_2d) and is_instance_valid(prof_billboard):
		prof_billboard.visible = _prof_2d.visible
		if _prof_2d.visible:
			var pp3 := _map_2d_to_3d(_prof_2d.position)
			pp3.y = 0.142 if room_kind == "valencius_lab" else 0.002
			prof_billboard.position = pp3
			if is_instance_valid(_player_2d):
				var dp := (_player_2d.position - _prof_2d.position)
				if dp.length_squared() > 1.0:
					prof_billboard.set_facing_dir(dp.normalized())

	if is_instance_valid(_rival_2d) and is_instance_valid(rival_billboard):
		rival_billboard.visible = _rival_2d.visible
		if _rival_2d.visible:
			var r3 := _map_2d_to_3d(_rival_2d.position)
			if room_kind == "valencius_lab":
				r3.y = get_lab_elevation_y(_rival_2d.position)
			rival_billboard.position = r3
			var raw_rw: Variant = _rival_2d.get("is_walking")
			var is_rw: bool = (raw_rw is bool) and bool(raw_rw)
			var raw_rcustom: Variant = _rival_2d.get("use_custom_facing")
			var use_rcustom: bool = (raw_rcustom is bool) and bool(raw_rcustom)
			var r_face := Vector2.LEFT
			if is_rw or use_rcustom:
				var rcf: Variant = _rival_2d.get("current_facing")
				if rcf is Vector2 and (rcf as Vector2).length_squared() > 0.01:
					r_face = (rcf as Vector2).normalized()
			elif is_instance_valid(_player_2d):
				var dr := (_player_2d.position - _rival_2d.position)
				if dr.length_squared() > 1.0:
					r_face = dr.normalized()
			rival_billboard.update_walk(r_face, is_rw, false, delta)

	for ap in _assistant_pairs:
		var a2d := ap["node2d"] as Node2D
		var abb := ap["billboard"] as HD2DSpriteBillboard
		if not is_instance_valid(a2d) or not is_instance_valid(abb):
			continue
		var a3 := _map_2d_to_3d(a2d.position)
		var is_counter_npc: bool = room_kind == "med_bay_2f" and str(a2d.name) in ["KindleGuildClerk", "SparringRingAttendant"]
		var is_fg_tea_master: bool = room_kind == "med_bay_2f" and str(a2d.name) == "TeaMasterNPC"
		var is_dojo_master: bool = room_kind == "battle_dojo" and str(a2d.name) == "DojoMasterKenji"
		var meta_y: float = float(a2d.get_meta("hd2d_y_offset", 0.0))
		a3.y = get_lab_elevation_y(a2d.position) if room_kind == "valencius_lab" else (meta_y if meta_y > 0.001 else (0.34 if is_fg_tea_master else (0.24 if is_counter_npc else (0.18 if is_dojo_master else 0.0))))
		abb.position = a3
		var raw_w: Variant = a2d.get("is_walking")
		var is_w: bool = (raw_w is bool) and bool(raw_w)
		var cf: Variant = a2d.get("current_facing")
		var face_v: Vector2 = (cf as Vector2) if (cf is Vector2) else (a2d.get_meta("base_facing", Vector2.DOWN) as Vector2)
		if not is_w and not (a2d is OverworldTrainer) and (room_kind == "med_bay_2f" or not _extended_cam_spec.is_empty()) and is_instance_valid(_player_2d):
			var d_pl := _player_2d.position - a2d.position
			if d_pl.length() <= 54.0 and d_pl.length_squared() > 1.0:
				face_v = d_pl.normalized()
		abb.update_walk(face_v, is_w, false, delta)
		if not is_w:
			# Subtle living indoor idle breathing squash-and-stretch so shop/lounge NPCs never look frozen!
			var idle_b := sin(_anim_t * 2.1 + float(a2d.get_instance_id() % 13)) * 0.016
			abb.scale = Vector3(1.0 + idle_b * 0.65, 1.0 - idle_b, 1.0)
		else:
			abb.scale = Vector3.ONE

	# Gentle attentive idle breathing for Med-Bay Nurse & Tech-Mart Clerk behind their counters
	if is_instance_valid(nurse_billboard) and (_nurse_bow_tween == null or not _nurse_bow_tween.is_valid()):
		var nb := sin(_anim_t * 2.2) * 0.015
		nurse_billboard.scale = Vector3(1.0 + nb * 0.6, 1.0 - nb, 1.0)
	if is_instance_valid(clerk_billboard):
		var cb := sin(_anim_t * 2.4 + 1.1) * 0.015
		clerk_billboard.scale = Vector3(1.0 + cb * 0.6, 1.0 - cb, 1.0)

	if is_instance_valid(_warden_2d) and is_instance_valid(warden_billboard):
		var w3 := _map_2d_to_3d(_warden_2d.position)
		warden_billboard.position = Vector3(w3.x, _warden_dais_y if room_kind == "trial_arena" else 0.0, w3.z)
		if is_instance_valid(_player_2d):
			var dw := (_player_2d.position - _warden_2d.position)
			if dw.length_squared() > 1.0:
				warden_billboard.set_facing_dir(dw.normalized())


func register_elemental_switch_3d(switch_id: String, orb_mat: StandardMaterial3D, glow_light: OmniLight3D, accent_col: Color) -> void:
	_elemental_switch_3d[switch_id.strip_edges().to_lower()] = {
		"mat": orb_mat,
		"light": glow_light,
		"accent": accent_col,
	}


func register_elemental_barrier_3d(beam_root: Node3D) -> void:
	_elemental_barrier_3d = beam_root


func register_elemental_subgate_3d(gate_id: String, gate_root: Node3D, kind: String = "laser") -> void:
	_elemental_subgates_3d[gate_id.strip_edges().to_lower()] = {
		"node": gate_root,
		"kind": kind,
	}


func set_elemental_subgate_open(gate_id: String, is_open: bool) -> void:
	var key := gate_id.strip_edges().to_lower()
	if not _elemental_subgates_3d.has(key):
		return
	var rec: Dictionary = _elemental_subgates_3d[key] as Dictionary
	var nd := rec.get("node") as Node3D
	var k := str(rec.get("kind", "laser"))
	if not is_instance_valid(nd):
		return
	if k == "bridge":
		nd.visible = true
		nd.position.y = 0.0 if is_open else -0.56
	else:
		nd.visible = not is_open


func set_elemental_switch_lit(switch_id: String, is_lit: bool) -> void:
	var key := switch_id.strip_edges().to_lower()
	if not _elemental_switch_3d.has(key):
		return
	var rec: Dictionary = _elemental_switch_3d[key] as Dictionary
	var mat := rec.get("mat") as StandardMaterial3D
	var lgt := rec.get("light") as OmniLight3D
	var acc: Color = rec.get("accent", Color("#F4B236")) as Color
	if is_instance_valid(mat):
		mat.albedo_color = Color("#74FA9E") if is_lit else acc.darkened(0.45)
		mat.emission = Color("#64F898") if is_lit else acc
		mat.emission_energy_multiplier = 0.85 if is_lit else 0.26
	if is_instance_valid(lgt):
		lgt.light_color = Color("#74FA9E") if is_lit else acc
		lgt.light_energy = 1.25 if is_lit else 0.36


func set_elemental_barrier_open(is_open: bool) -> void:
	if is_instance_valid(_elemental_barrier_3d):
		_elemental_barrier_3d.visible = not is_open


func _get_elemental_gym_elevation_y(pos_2d: Vector2) -> float:
	## Smoothly lifts player/follower up the Zone 3 Sanctum staircase onto the Warden's elevated terrace!
	if pos_2d.y <= -156.0:
		return _warden_dais_y
	if pos_2d.y < -126.0:
		var t := clampf((-126.0 - pos_2d.y) / 30.0, 0.0, 1.0)
		return t * _warden_dais_y
	return 0.0



# ==============================================================================
# Classic Pokémon-Style HD-2D Amber-Core Med-Bay & Furnished Residence Dioramas
# ==============================================================================

func play_medbay_heal_lights(explicit_party_count: int = -1, orb_tiers: Array[String] = []) -> void:
	## Places exact party Capture Orbs (0.06s stagger) into the 6-slot HealingTray & pulses
	## warm golden-green TWICE in sync with BOTH vital-sign monitors behind the counter!
	_medbay_heal_seq_t = 0.0
	if is_instance_valid(medbay_healing_tray):
		medbay_healing_tray.play_heal_sequence(explicit_party_count, orb_tiers)


func play_nurse_bow() -> void:
	## Quick friendly Med-Bay Nurse bow (~0.26s) right as healing completes and control returns!
	nurse_bow_count += 1
	if not is_instance_valid(nurse_billboard) or not is_inside_tree():
		return
	if is_instance_valid(_nurse_bow_tween):
		_nurse_bow_tween.kill()
	nurse_billboard.position.y = _nurse_base_y
	nurse_billboard.scale = Vector3.ONE
	_nurse_bow_tween = create_tween()
	_nurse_bow_tween.set_parallel(true)
	_nurse_bow_tween.tween_property(nurse_billboard, "position:y", _nurse_base_y - 0.075, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_nurse_bow_tween.tween_property(nurse_billboard, "scale", Vector3(1.04, 0.90, 1.0), 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_nurse_bow_tween.chain().set_parallel(true)
	_nurse_bow_tween.tween_property(nurse_billboard, "position:y", _nurse_base_y, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_nurse_bow_tween.tween_property(nurse_billboard, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func get_medbay_wall_monitor_mat() -> StandardMaterial3D:
	return _medbay_wall_monitor_mat


func _update_medbay_heal_machine(delta: float) -> void:
	if is_instance_valid(_amberbox_pc_mat):
		_amberbox_pc_mat.emission_energy_multiplier = 0.72 + 0.14 * sin(_anim_t * 2.4)
	if is_instance_valid(medbay_healing_tray):
		if _medbay_heal_seq_t >= 0.0:
			_medbay_heal_seq_t += delta
			if _medbay_heal_seq_t >= HealingTray.HEAL_SEQ_DURATION:
				_medbay_heal_seq_t = -1.0
		return
	if _medbay_heal_mats.is_empty():
		return
	var party_cnt := clampi(GameState.party.size() if GameState != null else 1, 1, 6)
	if _medbay_heal_seq_t >= 0.0:
		_medbay_heal_seq_t += delta
		for i in range(_medbay_heal_mats.size()):
			var m := _medbay_heal_mats[i]
			var slot_t := float(i) * 0.16
			var lit := (_medbay_heal_seq_t >= slot_t) and (i < party_cnt or _medbay_heal_seq_t >= 1.15)
			if _medbay_heal_seq_t >= 1.15 and _medbay_heal_seq_t <= 2.05:
				var pulse := 0.55 + 0.45 * sin((_medbay_heal_seq_t - 1.15) * 18.0)
				m.emission = Color(1.0, 0.84, 0.32).lerp(Color(0.28, 0.96, 0.90), pulse)
				m.emission_energy_multiplier = 1.65 + pulse * 0.95
			elif lit:
				m.emission = Color(1.0, 0.62, 0.14)
				m.emission_energy_multiplier = 1.05
			else:
				m.emission = Color(0.26, 0.30, 0.36)
				m.emission_energy_multiplier = 0.22
		if is_instance_valid(_medbay_heal_light):
			_medbay_heal_light.light_energy = 1.65 + 0.45 * sin(_medbay_heal_seq_t * 14.0)
		if _medbay_heal_seq_t >= 2.25:
			_medbay_heal_seq_t = -1.0
	else:
		for i in range(_medbay_heal_mats.size()):
			var m := _medbay_heal_mats[i]
			var idle_p := 0.55 + 0.45 * sin(_anim_t * 2.2 + float(i) * 0.65)
			m.emission = Color(0.96, 0.66, 0.22) if (i < party_cnt) else Color(0.22, 0.68, 0.74)
			m.emission_energy_multiplier = (0.72 + idle_p * 0.38) if (i < party_cnt) else 0.28
		if is_instance_valid(_medbay_heal_light):
			_medbay_heal_light.light_energy = 0.85


# Timber, paint and trim follow local building materials even in the service chains.
func _district_finish(base: Color, wall: bool = false) -> Color:
	var tint := base
	match _residence_id.get_slice("_", 0):
		"frosthearth", "tideglass":
			tint = Color("#83b2c8") if wall else Color("#b2b4b8")
		"bogstilt", "cycad", "fernhollow":
			tint = Color("#80b78c") if wall else Color("#bcab80")
		"sparkcrag", "amberlink", "fusion", "splice":
			tint = Color("#7ba1b5") if wall else Color("#a8afbe")
		"ashcradle", "ochrebasin":
			tint = Color("#d59165") if wall else Color("#d19b79")
		"rimwatch", "drakeperch", "citadel", "worldhearth":
			tint = Color("#a689af") if wall else Color("#b3907b")
	return base.lerp(tint, 0.70 if wall else 0.55)


func _fixture(section: String, shift: Vector2) -> Node3D:
	var group := Node3D.new()
	group.name = section
	group.position = Vector3(shift.x, 0, shift.y) * PX_TO_M
	add_child(group)
	return group


func _build_med_bay_diorama() -> void:
	var plan := ServicePlan.clinic(_residence_id)
	_build_bay(plan.divider, plan.dye, plan.focus, plan.display)
	var reception := _fixture("Reception", plan.shift)
	var waiting := _fixture("Waiting", plan.bench - Vector2(76,22))
	## Cozy Pokémon Center × Paleo-Tech HD-2D Amber-Core Med-Bay 1F:
	##  - Warm sandstone & cedar floor with circular Amber-Core / Poké-Ball rug leading from entrance to counter
	##  - North-Center: Curved beveled horseshoe reception desk with recessed glowing amber-coral cross/crest,
	##    Med-Bay Nurse centered behind it, reusable HealingTray.tscn (6 two-tone Capture Orbs + sparkles) to her left
	##  - Left Wing: Classic Gen 5 BW2 Compact Tech-Mart Counter (blue-and-amber awning, stocked item shelves)
	##  - Right Wing: Beveled AmberBox PC Terminal (animated pixel screen) + Cozy Waiting Nook (cushioned bench,
	##    coffee table, potted ferns & Resting Scout NPC)
	##  - Back-Left Corner: Warm-lit 2F Lounge Lift with "2F LOUNGE & GUILD" plaque
	##  - Wainscoted walls, Kindle Isles Map poster, ceiling rafters & 3 warm OmniLight3D ceiling pendants!
	var floor_tile := HD2DEnvironment.make_pixel_mat("res://assets/interiors/medbay_soft_wood_floor.png", _district_finish(Color(0.92, 0.86, 0.78)), Vector3(4.5, 3.2, 1.0), 0.88, true)
	var floor_trim := HD2DEnvironment.make_interior_wood_mat(Color(0.54, 0.36, 0.20), Vector3(4.0, 2.0, 1.0))
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(_district_finish(Color(0.79, 0.72, 0.60), true))
	var wainscot_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.50, 0.33, 0.19), Vector3(4.2, 1.2, 1.0))
	var cedar_dark := HD2DEnvironment.make_walnut_cabinet_mat(Color(0.76, 0.68, 0.60), Vector3(1.8, 1.4, 1.0))
	var coral_red := HD2DEnvironment.make_velvet_mat(false, Vector3(2.0, 1.0, 1.0))
	coral_red.albedo_color = plan.dye
	var cushion_red := HD2DEnvironment.make_velvet_mat(false, Vector3(2.0, 2.0, 1.0))
	var mart_blue := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#25629E"), Vector3(2.0, 1.0, 1.0), 0.80, false)
	var amber_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#DFA236"), Vector3(2.0, 1.0, 1.0), 0.65, false)
	var brass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.66, 0.32), Vector3(2.0, 2.0, 1.0), 0.42, true)
	brass_mat.metallic = 0.36
	var stone_counter := HD2DEnvironment.make_medbay_counter_mat(Vector3(1.0, 1.0, 1.0))
	var obsidian_recess := StandardMaterial3D.new()
	obsidian_recess.albedo_color = Color("#181A22")
	obsidian_recess.roughness = 0.58
	var cross_emissive := HD2DEnvironment.make_emissive_mat(Color("#F0764E"), 1.25)
	var window_sun := StandardMaterial3D.new()
	var sunset_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/medbay_sunset_window.png")
	window_sun.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if sunset_tex != null:
		window_sun.albedo_texture = sunset_tex
		# Keep below 1.0 so ACES tonemapping preserves the rich golden-hour sunset gradient without whiteout!
		window_sun.albedo_color = Color(0.96, 0.91, 0.85)
	else:
		window_sun.albedo_color = Color("#E89B4C")
	window_sun.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var pendant_glow := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.84, 0.48), 1.30)

	_finish_wing(plan,4.46,3.04,cedar_dark,brass_mat)
	# 1. Floor, Circular Amber-Core Rug Inlay & Entrance Welcome Mat
	HD2DEnvironment.add_box(self, Vector3(9.4, 0.24, 6.8), Vector3(0.0, -0.12, 0.0), floor_tile)
	HD2DEnvironment.add_box(self, Vector3(9.5, 0.04, 0.22), Vector3(0.0, 0.02, -3.15), floor_trim, false)

	# Crisp Woven Pokéball Medallion Floor Rug right in center of Med-Bay!
	if not TownCraft.PLACES.has(_residence_id):
		HD2DFurnitureKit.make_hd2d_flat_rug(self, "rug_pokeball_woven.png", Vector3(0.0, 0.022, 0.86), Vector2(2.03, 2.03), "MedBayCenterPokeballRug")

	var mat_mi := MeshInstance3D.new()
	var mat_qm := QuadMesh.new()
	mat_qm.size = Vector2(1.56, 0.84)
	mat_mi.mesh = mat_qm
	mat_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mat_mi.position = Vector3(0.0, 0.024, 2.74)
	mat_mi.material_override = _make_woven_welcome_mat()
	mat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mat_mi)

	# 2. Warm Wainscoted Walls, Ceiling Rafters, Framed Posters & Hanging Brass Pendants
	HD2DEnvironment.add_box(self, Vector3(9.6, 3.6, 0.28), Vector3(0.0, 1.80, -3.26), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.6, 6.9), Vector3(-4.68, 1.80, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.6, 6.9), Vector3(4.68, 1.80, 0.0), wall_cream)
	# Oak wainscoting + cedar chair rail around all 3 walls
	HD2DEnvironment.add_box(self, Vector3(9.4, 0.96, 0.32), Vector3(0.0, 0.48, -3.20), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(9.45, 0.07, 0.36), Vector3(0.0, 0.99, -3.18), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.96, 6.7), Vector3(-4.62, 0.48, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(0.38, 0.07, 6.7), Vector3(-4.60, 0.99, 0.0), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.96, 6.7), Vector3(4.62, 0.48, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(0.38, 0.07, 6.7), Vector3(4.60, 0.99, 0.0), cedar_dark)
	# Recessed upper timber crown & overhead ceiling rafters + vertical dark-oak wall pilasters for warm shadow relief!
	HD2DEnvironment.add_box(self, Vector3(9.5, 0.16, 0.36), Vector3(0.0, 3.52, -3.18), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(9.4, 0.14, 0.33), Vector3(0.0, 2.94, -3.18), coral_red)
	for pil_x in [-4.48, -2.92, 2.92, 4.48]:
		HD2DEnvironment.add_box(self, Vector3(0.16, 3.48, 0.20), Vector3(pil_x, 1.74, -3.14), cedar_dark)
	# Warm glowing brass floor-guide studs cleanly flanking the welcome mat & counter approach (zero rug overlap!)
	for gz in [2.26, -0.78]:
		HD2DEnvironment.add_box(self, Vector3(0.20, 0.022, 0.10), Vector3(-0.92, 0.014, gz), brass_mat, false)
		HD2DEnvironment.add_box(self, Vector3(0.20, 0.022, 0.10), Vector3(0.92, 0.014, gz), brass_mat, false)
	# Ornate Hand-Crafted HD-2D Pendulum Wall Clock mounted cleanly on the east wall above the bookcase!
	HD2DFurnitureKit.make_hd2d_wall_prop(self, "wall_clock_pendulum.png", Vector3(4.46, 2.16, -0.25), 0.68, -90.0, "MedBayWallClockHD2D")
	HD2DEnvironment.add_box(self, Vector3(9.5, 0.20, 0.22), Vector3(0.0, 3.62, -2.55), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(9.5, 0.20, 0.22), Vector3(0.0, 3.68, 0.35), cedar_dark)
	for rx in [-4.12, 4.12]:
		HD2DEnvironment.add_box(self, Vector3(0.20, 0.22, 6.8), Vector3(rx, 3.60, 0.0), cedar_dark)

	# 3 Hanging Brass Ceiling Pendant Lanterns (tucked high on the cross-beam so wall sign & lift plaque read 100% clearly!)
	var pendant_xs: Array[float] = [-2.40, 0.0, 2.40]
	for px in pendant_xs:
		var stem := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.024
		scyl.bottom_radius = 0.024
		scyl.height = 0.24
		scyl.radial_segments = 8
		stem.mesh = scyl
		stem.position = Vector3(px, 3.64, 0.42)
		stem.material_override = brass_mat
		add_child(stem)
		var shade := MeshInstance3D.new()
		var shc := CylinderMesh.new()
		shc.top_radius = 0.09
		shc.bottom_radius = 0.23
		shc.height = 0.13
		shc.radial_segments = 12
		shade.mesh = shc
		shade.position = Vector3(px, 3.49, 0.42)
		shade.material_override = brass_mat
		add_child(shade)
		var bulb := MeshInstance3D.new()
		var bsm := SphereMesh.new()
		bsm.radius = 0.090
		bsm.height = 0.16
		bsm.radial_segments = 10
		bsm.rings = 6
		bulb.mesh = bsm
		bulb.position = Vector3(px, 3.41, 0.42)
		bulb.material_override = pendant_glow
		add_child(bulb)
		HD2DEnvironment.add_omni_glow(self, Vector3(px, 2.78, 0.20), Color(1.0, 0.87, 0.62), 0.72, 5.8)

	# Warm Golden-Hour Sunset Window on Far Right North Wall (#D87A42 -> #F4A854 -> #FFD47E + soft angled light shaft!)
	HD2DEnvironment.add_box(self, Vector3(1.18, 1.20, 0.12), Vector3(3.55, 2.02, -3.08), cedar_dark)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.98, 1.00), Vector3(3.55, 2.02, -3.015), window_sun)
	HD2DEnvironment.add_box(self, Vector3(0.06, 1.00, 0.06), Vector3(3.55, 2.02, -2.995), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.98, 0.06, 0.06), Vector3(3.55, 2.02, -2.995), cedar_dark)
	HD2DEnvironment.add_omni_glow(self, Vector3(3.40, 1.98, -2.42), Color("#FFBE68"), 0.46, 3.8)
	add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(3.02, 1.82, -1.96), 1.18, 3.45, Vector3(26.0, -20.0, 22.0), Color("#FFD27A"), 0.16))

	if not TownCraft.PLACES.has(_residence_id):
		# Framed Med-Bay Care Poster (left-center north wall) + Framed Kindle Isles Map Poster (right-center north wall)
		var poster_p := "res://assets/interiors/posters/poster_medbay_care.png"
		if not _poster_path_override.is_empty():
			poster_p = _poster_path_override
		HD2DEnvironment.add_box(self, Vector3(1.14, 0.86, 0.08), Vector3(-2.12, 1.94, -3.08), cedar_dark)
		HD2DEnvironment.add_quad_screen(self, Vector2(0.98, 0.72), Vector3(-2.12, 1.94, -3.03), HD2DEnvironment.make_framed_poster_mat(poster_p))

		HD2DEnvironment.add_box(self, Vector3(1.18, 0.86, 0.08), Vector3(2.12, 1.94, -3.08), cedar_dark)
		HD2DEnvironment.add_quad_screen(self, Vector2(1.02, 0.72), Vector3(2.12, 1.94, -3.03), _make_kindle_isles_map_poster_mat())

		# Center North Wall Baked Pixel-Art Healing Crest / Capture-Orb Cross Emblem Plaque (ZERO floating Label3D, ZERO seam!)
		HD2DEnvironment.add_box(self, Vector3(2.40, 0.82, 0.10), Vector3(0.0, 2.04, -3.08), cedar_dark)
		var wall_crest_mat := StandardMaterial3D.new()
		var wall_crest_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/medbay_wall_crest_plaque.png")
		if wall_crest_tex != null:
			wall_crest_mat.albedo_texture = wall_crest_tex
		else:
			wall_crest_mat.albedo_color = Color("#A8342C")
		wall_crest_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		wall_crest_mat.roughness = 0.72
		HD2DEnvironment.add_quad_screen(self, Vector2(2.28, 0.76), Vector3(0.0, 2.04, -3.02), wall_crest_mat)

	# 3. NORTH-CENTER CURVED BEVELED RECEPTION COUNTER + RECESSED GLOWING AMBER-CORAL CROSS
	# Built as a smooth curved 5-segment horseshoe arc with rounded cylinder drums & beveled cedar lip (zero blocky intersecting slabs!)
	var arc_center := Vector3(0.0, 0.0, -2.02)
	var arc_radius: float = 1.24
	var curve: float = plan.curve
	var seg_angles: Array[float] = [-64.0, -32.0, 0.0, 32.0, 64.0]
	for ang_deg in seg_angles:
		var rad := deg_to_rad(ang_deg)
		var seg_root := Node3D.new()
		seg_root.position = Vector3(arc_center.x + sin(rad) * arc_radius, 0.0, arc_center.z + arc_radius*(1.-curve+curve*cos(rad)))
		seg_root.rotation.y = atan2(sin(rad)*curve,cos(rad))
		reception.add_child(seg_root)
		# Dark cedar recessed toe-kick
		HD2DEnvironment.add_box(seg_root, Vector3(0.76, 0.14, 0.42), Vector3(0.0, 0.07, -0.02), cedar_dark)
		# Warm sandstone front curved body
		HD2DEnvironment.add_box(seg_root, Vector3(0.78, 0.68, 0.48), Vector3(0.0, 0.48, 0.0), stone_counter)
		# Warm coral-amber accent inlay trim strip
		HD2DEnvironment.add_box(seg_root, Vector3(0.80, 0.10, 0.50), Vector3(0.0, 0.72, 0.01), coral_red)
		# Beveled dark cedar counter top overhang + brass edge bead
		HD2DEnvironment.add_box(seg_root, Vector3(0.84, 0.09, 0.60), Vector3(0.0, 0.86, 0.02), cedar_dark)
		HD2DEnvironment.add_box(seg_root, Vector3(0.85, 0.03, 0.61), Vector3(0.0, 0.81, 0.02), brass_mat)
	# Rounded cylindrical corner drums along the curve seams for seamless non-blocky curvature!
	for seam_deg in [-79.0, -48.0, -16.0, 16.0, 48.0, 79.0]:
		var srad := deg_to_rad(seam_deg)
		var sx := arc_center.x + sin(srad) * arc_radius
		var sz := arc_center.z + arc_radius*(1.-curve+curve*cos(srad))
		var drum := MeshInstance3D.new()
		var dcyl := CylinderMesh.new()
		dcyl.top_radius = 0.25
		dcyl.bottom_radius = 0.25
		dcyl.height = 0.82
		dcyl.radial_segments = 14
		drum.mesh = dcyl
		drum.position = Vector3(sx, 0.41, sz)
		drum.material_override = stone_counter
		drum.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		reception.add_child(drum)
		var cap := MeshInstance3D.new()
		var ccyl := CylinderMesh.new()
		ccyl.top_radius = 0.305
		ccyl.bottom_radius = 0.305
		ccyl.height = 0.09
		ccyl.radial_segments = 14
		cap.mesh = ccyl
		cap.position = Vector3(sx, 0.86, sz)
		cap.material_override = cedar_dark
		reception.add_child(cap)
	# Recessed glowing Amber-Coral Cross/Crest Emblem centered on the front face of the curved desk!
	var crest_z := arc_center.z + arc_radius + 0.245
	HD2DEnvironment.add_box(reception, Vector3(0.54, 0.48, 0.05), Vector3(0.0, 0.44, crest_z), brass_mat)
	HD2DEnvironment.add_box(reception, Vector3(0.46, 0.40, 0.055), Vector3(0.0, 0.44, crest_z + 0.01), obsidian_recess)
	HD2DEnvironment.add_box(reception, Vector3(0.11, 0.30, 0.06), Vector3(0.0, 0.44, crest_z + 0.02), cross_emissive, false)
	HD2DEnvironment.add_box(reception, Vector3(0.30, 0.11, 0.06), Vector3(0.0, 0.44, crest_z + 0.02), cross_emissive, false)
	HD2DEnvironment.add_omni_glow(reception, Vector3(0.0, 0.48, crest_z + 0.30), Color("#F0764E"), 0.42, 2.2)

	# 3b. REUSABLE 6-SLOT HEALING TRAY (HealingTray.tscn) — starts EMPTY at idle until player heals!
	var tray_ps := ResourceLoader.load("res://scenes/props/HealingTray.tscn") as PackedScene
	if tray_ps != null:
		medbay_healing_tray = tray_ps.instantiate() as HealingTray
	else:
		medbay_healing_tray = HealingTray.new()
	medbay_healing_tray.name = "MedBayHealingTray"
	medbay_healing_tray.position = Vector3(-1.56, 0.0, -2.14)
	medbay_healing_tray.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	reception.add_child(medbay_healing_tray)
	medbay_healing_tray.clear_tray()
	# Mirror orb shell nodes into _medbay_heal_slots so existing QA hooks inspect real colored orb nodes
	_medbay_heal_slots.clear()
	_medbay_heal_mats.clear()
	for orb_root in medbay_healing_tray.get_orb_nodes():
		var sh := orb_root.get_node_or_null("OrbShell") as MeshInstance3D
		if sh != null:
			_medbay_heal_slots.append(sh)

	# Second Diagnostic Vital Screen on the North Wall directly behind the Med-Bay Nurse (synced with HealingTray!)
	HD2DEnvironment.add_box(self, Vector3(1.12, 0.62, 0.10), Vector3(0.86, 1.24, -2.58), cedar_dark)
	_medbay_wall_monitor_mat = HealingTray._make_vital_monitor_mat()
	HD2DEnvironment.add_quad_screen(self, Vector2(0.96, 0.46), Vector3(0.86, 1.24, -2.52), _medbay_wall_monitor_mat)
	medbay_healing_tray.bind_secondary_vital_monitor(_medbay_wall_monitor_mat)

	# 4. LEFT WING — MOVE RELEARNER & NAME RATER SPECIALIST DESK (Replaces redundant Tech-Mart counter!)
	var side_desk := _fixture("TutorWing", Vector2.ZERO)
	side_desk.scale.x = plan.side
	var spec_p := _map_2d_to_3d(Vector2(-absf(plan.tutor.x),plan.tutor.y))
	var emerald_trim := HD2DEnvironment.make_velvet_mat(true, Vector3(1.5, 1.5, 1.0))
	var parchment_mat := StandardMaterial3D.new()
	parchment_mat.albedo_color = Color("#F5EAD0")
	parchment_mat.roughness = 0.85
	var lamp_glow := HD2DEnvironment.make_emissive_mat(Color("#4EE8A8"), 1.35)
	# Carved walnut & sandstone scholar desk facing +X (completely open overhead so the 2F Stairs shine clearly!)
	HD2DEnvironment.add_box(side_desk, Vector3(0.62, 0.14, 1.66), Vector3(spec_p.x, 0.07, spec_p.z), cedar_dark)
	HD2DEnvironment.add_box(side_desk, Vector3(0.68, 0.72, 1.72), Vector3(spec_p.x, 0.48, spec_p.z), stone_counter)
	HD2DEnvironment.add_box(side_desk, Vector3(0.70, 0.14, 1.74), Vector3(spec_p.x, 0.65, spec_p.z), emerald_trim)
	HD2DEnvironment.add_box(side_desk, Vector3(0.71, 0.045, 1.75), Vector3(spec_p.x, 0.56, spec_p.z), brass_mat)
	HD2DEnvironment.add_box(side_desk, Vector3(0.78, 0.09, 1.82), Vector3(spec_p.x, 0.89, spec_p.z), cedar_dark)
	# Open Amber Move-Codex Ledger & Brass Feather-Quill Inkwell on counter
	HD2DEnvironment.add_box(side_desk, Vector3(0.32, 0.04, 0.42), Vector3(spec_p.x + 0.04, 0.955, spec_p.z + 0.16), emerald_trim)
	HD2DEnvironment.add_box(side_desk, Vector3(0.28, 0.024, 0.38), Vector3(spec_p.x + 0.04, 0.985, spec_p.z + 0.16), parchment_mat, false)
	# Vintage Brass & Emerald Glass Banker's Lamp on north end of specialist desk
	var bl_stem := MeshInstance3D.new()
	var bl_c := CylinderMesh.new()
	bl_c.top_radius = 0.022
	bl_c.bottom_radius = 0.068
	bl_c.height = 0.26
	bl_c.radial_segments = 10
	bl_stem.mesh = bl_c
	bl_stem.position = Vector3(spec_p.x + 0.02, 1.06, spec_p.z - 0.54)
	bl_stem.material_override = brass_mat
	side_desk.add_child(bl_stem)
	HD2DEnvironment.add_box(side_desk, Vector3(0.16, 0.09, 0.24), Vector3(spec_p.x + 0.04, 1.20, spec_p.z - 0.54), lamp_glow, false)
	# Sculpted 3D Move-Tutor Tome Bookshelf along West Wall behind Specialist Maren!
	HD2DFurnitureKit.build_bookshelf_3d(side_desk, Vector3(-4.24, 0.0, spec_p.z), 1.48, 1.62, 0.54, wainscot_oak, cedar_dark, 0, 90.0)
	# Warm cozy reading light illuminating Maren's Move Codex & bookshelf
	HD2DEnvironment.add_omni_glow(side_desk, Vector3(spec_p.x - 0.36, 1.54, spec_p.z + 0.05), Color(0.82, 1.0, 0.88), 0.78, 3.4)

	# 5. RIGHT WING — SCULPTED HD-2D WALL-MOUNTED POKÉMON PC (flush against North Wall beside Nurse!) + COZY WAITING NOOK
	_amberbox_pc_mat = _make_amberbox_pc_screen_mat()
	HD2DFurnitureKit.build_wall_pc_terminal(self, Vector3(2.56, 0.0, -2.56), 0.0, _amberbox_pc_mat)

	# Cozy Waiting Nook on Right Wing (Ornate Woven Tapestry Rug + HD-2D Velvet Waiting Couch + Carved Walnut Coffee Table with Teapot!)
	HD2DFurnitureKit.make_hd2d_flat_rug(waiting, "rug_tapestry_ornate.png", Vector3(2.375, 0.020, 0.98), Vector2(1.94, 1.68), "MedBayLoungeTapestryRug")
	HD2DFurnitureKit.build_lounge_bench(waiting, Vector3(2.375, 0.0, 0.6875), 1.32, 0.52, 0.0, cedar_dark, cushion_red)
	HD2DFurnitureKit.build_coffee_table(waiting, Vector3(2.375, 0.0, 1.48), Vector2(1.02, 0.54), 0.36, floor_trim, cedar_dark)

	# Sculpted 3D Care Bookshelf along the East Wall beside Waiting Nook
	HD2DFurnitureKit.build_bookshelf_3d(self, Vector3(4.24*plan.side, 0.0, -0.25), 1.08, 1.56, 0.54, wainscot_oak, cedar_dark, 0, -90.0*plan.side)

	# Infinite Fusion-Style Med-Bay Town Quest Board mounted cleanly on the East Wall beside AmberBox PC!
	var qb_mat := StandardMaterial3D.new()
	var qb_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/medbay_quest_board.png")
	if qb_tex != null:
		qb_mat.albedo_texture = qb_tex
	qb_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	qb_mat.alpha_scissor_threshold = 0.5
	qb_mat.roughness = 0.86
	var qb_vis := HD2DEnvironment.add_quad_screen(self, Vector2(0.96, 0.96), Vector3(4.36, 1.48, -1.38), qb_mat, Vector3(0.0, -90.0, 0.0))
	qb_vis.name = "MedBayTownQuestBoardVisual"

	# 6. BACK-LEFT CORNER — UNMISTAKABLE ILLUMINATED 2F LOUNGE STAIRCASE (Glowing Steps + "2F ▲" Sign + Floor Runner!)
	var stair_p := Vector3(-3.48, 0.0, -2.28)
	var stair_glow_gold := HD2DEnvironment.make_emissive_mat(Color("#FFD45C"), 1.38)
	var stair_carpet := HD2DEnvironment.make_velvet_mat(false, Vector3(1.4, 2.6, 1.0))
	var upper_portal_glow := HD2DEnvironment.make_emissive_mat(Color("#FFD278"), 0.72)
	# Grand carved archway frame recessed into the north wall
	HD2DEnvironment.add_box(self, Vector3(1.62, 2.52, 0.42), Vector3(stair_p.x, 1.26, stair_p.z - 0.36), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.18, 2.50, 0.56), Vector3(stair_p.x - 0.72, 1.25, stair_p.z - 0.28), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.18, 2.50, 0.56), Vector3(stair_p.x + 0.72, 1.25, stair_p.z - 0.28), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(1.74, 0.28, 0.62), Vector3(stair_p.x, 2.48, stair_p.z - 0.26), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(1.64, 0.10, 0.66), Vector3(stair_p.x, 2.34, stair_p.z - 0.24), brass_mat)
	# Warm glowing upper-floor landing portal backing just in front of archway frame so warm 2F lantern light spills down!
	HD2DEnvironment.add_box(self, Vector3(1.22, 1.18, 0.05), Vector3(stair_p.x, 1.72, stair_p.z - 0.13), upper_portal_glow, false)
	# 6 Visible Sculpted Ascending Oak-and-Carpet Steps with Glowing Amber Edge Risers!
	for step_i in range(6):
		var sh := 0.14 + float(step_i) * 0.19
		var sz := stair_p.z + 0.42 - float(step_i) * 0.14
		HD2DEnvironment.add_box(self, Vector3(1.24, sh, 0.16), Vector3(stair_p.x, sh * 0.5, sz), wainscot_oak)
		HD2DEnvironment.add_box(self, Vector3(0.88, 0.025, 0.15), Vector3(stair_p.x, sh + 0.012, sz), stair_carpet, false)
		HD2DEnvironment.add_box(self, Vector3(1.26, 0.028, 0.026), Vector3(stair_p.x, sh + 0.015, sz + 0.075), stair_glow_gold, false)
	# Twin Flanking Brass Handrail Bannisters + Glowing Amber Newel Lantern Posts at the bottom of the stairs!
	for side_x: float in [-0.66, 0.66]:
		HD2DEnvironment.add_box(self, Vector3(0.11, 0.78, 0.11), Vector3(stair_p.x + side_x, 0.39, stair_p.z + 0.54), cedar_dark)
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.08, 0.14), Vector3(stair_p.x + side_x, 0.80, stair_p.z + 0.54), brass_mat)
		HD2DEnvironment.add_box(self, Vector3(0.11, 0.14, 0.11), Vector3(stair_p.x + side_x, 0.90, stair_p.z + 0.54), stair_glow_gold, false)
		# Sloped brass handrail rising into the archway
		var rail := HD2DEnvironment.add_box(self, Vector3(0.065, 0.065, 1.05), Vector3(stair_p.x + side_x, 1.06, stair_p.z + 0.12), brass_mat)
		rail.rotation_degrees.x = 34.0
	# Bold Crimson-and-Gold Welcome Carpet Runner + Glowing Golden Up-Arrow Chevrons leading right up to the 2F Stairs!
	HD2DEnvironment.add_box(self, Vector3(1.36, 0.018, 1.24), Vector3(stair_p.x, 0.009, stair_p.z + 1.08), brass_mat, false)
	HD2DEnvironment.add_box(self, Vector3(1.16, 0.024, 1.08), Vector3(stair_p.x, 0.012, stair_p.z + 1.08), stair_carpet, false)
	for ci in range(2):
		var cz_a := stair_p.z + 0.82 + float(ci) * 0.44
		HD2DEnvironment.add_box(self, Vector3(0.26, 0.032, 0.065), Vector3(stair_p.x - 0.10, 0.016, cz_a), stair_glow_gold, false, Vector3(0.0, 35.0, 0.0))
		HD2DEnvironment.add_box(self, Vector3(0.26, 0.032, 0.065), Vector3(stair_p.x + 0.10, 0.016, cz_a), stair_glow_gold, false, Vector3(0.0, -35.0, 0.0))
	# Bright inviting beacon glow drawing the eye immediately to the 2F Stairs!
	HD2DEnvironment.add_omni_glow(self, Vector3(stair_p.x, 1.72, stair_p.z + 0.45), Color(1.0, 0.82, 0.36), 1.35, 4.2)
	# Crisp Self-Illuminated Pixel-Art "▲ 2F" Header Signboard mounted cleanly on the staircase pediment!
	var sign_2f_mat := _make_2f_stairs_sign_mat()
	HD2DEnvironment.add_quad_screen(self, Vector2(1.26, 0.46), Vector3(stair_p.x, 2.50, stair_p.z + 0.065), sign_2f_mat)

	# 7. Hand-Crafted HD-2D Potted Prehistoric Cycad Ferns & Celadon Monsteras + Warm Wall Sconces
	var pot_positions: Array[Vector3] = [
		Vector3(-2.45, 0.0, -2.52),
		Vector3(4.02, 0.0, -2.55),
		Vector3(-4.02, 0.0, 2.32),
		Vector3(4.02, 0.0, 2.32),
	]
	for pi in range(pot_positions.size()):
		HD2DFurnitureKit.build_potted_plant(self, pot_positions[pi], pi % 2, 1.04)

	var sconce_glow := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.80, 0.40), 1.05)
	for sx in [-4.48, 4.48]:
		for sz in [-1.25, 1.35]:
			HD2DEnvironment.add_box(self, Vector3(0.14, 0.24, 0.16), Vector3(sx, 1.72, sz), sconce_glow, false)
			HD2DEnvironment.add_box(self, Vector3(0.18, 0.08, 0.22), Vector3(sx, 1.58, sz), brass_mat)


static func _make_2f_stairs_sign_mat() -> StandardMaterial3D:
	## Crisp 56x20 nearest-neighbor illuminated golden "▲ 2F" stairwell sign so 2F Lounge pops instantly!
	var w := 56
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg := Color("#161C2C")
	var bg_in := Color("#1E2840")
	var border := Color("#F4B838")
	var gold := Color("#FFE668")
	var gold_hi := Color("#FFF8C8")
	img.fill(bg)
	for y in range(h):
		for x in range(w):
			if x == 0 or x == w - 1 or y == 0 or y == h - 1:
				img.set_pixel(x, y, Color("#3A2A14"))
			elif x == 1 or x == w - 2 or y == 1 or y == h - 2:
				img.set_pixel(x, y, border)
			elif x > 2 and x < w - 3 and y > 2 and y < h - 3:
				img.set_pixel(x, y, bg_in)
	# Draw bold pixel Up-Arrow (▲) on left (x=7..17, y=5..14)
	for row in range(6):
		for dx in range(-row, row + 1):
			img.set_pixel(12 + dx, 5 + row, gold_hi if row < 3 else gold)
	for sy in range(11, 15):
		for sx in range(10, 15):
			img.set_pixel(sx, sy, gold)
	# Draw crisp blocky pixel "2" (x=23..33, y=5..14) & "F" (x=37..47, y=5..14)
	var glyph_2: Array[String] = [
		".#######.",
		"##.....##",
		".......##",
		"......##.",
		"...####..",
		".###.....",
		"##.......",
		"##.......",
		"#########",
		"#########",
	]
	var glyph_f: Array[String] = [
		"#########",
		"#########",
		"##.......",
		"##.......",
		"#######..",
		"#######..",
		"##.......",
		"##.......",
		"##.......",
		"##.......",
	]
	for gy in range(10):
		for gx in range(9):
			if glyph_2[gy].substr(gx, 1) == "#":
				img.set_pixel(23 + gx, 5 + gy, gold_hi if gy < 3 else gold)
			if glyph_f[gy].substr(gx, 1) == "#":
				img.set_pixel(37 + gx, 5 + gy, gold_hi if gy < 3 else gold)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture = tex
	mat.emission = Color(1.0, 0.96, 0.84)
	mat.emission_energy_multiplier = 0.78
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.55
	return mat


static func _make_techmart_stock_shelf_mat() -> StandardMaterial3D:
	## Crisp 32x32 pixel-art warm dark-stained walnut wood Tech-Mart shelves (Capture Orbs, Potions, Berry jars!)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var wood_dk := Color(0.35, 0.22, 0.13, 1.0)
	var wood_md := Color(0.56, 0.38, 0.22, 1.0)
	var back_sh := Color(0.30, 0.19, 0.12, 1.0)
	var back_grain := Color(0.34, 0.22, 0.14, 1.0)
	img.fill(back_sh)
	# Subtle vertical walnut panel grain in recess + frame + 4 horizontal wooden shelves
	for y in range(32):
		for x in range(32):
			if (x % 6 == 0) and x > 0 and x < 31:
				img.set_pixel(x, y, back_grain)
			if x == 0 or x == 31 or y == 0 or y == 31:
				img.set_pixel(x, y, wood_dk)
			elif y in [8, 16, 24]:
				img.set_pixel(x, y, wood_md)
			elif y in [9, 17, 25]:
				img.set_pixel(x, y, wood_dk)
	# Row 1 (y 2..7): Capture Orbs (crimson top + obsidian band + ivory bottom)
	for ox in [4, 10, 16, 22, 27]:
		for dx in range(-1, 2):
			img.set_pixel(clampi(ox + dx, 1, 30), 4, Color("#D94A38"))
			img.set_pixel(clampi(ox + dx, 1, 30), 5, Color("#1E2028"))
			img.set_pixel(clampi(ox + dx, 1, 30), 6, Color("#F2EDE2"))
	# Row 2 (y 10..15): Potions (purple/teal/gold spray bottles)
	var pot_cols: Array[Color] = [Color("#7E4BE8"), Color("#E86048"), Color("#38A8E8"), Color("#E8B838"), Color("#48C878")]
	for i in range(5):
		var px := 4 + i * 5
		var c := pot_cols[i]
		for dy in range(11, 16):
			for dx in range(0, 3):
				img.set_pixel(px + dx, dy, c if dy > 11 else Color("#EAE4D6"))
	# Row 3 (y 18..23): Amber Honey Jars & Berry Baskets
	for i in range(4):
		var jx := 4 + i * 7
		for dy in range(19, 24):
			for dx in range(0, 4):
				img.set_pixel(jx + dx, dy, Color("#F0A828") if (i % 2 == 0) else Color("#3AA4E8"))
		img.set_pixel(jx + 1, 18, Color("#C89B4B"))
		img.set_pixel(jx + 2, 18, Color("#C89B4B"))
	# Row 4 (y 26..30): Supply crates
	for i in range(3):
		var cx := 3 + i * 9
		for dy in range(26, 31):
			for dx in range(0, 7):
				img.set_pixel(cx + dx, dy, Color("#345C88") if (dy == 26 or dy == 30 or dx == 0 or dx == 6) else Color("#4C78A8"))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.82
	return mat


static func _make_amberbox_pc_screen_mat() -> StandardMaterial3D:
	## Crisp 32x24 pixel-art AmberBox PC grid screen (deep slate + glowing amber/cyan storage slots)
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.12, 0.18, 1.0))
	for x in range(32):
		img.set_pixel(x, 0, Color("#C89B4B"))
		img.set_pixel(x, 4, Color("#248CA8"))
	# Top header bar + 3x4 creature box slots
	for y in range(1, 4):
		for x in range(2, 18):
			if (x % 2 == 0):
				img.set_pixel(x, y, Color("#FFB84D"))
	var slot_cols: Array[Color] = [Color("#E85A3C"), Color("#38B6E8"), Color("#48C868"), Color("#F0B838")]
	for row in range(3):
		for col in range(5):
			var sx := 3 + col * 5
			var sy := 7 + row * 5
			var sc := slot_cols[(row + col) % slot_cols.size()]
			for dy in range(3):
				for dx in range(3):
					img.set_pixel(sx + dx, sy + dy, sc if ((row + col) % 3 != 2) else Color(0.14, 0.24, 0.30, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true
	mat.emission_texture = mat.albedo_texture
	mat.emission_energy_multiplier = 0.78
	mat.roughness = 0.28
	return mat


static func _make_kindle_isles_map_poster_mat() -> StandardMaterial3D:
	## Crisp 40x28 pixel-art framed Kindle Isles regional map poster (warm parchment + emerald/volcanic islands)
	var img := Image.create(40, 28, false, Image.FORMAT_RGBA8)
	var sea := Color("#2B5C78")
	var sea_sh := Color("#3E7B94")
	var land := Color("#5A8F4A")
	var peak := Color("#9E5436")
	var sand := Color("#DFC48A")
	var route := Color("#F4D268")
	img.fill(sea)
	for y in range(28):
		for x in range(40):
			if x == 0 or x == 39 or y == 0 or y == 27:
				img.set_pixel(x, y, Color("#C89B4B"))
			elif ((x + y) % 9 == 0):
				img.set_pixel(x, y, sea_sh)
	# Main Triassic Island + Caldera volcano + Northern Archipelago
	for y in range(7, 22):
		for x in range(6, 26):
			var d := Vector2(float(x) - 16.0, (float(y) - 14.5) * 1.3).length()
			if d < 9.5:
				img.set_pixel(x, y, sand if d > 8.0 else (peak if d < 3.0 else land))
	for y in range(5, 13):
		for x in range(27, 36):
			var d2 := Vector2(float(x) - 31.0, float(y) - 9.0).length()
			if d2 < 4.2:
				img.set_pixel(x, y, sand if d2 > 3.2 else land)
	# Glowing golden route line connecting Basalt Haven -> Route 1 -> Sparkcrag -> Archipelago
	for pt in [Vector2i(11,18), Vector2i(13,16), Vector2i(15,15), Vector2i(18,13), Vector2i(21,12), Vector2i(25,11), Vector2i(29,9)]:
		img.set_pixel(pt.x, pt.y, route)
		img.set_pixel(pt.x + 1, pt.y, route)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.85
	return mat


func _make_medbay_floor_medallion() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ring_dark := Color(0.28, 0.24, 0.22, 0.92)
	var top_red := Color(0.76, 0.26, 0.22, 0.86)
	var bot_cream := Color(0.92, 0.88, 0.78, 0.86)
	var gold := Color(0.88, 0.70, 0.30, 0.94)
	for y in range(64):
		for x in range(64):
			var dx := float(x) - 31.5
			var dy := float(y) - 31.5
			var d := sqrt(dx * dx + dy * dy)
			if d > 30.5:
				continue
			if d >= 28.0:
				img.set_pixel(x, y, gold)
			elif d >= 26.2:
				img.set_pixel(x, y, ring_dark)
			elif d <= 5.2:
				img.set_pixel(x, y, bot_cream if d <= 3.6 else ring_dark)
			elif d <= 8.2:
				img.set_pixel(x, y, gold if absf(dy) > 2.0 else ring_dark)
			elif absf(dy) <= 2.4:
				img.set_pixel(x, y, ring_dark)
			elif dy < 0.0:
				img.set_pixel(x, y, top_red)
			else:
				img.set_pixel(x, y, bot_cream)
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.88
	mat.metallic = 0.0
	return mat


func _spawn_custom_potted_plant(node_name: String, tex_path: String, pos: Vector3, height_m: float = 0.85) -> void:
	var tex := HD2DEnvironment.load_pixel_tex(tex_path)
	if tex == null:
		_spawn_potted_fern_sprite(pos, height_m)
		return
	var sp := Sprite3D.new()
	sp.name = node_name
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.45
	sp.shaded = true
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var th := maxf(1.0, float(tex.get_height()))
	sp.pixel_size = height_m / th
	sp.offset = Vector2(0.0, th * 0.44)
	sp.position = pos
	add_child(sp)


func _spawn_potted_fern_sprite(pos: Vector3, height_m: float = 1.05) -> void:
	var path := "res://assets/props/mesozoic_fern.png"
	if not ResourceLoader.exists(path):
		path = "res://assets/buildings/bw2_fern_prop.png"
	if not ResourceLoader.exists(path):
		return
	var tex := ResourceLoader.load(path) as Texture2D
	if tex == null:
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.35
	sp.shaded = true
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.modulate = Color(0.86, 0.90, 0.80)
	var th := maxf(1.0, float(tex.get_height()))
	sp.pixel_size = height_m / th
	sp.offset = Vector2(0.0, th * 0.45)
	sp.position = pos
	add_child(sp)


# Let the work surface and light distinguish a workshop from its living quarters.
# Heights stay below the woven rugs. The wall pier lands on the end of the screen.
func _finish_wing(plan: Dictionary, half: float, back: float, wood: Material, metal: Material) -> void:
	var dye: Color = plan.dye
	var district := _residence_id.get_slice("_",0)
	var civic := district in ["drakeperch","worldhearth","citadel","rimwatch","splice"]
	var technical := district in ["amberlink","sparkcrag","stormcrest","fusion"]
	var volcanic := district in ["ashcradle","ochrebasin"]
	var wall_end := signf(plan.divider.get_center().x)
	var z: float = plan.divider.get_center().y*PX_TO_M
	var wing_width: float = plan.divider.size.x*PX_TO_M
	var mid := wall_end*(half-wing_width*0.5)
	var border := HD2DEnvironment.make_interior_wood_mat(dye.darkened(0.26),Vector3(1.2,2.1,1))
	var glow := HD2DEnvironment.make_emissive_mat(dye, 0.84 if technical else 0.44)
	var tex := "lab_center_stone_tile" if technical or civic or volcanic else "house_soft_oak_floor"
	var inset := HD2DEnvironment.make_pixel_mat("res://assets/interiors/"+tex+".png",dye.lerp(Color.WHITE,0.36),Vector3(2,3,1),0.87,true)
	HD2DEnvironment.add_box(self,Vector3(wing_width,0.008,back+z),Vector3(mid,0.004,(z-back)*0.5),inset,false)
	for sign_x: float in [-1,1]:
		var edge: float = mid + sign_x*(wing_width*0.5-0.04)
		HD2DEnvironment.add_box(self,Vector3(0.055,0.012,back+z),Vector3(edge,0.006,(z-back)*0.5),metal,false)
	var pier := Vector3(wall_end*(half-0.055),0,z)
	HD2DEnvironment.add_box(self,Vector3(0.16,3.0,0.18),pier+Vector3.UP*1.50,wood)
	for y in [0.82,2.64,2.85]:
		HD2DEnvironment.add_box(self,Vector3(0.26,0.075,0.23),pier+Vector3.UP*y,metal)
	# Different north elevations for relay stations, civic halls and timber lodges.
	if technical:
		for y in [2.72,2.9]:
			HD2DEnvironment.add_box(self,Vector3(half*2,0.105,0.14),Vector3(0,y,-back+0.025),border)
			HD2DEnvironment.add_box(self,Vector3(half*2,0.026,0.15),Vector3(0,y+0.02,-back+0.028),glow,false)
	elif civic or volcanic:
		for x in [-half+0.18,half-0.18]:
			HD2DEnvironment.add_box(self,Vector3(0.26,3.10,0.32),Vector3(x,1.55,-back+0.10),border)
			for y in [1.14,2.32,2.84]:
				HD2DEnvironment.add_box(self,Vector3(0.36,0.095,0.40),Vector3(x,y,-back+0.10),metal)
			var brace := HD2DEnvironment.add_box(self,Vector3(1.24,0.15,0.22),Vector3(x-signf(x)*0.42,2.71,-back+0.20),wood)
			brace.rotation.z = -signf(x)*0.67
	else:
		HD2DEnvironment.add_box(self,Vector3(half*2.0,0.14,0.25),Vector3(0,2.86,-back+0.08),wood)
		for x in [-half+0.12,half-0.12]:
			HD2DEnvironment.add_box(self,Vector3(0.18,2.86,0.22),Vector3(x,1.43,-back+0.08),wood)
			for i in 3:
				HD2DEnvironment.add_box(self,Vector3(0.76-0.19*i,0.14,0.30),Vector3(x-signf(x)*0.14,2.71-0.13*i,-back+0.10),border)
	if room_kind == "med_bay":
		var pad := HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", dye.lerp(Color.WHITE,0.55),Vector3(4,2,1),0.72,true)
		var pos := _map_2d_to_3d(plan.shift) + Vector3(0,0.007,-1.86)
		HD2DEnvironment.add_box(self,Vector3(4.04,0.014,2.19),pos,pad,false)
		for x in [-1.99,1.99]:
			HD2DEnvironment.add_box(self,Vector3(0.05,0.018,2.23),pos+Vector3.RIGHT*x,metal,false)
		if civic:
			HD2DFurnitureKit.make_hd2d_flat_rug(self,"rug_grand_crimson_carpet.png",Vector3(0,0.019,0.87),Vector2(2.4,3.48),"CeremonyCarpet")
		elif technical:
			for x in [-1.15,1.15]:
				for i in 6:
					HD2DEnvironment.add_box(self,Vector3(0.06,0.024,0.30),Vector3(x,0.012,-0.1+i*0.45),glow,false)


# A cutaway screen keeps the walkable side of the bay visible from the door.
func _build_bay(box: Rect2, dye: Color, motif: String, focus: Vector2, radius: float = 1.05) -> void:
	var p := _map_2d_to_3d(box.get_center())
	var width := box.size.x * PX_TO_M
	var oak := HD2DEnvironment.make_interior_wood_mat(dye.darkened(0.61), Vector3(2, 1, 1))
	var piping := HD2DEnvironment.make_interior_wood_mat(Color("#edbe7e"), Vector3.ONE)
	var screen := HD2DEnvironment.make_quilt_mat(dye)
	var light := HD2DEnvironment.make_emissive_mat(dye.lightened(0.34), 1.35)
	var base := Node3D.new()
	base.name = "Bay_" + _residence_id
	add_child(base)
	base.position = p
	HD2DEnvironment.add_box(base, Vector3(width, 0.53, 0.13), Vector3(0,0.27,0), screen)
	for y in [0.07, 0.52]:
		HD2DEnvironment.add_box(base, Vector3(width, 0.08, 0.2), Vector3(0,y,0), oak)
		HD2DEnvironment.add_box(base, Vector3(width, 0.018, 0.212), Vector3(0,y+0.023,0), piping, false)
	var panels := maxi(2,roundi(width / 0.43))
	for i in range(panels+1):
		var x := width * (float(i)/panels - 0.5)
		HD2DEnvironment.add_box(base, Vector3(0.065,0.60,0.19), Vector3(x,0.3,0), oak)
		if i == 0 or i == panels:
			for y in [0.58, 0.83]:
				HD2DEnvironment.add_box(base, Vector3(0.22,0.06,0.22), Vector3(x,y,0), piping)
			HD2DEnvironment.add_box(base, Vector3(0.145,0.22,0.145), Vector3(x,0.70,0), light, false)
		else:
			HD2DEnvironment.add_box(base, Vector3(0.12,0.12,0.04), Vector3(x,0.29,0.10), piping, false).rotation.z = PI/4
	var stand := _map_2d_to_3d(focus)
	HD2DFurnitureKit.make_hd2d_flat_rug(self, "rug_tapestry_ornate.png", stand+Vector3.UP*0.032, Vector2(radius+0.22,0.88), "TradeMat")
	HD2DFurnitureKit.make_hd2d_prop_sprite(self, motif, stand, radius, 1.22, -6, false, Vector2(radius*0.9,0.55), 0.33, "LocalCraft")
	HD2DEnvironment.add_omni_glow(self, stand + Vector3(0,0.94,0.30), dye, 0.52, 2.15)


func _build_residence_diorama() -> void:
	## Lived-in Warm HD-2D Town Residence / NPC Home with 12 Distinct Pokémon-City Interior Personalities:
	##  - Core 6: botanist_cottage, fossil_researcher, fisherman_cottage, cartographer_studio, hearth_bakery, trainer_home
	##  - City 6: metropolis_office_tower, obsidian_foundry_smithy, maritime_museum_hall, nordic_longhouse, canopy_treehouse, dragon_citadel_keep
	const VALID_THEMES := [
		"trainer_home", "fossil_researcher", "fisherman_cottage", "botanist_cottage",
		"cartographer_studio", "hearth_bakery", "metropolis_office_tower", "obsidian_foundry_smithy",
		"maritime_museum_hall", "nordic_longhouse", "canopy_treehouse", "dragon_citadel_keep",
	]
	var theme_key := _residence_theme if _residence_theme in VALID_THEMES else "trainer_home"
	var plan := ResidencePlan.for_room(theme_key, _residence_id)
	var office: bool = plan.office
	var public_room: bool = plan.public_room
	var exhibits := theme_key == "maritime_museum_hall" or (public_room and theme_key == "fossil_researcher")
	var apothecary := _residence_id in ["ashcradle_herb_apothecary", "bogstilt_herbalist_hut"]
	var station := _residence_id in ["tideglass_ferry_dock", "sparkcrag_wind_wheel_generator"]
	var floor_tint := Color(0.95, 0.90, 0.84)
	var wall_tint := Color(0.85, 0.79, 0.68)
	var rug_col := Color(0.58, 0.22, 0.18)
	var quilt_col := Color(0.76, 0.46, 0.22)
	var screen_col := Color(0.26, 0.88, 0.74)
	match theme_key:
		"botanist_cottage":
			floor_tint = Color(0.90, 0.92, 0.82)
			wall_tint = Color(0.78, 0.85, 0.74)
			rug_col = Color(0.22, 0.48, 0.28)
			quilt_col = Color(0.42, 0.68, 0.36)
			screen_col = Color(0.46, 0.94, 0.56)
		"fossil_researcher":
			floor_tint = Color(0.92, 0.86, 0.76)
			wall_tint = Color(0.84, 0.79, 0.66)
			rug_col = Color(0.32, 0.44, 0.30)
			quilt_col = Color(0.78, 0.56, 0.24)
			screen_col = Color(0.96, 0.74, 0.28)
		"fisherman_cottage":
			floor_tint = Color(0.86, 0.88, 0.88)
			wall_tint = Color(0.78, 0.85, 0.86)
			rug_col = Color(0.16, 0.44, 0.54)
			quilt_col = Color(0.24, 0.58, 0.66)
			screen_col = Color(0.34, 0.88, 0.96)
		"cartographer_studio":
			floor_tint = Color(0.86, 0.84, 0.90)
			wall_tint = Color(0.76, 0.78, 0.86)
			rug_col = Color(0.22, 0.28, 0.56)
			quilt_col = Color(0.46, 0.38, 0.72)
			screen_col = Color(0.56, 0.76, 1.0)
		"hearth_bakery":
			floor_tint = Color(0.98, 0.90, 0.78)
			wall_tint = Color(0.90, 0.82, 0.68)
			rug_col = Color(0.72, 0.34, 0.20)
			quilt_col = Color(0.88, 0.56, 0.24)
			screen_col = Color(1.0, 0.70, 0.30)
		"metropolis_office_tower":
			floor_tint = Color(0.74, 0.78, 0.84)
			wall_tint = Color(0.68, 0.74, 0.82)
			rug_col = Color(0.18, 0.32, 0.52)
			quilt_col = Color(0.26, 0.44, 0.66)
			screen_col = Color(0.32, 0.86, 1.0)
		"obsidian_foundry_smithy":
			floor_tint = Color(0.62, 0.56, 0.54)
			wall_tint = Color(0.68, 0.60, 0.55)
			rug_col = Color(0.64, 0.24, 0.14)
			quilt_col = Color(0.84, 0.42, 0.18)
			screen_col = Color(1.0, 0.54, 0.22)
		"maritime_museum_hall":
			floor_tint = Color(0.90, 0.92, 0.94)
			wall_tint = Color(0.82, 0.88, 0.92)
			rug_col = Color(0.16, 0.38, 0.62)
			quilt_col = Color(0.24, 0.52, 0.72)
			screen_col = Color(0.38, 0.92, 0.96)
		"nordic_longhouse":
			floor_tint = Color(0.82, 0.86, 0.92)
			wall_tint = Color(0.78, 0.84, 0.90)
			rug_col = Color(0.24, 0.40, 0.58)
			quilt_col = Color(0.78, 0.42, 0.24)
			screen_col = Color(0.60, 0.90, 1.0)
		"canopy_treehouse":
			floor_tint = Color(0.84, 0.88, 0.74)
			wall_tint = Color(0.72, 0.82, 0.66)
			rug_col = Color(0.22, 0.52, 0.26)
			quilt_col = Color(0.56, 0.72, 0.28)
			screen_col = Color(0.52, 0.96, 0.48)
		"dragon_citadel_keep":
			floor_tint = Color(0.66, 0.62, 0.68)
			wall_tint = Color(0.64, 0.60, 0.66)
			rug_col = Color(0.54, 0.16, 0.22)
			quilt_col = Color(0.76, 0.52, 0.18)
			screen_col = Color(1.0, 0.76, 0.30)
	var floor_oak := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", floor_tint, Vector3(4.0, 3.0, 1.0), 0.88, true)
	if exhibits or station or theme_key == "obsidian_foundry_smithy" or _residence_id == "ashcradle_cottage_west":
		var masonry := Color("#727789") if theme_key == "obsidian_foundry_smithy" else _district_finish(Color("#bdc9d1"))
		floor_oak = HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", masonry, Vector3(6, 4, 1), 0.8, true)
	elif office:
		floor_oak = HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", Color("#a6bdc8"), Vector3(4, 3, 1), 0.72, true)
	var wall_plaster := HD2DEnvironment.make_interior_plaster_mat(_district_finish(wall_tint, true).darkened(0.16))
	var wainscot := HD2DEnvironment.make_interior_wood_mat(Color(0.48, 0.32, 0.18), Vector3(3.5, 1.2, 1.0))
	var walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.19, 0.11), Vector3(2.0, 2.0, 1.0))
	var rug_main := HD2DEnvironment.make_velvet_mat(false, Vector3(2.0, 2.0, 1.0))
	var quilt_amber := HD2DEnvironment.make_quilt_mat(quilt_col)
	var pillow_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.94, 0.91, 0.84))
	var stone_hearth := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.56, 0.52, 0.46), Vector3(2.0, 2.0, 1.0), 0.92, true)
	var brass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.66, 0.30), Vector3(2.0, 2.0, 1.0), 0.44, true, Color.BLACK, 0.0, false)
	brass.metallic = 0.35
	var curt_win_mat := _make_curtained_sunset_window_mat()
	var lamp_glow := HD2DEnvironment.make_emissive_mat(Color("#FFC85E"), 1.20)
	var console_screen := HD2DEnvironment.make_emissive_mat(screen_col, 1.15)
	var cast_iron := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.16, 0.16, 0.19), Vector3.ONE, 0.52, true)
	var kitchen_tile := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_kitchen_tile.png", Color(0.96, 0.92, 0.86), Vector3(2.0, 1.4, 1.0), 0.88, true)

	# 1. Softened Honey-Oak Floor, Kitchen Hearth Tile, Woven Pixel-Art Living Rug & South Welcome Mat
	var res_full_pal := ExtendedRooms._palette()
	HD2DEnvironment.add_box(self, Vector3(7.6, 0.24, 5.8), Vector3(0.0, -0.12, 0.0), floor_oak)
	if not (exhibits or station or office or public_room):
		HD2DEnvironment.add_box(self, Vector3(2.2, 0.018, 1.45), Vector3(2.05, 0.009, -1.96), kitchen_tile, false)
	if plan.has("divider"):
		var screen: Rect2 = plan.divider
		if screen.position.x>0 and screen.position.y<0:
			screen.size.x -= 15
		_build_bay(screen, plan.dye, plan.focus, plan.display)
		_finish_wing(plan,3.60,2.63,walnut,brass)
		var is_runner: bool = absf(plan.rest.x) > 50 and plan.desk.y < 0
		var size := Vector2(1.28, 3.25) if is_runner else Vector2(2.80, 1.40)
		var center := Vector3(0, 0, 0.18) if is_runner else Vector3(plan.host.x*0.012, 0, 0.65)
		ExtendedRooms._add_woven_rug(self, center, size, res_full_pal, plan.rug)
		var bed_bay := _map_2d_to_3d(plan.rest)
		HD2DFurnitureKit.make_hd2d_flat_rug(self, "rug_emerald_runner.png", bed_bay+Vector3.UP*0.03, Vector2(1.55,1.05), "RestBay")
	elif exhibits or station:
		ExtendedRooms._add_woven_rug(self, Vector3(0, 0, 0.24), Vector2(1.26, 3.68), res_full_pal, "teal")
	elif plan.rug == "crimson":
		ExtendedRooms._add_woven_rug(self, Vector3(0, 0, 0.35), Vector2(3.15, 2.05), res_full_pal, "crimson", "res://assets/sprites/furniture_hd2d/rug_tapestry_ornate.png")
	else:
		ExtendedRooms._add_woven_rug(self, Vector3(0, 0, 0.28), Vector2(1.78, 3.22), res_full_pal, plan.rug)
	var mat_mi := MeshInstance3D.new()
	var mat_qm := QuadMesh.new()
	mat_qm.size = Vector2(1.36, 0.76)
	mat_mi.mesh = mat_qm
	mat_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mat_mi.position = Vector3(0.0, 0.024, 2.38)
	mat_mi.material_override = _make_woven_welcome_mat()
	mat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mat_mi)

	# 2. Warm Walls, Wainscoting, Curtained Golden-Hour Window (never flat white!) & Framed Era Poster
	HD2DEnvironment.add_box(self, Vector3(7.8, 3.2, 0.26), Vector3(0.0, 1.60, -2.76), wall_plaster)
	HD2DEnvironment.add_box(self, Vector3(0.26, 3.2, 5.9), Vector3(-3.78, 1.60, 0.0), wall_plaster)
	HD2DEnvironment.add_box(self, Vector3(0.26, 3.2, 5.9), Vector3(3.78, 1.60, 0.0), wall_plaster)
	HD2DEnvironment.add_box(self, Vector3(7.6, 0.86, 0.30), Vector3(0.0, 0.43, -2.70), wainscot)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.86, 5.7), Vector3(-3.72, 0.43, 0.0), wainscot)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.86, 5.7), Vector3(3.72, 0.43, 0.0), wainscot)

	if office:
		# The observation deck looks back over the valley seen in the prologue.
		var view := ExtendedRooms._make_window_mat(HD2DFrontendStage.TITLE_SUNSET_PANORAMA_TEX_PATH, Color.WHITE, 0.18)
		view.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		view.albedo_color = Color("#c9c7df")
		HD2DEnvironment.add_quad_screen(self, Vector2(2.26, 1.43), Vector3(0.12, 1.87, -2.59), view)
		for x in [-1.02, -0.31, 0.55, 1.26]:
			HD2DEnvironment.add_box(self, Vector3(0.06, 1.54, 0.09), Vector3(x, 1.87, -2.53), cast_iron, false)
		for y in [1.13, 2.61]:
			HD2DEnvironment.add_box(self, Vector3(2.38, 0.07, 0.15), Vector3(0.12, y, -2.53), brass, false)
	else:
		HD2DEnvironment.add_quad_screen(self, Vector2(1.44, 1.08), Vector3(0.18, 1.88, -2.59), curt_win_mat)
		HD2DFurnitureKit.make_hd2d_wall_prop(self, "wall_clock_pendulum.png", Vector3(-2.67, 2.10, -2.53), 0.62, 0.0, "MantelClock")
	HD2DEnvironment.add_omni_glow(self, Vector3(0.18, 1.72, -1.60), Color("#FFD890"), 0.68, 4.4)
	add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(0.18, 1.85, -1.65), 1.24, 3.1, Vector3(24.0, -18.0, 20.0), Color("#FFE2A4"), 0.14))

	var p_path := _poster_path_override if not _poster_path_override.is_empty() else "res://assets/interiors/posters/poster_triassic_volcano.png"
	if office:
		p_path = "res://assets/interiors/lab_paleo_chart.png" if _residence_id.contains("exchange") else "res://assets/interiors/house_2f/map_kindle_isles.png"
	var poster_x := -2.05 if office else -1.45
	HD2DEnvironment.add_box(self, Vector3(1.08, 0.82, 0.08), Vector3(poster_x, 1.86, -2.58), walnut)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.92, 0.68), Vector3(poster_x, 1.86, -2.53), HD2DEnvironment.make_framed_poster_mat(p_path))

	# 3. Hand-Crafted HD-2D Furnished Props Synced 1:1 with BuildingInterior's Colliders + Simmering Hearth Stove!
	if exhibits:
		HD2DFurnitureKit.build_fossil_vitrine(self, _map_2d_to_3d(plan.get("shelf", Vector2(-84, -48))), 1.68, "CollectionCase")
	elif station or _residence_id == "amberlink_radio_tower":
		HD2DFurnitureKit.build_lab_server_rack(self, _map_2d_to_3d(plan.get("shelf", Vector2(-84, -48))), 1.80)
	elif apothecary:
		HD2DFurnitureKit.make_hd2d_prop_sprite(self, "mart_medicine_shelf.png", _map_2d_to_3d(plan.get("shelf", Vector2(-84, -48))), 1.16, 1.52, -8, false, Vector2(1.02, 0.50), 0.36, "ApothecaryShelf")
	else:
		HD2DFurnitureKit.build_bookshelf_3d(self, _map_2d_to_3d(plan.get("shelf", Vector2(-84, -48))), 1.02, 1.54, 0.50, wainscot, walnut, 2, 0.0)
	if office or theme_key in ["fossil_researcher", "cartographer_studio"]:
		HD2DFurnitureKit.build_bedroom_pc_desk(self, _map_2d_to_3d(plan.desk), 1.15, 0.62)
	else:
		HD2DFurnitureKit.build_study_desk(self, _map_2d_to_3d(plan.desk), 1.12, 0.62, 0.72, wainscot, walnut)
	if station:
		HD2DFurnitureKit.build_lab_revival_console(self, Vector3(1.92, 0, -2.15), 1.56)
	elif exhibits and theme_key != "maritime_museum_hall":
		HD2DFurnitureKit.build_lab_cryo_cylinder(self, Vector3(1.96, 0, -2.25), false, 1.58)
	elif not (theme_key in ["metropolis_office_tower", "obsidian_foundry_smithy", "nordic_longhouse", "hearth_bakery", "maritime_museum_hall"]):
		HD2DFurnitureKit.build_kitchen_hearth_stove(self, Vector3(2.05, 0.0, -2.26), 1.66, true)
	# Warm Framed Side-Wall Posters & Glowing Brass Wall Sconces!
	ExtendedRooms._add_framed_art(self, Vector3(-3.62, 1.88, -0.35), Vector2(1.04, 0.76), "res://assets/interiors/house_2f/map_kindle_isles.png", res_full_pal, 90.0)
	ExtendedRooms._add_framed_art(self, Vector3(3.62, 1.88, 0.35), Vector2(1.04, 0.76), "res://assets/interiors/posters/poster_jurassic_canopy.png", res_full_pal, -90.0)
	ExtendedRooms._add_wall_sconce(self, Vector3(-3.62, 1.92, 1.25), 90.0, res_full_pal, Color("#FFD074"), true)
	ExtendedRooms._add_wall_sconce(self, Vector3(3.62, 1.92, 1.55), -90.0, res_full_pal, Color("#FFD074"), true)
	if _residence_id in ["basalt_cottage_green", "frosthearth_alpine_teahouse", "splice_battle_cafe"]:
		HD2DFurnitureKit.build_pedestal_cafe_table(self, _map_2d_to_3d(plan.get("gift", Vector2(68, -24))), 0.5, 0.66, wainscot, walnut)
	else:
		HD2DFurnitureKit.build_nightstand(self, _map_2d_to_3d(plan.get("gift", Vector2(68, -24))), 0.58, 0.54, 0.54, wainscot, walnut)
	if exhibits or apothecary or station:
		for side in [-1, 1]:
			HD2DFurnitureKit.build_plush_sofa(self, _map_2d_to_3d(plan.rest) + Vector3(0.42 * side, 0, 0), 0.69, 0.68, 0, walnut, quilt_amber, pillow_cream, 1)
	elif public_room:
		HD2DFurnitureKit.build_plush_sofa(self, _map_2d_to_3d(plan.rest), 1.44, 0.72, 0.0, walnut, quilt_amber, pillow_cream)
	else:
		HD2DFurnitureKit.build_bed(self, _map_2d_to_3d(plan.rest), 1.38, 0.94, walnut, wainscot, quilt_amber, pillow_cream, -1.0)
	HD2DFurnitureKit.build_lounge_bench(self, _map_2d_to_3d(plan.seat), 1.06, 0.48, 180.0, walnut, quilt_amber)

	# 4. Resident Personality Signature Accents (zero new walkways blocked!)
	var theme_root := Node3D.new()
	theme_root.name = "ResidenceTheme_" + theme_key
	add_child(theme_root)
	if theme_key == "trainer_home":
		# Hand-Crafted HD-2D League Poster, Brass Floor Lamp, Oak Bookcase & Bonsai!
		ExtendedRooms._add_framed_art(theme_root, Vector3(2.05, 1.98, -2.58), Vector2(1.24, 0.82), "res://assets/interiors/posters/poster_bedroom_league.png", res_full_pal, 0.0)
		HD2DFurnitureKit.build_floor_lamp(theme_root, Vector3(3.26, 0.0, -1.78), 0.94, true)
		HD2DFurnitureKit.build_bookshelf_3d(theme_root, Vector3(3.36, 0.0, -0.58), 1.18, 1.54, 0.42, wainscot, walnut, 1, -90.0)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.22, 0.0, 0.45), 2, 0.92)
	elif theme_key == "fossil_researcher":
		# Hand-Crafted Paleo-Research Chart, Illuminated Fossil Vitrine, Oak Bookcase & Glowing Amber Specimen!
		ExtendedRooms._add_framed_art(theme_root, Vector3(2.05, 1.98, -2.58), Vector2(1.26, 0.82), "res://assets/interiors/posters/poster_lab_fossils.png", res_full_pal, 0.0)
		HD2DFurnitureKit.build_fossil_vitrine(theme_root, Vector3(3.24, 0.0, -1.48), 1.62, "ResearcherFossilVitrine")
		HD2DFurnitureKit.build_bookshelf_3d(theme_root, Vector3(3.36, 0.0, -0.22), 1.20, 1.54, 0.42, wainscot, walnut, 3, -90.0)
		theme_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(-1.42, 0.74, -0.96), 0.18, true))
	elif theme_key == "fisherman_cottage":
		# Hand-Crafted Coastal Chart, Wooden Bait Barrel, Warm Brass Lamp & Coastal Foliage!
		ExtendedRooms._add_framed_art(theme_root, Vector3(2.05, 1.98, -2.58), Vector2(1.28, 0.82), "res://assets/interiors/house_2f/map_kindle_isles.png", res_full_pal, 0.0)
		ExtendedRooms._add_sprite_prop(theme_root, "res://assets/interiors/dojo_water_barrel.png", Vector3(3.22, 0.0, -1.68), 0.96, true, false, 0.42)
		HD2DFurnitureKit.build_floor_lamp(theme_root, Vector3(3.28, 0.0, -0.82), 0.92, true)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.22, 0.0, 0.15), 1, 0.94)
	elif theme_key == "botanist_cottage":
		# Hand-Crafted HD-2D Hanging Herb Shelf, Bonsai-Amber Terrarium & Lush Potted Plants!
		HD2DFurnitureKit.make_hd2d_wall_prop(theme_root, "herb_wall_shelf.png", Vector3(2.05, 1.98, -2.54), 1.44, 0.0, "BotanistHerbWallShelf")
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.22, 0.0, -1.15), 2, 1.04)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(-3.20, 0.0, 1.98), 1, 0.98)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.26, 0.0, -2.06), 0, 0.94)
	elif theme_key == "cartographer_studio":
		# Hand-Crafted Kindle Isles Expedition Map, Archival Oak Bookcase, Reading Floor Lamp & Bonsai!
		ExtendedRooms._add_framed_art(theme_root, Vector3(2.05, 1.98, -2.58), Vector2(1.36, 0.86), "res://assets/interiors/house_2f/map_kindle_isles.png", res_full_pal, 0.0)
		HD2DFurnitureKit.build_bookshelf_3d(theme_root, Vector3(3.36, 0.0, -1.24), 1.24, 1.56, 0.42, wainscot, walnut, 5, -90.0)
		HD2DFurnitureKit.build_floor_lamp(theme_root, Vector3(3.24, 0.0, -0.10), 0.96, true)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.24, 0.0, 0.60), 2, 0.92)
	elif theme_key == "hearth_bakery":
		# Hand-Crafted Crackling Stone Baking Hearth, Retro Pantry Fridge, Hanging Herb Shelf & Bonsai!
		HD2DFurnitureKit.build_stone_fireplace(theme_root, Vector3(2.05, 0.0, -2.44), 1.98, _extended_anims)
		HD2DFurnitureKit.build_retro_fridge(theme_root, Vector3(3.22, 0.0, -1.68), null, null)
		HD2DFurnitureKit.make_hd2d_wall_prop(theme_root, "herb_wall_shelf.png", Vector3(3.56, 1.88, -0.58), 1.24, -90.0, "BakerySpiceShelf")
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.22, 0.0, 0.35), 2, 0.94)
	elif theme_key == "metropolis_office_tower":
		match _residence_id:
			"sparkcrag_amber_exchange_tower":
				HD2DFurnitureKit.build_fossil_vitrine(theme_root, Vector3(2.85, 0, -2.22), 1.76, "ExchangeSpecimen")
				HD2DFurnitureKit.build_wall_pc_terminal(theme_root, Vector3(1.65, 0, -2.48), 0.0, null)
			"sparkcrag_stormglass_tower_ne":
				HD2DFurnitureKit.build_lab_revival_console(theme_root, Vector3(2.16, 0, -2.20), 1.70)
			"amberlink_amber_tower_ne":
				HD2DFurnitureKit.build_tv_console(theme_root, Vector3(2.12, 0, -2.16), 1.56, 0.54, 0.6, wainscot, walnut, cast_iron, HD2DEnvironment.make_tv_broadcast_mat())
			_:
				HD2DFurnitureKit.build_wall_pc_terminal(theme_root, Vector3(1.65, 0, -2.50), 0.0, null)
				HD2DFurnitureKit.build_lab_server_rack(theme_root, Vector3(2.86, 0, -2.26), 1.86)
		HD2DFurnitureKit.build_floor_lamp(theme_root, Vector3(3.26, 0.0, -1.35), 0.94, true)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.24, 0.0, -0.42), 1, 0.96)
	elif theme_key == "obsidian_foundry_smithy" and (station or apothecary):
		if apothecary:
			HD2DFurnitureKit.make_hd2d_wall_prop(theme_root, "herb_wall_shelf.png", Vector3(2.05, 1.76, -2.54), 1.6, 0.0, "Dispensary")
			HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(2.75, 0, -1.92), 1, 1.15)
		else:
			HD2DFurnitureKit.build_lab_server_rack(theme_root, Vector3(3.08, 0, -1.45), 1.98)
	elif theme_key == "obsidian_foundry_smithy":
		# Oreburgh / Lavaridge Volcanic Forge & Apricorn Smithy: Hand-crafted Crackling Stone Hearth, Stone Brazier, Oak Craft Shelves & Relic Vitrine!
		HD2DFurnitureKit.build_stone_fireplace(theme_root, Vector3(2.05, 0.0, -2.44), 1.98, _extended_anims)
		theme_root.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(3.18, 0.0, -2.02), 0.86, true))
		HD2DFurnitureKit.build_bookshelf_3d(theme_root, Vector3(3.36, 0.0, -0.92), 1.24, 1.56, 0.42, walnut, cast_iron, 4, -90.0)
		HD2DFurnitureKit.build_fossil_vitrine(theme_root, Vector3(3.26, 0.0, 0.30), 1.52, "SmithyRelicCase")
	elif theme_key == "maritime_museum_hall":
		# Slateport Oceanic & Pewter Fossil Museum: Hand-crafted Cyan Cryo-Specimen Cylinder, Fossil Vitrine, Archive Bookcase & Foliage!
		HD2DFurnitureKit.build_lab_cryo_cylinder(theme_root, Vector3(1.52, 0.0, -2.26), true, 1.96)
		HD2DFurnitureKit.build_fossil_vitrine(theme_root, Vector3(2.74, 0.0, -2.18), 1.68, "MarineMuseumVitrine")
		HD2DFurnitureKit.build_bookshelf_3d(theme_root, Vector3(3.36, 0.0, -0.78), 1.24, 1.56, 0.42, wainscot, walnut, 7, -90.0)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.24, 0.0, 0.38), 1, 0.94)
	elif theme_key == "nordic_longhouse":
		# Snowpoint / Frosthearth Thermal Longhouse: Carved Stone Hearth, Faceted Aurora Crystal Prism, Timber Bookcase & Bonsai!
		HD2DFurnitureKit.build_stone_fireplace(theme_root, Vector3(2.05, 0.0, -2.44), 1.96, _extended_anims)
		HD2DFurnitureKit.make_hd2d_prop_sprite(theme_root, "gym6_aurora_prism.png", Vector3(3.22, 0.0, -1.96), 0.86, 1.32, -8.0, false, Vector2(0.76, 0.56), 0.38, "NordicFrostCrystal")
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(3.06, 0.96, -1.86), Color("#7CE4FF"), 0.54, 3.0)
		HD2DFurnitureKit.build_bookshelf_3d(theme_root, Vector3(3.36, 0.0, -0.68), 1.24, 1.56, 0.42, wainscot, walnut, 6, -90.0)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.24, 0.0, 0.42), 2, 0.94)
	elif theme_key == "canopy_treehouse":
		# Fortree / Cycad Spire Suspended Treehouse: Hand-crafted Hanging Herb Shelf, Bayou Glow Lantern & Lush Canopy Ferns!
		HD2DFurnitureKit.make_hd2d_wall_prop(theme_root, "herb_wall_shelf.png", Vector3(2.05, 1.98, -2.54), 1.44, 0.0, "CanopyHerbShelf")
		HD2DFurnitureKit.make_hd2d_prop_sprite(theme_root, "gym4_bayou_lantern.png", Vector3(3.20, 0.0, -1.96), 0.78, 1.38, -8.0, false, Vector2(0.68, 0.52), 0.38, "CanopyLantern")
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(3.04, 1.05, -1.86), Color("#FFCC64"), 0.62, 3.2)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.24, 0.0, -0.95), 0, 1.02)
		HD2DFurnitureKit.build_potted_plant(theme_root, Vector3(3.22, 0.0, 0.12), 2, 0.98)
	elif theme_key == "dragon_citadel_keep":
		# Blackthorn / Opelucid Dragon-Clan Hall: Sculpted Imperial Dragon Crest, Swaying Honor Banner, Stone Brazier, Oak Archive & Relic Vitrine!
		HD2DFurnitureKit.make_hd2d_wall_prop(theme_root, "gym8_dragon_crest.png", Vector3(2.15, 2.02, -2.54), 1.48, 0.0, "DragonShrineCrest")
		theme_root.add_child(HD2DEnvironment.make_swaying_prop_quad("res://assets/interiors/dojo_honor_banner.png", Vector2(0.70, 1.38), Vector3(0.95, 1.98, -2.54), true, 0.0, 0.016))
		theme_root.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(3.14, 0.0, -2.06), 0.88, true))
		HD2DFurnitureKit.build_bookshelf_3d(theme_root, Vector3(3.36, 0.0, -0.84), 1.24, 1.56, 0.42, walnut, brass, 8, -90.0)
		HD2DFurnitureKit.build_fossil_vitrine(theme_root, Vector3(3.26, 0.0, 0.36), 1.52, "DragonRelicVitrine")

	var res_pots: Array[Vector3] = [Vector3(-3.26, 0.0, -2.18), Vector3(3.26, 0.0, 2.02)]
	for rpi in range(res_pots.size()):
		HD2DFurnitureKit.build_potted_plant(self, res_pots[rpi], rpi % 2, 0.96)


func _build_med_bay_2f_diorama() -> void:
	## 2F Amber-Core Med-Bay Lounge (Octopath × Pokémon BW2 Warm Wood & Sandstone HD-2D Diorama):
	##  1. Back-Left: Glowing Amber-Glass Lift down to 1F Med-Bay ((-4.125, -2.25))
	##  2. North-West: Kindle Guild Desk (Clerk Lyra + golden '?' alert) & Warm-Lit Scout & Raid Board
	##  3. Center-North: Recessed Circular Holographic PB Ranked Sparring Ring + 2 Challenger Tables
	##  4. North-East: Sleek Paleo-Tech Remote Arena Terminal (Battle Dojo & Battle Tower)
	##  5. East Wing: Clutter-Filled Scholar's Relic Appraiser Desk & Glass Relic Case
	##  6. South-West: Cozy Timber Amber-Tea Counter + 2 Sittable Bar Stools + Copper Teapot & Herbs
	var floor_wood := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color(0.95, 0.90, 0.84), Vector3(6.0, 4.2, 1.0), 0.88, true)
	var floor_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.80, 0.74, 0.64), Vector3(6.0, 4.0, 1.0), 0.88, true)
	var wall_sandstone := HD2DEnvironment.make_interior_plaster_mat(Color(0.86, 0.80, 0.69))
	var wainscot_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.49, 0.33, 0.19), Vector3(5.0, 1.2, 1.0))
	var walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.19, 0.11), Vector3(2.5, 2.0, 1.0))
	var crimson_rug := HD2DEnvironment.make_velvet_mat(false, Vector3(2.0, 2.0, 1.0))
	var gold_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.64, 0.28), Vector3(2.0, 2.0, 1.0), 0.44, true, Color.BLACK, 0.0, false)
	gold_trim.metallic = 0.34
	var dark_slate := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.20, 0.23, 0.28), Vector3(3.0, 3.0, 1.0), 0.82, true)
	var cork_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.64, 0.48, 0.31), Vector3(2.0, 2.0, 1.0), 0.94, false, Color.BLACK, 0.0, false)
	var parchment := HD2DEnvironment.make_interior_plaster_mat(Color(0.95, 0.91, 0.80))
	var copper_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.46, 0.22), Vector3(1.0, 1.0, 1.0), 0.36, true, Color.BLACK, 0.0, false)
	copper_mat.metallic = 0.48
	var herb_green := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.34, 0.56, 0.32), Vector3(1.0, 1.0, 1.0), 0.92, false, Color.BLACK, 0.0, false)
	var window_sun := _make_lab_sunset_window_mat()
	var sconce_glow := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.78, 0.36), 1.06)
	var cyan_screen := HD2DEnvironment.make_emissive_mat(Color(0.18, 0.76, 0.90), 0.86)
	var amber_glass := StandardMaterial3D.new()
	amber_glass.albedo_color = Color(0.98, 0.72, 0.22, 0.80)
	amber_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber_glass.emission_enabled = true
	amber_glass.emission = Color("#FFB020")
	amber_glass.emission_energy_multiplier = 1.15
	amber_glass.roughness = 0.24

	if TownCraft.PLACES.has(_residence_id):
		var paint := Color(TownCraft.PLACES[_residence_id][2])
		floor_wood.albedo_color = paint.lightened(.38)
		floor_stone.albedo_color = paint.lightened(.18)
		wall_sandstone = HD2DEnvironment.make_interior_plaster_mat(paint.lightened(.56))
		wainscot_oak = HD2DEnvironment.make_interior_wood_mat(paint.darkened(.22),Vector3(5.,1.2,1.))

	# 1. Warm Honey-Oak Floor, Sandstone Ring Apron & Cutaway Sandstone/Timber Walls
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.24, 7.6), Vector3(0.0, -0.12, 0.0), floor_wood)
	HD2DEnvironment.add_box(self, Vector3(4.5, 0.025, 4.1), Vector3(0.35, 0.012, -0.62), floor_stone, false)
	# Crisp 256px Crimson & Gold Woven Runner Carpet from the Lift to the Sparring Ring & Tea Counter
	HD2DFurnitureKit.make_hd2d_flat_rug(self, "rug_grand_crimson_carpet.png", Vector3(-2.65, 0.022, -0.35), Vector2(2.96, 1.44), "MedBay2FRunnerRug")

	HD2DEnvironment.add_box(self, Vector3(11.6, 3.7, 0.28), Vector3(0.0, 1.85, -3.55), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.7, 7.7), Vector3(-5.65, 1.85, 0.0), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.7, 7.7), Vector3(5.65, 1.85, 0.0), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.94, 0.34), Vector3(0.0, 0.47, -3.48), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.94, 7.5), Vector3(-5.58, 0.47, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.94, 7.5), Vector3(5.58, 0.47, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(11.5, 0.16, 0.38), Vector3(0.0, 3.65, -3.48), walnut)
	for px in [-5.35, -3.20, 0.35, 3.00, 5.35]:
		HD2DEnvironment.add_box(self, Vector3(0.20, 3.65, 0.22), Vector3(px, 1.82, -3.42), walnut)

	if not TownCraft.PLACES.has(_residence_id):
		# Tall Sunlit Golden-Hour Sunset Windows (never flat white!) + Soft Volumetric Sunlight Shafts
		for wx in [-2.65, 0.35, 2.45]:
			HD2DEnvironment.add_box(self, Vector3(1.18, 1.12, 0.12), Vector3(wx, 2.38, -3.38), walnut)
			HD2DEnvironment.add_quad_screen(self, Vector2(1.06, 0.98), Vector3(wx, 2.38, -3.31), window_sun)
			add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.10, -2.15), 1.15, 3.6, Vector3(24.0, -18.0, 20.0), Color("#FFE2A4"), 0.13))

	# 2. BACK-LEFT GLOWING AMBER-GLASS LIFT DOWN TO 1F MED-BAY ((-132,-72) -> (-4.125, -2.25))
	var lp := Vector3(-4.18, 0.0, -2.72)
	HD2DEnvironment.add_box(self, Vector3(1.36, 2.46, 0.66), Vector3(lp.x, 1.23, lp.z - 0.18), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.14, 2.44, 0.74), Vector3(lp.x - 0.60, 1.22, lp.z - 0.10), gold_trim)
	HD2DEnvironment.add_box(self, Vector3(0.14, 2.44, 0.74), Vector3(lp.x + 0.60, 1.22, lp.z - 0.10), gold_trim)
	HD2DEnvironment.add_box(self, Vector3(1.40, 0.24, 0.78), Vector3(lp.x, 2.44, lp.z - 0.10), gold_trim)
	HD2DEnvironment.add_box(self, Vector3(0.49, 2.04, 0.08), Vector3(lp.x - 0.25, 1.10, lp.z + 0.16), amber_glass, false)
	HD2DEnvironment.add_box(self, Vector3(0.49, 2.04, 0.08), Vector3(lp.x + 0.25, 1.10, lp.z + 0.16), amber_glass, false)
	HD2DEnvironment.add_box(self, Vector3(0.06, 2.08, 0.12), Vector3(lp.x, 1.10, lp.z + 0.17), gold_trim)
	HD2DEnvironment.add_box(self, Vector3(1.22, 0.07, 0.44), Vector3(lp.x, 0.035, lp.z + 0.40), floor_stone)
	HD2DEnvironment.add_omni_glow(self, Vector3(lp.x, 1.50, lp.z + 0.50), Color(1.0, 0.78, 0.30), 0.75, 3.4)
	# Baked pixel-art 1F Down-Lift Icon Plaque (ZERO floating Label3D!)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.76, 0.48), Vector3(lp.x, 2.48, lp.z + 0.32), _make_plaque_emblem_mat("res://assets/interiors/guild_lift_down_plaque.png"))

	# 3. NORTH-WEST KINDLE GUILD DESK & WARM-LIT SCOUT & RAID BOARD
	# Guild Desk Counter in front of GuildClerkNPC ((-2.56, -1.69)) — tuned low enough so Clerk Lyra's face & shoulders shine clearly!
	var gd_p := Vector3(-2.56, 0.0, -1.26)
	HD2DEnvironment.add_box(self, Vector3(1.52, 0.68, 0.50), Vector3(gd_p.x, 0.34, gd_p.z), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.62, 0.08, 0.58), Vector3(gd_p.x, 0.72, gd_p.z), walnut)
	HD2DEnvironment.add_box(self, Vector3(1.54, 0.10, 0.52), Vector3(gd_p.x, 0.54, gd_p.z), gold_trim)
	# Parchment scroll, brass seal lamp & guild ledger on desk
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.04, 0.24), Vector3(gd_p.x - 0.34, 0.78, gd_p.z), parchment, false)
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.06, 0.22), Vector3(gd_p.x + 0.36, 0.79, gd_p.z), crimson_rug, false)
	HD2DEnvironment.add_box(self, Vector3(0.12, 0.18, 0.12), Vector3(gd_p.x - 0.62, 0.85, gd_p.z - 0.10), sconce_glow, false)
	# Baked pixel-art Kindle Guild Shield Crest Plaque on front counter (ZERO floating Label3D!)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.68, 0.42), Vector3(gd_p.x, 0.44, gd_p.z + 0.275), _make_plaque_emblem_mat("res://assets/interiors/guild_crest_plaque.png"))

	# Warm-Lit Wall Mission & Mass Outbreak Notice Board covered in pinned pixel-art flyers!
	var sb_p := Vector3(-1.32, 1.56, -3.32)
	HD2DEnvironment.add_box(self, Vector3(1.56, 1.10, 0.10), sb_p, walnut)
	var flyers_mat := StandardMaterial3D.new()
	var flyers_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/guild_notice_board_flyers.png")
	if flyers_tex != null:
		flyers_mat.albedo_texture = flyers_tex
	flyers_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	flyers_mat.roughness = 0.90
	HD2DEnvironment.add_quad_screen(self, Vector2(1.44, 0.98), sb_p + Vector3(0.0, 0.0, 0.06), flyers_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.64, 0.40), sb_p + Vector3(0.0, 0.72, 0.08), _make_plaque_emblem_mat("res://assets/interiors/guild_crest_plaque.png"))
	HD2DEnvironment.add_omni_glow(self, sb_p + Vector3(0.0, 0.45, 0.42), Color(1.0, 0.86, 0.54), 0.55, 2.6)

	# 4. CENTER-NORTH RECESSED HOLOGRAPHIC PB RANKED SPARRING RING
	var ring_c := Vector3(0.35, 0.0, -0.68)
	# Outer brass bevel + dark slate recessed arena disc
	var outer_disc := MeshInstance3D.new()
	var od_cyl := CylinderMesh.new()
	od_cyl.top_radius = 1.68
	od_cyl.bottom_radius = 1.72
	od_cyl.height = 0.05
	od_cyl.radial_segments = 24
	outer_disc.mesh = od_cyl
	outer_disc.position = Vector3(ring_c.x, 0.025, ring_c.z)
	outer_disc.material_override = gold_trim
	outer_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outer_disc)

	var inner_disc := MeshInstance3D.new()
	var id_cyl := CylinderMesh.new()
	id_cyl.top_radius = 1.54
	id_cyl.bottom_radius = 1.54
	id_cyl.height = 0.06
	id_cyl.radial_segments = 24
	inner_disc.mesh = id_cyl
	inner_disc.position = Vector3(ring_c.x, 0.028, ring_c.z)
	inner_disc.material_override = dark_slate
	inner_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inner_disc)

	# Center Poké-Ball tactical line & glowing translucent amber hologram perimeter ring!
	var holo_mat := StandardMaterial3D.new()
	holo_mat.albedo_color = Color(1.0, 0.74, 0.24, 0.42)
	holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo_mat.emission_enabled = true
	holo_mat.emission = ServicePlan.clinic(_residence_id).dye
	holo_mat.emission_energy_multiplier = 1.15
	holo_mat.roughness = 0.22
	holo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sparring_ring_mat = holo_mat

	var holo_torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.46
	tm.outer_radius = 1.56
	tm.rings = 24
	tm.ring_segments = 8
	holo_torus.mesh = tm
	holo_torus.position = Vector3(ring_c.x, 0.14, ring_c.z)
	holo_torus.material_override = holo_mat
	holo_torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holo_torus)

	var center_dot := MeshInstance3D.new()
	var cd_tm := TorusMesh.new()
	cd_tm.inner_radius = 0.24
	cd_tm.outer_radius = 0.30
	cd_tm.rings = 16
	cd_tm.ring_segments = 6
	center_dot.mesh = cd_tm
	center_dot.position = Vector3(ring_c.x, 0.062, ring_c.z)
	center_dot.material_override = holo_mat
	center_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(center_dot)
	HD2DEnvironment.add_box(self, Vector3(2.96, 0.02, 0.05), Vector3(ring_c.x, 0.062, ring_c.z), holo_mat, false)

	# 4 Brass Corner Hologram Pylons framing the Sparring Ring
	var pylon_offsets: Array[Vector3] = [Vector3(-1.26, 0.0, -1.26), Vector3(1.26, 0.0, -1.26), Vector3(-1.26, 0.0, 1.26), Vector3(1.26, 0.0, 1.26)]
	for p_off in pylon_offsets:
		var pp: Vector3 = ring_c + p_off
		HD2DEnvironment.add_box(self, Vector3(0.18, 0.54, 0.18), Vector3(pp.x, 0.27, pp.z), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.12, 0.14, 0.12), Vector3(pp.x, 0.60, pp.z), sconce_glow, false)
	_sparring_ring_light = HD2DEnvironment.add_omni_glow(self, Vector3(ring_c.x, 0.85, ring_c.z), Color(1.0, 0.78, 0.34), 0.72, 4.2)

	# Referee Podium behind north edge of ring (SparringRingAttendant stands right behind at (0.31, -2.31))
	HD2DEnvironment.add_box(self, Vector3(0.86, 0.58, 0.34), Vector3(0.31, 0.29, -1.96), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.92, 0.06, 0.40), Vector3(0.31, 0.61, -1.96), gold_trim)

	# 2 Sculpted Round Challenger Cafe Tables + Plush Crimson Lounge Booth Benches!
	for center in ServicePlan.tables(_residence_id):
		var ct_p := _map_2d_to_3d(center)
		HD2DFurnitureKit.build_pedestal_cafe_table(self, ct_p, 0.36, 0.56, walnut, wainscot_oak)
		HD2DFurnitureKit.build_lounge_bench(self, Vector3(ct_p.x, 0.0, ct_p.z + 0.64), 0.98, 0.44, 180.0, walnut, crimson_rug)

	# Cozy HD-2D Carved Stone Fireplace & Crackling Hearth along the North-East Wall!
	HD2DFurnitureKit.build_stone_fireplace(self, Vector3(1.75, 0.0, -3.14), 1.92)

	# 5. NORTH-EAST REMOTE ARENA TERMINAL ((118,-64) -> (3.69, -2.00)) — crisp unshaded pixel-art grid CRT screen!
	var tp := Vector3(3.69, 0.0, -2.26)
	HD2DEnvironment.add_box(self, Vector3(1.12, 0.92, 0.66), Vector3(tp.x, 0.46, tp.z), dark_slate)
	HD2DEnvironment.add_box(self, Vector3(1.20, 0.08, 0.72), Vector3(tp.x, 0.95, tp.z), gold_trim)
	HD2DEnvironment.add_box(self, Vector3(0.92, 0.66, 0.16), Vector3(tp.x, 1.32, tp.z - 0.18), dark_slate)
	var remote_pc_mat := HD2DEnvironment.make_pc_screen_mat()
	remote_pc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	HD2DEnvironment.add_quad_screen(self, Vector2(0.76, 0.50), Vector3(tp.x, 1.32, tp.z - 0.095), remote_pc_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(tp.x, 1.36, tp.z + 0.30), Color(0.24, 0.84, 0.96), 0.62, 3.0)
	# Baked pixel-art Remote Arena Holo-Rings Plaque (ZERO floating Label3D!)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.76, 0.46), Vector3(tp.x, 1.88, tp.z - 0.12), _make_plaque_emblem_mat("res://assets/interiors/guild_arena_plaque.png"))

	# 6. EAST WING RELIC APPRAISER SCHOLAR'S DESK (RelicAppraiserNPC at (3.69, 0.375))
	var ap_desk := Vector3(4.55, 0.0, 0.42)
	HD2DEnvironment.add_box(self, Vector3(0.92, 0.78, 2.05), Vector3(ap_desk.x, 0.39, ap_desk.z), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.00, 0.09, 2.15), Vector3(ap_desk.x, 0.82, ap_desk.z), walnut)
	# Cluttered scholar items: stacked leather tomes, glowing amber relic shard, magnifying lens & sculpted brass lamp!
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.18, 0.24), Vector3(ap_desk.x - 0.12, 0.96, ap_desk.z - 0.62), crimson_rug)
	HD2DEnvironment.add_box(self, Vector3(0.26, 0.12, 0.22), Vector3(ap_desk.x - 0.10, 1.10, ap_desk.z - 0.60), gold_trim)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.04, 0.28), Vector3(ap_desk.x - 0.14, 0.89, ap_desk.z + 0.02), parchment, false)
	var relic_gem := HD2DEnvironment.build_amber_crystal_cluster(Vector3(ap_desk.x - 0.10, 0.87, ap_desk.z + 0.56), 0.30, true)
	add_child(relic_gem)
	var m2_pal := { "walnut": walnut, "brass": gold_trim }
	ExtendedRooms._add_brass_desk_lamp(self, Vector3(ap_desk.x + 0.14, 0.86, ap_desk.z - 0.18), m2_pal, Color("#FFD274"))
	HD2DEnvironment.add_omni_glow(self, Vector3(ap_desk.x - 0.10, 1.32, ap_desk.z + 0.15), Color(1.0, 0.80, 0.36), 0.72, 3.2)
	# Sculpted 3D Relic Bookshelf along East Wall behind the desk
	HD2DFurnitureKit.build_bookshelf_3d(self, Vector3(5.30, 0.0, ap_desk.z), 1.88, 1.82, 0.48, wainscot_oak, walnut, 2, -90.0)

	# 7. SOUTH-WEST COZY AMBER-TEA COUNTER & 2 SITTABLE BAR STOOLS!
	# Open-top timber bar so the Guild Desk & 1F Lift stay 100% unobstructed, with hanging herbs & tea shelf on the West Wall!
	var tea_c := Vector3(-3.31, 0.0, 1.66)
	HD2DEnvironment.add_box(self, Vector3(2.12, 0.68, 0.46), Vector3(tea_c.x, 0.34, tea_c.z), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(2.24, 0.08, 0.56), Vector3(tea_c.x, 0.72, tea_c.z), walnut)
	HD2DEnvironment.add_box(self, Vector3(2.14, 0.09, 0.48), Vector3(tea_c.x, 0.52, tea_c.z), gold_trim)
	# Hand-crafted HD-2D Wall Herb Shelf mounted cleanly on the West Wall beside Tea Master!
	HD2DFurnitureKit.make_hd2d_wall_prop(self, "herb_wall_shelf.png", Vector3(-5.34, 1.66, 1.38), 1.48, 90.0, "MedBay2FHerbShelf")
	# Hand-crafted HD-2D Copper Teapot Sprite3D, glowing amber teacups & Paleo-Biscuit tray on bar top (ZERO SphereMesh!)
	var pot_mi := Sprite3D.new()
	pot_mi.name = "GuildTeaCopperKettleHD2D"
	pot_mi.set_meta("no_contact_shadow", true)
	pot_mi.texture = HD2DEnvironment.load_pixel_tex("res://assets/sprites/items/overworld_hd2d/item_copper_kettle.png")
	pot_mi.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pot_mi.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	pot_mi.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pot_mi.shaded = false
	pot_mi.pixel_size = 0.011
	pot_mi.position = Vector3(tea_c.x - 0.52, 0.90, tea_c.z)
	add_child(pot_mi)
	for cup_x in [-3.74, -2.88]:
		HD2DEnvironment.add_box(self, Vector3(0.10, 0.10, 0.10), Vector3(cup_x, 0.82, tea_c.z + 0.06), amber_glass, false)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.04, 0.22), Vector3(tea_c.x + 0.04, 0.79, tea_c.z), gold_trim, false)
	HD2DEnvironment.add_omni_glow(self, Vector3(tea_c.x, 1.38, tea_c.z + 0.10), Color(1.0, 0.80, 0.42), 0.70, 3.4)
	# Baked pixel-art Steaming Amber-Tea Plaque (ZERO floating Label3D!)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.68, 0.42), Vector3(tea_c.x, 0.44, tea_c.z + 0.255), _make_plaque_emblem_mat("res://assets/interiors/guild_tea_plaque.png"))

	# 2 Sculpted 4-Legged Wooden Bar Stools with Brass Foot-Ring & Cushioned Seats!
	for sx in [-3.75, -2.875]:
		HD2DFurnitureKit.build_bar_stool(self, Vector3(sx, 0.0, 2.125), walnut, crimson_rug)

	# 8. Hand-Crafted HD-2D Potted Prehistoric Cycad Ferns & Celadon Monsteras + Warm Brass Wall Lanterns
	var m2_pots: Array[Vector3] = [Vector3(-5.05, 0.0, 0.15), Vector3(4.95, 0.0, -2.75), Vector3(4.95, 0.0, 2.55)]
	for m2i in range(m2_pots.size()):
		HD2DFurnitureKit.build_potted_plant(self, m2_pots[m2i], m2i % 2, 1.08)

	for lx in [-5.42, 5.42]:
		for lz in [-1.50, 1.50]:
			HD2DEnvironment.add_box(self, Vector3(0.14, 0.24, 0.16), Vector3(lx, 1.76, lz), sconce_glow, false)
			HD2DEnvironment.add_box(self, Vector3(0.18, 0.08, 0.22), Vector3(lx, 1.62, lz), gold_trim)
	HD2DEnvironment.add_omni_glow(self, Vector3(-3.8, 2.0, -0.2), Color(1.0, 0.85, 0.56), 0.65, 5.4)
	HD2DEnvironment.add_omni_glow(self, Vector3(3.8, 2.0, -0.2), Color(1.0, 0.85, 0.56), 0.65, 5.4)


func _build_battle_dojo_diorama() -> void:
	var plan := ServicePlan.school(_residence_id)
	_build_bay(plan.divider, plan.dye, plan.focus, plan.display)
	## Authentic Martial & Tactical HD-2D Battle Dojo Training Hall (Octopath × Pokémon Scarlet & Violet):
	##  1. Center Sparring Mat: Woven pixel-art tatami mat with crisp arena boundary lines & overhead warm lanterns.
	##  2. Equipment & Study Perimeter: Tactical Chalkboard (Type Triangle + EV/Pokérus charts), carved oak
	##     training dummies & wooden bo-staff rack, hanging canvas punching sandbag, folded towels bench, and
	##     Berry-Tea Hydration Station with steaming copper kettle (GPUParticles3D!).
	##  3. Trophy & Honor Wall: Baked pixel-art Dojo Crest plaque (ZERO Label3Ds!), framed Apex Trial Emblems,
	##     swaying crimson/gold honor banners (sway shader), warm golden-hour windows & sunlit dust motes!
	var floor_wood := HD2DEnvironment.make_pixel_mat("res://assets/interiors/dojo_soft_wood_floor.png", Color(0.96, 0.92, 0.86), Vector3(5.0, 3.6, 1.0), 0.88, true)
	var wall_plaster := HD2DEnvironment.make_interior_plaster_mat(Color(0.87, 0.81, 0.70))
	var cedar := HD2DEnvironment.make_interior_wood_mat(Color(0.46, 0.30, 0.17), Vector3(4.5, 1.4, 1.0))
	var walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.28, 0.17, 0.10), Vector3(2.2, 2.0, 1.0))
	var brass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.30), Vector3.ONE, 0.44, true)
	brass.metallic = 0.36
	var crimson := HD2DEnvironment.make_velvet_mat(false)
	var cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.95, 0.92, 0.85))
	var canvas_bag := HD2DEnvironment.make_interior_plaster_mat(Color(0.76, 0.68, 0.54))
	var copper := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.46, 0.22), Vector3.ONE, 0.36, true)
	copper.metallic = 0.46
	var lantern_glow := HD2DEnvironment.make_emissive_mat(Color("#FFC658"), 1.25)
	var sunset_win := _make_lab_sunset_window_mat()

	# 1. Softened Timber Floor, Perimeter Walls & Golden-Hour Shoji Windows + Volumetric Light Shafts
	var dojo_fl_nd := HD2DEnvironment.add_box(self, Vector3(11.4, 0.24, 7.6), Vector3(0.0, -0.12, 0.0), floor_wood)
	dojo_fl_nd.name = "DojoWoodFloor"
	HD2DEnvironment.add_box(self, Vector3(11.6, 3.7, 0.28), Vector3(0.0, 1.85, -3.55), wall_plaster)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.7, 7.7), Vector3(-5.65, 1.85, 0.0), wall_plaster)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.7, 7.7), Vector3(5.65, 1.85, 0.0), wall_plaster)
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.94, 0.34), Vector3(0.0, 0.47, -3.48), cedar)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.94, 7.5), Vector3(-5.58, 0.47, 0.0), cedar)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.94, 7.5), Vector3(5.58, 0.47, 0.0), cedar)
	HD2DEnvironment.add_box(self, Vector3(11.5, 0.16, 0.38), Vector3(0.0, 3.65, -3.48), walnut)
	for px in [-5.35, -2.55, 2.55, 5.35]:
		HD2DEnvironment.add_box(self, Vector3(0.20, 3.65, 0.22), Vector3(px, 1.82, -3.42), walnut)

	if not TownCraft.PLACES.has(_residence_id):
		# Golden-Hour Sunset Windows flanking the Honor Wall + Volumetric Shafts!
		for wx in [-3.85, 3.85]:
			HD2DEnvironment.add_box(self, Vector3(1.36, 1.18, 0.12), Vector3(wx, 2.48, -3.38), walnut)
			HD2DEnvironment.add_quad_screen(self, Vector2(1.22, 1.04), Vector3(wx, 2.48, -3.31), sunset_win)
			add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.15, -2.10), 1.32, 3.8, Vector3(24.0, -18.0, 20.0), Color("#FFE2A4"), 0.14))

		# Woven South Welcome Mat
	var mat_mi := MeshInstance3D.new()
	var mat_qm := QuadMesh.new()
	mat_qm.size = Vector2(1.56, 0.84)
	mat_mi.mesh = mat_qm
	mat_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mat_mi.position = Vector3(0.0, 0.025, 3.12)
	mat_mi.material_override = _make_woven_welcome_mat()
	mat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mat_mi)

	# Each school trains in a different formation.
	var mat := "rug_dojo_tatami_arena.png"
	if _residence_id == "tideglass_battle_dojo":
		for sign_x in [-1,1]:
			HD2DFurnitureKit.make_hd2d_flat_rug(self, mat, Vector3(sign_x * 1.43,0.032,-0.35),Vector2(2.55,2.7),"TideRing")
	elif _residence_id == "rimwatch_tournament_tent":
		HD2DFurnitureKit.make_hd2d_flat_rug(self, "rug_pokeball_woven.png", Vector3(0,0.032,0.08),Vector2(4.05,4.05),"FinalRing")
	else:
		var angle := -0.22 if _residence_id == "fernhollow_battle_dojo" else 0.22
		var ring := _fixture("DrillLane", Vector2.ZERO)
		ring.rotation.y = -angle
		HD2DEnvironment.add_box(ring, Vector3(5.24,0.035,2.82), Vector3(0,0.017,0), walnut, false)
		HD2DFurnitureKit.make_hd2d_flat_rug(ring, mat, Vector3(0,0.04,0),Vector2(5.16,2.74),"SparringMat")

	# Warm Hanging Paper-and-Brass Overhead Dojo Lanterns framing the Sparring Mat!
	for lx in [-1.85, 1.85]:
		HD2DEnvironment.add_box(self, Vector3(0.06, 0.65, 0.06), Vector3(lx, 3.35, -0.35), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.32, 0.42, 0.32), Vector3(lx, 2.86, -0.35), lantern_glow, false)
		HD2DEnvironment.add_box(self, Vector3(0.36, 0.06, 0.36), Vector3(lx, 3.08, -0.35), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.36, 0.06, 0.36), Vector3(lx, 2.64, -0.35), walnut)
		HD2DEnvironment.add_omni_glow(self, Vector3(lx, 2.55, -0.25), Color("#FFD078"), 0.88, 5.2)

	# 3. NORTH TROPHY & HONOR WALL: Seated Master Dais, Baked Dojo Crest Plaque, Framed Apex Emblems & Swaying Banners!
	# Master Kenji's Low Timber Dais & Crimson Meditation Cushion ((0, -70) -> (0.0, 0, -2.19))
	HD2DEnvironment.add_box(self, Vector3(2.35, 0.14, 1.15), Vector3(0.0, 0.07, -2.22), cedar)
	HD2DEnvironment.add_box(self, Vector3(0.84, 0.08, 0.72), Vector3(0.0, 0.17, -2.19), crimson)
	# Baked Pixel-Art Dojo Wall Crest Plaque centered above Master Kenji (ZERO floating Label3D!)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.48, 0.94), Vector3(0.0, 2.46, -3.35), _make_plaque_emblem_mat("res://assets/interiors/dojo_wall_emblem.png"))
	# Gently Swaying Woven Crimson & Gold Apex Honor Banners hanging from the rafters!
	for bx in [-1.62, 1.62]:
		var ban_q := HD2DEnvironment.make_swaying_prop_quad(
			"res://assets/interiors/dojo_honor_banner.png",
			Vector2(0.86, 1.72),
			Vector3(bx, 2.18, -3.26),
			true,
			bx * 1.1,
			0.024
		)
		ban_q.name = "DojoHonorBanner_" + ("L" if bx < 0.0 else "R")
		add_child(ban_q)
	# Framed Apex Trial Emblems row along North Wall
	for ei in range(3):
		var ex: float = -0.68 + float(ei) * 0.68
		HD2DEnvironment.add_box(self, Vector3(0.42, 0.42, 0.06), Vector3(ex, 1.56, -3.36), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.28, 0.28, 0.07), Vector3(ex, 1.56, -3.34), brass if ei == 1 else crimson, false)

	# 4. WEST EQUIPMENT & STUDY PERIMETER: Tactical Chalkboard, Oak Training Dummies & Hanging Sandbag!
	# Tactical Chalkboard ((-116, -72) -> (-3.62, -2.25) mounted visibly on NW wall!)
	var cb_mat := StandardMaterial3D.new()
	var cb_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/dojo_tactical_chalkboard.png")
	if cb_tex != null:
		cb_mat.albedo_texture = cb_tex
	cb_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cb_mat.roughness = 0.88
	HD2DEnvironment.add_box(self, Vector3(1.88, 1.24, 0.10), Vector3(-3.62, 1.50, -3.34), walnut)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.76, 1.14), Vector3(-3.62, 1.50, -3.28), cb_mat)

	# Two HD-2D Carved Wing-Chun Martial Training Dummies + Heavy Hanging Punching Sandbag Stand (cleanly spaced!)
	for dz in [-1.18, -0.22]:
		HD2DFurnitureKit.make_hd2d_prop_sprite(self, "dojo_training_dummy.png", Vector3(-4.24, 0.0, dz), 0.88, 1.48, -8.0, dz > -0.5, Vector2(0.78, 0.56), 0.42, "DojoTrainingDummySprite")
	# HD-2D Heavy Hanging Canvas Punching Sandbag on Carved Timber Gallows Frame (SW corner clear of dummies!)
	HD2DFurnitureKit.make_hd2d_prop_sprite(self, "dojo_sandbag_stand.png", Vector3(-4.18, 0.0, 1.54), 1.56, 1.66, -8.0, false, Vector2(1.52, 0.76), 0.46, "DojoSandbagStandSprite")

	# 5. EAST HYDRATION & BERRY-TEA STATION (Steaming Copper Kettle GPUParticles3D!) + Towels Rest Bench!
	var ts_p := Vector3(3.88, 0.0, -1.75)
	HD2DEnvironment.add_box(self, Vector3(1.18, 0.72, 0.72), Vector3(ts_p.x, 0.36, ts_p.z), cedar)
	HD2DEnvironment.add_box(self, Vector3(1.26, 0.08, 0.78), Vector3(ts_p.x, 0.76, ts_p.z), walnut)
	# Steaming HD-2D Copper Berry-Tea Kettle Sprite3D + Ceramic Cups + Stacked Towels (ZERO SphereMesh!)
	var ket := Sprite3D.new()
	ket.name = "DojoCopperKettleHD2D"
	ket.set_meta("no_contact_shadow", true)
	ket.texture = HD2DEnvironment.load_pixel_tex("res://assets/sprites/items/overworld_hd2d/item_copper_kettle.png")
	ket.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ket.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	ket.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	ket.shaded = false
	ket.pixel_size = 0.012
	ket.position = Vector3(ts_p.x - 0.24, 0.96, ts_p.z)
	add_child(ket)
	var ket_steam := HD2DEnvironment.build_chimney_smoke_gpu(Vector3(ts_p.x - 0.24, 1.08, ts_p.z), 0.62, true)
	ket_steam.name = "DojoKettleSteamGPU"
	add_child(ket_steam)
	HD2DEnvironment.add_box(self, Vector3(0.11, 0.10, 0.11), Vector3(ts_p.x + 0.18, 0.85, ts_p.z + 0.10), cream, false)
	HD2DEnvironment.add_box(self, Vector3(0.11, 0.10, 0.11), Vector3(ts_p.x + 0.36, 0.85, ts_p.z - 0.04), cream, false)
	# Folded Cotton Training Towels stacked on the East Rest Bench ((124, 48) -> (3.88, 1.50))
	HD2DEnvironment.add_box(self, Vector3(0.74, 0.38, 1.18), Vector3(3.88, 0.19, 1.50), cedar)
	HD2DEnvironment.add_box(self, Vector3(0.80, 0.08, 1.24), Vector3(3.88, 0.42, 1.50), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.10, 0.24), Vector3(3.92, 0.51, 1.84), cream, false)
	HD2DEnvironment.add_box(self, Vector3(0.30, 0.10, 0.22), Vector3(3.92, 0.61, 1.84), crimson, false)

	# 6. EAST WALL VISUAL BALANCE (HD-2D Bo-Staff & Scroll Weapon Rack + Hydration Barrel + Discipline Scroll!)
	HD2DFurnitureKit.make_hd2d_prop_sprite(self, "dojo_weapon_rack.png", Vector3(4.56, 0.0, -0.44), 1.16, 1.72, -8.0, false, Vector2(1.10, 0.72), 0.42, "DojoEquipmentRackSprite")

	var barrel_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/dojo_water_barrel.png")
	if barrel_tex != null:
		var bar_sp := Sprite3D.new()
		bar_sp.name = "DojoWaterBarrelSprite"
		bar_sp.texture = barrel_tex
		bar_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bar_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		bar_sp.alpha_scissor_threshold = 0.50
		bar_sp.shaded = true
		bar_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		bar_sp.pixel_size = 1.26 / 52.0
		bar_sp.offset = Vector2(0.0, 25.0)
		bar_sp.position = Vector3(4.46, 0.02, 0.52)
		add_child(bar_sp)
		HD2DEnvironment.add_ground_shadow_decal(self, Vector3(4.46, 0.015, 0.52), Vector2(1.12, 0.76), 0.44)

	# Hanging Parchment & Crimson-Silk Dojo Discipline Scroll mounted flat on the East wall!
	var scroll_mat := StandardMaterial3D.new()
	var scroll_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/dojo_training_scroll.png")
	if scroll_tex != null:
		scroll_mat.albedo_texture = scroll_tex
	scroll_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	scroll_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	scroll_mat.alpha_scissor_threshold = 0.5
	scroll_mat.roughness = 0.88
	var scroll_nd := HD2DEnvironment.add_quad_screen(self, Vector2(0.92, 1.28), Vector3(5.46, 2.04, 0.04), scroll_mat, Vector3(0.0, -90.0, 0.0))
	scroll_nd.name = "DojoRightWallScroll"

	# Corner HD-2D Potted Prehistoric Cycad Ferns & Celadon Monsteras (zero blocky crimson cubes!)
	HD2DFurnitureKit.build_potted_plant(self, Vector3(-4.52, 0.0, 2.52), 0, 1.06)
	HD2DFurnitureKit.build_potted_plant(self, Vector3(4.52, 0.0, 2.52), 1, 1.06)


func _build_tech_mart_diorama() -> void:
	var plan := ServicePlan.market(_residence_id)
	_build_bay(plan.divider, plan.dye, plan.focus, plan.display)
	var till := _fixture("Till", plan.clerk - Vector2(-56,-30))
	## Authentic Pokémon Scarlet & Violet × Octopath HD-2D Trading Post / Tech-Mart Interior:
	##  - Softened honey-oak floor planks, golden-hour curtained windows with warm sunlight shafts,
	##    baked pixel-art Trading Post Crest plaque (ZERO Label3Ds!), woven welcome mat, and
	##  - 3 Distinct Stocked Visual Sections:
	##    1. Capture Orb Display (color-coded orb tiers gleaming behind illuminated glass)
	##    2. Medicine & Berry Counter (potions, revives & overflowing fresh fruit crates)
	##    3. Field Gear Corner (expedition backpacks, glowing Amber Lures & Repels)!
	var floor_wood := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", _district_finish(Color(0.92, 0.86, 0.78)), Vector3(4.4, 3.2, 1.0), 0.88, true)
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(_district_finish(Color(0.78, 0.71, 0.59), true))
	var wainscot := HD2DEnvironment.make_interior_wood_mat(Color(0.46, 0.32, 0.18), Vector3(3.6, 1.2, 1.0))
	var walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.28, 0.18, 0.11), Vector3(2.0, 2.0, 1.0))
	var brass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.30), Vector3.ONE, 0.42, true)
	brass.metallic = 0.36
	var teal_trim := StandardMaterial3D.new()
	teal_trim.albedo_color = plan.dye.darkened(.16)
	teal_trim.roughness = 0.88
	var cream_awning := HD2DEnvironment.make_interior_plaster_mat(Color(0.90, 0.85, 0.74))
	var slate_board := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color("#1C242C"), Vector3.ONE, 0.86, false)
	var curt_win := _make_curtained_sunset_window_mat()

	_finish_wing(plan,3.98,2.76,walnut,brass)
	# 1. Softened Floor, Cutaway Walls, Curtained Sunset Windows & Woven Welcome Mat
	HD2DEnvironment.add_box(self, Vector3(8.4, 0.24, 6.2), Vector3(0.0, -0.12, 0.0), floor_wood)
	HD2DEnvironment.add_box(self, Vector3(8.6, 3.25, 0.26), Vector3(0.0, 1.62, -2.95), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.26, 3.25, 6.3), Vector3(-4.15, 1.62, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(0.26, 3.25, 6.3), Vector3(4.15, 1.62, 0.0), wall_cream)
	HD2DEnvironment.add_box(self, Vector3(8.4, 0.88, 0.30), Vector3(0.0, 0.44, -2.88), wainscot)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.88, 6.1), Vector3(-4.08, 0.44, 0.0), wainscot)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.88, 6.1), Vector3(4.08, 0.44, 0.0), wainscot)
	HD2DEnvironment.add_box(self, Vector3(8.5, 0.14, 0.34), Vector3(0.0, 3.20, -2.88), walnut)
	# Vertical walnut wall pilasters & chair-rail trim for authentic Octopath HD-2D room framing!
	for mx_p in [-3.98, -1.22, 1.22, 3.98]:
		HD2DEnvironment.add_box(self, Vector3(0.14, 3.16, 0.18), Vector3(mx_p, 1.58, -2.82), walnut)
	HD2DEnvironment.add_box(self, Vector3(8.42, 0.06, 0.34), Vector3(0.0, 0.91, -2.86), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.06, 6.12), Vector3(-4.06, 0.91, 0.0), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.06, 6.12), Vector3(4.06, 0.91, 0.0), walnut)

	if not TownCraft.PLACES.has(_residence_id):
		# Golden-Hour Curtained Windows + Sunlight Shafts + Baked Trading Post Emblem Plaque (ZERO Label3Ds!)
		for wx in [-2.35, 2.35]:
			HD2DEnvironment.add_quad_screen(self, Vector2(1.36, 1.02), Vector3(wx, 1.98, -2.78), curt_win)
			add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 1.95, -1.75), 1.24, 3.3, Vector3(24.0, -18.0, 20.0), Color("#FFE2A4"), 0.13))
	HD2DEnvironment.add_quad_screen(self, Vector2(1.28, 0.82), Vector3(0.0, 2.02, -2.78), _make_plaque_emblem_mat("res://assets/interiors/mart_crest_plaque.png"))

	var mat_mi := MeshInstance3D.new()
	var mat_qm := QuadMesh.new()
	mat_qm.size = Vector2(1.42, 0.78)
	mat_mi.mesh = mat_qm
	mat_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mat_mi.position = Vector3(0.0, 0.025, 2.52)
	mat_mi.material_override = _make_woven_welcome_mat()
	mat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mat_mi)

	# 2. Left Checkout Counter (TechMartClerk at (-56, -30) -> (-1.75, -0.94))
	HD2DEnvironment.add_box(till, Vector3(2.25, 0.78, 0.56), Vector3(-1.75, 0.39, -0.78), wainscot)
	HD2DEnvironment.add_box(till, Vector3(2.34, 0.08, 0.64), Vector3(-1.75, 0.82, -0.78), walnut)
	HD2DEnvironment.add_box(till, Vector3(2.28, 0.12, 0.58), Vector3(-1.75, 0.62, -0.78), teal_trim)
	# Brass Shop Register & Sculpted Brass Banker's Counter Lamp + Classic Cobalt & Cream Shop Counter Awning!
	HD2DEnvironment.add_box(till, Vector3(0.36, 0.24, 0.28), Vector3(-1.25, 0.98, -0.78), brass)
	var mart_pal := { "walnut": walnut, "brass": brass }
	ExtendedRooms._add_brass_desk_lamp(till, Vector3(-2.45, 0.86, -0.78), mart_pal, Color("#FFD274"))
	# Slim brass awning stanchions + striped cobalt-and-cream shop canopy framing the checkout clerk!
	for apx in [-2.78, -0.72]:
		var pst := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.028
		pcyl.bottom_radius = 0.034
		pcyl.height = 1.06
		pcyl.radial_segments = 8
		pst.mesh = pcyl
		pst.position = Vector3(apx, 1.38, -0.56)
		pst.material_override = brass
		till.add_child(pst)
	for asi in range(6):
		var ax := -2.62 + float(asi) * 0.35
		var amat := teal_trim if (asi % 2 == 0) else cream_awning
		var slp := HD2DEnvironment.add_box(till, Vector3(0.34, 0.07, 0.58), Vector3(ax, 1.94, -0.74), amat)
		slp.rotation_degrees.x = 16.0
		HD2DEnvironment.add_box(till, Vector3(0.34, 0.12, 0.06), Vector3(ax, 1.82, -0.46), amat, false)
	# Framed "Daily Specials" Chalkboard Menu mounted cleanly on the West Wall beside the checkout counter!
	HD2DEnvironment.add_box(self, Vector3(0.06, 0.64, 0.92), Vector3(-4.00, 1.82, -1.62), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.07, 0.52, 0.80), Vector3(-3.98, 1.82, -1.62), slate_board, false)
	for ch_y in [1.94, 1.82, 1.70]:
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.04, 0.54), Vector3(-3.97, ch_y, -1.62), cream_awning, false)
	HD2DEnvironment.add_omni_glow(till, Vector3(-1.75, 1.55, -0.35), Color("#FFD27C"), 0.72, 4.2)

	# 3. SECTION A: HD-2D MEDICINE, POTION & BERRY RETAIL SHELF (tall unit cleanly behind glass showcase!)
	HD2DFurnitureKit.make_hd2d_prop_sprite(self, "mart_medicine_shelf.png", _map_2d_to_3d(plan.med), 2.10, 1.76, -8.0, false, Vector2(2.10, 0.84), 0.42, "MartMedicineShelfHD2D")

	# 4. SECTION B: HD-2D ILLUMINATED CAPTURE ORB GLASS SHOWCASE (low glass case in foreground — zero occlusion!)
	HD2DFurnitureKit.make_hd2d_prop_sprite(self, "mart_orb_showcase.png", _map_2d_to_3d(plan.orb), 2.10, 1.28, -12.0, false, Vector2(2.12, 0.86), 0.42, "MartOrbShowcaseHD2D")
	HD2DEnvironment.add_omni_glow(self, _map_2d_to_3d(plan.orb) + Vector3(0,1.28,0.20), Color("#B8E6FF"), 0.56, 3.2)

	# 5. SECTION C: HD-2D EXPEDITION FIELD GEAR RACK ((-84, 26) -> (-2.74, 0.92))!
	HD2DFurnitureKit.make_hd2d_prop_sprite(self, "mart_field_gear_rack.png", _map_2d_to_3d(plan.gear), 1.56, 1.52, -10.0, false, Vector2(1.52, 0.78), 0.42, "MartFieldGearRackHD2D")
	HD2DEnvironment.add_omni_glow(self, _map_2d_to_3d(plan.gear) + Vector3(0,1.48,0.20), Color("#FFC85E"), 0.56, 3.0)

	# 6. Cozy Shopper Runner Rug, Framed Side-Wall Posters & Warm Brass Wall Sconces!
	var mart_full_pal := ExtendedRooms._palette()
	ExtendedRooms._add_woven_rug(self, Vector3(-0.08, 0.0, 0.82), Vector2(1.18, 2.35), mart_full_pal, "teal")
	ExtendedRooms._add_framed_art(self, Vector3(-4.00, 1.92, -0.45), Vector2(1.08, 0.78), "res://assets/interiors/house_2f/map_kindle_isles.png", mart_full_pal, 90.0)
	ExtendedRooms._add_framed_art(self, Vector3(4.00, 1.92, -0.45), Vector2(1.08, 0.78), _poster_path_override if not _poster_path_override.is_empty() else "res://assets/interiors/lab_paleo_chart.png", mart_full_pal, -90.0)
	ExtendedRooms._add_wall_sconce(self, Vector3(-4.00, 1.96, 1.25), 90.0, mart_full_pal, Color("#FFD074"), true)
	ExtendedRooms._add_wall_sconce(self, Vector3(4.00, 1.96, 1.25), -90.0, mart_full_pal, Color("#FFD074"), true)

	# Corner HD-2D Potted Prehistoric Ferns + Cozy Wooden Tasting Cafe Table + Pendulum Wall Clock!
	HD2DFurnitureKit.build_potted_plant(self, Vector3(-3.55, 0.0, 2.25), 0, 1.02)
	HD2DFurnitureKit.build_potted_plant(self, Vector3(3.55, 0.0, 2.25), 1, 1.02)
	# HD-2D Carved Pendulum Wall Clock mounted cleanly on the East Wall!
	HD2DFurnitureKit.make_hd2d_wall_prop(self, "wall_clock_pendulum.png", Vector3(3.98, 2.24, 0.68), 0.56, -90.0, "TechMartWallClock")
	var pen_cols: Array[Color] = [Color("#2CA6B8"), Color("#E89B34"), Color("#D44A42"), Color("#48B872")]
	for pni in range(7):
		var px_p: float = -2.70 + float(pni) * 0.90
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = pen_cols[pni % pen_cols.size()]
		pmat.roughness = 0.88
		HD2DEnvironment.add_box(self, Vector3(0.32, 0.36, 0.03), Vector3(px_p, 2.86, -2.35), pmat, false)
	HD2DEnvironment.add_box(self, Vector3(6.2, 0.04, 0.04), Vector3(0.0, 3.06, -2.35), brass, false)
