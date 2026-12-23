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
	## Continuous 2-story split-level elevation mapping matching ValenciusLabInterior's tight colliders:
	##  - 2F Back Balcony (y <= -70): +2.402m (flush atop wooden mezzanine deck)
	##  - Far-Left & Far-Right Staircases (|x| >= 138, y from +52 up to -28): smooth ramp 0.0m -> +2.402m
	##  - 2F Side Balcony Landings (|x| >= 138, y <= -28): +2.402m
	##  - 1F Raised Center Stone Dais (|x| <= 94, y: -64..+78): +0.077m (top of LabCenterStoneDais is 0.0755m!)
	##  - 1F Oak Floor: 0.002m
	if pos_2d.y <= -70.0:
		return 2.402
	if absf(pos_2d.x) >= 138.0:
		if pos_2d.y <= -28.0:
			return 2.402
		if pos_2d.y >= 52.0:
			return 0.002
		var t: float = clampf((52.0 - pos_2d.y) / 80.0, 0.0, 1.0)
		return 0.002 + t * 2.40
	if absf(pos_2d.x) <= 94.0 and pos_2d.y >= -64.0 and pos_2d.y <= 78.0:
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
	_residence_theme = str(extra_refs.get("residence_theme", "trainer_home")).strip_edges().to_lower()
	_poster_path_override = str(extra_refs.get("poster_path", ""))
	_lab_pedestals_2d = extra_refs.get("pedestals", {}) as Dictionary
	_lab_ref = extra_refs.get("lab_ref", null) as Node
	_gym_ref = extra_refs.get("gym_ref", null) as Node
	_active_trial_id = str(extra_refs.get("trial_id", "")).strip_edges().to_lower()
	_is_elemental_gym = (kind == "trial_arena" and (bool(extra_refs.get("elemental_gym_mode", false)) or (_gym_ref == null and GymArenas.is_custom_elemental_gym(_active_trial_id))))
	_elemental_switch_3d.clear()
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
	HD2DEnvironment.build_world_env_and_sun(self, env_preset, focus_d)

	# Tilted HD-2D Diorama Camera framing the warm 2-story lab / Med-Bay / 2F Lounge / Dojo / Trading Post!
	camera = Camera3D.new()
	camera.name = "HD2DInteriorCamera"
	camera.fov = float(_extended_cam_spec.get("fov", 37.0)) if not _extended_cam_spec.is_empty() else (38.0 if kind == "valencius_lab" else (37.0 if kind in ["med_bay_2f", "battle_dojo"] else (36.0 if kind in ["house_f1", "tech_mart"] else 34.0)))
	var cam_init_pos := Vector3(0.0, 5.4, 7.6)
	if not _extended_cam_spec.is_empty():
		cam_init_pos = Vector3(0.0, float(_extended_cam_spec.get("base_y", 6.0)), float(_extended_cam_spec.get("base_z", 9.2)))
	elif kind == "house_f1":
		cam_init_pos = Vector3(0.0, 5.85, 8.75)
	elif kind == "trial_arena":
		cam_init_pos = Vector3(0.0, 6.8, 9.2)
	elif kind == "valencius_lab":
		cam_init_pos = Vector3(0.0, 5.2, 9.6)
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
		PixelArtEnforcer.attach_gen5_pixel_outline_pass(self)
	var init_look := Vector3(0.0, 0.50, -0.15)
	if not _extended_cam_spec.is_empty():
		init_look = Vector3(0.0, float(_extended_cam_spec.get("look_y", 0.72)), -0.35)
	elif kind == "valencius_lab":
		init_look = Vector3(0.0, 1.42, -0.75)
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
					_extended_anims = GymArenas.build_elemental_gym(self, _active_trial_id)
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

	# Crisp shaded Sprite3D Player synced 1:1 with active GameState / TrainerSettings avatar!
	player_billboard = HD2DSpriteBillboard.new()
	player_billboard.name = "HD2DPlayer"
	var role := OverworldPlayer.resolve_active_player_role(false)
	player_billboard.set_character_role(role, 1.22)
	player_billboard.set_contact_shadow_style(Vector2(1.06, 0.94), 0.94, 0.0)
	player_billboard.set_meta("active_avatar_role", role)
	add_child(player_billboard)

	_e_keycap_3d = HD2DEnvironment.make_floating_e_keycap_indicator()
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

	if kind == "med_bay":
		nurse_billboard = HD2DSpriteBillboard.new()
		nurse_billboard.name = "HD2DMedBayNurse"
		if not nurse_billboard.set_character_role("nurse", 1.44):
			if not nurse_billboard.set_character_role("lab_assistant_f", 1.44):
				nurse_billboard.set_character_role("mom", 1.44)
		nurse_billboard.position = Vector3(0.0, 0.44, -1.48)
		nurse_billboard.set_facing_dir(Vector2.DOWN)
		add_child(nurse_billboard)

	if is_instance_valid(_clerk_2d):
		clerk_billboard = HD2DSpriteBillboard.new()
		clerk_billboard.name = "HD2DTechMartClerk"
		if not clerk_billboard.set_character_role("mart_clerk", 1.40):
			clerk_billboard.set_character_role("lab_assistant_m", 1.40)
		var cp := _map_2d_to_3d(_clerk_2d.position)
		if kind == "med_bay":
			# BW2 Left-Wing Tech-Mart: clerk stands behind the left counter facing right (+X) toward the room
			clerk_billboard.position = Vector3(cp.x - 0.68, 0.36, cp.z - 0.04)
			clerk_billboard.set_facing_dir(Vector2.RIGHT)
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
		var is_counter_npc: bool = kind == "med_bay_2f" and str(a_node.name) in ["KindleGuildClerk", "SparringRingAttendant", "TeaMasterNPC"]
		var is_dojo_master: bool = kind == "battle_dojo" and str(a_node.name) == "DojoMasterKenji"
		var npc_h: float = 1.36 if (is_counter_npc or is_dojo_master) else 1.24
		if not abb.set_character_role(role_s, npc_h):
			abb.set_character_role("scientist", npc_h)
		var ap2: Vector2 = (a_node as Node2D).position
		var ap3 := _map_2d_to_3d(ap2)
		ap3.y = get_lab_elevation_y(ap2) if kind == "valencius_lab" else (0.24 if is_counter_npc else (0.18 if is_dojo_master else 0.002))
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
			if room_kind in ["med_bay", "med_bay_2f"]:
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
		"morning":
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

	# Warm indoor OmniLight3D lamps brighten naturally at Dusk & Night!
	for ch in get_children():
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
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.84, 0.78, 0.67))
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

	# Iconic Pokémon-Style Bright Amber-Orb Rug right in center of room!
	var rug := MeshInstance3D.new()
	var rpm := PlaneMesh.new()
	rpm.size = Vector2(2.68, 2.68)
	rug.mesh = rpm
	rug.position = Vector3(0.0, 0.025, 0.28)
	rug.material_override = rug_mat
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rug)

	# 2. Curtained Golden-Hour Window (never flat white!) + Soft Volumetric Window Light Shaft!
	HD2DEnvironment.add_quad_screen(self, Vector2(1.56, 1.18), Vector3(2.45, 1.70, -2.38), curt_win_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(2.15, 1.75, -1.25), Color("#FFD68A"), 0.78, 4.8, true)
	add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(2.38, 2.18, -2.05), 1.45, 4.1, Vector3(24.0, -18.0, 22.0), Color("#FFE2A4"), 0.16))

	# 3. Framed PB Ranked League / Epoch Citadel Skyline Poster on North Wall
	HD2DEnvironment.add_box(self, Vector3(1.18, 1.18, 0.08), Vector3(1.02, 1.78, -2.40), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.04, 1.04), Vector3(1.02, 1.78, -2.352), poster_mat)

	# 4. Wooden Study Desk + Glowing Amber Desk Lamp + Personal Paleo-PC + Handheld Console!
	HD2DEnvironment.add_box(self, Vector3(2.05, 0.12, 0.96), Vector3(-2.78, 0.72, -1.85), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.72, 0.88), Vector3(-3.72, 0.36, -1.85), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.46, 0.72, 0.88), Vector3(-2.02, 0.36, -1.85), dark_oak)
	# Monitor & PC Tower (crisp Paleo-Link OS screen)
	HD2DEnvironment.add_box(self, Vector3(0.76, 0.54, 0.10), Vector3(-2.96, 1.12, -2.00), slate_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.66, 0.44), Vector3(-2.96, 1.12, -1.942), HD2DEnvironment.make_pc_screen_mat())
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.58, 0.44), Vector3(-3.52, 1.06, -1.94), slate_mat)
	# Sculpted Brass Amber Desk Lamp on right side of study desk (zero raw white cube!)
	var bed_pal := { "walnut": dark_oak, "brass": HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.30), Vector3.ONE, 0.42, true) }
	ExtendedRooms._add_brass_desk_lamp(self, Vector3(-2.12, 0.78, -2.02), bed_pal, Color("#FFC25C"))
	HD2DEnvironment.add_omni_glow(self, Vector3(-2.12, 1.30, -1.78), Color("#FFC25C"), 0.80, 3.4)
	# Handheld Paleo-Switch Console resting on desk front!
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.05, 0.18), Vector3(-2.66, 0.81, -1.56), slate_mat)
	HD2DEnvironment.add_box(self, Vector3(0.22, 0.055, 0.13), Vector3(-2.66, 0.815, -1.56), cyan_screen, false)
	HD2DEnvironment.add_box(self, Vector3(0.08, 0.055, 0.18), Vector3(-2.85, 0.812, -1.56), HD2DEnvironment.make_emissive_mat(Color(1.0, 0.36, 0.18), 1.4), false)
	HD2DEnvironment.add_box(self, Vector3(0.08, 0.055, 0.18), Vector3(-2.47, 0.812, -1.56), HD2DEnvironment.make_emissive_mat(Color(0.18, 0.86, 1.0), 1.4), false)
	# Classic HD-2D Poké Ball Sprite3D resting on desk stand (ZERO SphereMesh geometry!)
	var desk_ball_sp := Sprite3D.new()
	desk_ball_sp.name = "BedroomDeskPokeballHD2D"
	desk_ball_sp.set_meta("no_contact_shadow", true)
	desk_ball_sp.texture = HD2DEnvironment.load_pixel_tex("res://assets/sprites/items/overworld_hd2d/item_ball_pokeball.png")
	desk_ball_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	desk_ball_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	desk_ball_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	desk_ball_sp.shaded = false
	desk_ball_sp.pixel_size = 0.011
	desk_ball_sp.position = Vector3(-2.06, 0.94, -1.60)
	add_child(desk_ball_sp)
	_amber_orb_mesh = desk_ball_sp

	# 5. Packed Bookshelf + Starter Dino Plushies Wall Shelf (Kindlony, Finnyx & Cycylo!) + Retro TV + World Map
	HD2DEnvironment.add_box(self, Vector3(1.10, 1.48, 0.52), Vector3(-1.26, 0.74, -2.08), trim_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.96, 1.32), Vector3(-1.26, 0.74, -1.812), _make_bookshelf_front_mat(1))
	# Adorable Starter/Dinosaur Plushies Shelf mounted above the bookcase!
	var plush_sp := Sprite3D.new()
	plush_sp.name = "BedroomDinoPlushiesShelf"
	plush_sp.texture = HD2DEnvironment.load_pixel_tex("res://assets/interiors/dino_plushies_shelf.png")
	plush_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	plush_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	plush_sp.alpha_scissor_threshold = 0.50
	plush_sp.shaded = true
	plush_sp.pixel_size = 1.24 / 64.0
	plush_sp.position = Vector3(-1.26, 1.98, -2.34)
	add_child(plush_sp)

	HD2DEnvironment.add_box(self, Vector3(1.24, 0.46, 0.58), Vector3(-0.08, 0.23, -2.05), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.62, 0.10), Vector3(-0.08, 0.82, -2.08), slate_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.86, 0.52), Vector3(-0.08, 0.82, -2.022), HD2DEnvironment.make_tv_broadcast_mat())
	HD2DEnvironment.add_box(self, Vector3(1.22, 0.80, 0.08), Vector3(-0.12, 1.80, -2.40), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.08, 0.68), Vector3(-0.12, 1.80, -2.352), HD2DEnvironment.make_world_map_mat())

	# 6. Cozy Bed with Patterned Amber-Crimson Quilt & Bedside Lamp (Bottom-Left)
	HD2DEnvironment.add_box(self, Vector3(1.78, 0.38, 1.18), Vector3(-2.88, 0.24, 1.05), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.92, 1.22), Vector3(-3.72, 0.46, 1.05), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.26, 1.10), Vector3(-2.62, 0.48, 1.05), quilt_mat)
	HD2DEnvironment.add_box(self, Vector3(0.44, 0.22, 0.86), Vector3(-3.40, 0.52, 1.05), pillow_mat)
	HD2DEnvironment.add_box(self, Vector3(0.56, 0.52, 0.56), Vector3(-3.55, 0.26, 0.02), trim_oak)
	ExtendedRooms._add_brass_desk_lamp(self, Vector3(-3.55, 0.52, 0.02), bed_pal, Color("#FFC664"))
	HD2DEnvironment.add_omni_glow(self, Vector3(-3.35, 0.96, 0.12), Color("#FFC664"), 0.78, 3.4)

	# 7. Wooden Staircase Descending to 1F (clean handrails, ZERO floating Label3D!) + Potted Fern & Amber Display
	HD2DEnvironment.add_box(self, Vector3(1.65, 0.88, 0.14), Vector3(2.85, 0.44, 0.26), dark_oak)
	for si in range(5):
		var step_h := 0.16 * float(5 - si)
		HD2DEnvironment.add_box(self, Vector3(0.32, step_h, 0.95), Vector3(2.15 + float(si) * 0.30, step_h * 0.5 - 0.10, -0.35), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.58, 0.54, 0.58), Vector3(3.30, 0.27, 1.35), trim_oak)
	var mini_amber := HD2DEnvironment.build_amber_crystal_cluster(Vector3(3.30, 0.52, 1.35), 0.38, true)
	add_child(mini_amber)
	var pot_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.76, 0.34, 0.18), Vector3.ONE)
	HD2DEnvironment.add_box(self, Vector3(0.52, 0.42, 0.52), Vector3(2.38, 0.21, 1.48), pot_mat)
	add_child(HD2DEnvironment.build_3d_fern_or_tree(Vector3(2.38, 0.38, 1.48), false, 0.68))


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
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.88, 0.82, 0.71))
	var trim_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.52, 0.34, 0.19), Vector3(2.4, 1.8, 1.0))
	var dark_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.19, 0.11), Vector3(2.0, 2.0, 1.0))
	var dining_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.56, 0.37, 0.21), Vector3(2.0, 2.0, 1.0))
	var dining_honey := HD2DEnvironment.make_interior_wood_mat(Color(0.68, 0.48, 0.29), Vector3(2.0, 2.0, 1.0))
	var counter_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.86, 0.81, 0.72), Vector3(2.2, 1.2, 1.0), 0.84, true)
	var brick_hearth := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.66, 0.36, 0.28), Vector3(2.0, 2.0, 1.0), 0.90, true)
	var rug_crimson := HD2DEnvironment.make_quilt_mat(Color(0.82, 0.30, 0.22))
	var sofa_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B63E34"), Vector3(2.0, 1.5, 1.0), 0.90, false)
	var chair_teal := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#346E6A"), Vector3(2.0, 1.5, 1.0), 0.90, false)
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

	# Retro Cream Pantry Fridge (Far NW corner: x=-3.75, z=-2.18)
	HD2DEnvironment.add_box(self, Vector3(0.84, 1.58, 0.72), Vector3(-3.78, 0.79, -2.20), fridge_cream)
	HD2DEnvironment.add_box(self, Vector3(0.86, 0.05, 0.74), Vector3(-3.78, 1.12, -2.18), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.06, 0.28, 0.08), Vector3(-3.48, 1.32, -1.82), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.06, 0.36, 0.08), Vector3(-3.48, 0.82, -1.82), brass_mat)

	# Kitchen Prep Counter & Stone Hearth Stove (x=-3.25..-1.35, z=-2.20)
	HD2DEnvironment.add_box(self, Vector3(2.02, 0.76, 0.74), Vector3(-2.30, 0.38, -2.20), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(2.08, 0.08, 0.80), Vector3(-2.30, 0.78, -2.20), counter_stone)
	# Warm Kitchen Brick Hearth Stove & Simmering Stew Pot + Rising Cooking Steam GPUParticles3D!
	HD2DEnvironment.add_box(self, Vector3(0.84, 0.82, 0.78), Vector3(-2.72, 0.41, -2.20), brick_hearth)
	HD2DEnvironment.add_box(self, Vector3(0.56, 0.32, 0.08), Vector3(-2.72, 0.34, -1.80), hearth_glow, false)
	var pot_sp := Sprite3D.new()
	pot_sp.name = "KitchenSimmeringPotSprite"
	pot_sp.texture = HD2DEnvironment.load_pixel_tex("res://assets/interiors/kitchen_hearth_pot.png")
	pot_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pot_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pot_sp.alpha_scissor_threshold = 0.50
	pot_sp.shaded = true
	pot_sp.pixel_size = 0.62 / 48.0
	pot_sp.offset = Vector2(0.0, 22.0)
	pot_sp.position = Vector3(-2.72, 0.82, -2.14)
	add_child(pot_sp)
	var cook_steam := HD2DEnvironment.build_chimney_smoke_gpu(Vector3(-2.72, 1.32, -2.14), 0.75, true)
	add_child(cook_steam)
	HD2DEnvironment.add_omni_glow(self, Vector3(-2.72, 0.96, -1.78), Color("#FFA848"), 0.68, 3.6)

	# Cutting board, berry basket & stacked ceramic dishes on the prep counter (x=-2.15..-1.45)
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.04, 0.28), Vector3(-2.02, 0.84, -2.14), dark_oak, false)
	HD2DEnvironment.add_box(self, Vector3(0.18, 0.14, 0.18), Vector3(-1.62, 0.89, -2.16), pot_terra, false)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.08, 0.10), Vector3(-1.60, 0.98, -2.16), sofa_red, false)
	HD2DEnvironment.add_box(self, Vector3(0.20, 0.12, 0.20), Vector3(-1.38, 0.88, -2.18), fridge_cream, false)
	# Kitchen hanging spice/pot wall shelf
	HD2DEnvironment.add_box(self, Vector3(1.65, 0.08, 0.26), Vector3(-2.22, 1.72, -2.54), dark_oak)
	for jx in [-2.78, -2.44, -2.06, -1.72]:
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.20, 0.14), Vector3(jx, 1.86, -2.54), brass_mat if jx < -2.3 else pot_terra, false)

	# Warm Honey-Chestnut Dining Table + 4 Wooden Chairs + Centerpiece Fruit Bowl (1:1 synced to 2D collider (-2.60, 0.22)!)
	var dt := Vector3(-2.60, 0.0, 0.22)
	var dining_top_nd := HD2DEnvironment.add_box(self, Vector3(1.42, 0.09, 0.92), Vector3(dt.x, 0.62, dt.z), dining_oak)
	dining_top_nd.name = "HouseDiningTableTop"
	HD2DEnvironment.add_box(self, Vector3(1.26, 0.56, 0.76), Vector3(dt.x, 0.30, dt.z), dining_honey)
	# Soft warm overhead kitchen/dining fill light so the west dining set reads cleanly & warmly
	HD2DEnvironment.add_omni_glow(self, Vector3(dt.x, 2.08, dt.z), Color("#FFE2A8"), 0.46, 3.8)
	# Centerpiece wooden fruit bowl + colorful berries + 2 ceramic mugs
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.10, 0.28), Vector3(dt.x, 0.71, dt.z), pot_terra, false)
	HD2DEnvironment.add_box(self, Vector3(0.12, 0.10, 0.12), Vector3(dt.x - 0.06, 0.78, dt.z), sofa_red, false)
	HD2DEnvironment.add_box(self, Vector3(0.12, 0.10, 0.12), Vector3(dt.x + 0.07, 0.78, dt.z - 0.02), brass_mat, false)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.12, 0.10), Vector3(dt.x + 0.44, 0.72, dt.z + 0.18), fridge_cream, false)
	# 4 Wooden dining chairs tucked snugly around the table
	for ch_off in [Vector3(-0.42, 0.0, -0.52), Vector3(0.42, 0.0, -0.52), Vector3(-0.42, 0.0, 0.52), Vector3(0.42, 0.0, 0.52)]:
		var cp: Vector3 = dt + ch_off
		HD2DEnvironment.add_box(self, Vector3(0.36, 0.36, 0.34), Vector3(cp.x, 0.18, cp.z), dining_honey)
		HD2DEnvironment.add_box(self, Vector3(0.36, 0.34, 0.07), Vector3(cp.x, 0.52, cp.z + (-0.14 if ch_off.z < 0.0 else 0.14)), dining_oak)

	# --------------------------------------------------------------------------
	# 3. ZONE 2: CENTER-EAST COZY LIVING ROOM (Area Rug, Plush Sofa, Armchair, Coffee Table, TV Hearth & Bookshelf!)
	# --------------------------------------------------------------------------
	# Large Woven Crimson-Amber Area Rug anchoring the Living Room!
	HD2DEnvironment.add_box(self, Vector3(3.15, 0.018, 2.24), Vector3(1.18, 0.010, 0.18), brass_mat, false)
	HD2DEnvironment.add_box(self, Vector3(2.96, 0.024, 2.06), Vector3(1.18, 0.014, 0.18), rug_crimson, false)

	# Framed Kindle Isles Regional Map on North-Center Wall (-0.72, 1.78, -2.58)
	HD2DEnvironment.add_box(self, Vector3(1.14, 0.82, 0.08), Vector3(-0.72, 1.78, -2.60), dark_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.00, 0.68), Vector3(-0.72, 1.78, -2.552), _make_kindle_isles_map_poster_mat())

	# Retro TV & Cozy Brick Hearth Console (0.58, -2.18)
	HD2DEnvironment.add_box(self, Vector3(1.18, 0.48, 0.58), Vector3(0.58, 0.24, -2.20), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.06, 0.62), Vector3(0.58, 0.50, -2.20), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.92, 0.60, 0.10), Vector3(0.58, 0.84, -2.24), slate_mat)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.80, 0.48), Vector3(0.58, 0.84, -2.182), HD2DEnvironment.make_tv_broadcast_mat())

	# Packed Colorful Family Bookshelf (1.88, -2.20)
	HD2DEnvironment.add_box(self, Vector3(1.06, 1.54, 0.52), Vector3(1.88, 0.77, -2.22), trim_oak)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.92, 1.38), Vector3(1.88, 0.77, -1.954), _make_bookshelf_front_mat(4))

	# Golden-Hour Curtained Living Room Windows (unshaded warm sunset gradient, NEVER flat white!) + Sunlight Shaft!
	HD2DEnvironment.add_quad_screen(self, Vector2(1.42, 1.08), Vector3(0.58, 1.88, -2.58), curt_win_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(0.68, 1.92, -1.25), Color("#FFD890"), 0.86, 5.4, true)
	add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(0.58, 2.20, -2.15), 1.48, 4.2, Vector3(24.0, -18.0, 20.0), Color("#FFE2A4"), 0.16))

	# Low Oak Coffee Table with ceramic mugs & colorful field magazines (1:1 with collider (1.30, 0.26)!)
	var ct := Vector3(1.30, 0.0, 0.26)
	HD2DEnvironment.add_box(self, Vector3(0.84, 0.07, 0.48), Vector3(ct.x, 0.34, ct.z), dark_oak)
	for clx in [ct.x - 0.34, ct.x + 0.34]:
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.32, 0.40), Vector3(clx, 0.16, ct.z), trim_oak)
	HD2DEnvironment.add_box(self, Vector3(0.24, 0.03, 0.18), Vector3(ct.x - 0.16, 0.39, ct.z), chair_teal, false)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.10, 0.10), Vector3(ct.x + 0.20, 0.42, ct.z - 0.05), fridge_cream, false)

	# Plush Crimson Living Room Sofa facing North toward the TV (1:1 with collider (1.30, 0.92)!)
	var sf := Vector3(1.30, 0.0, 0.92)
	HD2DEnvironment.add_box(self, Vector3(1.38, 0.30, 0.56), Vector3(sf.x, 0.15, sf.z), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.14, 0.48), Vector3(sf.x, 0.36, sf.z - 0.02), sofa_red)
	HD2DEnvironment.add_box(self, Vector3(1.38, 0.42, 0.14), Vector3(sf.x, 0.54, sf.z + 0.22), sofa_red)
	for sax in [sf.x - 0.64, sf.x + 0.64]:
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.48, 0.58), Vector3(sax, 0.32, sf.z), dark_oak)

	# Cozy Reading Armchair on the East edge of the area rug (1:1 with collider (2.62, 0.34)!)
	var ac := Vector3(2.62, 0.0, 0.34)
	HD2DEnvironment.add_box(self, Vector3(0.62, 0.30, 0.64), Vector3(ac.x, 0.15, ac.z), dark_oak)
	HD2DEnvironment.add_box(self, Vector3(0.52, 0.14, 0.52), Vector3(ac.x - 0.03, 0.36, ac.z), chair_teal)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.44, 0.64), Vector3(ac.x + 0.24, 0.52, ac.z), chair_teal)

	# --------------------------------------------------------------------------
	# 4. ZONE 3: SOUTH-CENTER ENTRY FOYER (Welcome Mat, Shoe Rack, Coat Hooks & Umbrella Stand, Potted Ferns!)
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

	# Entry Foyer Shoe Rack tucked beside welcome mat + Wall Coat Hooks / Umbrella Stand mounted flat on East wall!
	HD2DEnvironment.add_box(self, Vector3(0.62, 0.28, 0.28), Vector3(-1.12, 0.14, 1.92), dark_oak)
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

	# 3 Distinct Indoor Potted Plants across the Foreground (Terracotta Wildflower Pot, Small Triassic Fern & Tall Sprout!)
	var pot_ceramic := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.80, 0.84, 0.74), Vector3(1.4, 1.2, 1.0), 0.74, true)
	# (a) Left Kitchen-side: Rounded Terracotta Wildflower Pot (-2.45, 1.92)
	var wf_pot_m := MeshInstance3D.new()
	var wf_cyl := CylinderMesh.new()
	wf_cyl.top_radius = 0.21
	wf_cyl.bottom_radius = 0.15
	wf_cyl.height = 0.34
	wf_cyl.radial_segments = 12
	wf_pot_m.mesh = wf_cyl
	wf_pot_m.position = Vector3(-2.45, 0.17, 1.92)
	wf_pot_m.material_override = pot_terra
	wf_pot_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(wf_pot_m)
	var wf_rim := MeshInstance3D.new()
	var wfr_c := CylinderMesh.new()
	wfr_c.top_radius = 0.23
	wfr_c.bottom_radius = 0.22
	wfr_c.height = 0.06
	wfr_c.radial_segments = 12
	wf_rim.mesh = wfr_c
	wf_rim.position = Vector3(-2.45, 0.33, 1.92)
	wf_rim.material_override = pot_terra
	add_child(wf_rim)
	_spawn_custom_potted_plant("HousePlant_WildflowerPot", "res://assets/interiors/house_plant_wildflower.png", Vector3(-2.45, 0.31, 1.92), 0.84)

	# (b) Center-Right Sofa-side: Glazed Sage-Cream Small Triassic Fern (2.26, 1.88)
	var tf_pot_m := MeshInstance3D.new()
	var tf_cyl := CylinderMesh.new()
	tf_cyl.top_radius = 0.19
	tf_cyl.bottom_radius = 0.15
	tf_cyl.height = 0.30
	tf_cyl.radial_segments = 12
	tf_pot_m.mesh = tf_cyl
	tf_pot_m.position = Vector3(2.26, 0.15, 1.88)
	tf_pot_m.material_override = pot_ceramic
	tf_pot_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(tf_pot_m)
	_spawn_custom_potted_plant("HousePlant_TriassicFern", "res://assets/interiors/house_plant_triassic_fern.png", Vector3(2.26, 0.27, 1.88), 0.78)

	# (c) Far-Right East Wall: Walnut Square Planter w/ Brass Collar & Tall Prehistoric Sprout (3.88, 1.48)
	HD2DEnvironment.add_box(self, Vector3(0.40, 0.36, 0.40), Vector3(3.88, 0.18, 1.48), dining_oak)
	HD2DEnvironment.add_box(self, Vector3(0.44, 0.05, 0.44), Vector3(3.88, 0.36, 1.48), brass_mat)
	_spawn_custom_potted_plant("HousePlant_TallSprout", "res://assets/props/mesozoic_fern.png", Vector3(3.88, 0.34, 1.48), 0.92)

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
	# Warm floor standing lamp by the Reading Armchair — tapered pixel-art woven fabric shade (ZERO flat yellow cube!)
	var lamp_base := MeshInstance3D.new()
	var lb_c := CylinderMesh.new()
	lb_c.top_radius = 0.13
	lb_c.bottom_radius = 0.16
	lb_c.height = 0.06
	lb_c.radial_segments = 12
	lamp_base.mesh = lb_c
	lamp_base.position = Vector3(3.32, 0.03, 0.52)
	lamp_base.material_override = brass_mat
	add_child(lamp_base)
	HD2DEnvironment.add_box(self, Vector3(0.08, 1.14, 0.08), Vector3(3.32, 0.60, 0.52), dark_oak)
	var shade_mi := MeshInstance3D.new()
	shade_mi.name = "StandingLampShade"
	var shade_cyl := CylinderMesh.new()
	shade_cyl.top_radius = 0.14
	shade_cyl.bottom_radius = 0.22
	shade_cyl.height = 0.27
	shade_cyl.radial_segments = 12
	shade_mi.mesh = shade_cyl
	shade_mi.position = Vector3(3.32, 1.24, 0.52)
	var shade_mat := StandardMaterial3D.new()
	var shade_albedo := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_lamp_shade_woven.png")
	var shade_emiss := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_lamp_shade_emissive.png")
	if shade_albedo != null:
		shade_mat.albedo_texture = shade_albedo
	shade_mat.albedo_color = Color(1.0, 0.96, 0.90)
	shade_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
	shade_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shade_mat.roughness = 0.86
	shade_mat.emission_enabled = true
	shade_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if shade_emiss != null:
		shade_mat.emission_texture = shade_emiss
	shade_mat.emission = Color("#FFD684")
	shade_mat.emission_energy_multiplier = 0.72
	shade_mi.material_override = shade_mat
	shade_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade_mi)
	var lamp_cap := MeshInstance3D.new()
	var lc_s := SphereMesh.new()
	lc_s.radius = 0.042
	lc_s.height = 0.075
	lc_s.radial_segments = 8
	lc_s.rings = 6
	lamp_cap.mesh = lc_s
	lamp_cap.position = Vector3(3.32, 1.39, 0.52)
	lamp_cap.material_override = brass_mat
	add_child(lamp_cap)
	HD2DEnvironment.add_omni_glow(self, Vector3(3.15, 1.38, 0.52), Color("#FFC664"), 0.72, 4.2)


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
	var tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_curtained_window.png")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tex != null:
		mat.albedo_texture = tex
		mat.albedo_color = Color(0.98, 0.84, 0.62)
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
	## Classic Pokémon Lab crimson & warm amber woven doormat with cream tassel fringe!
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


func _build_valencius_lab_diorama() -> void:
	## Warm, Sunlit, 2-Story HD-2D Pokémon Paleo-Tech Lab (Professor Von Valencius's Sanctuary):
	##  - 1F: Warm cream sandstone walls, honey-oak wainscoting, light-oak floor + carved slate inlay,
	##        red/amber woven welcome mat, one wide wooden & brushed-brass Starter Research Table
	##  - Center-Wall Prehistoric Aquarium recessed cleanly beneath the 2F balcony with backlit teal water,
	##        aquatic ferns, mossy ammonites, glowing amber pebbles, rising bubbles & 3 swimming creatures
	##  - 2F Upper Mezzanine Balcony (y=+2.4m) wrapping across back & side walls with walnut/brass railings,
	##        connected by twin pixel-textured staircases on far left & right, bookshelves, fossil display
	##        cases, tall sunlit upper windows & soft low-opacity (0.14) volumetric sunlight shafts!
	var floor_oak := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color(0.95, 0.90, 0.84), Vector3(6.2, 4.4, 1.0), 0.88, true)
	var floor_slate := HD2DEnvironment.make_pixel_mat("res://assets/interiors/lab_center_stone_tile.png", Color(0.88, 0.85, 0.80), Vector3(3.2, 2.4, 1.0), 0.90, true)
	var wall_sandstone := HD2DEnvironment.make_interior_plaster_mat(Color(0.84, 0.78, 0.66))
	var wall_stone_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.76, 0.70, 0.58), Vector3(3.0, 2.0, 1.0), 0.92, true)
	var wainscot_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.50, 0.34, 0.19), Vector3(4.5, 1.4, 1.0))
	var walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.32, 0.21, 0.12), Vector3(2.5, 2.0, 1.0))
	var stair_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.60, 0.43, 0.26), Vector3(2.0, 2.0, 1.0))
	var brass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.76, 0.60, 0.28), Vector3(2.0, 2.0, 1.0), 0.48, true, Color.BLACK, 0.0, false)
	brass_mat.metallic = 0.35
	var felt_runner := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.24, 0.40, 0.34), Vector3(3.0, 1.0, 1.0), 0.94, false, Color.BLACK, 0.0, false)
	var velvet_crimson := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.66, 0.18, 0.18), Vector3(1.5, 1.5, 1.0), 0.90, false, Color.BLACK, 0.0, false)
	var window_sun := _make_lab_sunset_window_mat()

	# --------------------------------------------------------------------------
	# 1. GROUND FLOOR (1F) — Light-Oak Floor, Slate Center Inlay, Warm Sandstone Walls & Welcome Mat
	# --------------------------------------------------------------------------
	HD2DEnvironment.add_box(self, Vector3(11.6, 0.28, 8.2), Vector3(0.0, -0.14, 0.0), floor_oak)
	# Raised Carved Stone & Brass Starter Selection Dais framing the Starter Table!
	HD2DEnvironment.add_box(self, Vector3(6.1, 0.05, 4.65), Vector3(0.0, 0.025, 0.22), brass_mat, false)
	var dais_nd := HD2DEnvironment.add_box(self, Vector3(5.85, 0.075, 4.42), Vector3(0.0, 0.038, 0.22), floor_slate, false)
	dais_nd.name = "LabCenterStoneDais"
	HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 2.35, 0.22), Color("#FFD888"), 0.85, 5.2)

	# Tall Outer 2-Story Perimeter Walls (height = 4.95m!)
	HD2DEnvironment.add_box(self, Vector3(11.8, 4.95, 0.30), Vector3(0.0, 2.475, -4.12), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(0.30, 4.95, 8.3), Vector3(-5.82, 2.475, 0.0), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(0.30, 4.95, 8.3), Vector3(5.82, 2.475, 0.0), wall_sandstone)
	# Warm Oak Wainscoting & Crown Molding along 1F & 2F Side Walls
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.96, 8.1), Vector3(-5.76, 0.48, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.96, 8.1), Vector3(5.76, 0.48, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(11.6, 0.92, 0.34), Vector3(0.0, 2.86, -4.04), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(11.8, 0.18, 0.38), Vector3(0.0, 4.94, -4.10), walnut)

	# Classic Red & Amber Woven Welcome Mat at South Entrance Doorway (ZERO giant yellow neon block!)
	var mat_mi := MeshInstance3D.new()
	var mat_qm := QuadMesh.new()
	mat_qm.size = Vector2(1.62, 0.96)
	mat_mi.mesh = mat_qm
	mat_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mat_mi.position = Vector3(0.0, 0.025, 3.68)
	mat_mi.material_override = _make_woven_welcome_mat()
	mat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mat_mi)

	# --------------------------------------------------------------------------
	# 2. CENTER-WALL PREHISTORIC AQUARIUM (Recessed in 1F Back Wall Directly Below 2F Balcony!)
	# --------------------------------------------------------------------------
	# Left & Right 1F Back Wall Piers supporting the 2F Mezzanine Balcony & framing the recessed Aquarium
	for side_s in [-1.0, 1.0]:
		HD2DEnvironment.add_box(self, Vector3(2.05, 2.38, 0.32), Vector3(side_s * 3.40, 1.19, -2.22), wall_sandstone)
		HD2DEnvironment.add_box(self, Vector3(2.08, 0.96, 0.36), Vector3(side_s * 3.40, 0.48, -2.20), wainscot_oak)
		HD2DEnvironment.add_box(self, Vector3(0.28, 2.40, 0.42), Vector3(side_s * 2.42, 1.20, -2.18), wall_stone_trim)
		# Framed Evolutionary Paleodex Wall Chart (left pier) & Vintage Mesozoic Fossil Anatomy Schematic (right pier)
		HD2DEnvironment.add_box(self, Vector3(1.16, 0.84, 0.08), Vector3(side_s * 3.42, 1.62, -2.04), walnut)
		HD2DEnvironment.add_quad_screen(
			self,
			Vector2(1.02, 0.72),
			Vector3(side_s * 3.42, 1.62, -1.992),
			HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/lab_paleo_chart.png") if side_s < 0.0 else HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/posters/poster_lab_fossils.png")
		)

	# Recessed Aquarium Basin & Walnut/Brass Frame (x: -2.30..+2.30, y: 0.24..2.22, z: -2.18..-3.40)
	HD2DEnvironment.add_box(self, Vector3(4.84, 0.34, 1.38), Vector3(0.0, 0.17, -2.76), walnut)
	HD2DEnvironment.add_box(self, Vector3(4.88, 0.08, 0.22), Vector3(0.0, 0.36, -2.14), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(4.88, 0.12, 0.24), Vector3(0.0, 2.24, -2.14), walnut)
	HD2DEnvironment.add_box(self, Vector3(4.82, 0.05, 0.26), Vector3(0.0, 2.18, -2.13), brass_mat)
	# Aquarium interior side walls & sandy gravel bed
	var gravel_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.54, 0.56, 0.46), Vector3(3.0, 1.2, 1.0), 0.94, true)
	HD2DEnvironment.add_box(self, Vector3(4.60, 0.14, 1.20), Vector3(0.0, 0.36, -2.80), gravel_mat)
	HD2DEnvironment.add_box(self, Vector3(0.14, 1.92, 1.24), Vector3(-2.32, 1.28, -2.80), wall_stone_trim)
	HD2DEnvironment.add_box(self, Vector3(0.14, 1.92, 1.24), Vector3(2.32, 1.28, -2.80), wall_stone_trim)

	# Warm Backlit Teal-Blue Caustic Water Backdrop (moderate emission 0.50 -> gentle ambient glow, zero blowout!)
	var water_back := MeshInstance3D.new()
	var wqm := QuadMesh.new()
	wqm.size = Vector2(4.56, 1.92)
	water_back.mesh = wqm
	water_back.position = Vector3(0.0, 1.28, -3.34)
	var aq_mat := ShaderMaterial.new()
	aq_mat.shader = _get_aquarium_water_shader()
	water_back.material_override = aq_mat
	water_back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_back)

	# Translucent Front Glass Pane with crisp diagonal pixel-art reflection/sheen overlay
	var glass_front := MeshInstance3D.new()
	glass_front.name = "AquariumGlassSheenOverlay"
	var gqm := QuadMesh.new()
	gqm.size = Vector2(4.56, 1.84)
	glass_front.mesh = gqm
	glass_front.position = Vector3(0.0, 1.28, -2.148)
	var gf_mat := StandardMaterial3D.new()
	var sheen_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_aquarium_glass_sheen.png")
	if sheen_tex != null:
		gf_mat.albedo_texture = sheen_tex
		gf_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.94)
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
	# Gentle teal-aqua aquarium ambient glow + soft cool-cyan forward spill onto the rear edge of the starter table!
	HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.28, -1.75), Color(0.28, 0.78, 0.86), 0.72, 4.8)
	var aq_spill := HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.12, -0.52), Color("#46DCF4"), 0.72, 3.6)
	aq_spill.name = "AquariumCoolSpillLight"
	aq_spill.omni_attenuation = 1.35

	# Inside the Aquarium: Layered Pixel Aquatic Ferns, Mossy Ammonites, Glowing Amber Pebbles & Bubbles!
	var pebble_mat := HD2DEnvironment.make_emissive_mat(Color(0.96, 0.64, 0.18), 0.95)
	for peb_pos in [
		Vector3(-1.65, 0.45, -2.55), Vector3(-0.75, 0.44, -2.70), Vector3(0.15, 0.45, -2.62),
		Vector3(0.95, 0.44, -2.74), Vector3(1.70, 0.45, -2.56),
	]:
		HD2DEnvironment.add_box(self, Vector3(0.16, 0.10, 0.14), peb_pos, pebble_mat, false, Vector3(8.0, peb_pos.x * 30.0, 6.0))
	# Mossy rock clusters inside the gravel bed
	add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(-1.55, 0.40, -2.88), 1, 0.65, Color(0.30, 0.44, 0.42)))
	add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(1.48, 0.40, -2.85), 4, 0.70, Color(0.30, 0.44, 0.42)))
	add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(-0.15, 0.40, -3.02), 7, 0.58, Color(0.32, 0.46, 0.44)))

	_aquarium_ferns.clear()
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/mesozoic_fern.png")
	if fern_tex != null:
		var f_specs: Array[Array] = [
			[Vector3(-1.90, 0.42, -2.98), 1.15, false],
			[Vector3(-1.12, 0.42, -3.06), 0.92, true],
			[Vector3(0.55, 0.42, -3.08), 1.05, false],
			[Vector3(1.25, 0.42, -2.96), 0.88, true],
			[Vector3(1.92, 0.42, -3.02), 1.18, true],
		]
		for fi in range(f_specs.size()):
			var fsp := Sprite3D.new()
			fsp.texture = fern_tex
			fsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			fsp.shaded = false
			fsp.double_sided = true
			fsp.flip_h = bool(f_specs[fi][2])
			fsp.modulate = Color(0.36, 0.78, 0.68)
			fsp.pixel_size = float(f_specs[fi][1]) / maxf(1.0, float(fern_tex.get_height()))
			fsp.offset = Vector2(0.0, float(fern_tex.get_height()) * 0.48)
			fsp.position = f_specs[fi][0] as Vector3
			add_child(fsp)
			_aquarium_ferns.append({ "node": fsp, "phase": float(fi) * 1.3 })

	# Mossy Ammonite & Trilobite Fossil Shells resting on the aquarium floor
	for sh_spec in [
		["res://assets/props/fossil_ammonite_px.png", Vector3(-0.88, 0.56, -2.66), 0.36],
		["res://assets/props/fossil_trilobite_px.png", Vector3(0.84, 0.54, -2.62), 0.32],
	]:
		var stex := HD2DEnvironment.load_pixel_tex(str(sh_spec[0]))
		if stex != null:
			var sh_sp := Sprite3D.new()
			sh_sp.texture = stex
			sh_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sh_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sh_sp.shaded = false
			sh_sp.modulate = Color(0.82, 0.88, 0.78)
			sh_sp.pixel_size = float(sh_spec[2]) / maxf(1.0, float(stex.get_height()))
			sh_sp.position = sh_spec[1] as Vector3
			add_child(sh_sp)

	# Rising Soft Pixel Bubble Particles inside the Aquarium!
	var bubbles := CPUParticles3D.new()
	bubbles.name = "AquariumBubbles"
	bubbles.position = Vector3(0.0, 0.48, -2.74)
	bubbles.amount = 22
	bubbles.lifetime = 2.6
	bubbles.preprocess = 1.5
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bubbles.emission_box_extents = Vector3(1.9, 0.08, 0.35)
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

	# 3 Animated Sprite3D Prehistoric Aquatic Creatures swimming slowly in figure-eight loops!
	# Plus a cozy wooden Aquarium Viewing Bench at (54, -36) -> (1.6875, 0.0, -1.125) facing the tank!
	add_child(HD2DEnvironment.build_3d_park_bench(Vector3(54.0 / 32.0, 0.0, -36.0 / 32.0), 180.0))
	_aquarium_swimmers.clear()
	var finnyx_tex := HD2DEnvironment.load_pixel_tex("res://assets/sprites/cutouts/finnyx.png")
	var ammo_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/fossil_ammonite_px.png")
	var fish_tex := _make_prehistoric_fish_texture()
	var swim_specs: Array[Dictionary] = [
		{"tex": finnyx_tex, "h": 0.64, "center": Vector3(0.0, 1.38, -2.62), "rx": 1.38, "ry": 0.24, "rz": 0.16, "spd": 0.52, "phase": 0.2},
		{"tex": ammo_tex,   "h": 0.40, "center": Vector3(-1.05, 1.08, -2.82), "rx": 0.65, "ry": 0.18, "rz": 0.12, "spd": 0.38, "phase": 2.4},
		{"tex": fish_tex,   "h": 0.42, "center": Vector3(0.95, 1.56, -2.70), "rx": 0.78, "ry": 0.16, "rz": 0.12, "spd": 0.64, "phase": 4.1},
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
	# 3. UPPER MEZZANINE BALCONY (2F, y=+2.40m) + TWIN SIDE STAIRCASES + SUNLIT WINDOWS
	# --------------------------------------------------------------------------
	# Back Mezzanine Deck (spanning cleanly over the Aquarium & back 1F wall!)
	HD2DEnvironment.add_box(self, Vector3(11.6, 0.22, 1.98), Vector3(0.0, 2.29, -3.12), floor_oak)
	HD2DEnvironment.add_box(self, Vector3(11.6, 0.14, 0.18), Vector3(0.0, 2.34, -2.14), walnut)
	HD2DEnvironment.add_box(self, Vector3(11.6, 0.05, 0.20), Vector3(0.0, 2.42, -2.14), brass_mat)

	# Far-Left & Far-Right 2F Side Balcony Wings + Twin Pixel-Textured Staircases (0.0m -> +2.40m)!
	for side_x in [-1.0, 1.0]:
		var wing_x: float = side_x * 5.04
		# Side Balcony Landing Deck (z: -2.15 .. -0.82)
		HD2DEnvironment.add_box(self, Vector3(1.36, 0.22, 1.42), Vector3(wing_x, 2.29, -1.48), floor_oak)
		HD2DEnvironment.add_box(self, Vector3(0.16, 2.32, 0.16), Vector3(side_x * 4.42, 1.16, -2.14), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.16, 2.32, 0.16), Vector3(side_x * 4.42, 1.16, -0.86), walnut)
		# Side Balcony Front Railing (x = ±4.42, z: -2.15 .. -0.82)
		HD2DEnvironment.add_box(self, Vector3(0.10, 0.08, 1.38), Vector3(side_x * 4.42, 3.08, -1.48), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.06, 0.04, 1.38), Vector3(side_x * 4.42, 2.74, -1.48), brass_mat)

		# Pixel-Textured 10-Step Staircase climbing smoothly from 1F (z=+1.64, y=0.0) UP to 2F (z=-0.86, y=2.40)!
		var step_cnt := 10
		var z_bot := 1.64
		var z_top := -0.86
		var step_d := (z_bot - z_top) / float(step_cnt)
		for si in range(step_cnt):
			var sh: float = (float(si + 1) / float(step_cnt)) * 2.40
			var sz: float = z_bot - (float(si) + 0.5) * step_d
			HD2DEnvironment.add_box(self, Vector3(1.24, sh, step_d + 0.04), Vector3(wing_x, sh * 0.5, sz), stair_oak)
			HD2DEnvironment.add_box(self, Vector3(1.28, 0.04, 0.05), Vector3(wing_x, sh + 0.01, sz + step_d * 0.45), brass_mat)
			# Inner balustrade post climbing with every 2nd step
			if si % 2 == 0 or si == step_cnt - 1:
				HD2DEnvironment.add_box(self, Vector3(0.07, 0.68, 0.07), Vector3(side_x * 4.40, sh + 0.34, sz), brass_mat)
		# Slanted Walnut Stair Handrail & Bottom Newel Post
		HD2DEnvironment.add_box(self, Vector3(0.10, 0.09, 3.55), Vector3(side_x * 4.40, 1.88, 0.39), walnut, true, Vector3(43.8, 0.0, 0.0))
		HD2DEnvironment.add_box(self, Vector3(0.16, 0.92, 0.16), Vector3(side_x * 4.40, 0.46, z_bot + 0.06), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.20, 0.08, 0.20), Vector3(side_x * 4.40, 0.94, z_bot + 0.06), brass_mat)

	# Back Mezzanine Balcony Railing (Walnut top rail + Brushed-Brass balusters spanning cleanly above Aquarium!)
	HD2DEnvironment.add_box(self, Vector3(8.92, 0.09, 0.11), Vector3(0.0, 3.08, -2.16), walnut)
	HD2DEnvironment.add_box(self, Vector3(8.92, 0.04, 0.06), Vector3(0.0, 2.74, -2.16), brass_mat)
	for bi in range(15):
		var bx: float = lerpf(-4.36, 4.36, float(bi) / 14.0)
		var is_major := (bi == 0 or bi == 4 or bi == 10 or bi == 14)
		HD2DEnvironment.add_box(
			self,
			Vector3(0.14 if is_major else 0.06, 0.72, 0.14 if is_major else 0.06),
			Vector3(bx, 2.76, -2.16),
			walnut if is_major else brass_mat
		)

	# 2F Upper Furniture: Oak Bookshelves, Center Fossil Display Case & Brass Reading Lamps!
	for sh_i in range(4):
		var sx_list := [-4.05, -2.65, 2.65, 4.05]
		var bs_x: float = sx_list[sh_i]
		HD2DEnvironment.add_box(self, Vector3(1.18, 1.48, 0.48), Vector3(bs_x, 3.14, -3.72), walnut)
		HD2DEnvironment.add_quad_screen(self, Vector2(1.06, 1.34), Vector3(bs_x, 3.14, -3.472), _make_bookshelf_front_mat(sh_i))
	# Center 2F Fossil Display Case (between bookshelves!) + Aged Dark-Bronze Skull Display Stand
	HD2DEnvironment.add_box(self, Vector3(1.75, 0.86, 0.54), Vector3(0.0, 2.83, -3.72), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.80, 0.06, 0.58), Vector3(0.0, 3.28, -3.72), brass_mat)
	# Compact Dark-Bronze Museum Display Stand grounding the ancient fossil skull onto the dresser!
	var dark_bronze_mat := StandardMaterial3D.new()
	dark_bronze_mat.albedo_color = Color("#3D2B1B")
	dark_bronze_mat.metallic = 0.45
	dark_bronze_mat.roughness = 0.52
	var aged_bronze_trim := StandardMaterial3D.new()
	aged_bronze_trim.albedo_color = Color("#8C6239")
	aged_bronze_trim.metallic = 0.48
	aged_bronze_trim.roughness = 0.42
	var skull_stand := Node3D.new()
	skull_stand.name = "BalconySkullStand"
	skull_stand.position = Vector3(0.0, 3.31, -3.70)
	add_child(skull_stand)
	HD2DEnvironment.add_ground_shadow_decal(skull_stand, Vector3(0.0, 0.004, 0.0), Vector2(0.76, 0.44), 0.62)
	HD2DEnvironment.add_box(skull_stand, Vector3(0.56, 0.065, 0.34), Vector3(0.0, 0.032, 0.0), dark_bronze_mat)
	HD2DEnvironment.add_box(skull_stand, Vector3(0.44, 0.032, 0.26), Vector3(0.0, 0.078, 0.0), aged_bronze_trim)
	# Twin angled dark-bronze cradle risers holding the skull jaw solidly (zero floating gap!)
	HD2DEnvironment.add_box(skull_stand, Vector3(0.07, 0.11, 0.07), Vector3(-0.12, 0.13, 0.0), dark_bronze_mat, true, Vector3(0.0, 0.0, 10.0))
	HD2DEnvironment.add_box(skull_stand, Vector3(0.07, 0.11, 0.07), Vector3(0.12, 0.13, 0.0), dark_bronze_mat, true, Vector3(0.0, 0.0, -10.0))
	HD2DEnvironment.add_box(skull_stand, Vector3(0.32, 0.035, 0.10), Vector3(0.0, 0.155, 0.0), aged_bronze_trim)
	var skull_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/fossil_rex_skull_px.png")
	if skull_tex != null:
		var sk_sp := Sprite3D.new()
		sk_sp.name = "BalconyFossilSkull"
		sk_sp.texture = skull_tex
		sk_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sk_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sk_sp.shaded = true
		sk_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sk_sp.pixel_size = 0.62 / maxf(1.0, float(skull_tex.get_height()))
		# Warm sunset bounce tint so ancient-bone pixels (#D8C8A8) blend naturally with golden window light!
		sk_sp.modulate = Color(0.98, 0.91, 0.80, 1.0)
		sk_sp.offset = Vector2(0.0, float(skull_tex.get_height()) * 0.44)
		sk_sp.position = Vector3(0.0, 3.455, -3.69)
		add_child(sk_sp)
	# Warm Brass Balcony Wall Sconces
	for lx in [-4.9, -1.65, 1.65, 4.9]:
		HD2DEnvironment.add_omni_glow(self, Vector3(lx, 3.65, -3.35), Color(1.0, 0.86, 0.56), 0.62, 4.2)

	# Tall Sunlit Golden-Hour Upper 2F Windows (NEVER flat white!) + Subtle Volumetric Sunlight Shafts!
	for wx in [-2.75, 0.0, 2.75]:
		HD2DEnvironment.add_box(self, Vector3(1.56, 1.48, 0.14), Vector3(wx, 4.10, -3.96), walnut)
		HD2DEnvironment.add_quad_screen(self, Vector2(1.42, 1.34), Vector3(wx, 4.10, -3.88), window_sun)
		# Diagonal Volumetric Sunlight Shaft streaming from tall 2F window onto 1F oak floor!
		add_child(HD2DEnvironment.build_volumetric_light_shaft(
			Vector3(wx - 0.10, 4.45, -3.45), 1.65, 6.2, Vector3(28.0, -18.0, -22.0), Color("#FFE2A4"), 0.14
		))
	# Side Upper Sunlit Golden-Hour Windows on West & East 2F Walls!
	for sx_w in [-5.66, 5.66]:
		var inward: float = 0.08 if sx_w < 0.0 else -0.08
		var rot_y: float = 90.0 if sx_w < 0.0 else -90.0
		HD2DEnvironment.add_box(self, Vector3(0.14, 1.38, 1.46), Vector3(sx_w, 3.92, -1.55), walnut)
		HD2DEnvironment.add_quad_screen(self, Vector2(1.30, 1.24), Vector3(sx_w + inward, 3.92, -1.55), window_sun, Vector3(0.0, rot_y, 0.0))

	# --------------------------------------------------------------------------
	# 4. CENTER STARTER TABLE (1F, Wide Wooden & Brushed-Brass Research Table + 3 Classic Poké Balls!)
	# --------------------------------------------------------------------------
	var tbl_z := 0.125
	# Subtle raised oak & brass lecturer's step behind the table so Prof. Von Valencius stands tall & unobstructed!
	HD2DEnvironment.add_box(self, Vector3(1.56, 0.12, 0.86), Vector3(0.0, 0.06, -1.375), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.62, 0.03, 0.92), Vector3(0.0, 0.125, -1.375), brass_mat, false)

	HD2DEnvironment.add_box(self, Vector3(3.04, 0.10, 0.80), Vector3(0.0, 0.78, tbl_z), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(3.10, 0.05, 0.84), Vector3(0.0, 0.74, tbl_z), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(2.76, 0.02, 0.56), Vector3(0.0, 0.835, tbl_z), felt_runner, false)
	for lx_t in [-1.36, 1.36]:
		for lz_t in [-0.28, 0.28]:
			HD2DEnvironment.add_box(self, Vector3(0.13, 0.74, 0.13), Vector3(lx_t, 0.37, tbl_z + lz_t), walnut)
	HD2DEnvironment.add_box(self, Vector3(2.72, 0.08, 0.10), Vector3(0.0, 0.24, tbl_z), walnut)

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

		# Carved-Basalt & Aged-Bronze Pedestal Coaster with Glowing Elemental Ring!
		var coaster_wood := MeshInstance3D.new()
		var cwm := CylinderMesh.new()
		cwm.top_radius = 0.24
		cwm.bottom_radius = 0.27
		cwm.height = 0.044
		cwm.radial_segments = 18
		coaster_wood.mesh = cwm
		coaster_wood.position = p3 + Vector3(0.0, 0.865, 0.0)
		coaster_wood.material_override = brass_mat
		add_child(coaster_wood)

		var coaster_pad := MeshInstance3D.new()
		var cbm := CylinderMesh.new()
		cbm.top_radius = 0.195
		cbm.bottom_radius = 0.205
		cbm.height = 0.022
		cbm.radial_segments = 18
		coaster_pad.mesh = cbm
		coaster_pad.position = p3 + Vector3(0.0, 0.892, 0.0)
		coaster_pad.material_override = basalt_pad_mat
		add_child(coaster_pad)

		# Subtle Glowing Elemental Pedestal Ring (Ember-Red Left / Forest-Emerald Center / Tide-Cyan Right)
		var ped_ring := MeshInstance3D.new()
		ped_ring.name = "ElementalPedestalRing_" + sp_id
		var pr_tm := TorusMesh.new()
		pr_tm.inner_radius = 0.175
		pr_tm.outer_radius = 0.232
		pr_tm.rings = 20
		pr_tm.ring_segments = 8
		ped_ring.mesh = pr_tm
		ped_ring.position = p3 + Vector3(0.0, 0.898, 0.0)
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

		# Matching elemental indicator gem stud on the front rim of the bronze coaster
		var stud_mi := MeshInstance3D.new()
		var stud_m := SphereMesh.new()
		stud_m.radius = 0.028
		stud_m.height = 0.056
		stud_mi.mesh = stud_m
		stud_mi.position = p3 + Vector3(0.0, 0.872, 0.235)
		stud_mi.material_override = HD2DEnvironment.make_emissive_mat(col, 1.15)
		add_child(stud_mi)

		# Crisp Pixel-Art Classic Poké Ball resting proportionally on its Elemental Pedestal (~15% refined scale!)
		var orb_root := Node3D.new()
		orb_root.name = "StarterOrb3D_" + sp_id
		orb_root.position = p3 + Vector3(0.0, 1.048, 0.0)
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

		# Subtle elemental pedestal rim-glow halo behind each Poké Ball (scaled -15% in tandem!)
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

		# Subtle Rising Pixel-Art Elemental Particles above each Poké Ball (Embers / Leaf Motes / Water Sparkles)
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

		# Soft local elemental uplight tinting the bronze coaster & felt runner
		var orb_light := HD2DEnvironment.add_omni_glow(orb_root, Vector3(0.0, -0.02, 0.14), col, 0.55, 1.10)
		orb_light.name = "ElementalOrbLight_" + sp_id

		# Inspection-ONLY Holographic Preview & Name Label (hidden until player inspects this orb!)
		var inspect_root := Node3D.new()
		inspect_root.name = "StarterInspectOverlay_" + sp_id
		inspect_root.position = p3 + Vector3(0.0, 1.48, 0.0)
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
			holo_sp.pixel_size = 0.72 / maxf(1.0, float(sp_tex.get_height()))
			holo_sp.position = Vector3(0.0, 0.20, 0.0)
			holo_sp.modulate = Color(1.0, 1.0, 1.0, 0.94)
			inspect_root.add_child(holo_sp)
		# Crisp elemental glow ring beneath inspected holographic sprite (ZERO floating Label3D!)
		var halo_mi := MeshInstance3D.new()
		var halo_tm := TorusMesh.new()
		halo_tm.inner_radius = 0.18
		halo_tm.outer_radius = 0.22
		halo_tm.rings = 16
		halo_tm.ring_segments = 6
		halo_mi.mesh = halo_tm
		halo_mi.position = Vector3(0.0, -0.14, 0.0)
		halo_mi.material_override = HD2DEnvironment.make_emissive_mat(col, 1.25)
		halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inspect_root.add_child(halo_mi)

		_lab_orb_nodes[sp_id] = orb_root
		_lab_inspect_overlays[sp_id] = inspect_root

	# --------------------------------------------------------------------------
	# 5. 1F LEFT & RIGHT WOODEN LAB DESKS (Revival Matrix, Paleodex PC, Study Stands & Potted Ferns!)
	# --------------------------------------------------------------------------
	var pc_screen := HD2DEnvironment.make_pc_screen_mat()
	var slate_casing := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.24, 0.27, 0.32), Vector3.ONE, 0.78, true)

	# 1F Left Desk (Fossil Revival Matrix Desk at 2D (-112, -14) -> 3D (-3.50, 0, -0.44) — amber shard + brass microscope!)
	var ld_p := _map_2d_to_3d(Vector2(-112.0, -14.0))
	HD2DEnvironment.add_box(self, Vector3(1.45, 0.78, 0.76), ld_p + Vector3(0.0, 0.39, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.52, 0.07, 0.82), ld_p + Vector3(0.0, 0.80, 0.0), walnut)
	# Fossil specimen tray + glowing amber shard + brass microscope (zero repeating blue wireframe monitor!)
	HD2DEnvironment.add_box(self, Vector3(0.56, 0.06, 0.42), ld_p + Vector3(-0.28, 0.86, 0.02), slate_casing)
	add_child(HD2DEnvironment.build_amber_crystal_cluster(ld_p + Vector3(-0.28, 0.88, 0.02), 0.28, true))
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.06, 0.26), ld_p + Vector3(0.32, 0.86, 0.0), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.10, 0.36, 0.10), ld_p + Vector3(0.32, 1.04, -0.06), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.12, 0.24, 0.12), ld_p + Vector3(0.32, 1.18, 0.02), slate_casing, true, Vector3(-24.0, 0.0, 0.0))

	# 1F Right Desk (Paleodex & AmberBox PC Desk at 2D (+112, -14) -> 3D (+3.50, 0, -0.44))
	var rd_p := _map_2d_to_3d(Vector2(112.0, -14.0))
	HD2DEnvironment.add_box(self, Vector3(1.45, 0.78, 0.76), rd_p + Vector3(0.0, 0.39, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.52, 0.07, 0.82), rd_p + Vector3(0.0, 0.80, 0.0), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.76, 0.52, 0.14), rd_p + Vector3(-0.14, 1.10, -0.14), slate_casing)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.64, 0.40), rd_p + Vector3(-0.14, 1.10, -0.064), pc_screen)
	# Stack of field notebooks & warm brass lamp on right desk
	HD2DEnvironment.add_box(self, Vector3(0.30, 0.14, 0.24), rd_p + Vector3(0.42, 0.90, 0.06), HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.68, 0.28, 0.22), Vector3.ONE, 0.92, false, Color.BLACK, 0.0, false))
	HD2DEnvironment.add_omni_glow(self, rd_p + Vector3(0.0, 1.25, 0.25), Color(1.0, 0.86, 0.58), 0.55, 3.2)

	# 1F Front-Left & Front-Right Study Lecterns (Open Leather Field Guide Book on Left; Basin Map Board on Right!)
	var parchment_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.92, 0.87, 0.74))
	var leather_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.46, 0.20, 0.14), Vector3.ONE)
	for st_x in [-112.0, 112.0]:
		var sp3 := _map_2d_to_3d(Vector2(st_x, 42.0))
		HD2DEnvironment.add_box(self, Vector3(1.05, 0.84, 0.64), sp3 + Vector3(0.0, 0.42, 0.0), wainscot_oak)
		HD2DEnvironment.add_box(self, Vector3(1.10, 0.08, 0.70), sp3 + Vector3(0.0, 0.86, 0.0), walnut)
		if st_x < 0.0:
			# Open Leather-Bound Tactical Field Guide on Brass Lectern
			HD2DEnvironment.add_box(self, Vector3(0.68, 0.08, 0.46), sp3 + Vector3(0.0, 0.96, 0.0), leather_mat, true, Vector3(16.0, 0.0, 0.0))
			HD2DEnvironment.add_box(self, Vector3(0.28, 0.06, 0.38), sp3 + Vector3(-0.15, 1.00, 0.0), parchment_mat, false, Vector3(16.0, 0.0, -4.0))
			HD2DEnvironment.add_box(self, Vector3(0.28, 0.06, 0.38), sp3 + Vector3(0.15, 1.00, 0.0), parchment_mat, false, Vector3(16.0, 0.0, 4.0))
		else:
			# Framed Mesozoic Basin Cartography Research Board
			HD2DEnvironment.add_box(self, Vector3(0.76, 0.48, 0.10), sp3 + Vector3(0.0, 1.12, -0.08), walnut, true, Vector3(-20.0, 0.0, 0.0))
			HD2DEnvironment.add_quad_screen(self, Vector2(0.66, 0.38), sp3 + Vector3(0.0, 1.13, -0.02), HD2DEnvironment.make_world_map_mat(), Vector3(-20.0, 0.0, 0.0))

	# Terracotta Potted Prehistoric Ferns warming up the 1F entrance corners & aquarium flanks!
	# Bottom-right fern shifted right to (2.74, 0, 3.44) so it stays 100% clear of the creature resting on the red cushion!
	var pot_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.64, 0.32, 0.18), Vector3.ONE)
	var lab_fern_specs: Array[Array] = [
		["LabPottedFern_NW", Vector3(-2.65, 0.0, -1.75)],
		["LabPottedFern_NE", Vector3(2.65, 0.0, -1.75)],
		["LabPottedFern_SW", Vector3(-2.15, 0.0, 3.35)],
		["LabPottedFern_SE", Vector3(2.74, 0.0, 3.44)],
	]
	for fspec in lab_fern_specs:
		var fern_root := Node3D.new()
		fern_root.name = str(fspec[0])
		fern_root.position = fspec[1] as Vector3
		add_child(fern_root)
		HD2DEnvironment.add_box(fern_root, Vector3(0.48, 0.42, 0.48), Vector3(0.0, 0.21, 0.0), pot_mat)
		fern_root.add_child(HD2DEnvironment.build_3d_fern_or_tree(Vector3(0.0, 0.36, 0.0), false, 0.68))

	# --------------------------------------------------------------------------
	# 6. PALEO-RESEARCH CONSERVATORY ZONES:
	#    (a) Towering Amber-Encased Fossil Showcase (SW Entry Foyer: (-62, 74) -> (-1.94, 0, 2.31))
	#    (b) Glowing Amber-Extraction Vat with Rising Bubbles GPUParticles3D (West Research Wing: (-84, -34))
	#    (c) Fossil-Cleaning Table with Brushes & Rock Hammer (SW Research Wing: (-112, 78))
	#    (d) Professor's Study Nook: Mahogany Desk, Banker's Lamp, Tall Bookshelf & Pet Cushion (SE Wing: (88, 78))
	# --------------------------------------------------------------------------
	# (a) Waist-Height Glass Fossil Display Case at (-62, 74) — clears sightline to Left Researcher & Microscope Desk!
	#     Relocates the vertical amber emblem cleanly onto the far-west side wall so zero actors are obstructed!
	var sc_p := _map_2d_to_3d(Vector2(-62.0, 74.0))
	var case_root := Node3D.new()
	case_root.name = "LabLowFossilDisplayCase"
	case_root.position = sc_p
	add_child(case_root)
	# Oak & brass waist-height museum plinth (height = 0.48m)
	HD2DEnvironment.add_box(case_root, Vector3(0.86, 0.44, 0.56), Vector3(0.0, 0.22, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(case_root, Vector3(0.92, 0.06, 0.62), Vector3(0.0, 0.45, 0.0), walnut)
	HD2DEnvironment.add_box(case_root, Vector3(0.94, 0.03, 0.64), Vector3(0.0, 0.485, 0.0), brass_mat, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.72, 0.04, 0.44), Vector3(0.0, 0.51, 0.0), velvet_crimson, false)
	# Pixel-art glowing Amber-Encased Ammonite specimen resting cleanly inside the low glass vitrine!
	var spec_sp := Sprite3D.new()
	spec_sp.name = "LabAmberSpecimenSprite"
	spec_sp.texture = HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_amber_specimen_case.png")
	spec_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spec_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spec_sp.alpha_scissor_threshold = 0.50
	spec_sp.shaded = false
	spec_sp.pixel_size = 0.34 / 48.0
	spec_sp.offset = Vector2(0.0, 21.0)
	spec_sp.position = Vector3(0.0, 0.54, 0.0)
	case_root.add_child(spec_sp)
	# Clear low museum glass vitrine box + hollow 4-edge slim brass top rim (so amber ammonite shines clearly through top glass!)
	var case_glass := StandardMaterial3D.new()
	case_glass.albedo_color = Color(0.84, 0.95, 0.98, 0.16)
	case_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	case_glass.roughness = 0.10
	case_glass.metallic = 0.10
	case_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	HD2DEnvironment.add_box(case_root, Vector3(0.80, 0.34, 0.50), Vector3(0.0, 0.68, 0.0), case_glass, false)
	for gcx in [-0.40, 0.40]:
		for gcz in [-0.25, 0.25]:
			HD2DEnvironment.add_box(case_root, Vector3(0.03, 0.35, 0.03), Vector3(gcx, 0.68, gcz), brass_mat, false)
	# Slim perimeter brass lip around clear top glass (never an opaque lid blocking the specimen!)
	HD2DEnvironment.add_box(case_root, Vector3(0.84, 0.03, 0.035), Vector3(0.0, 0.855, -0.25), brass_mat, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.84, 0.03, 0.035), Vector3(0.0, 0.855, 0.25), brass_mat, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.035, 0.03, 0.53), Vector3(-0.40, 0.855, 0.0), brass_mat, false)
	HD2DEnvironment.add_box(case_root, Vector3(0.035, 0.03, 0.53), Vector3(0.40, 0.855, 0.0), brass_mat, false)
	HD2DEnvironment.add_omni_glow(case_root, Vector3(0.0, 0.72, 0.12), Color("#FFB042"), 0.42, 2.4)

	# Relocated Amber Emblem Tapestry mounted flat on the far-west side wall (zero sightline obstruction!)
	var wall_emb := HD2DEnvironment.make_swaying_prop_quad(
		"res://assets/interiors/lab_amber_showcase_fossil.png",
		Vector2(0.84, 1.28),
		Vector3(-5.62, 2.18, 2.28),
		false,
		0.0,
		0.0
	)
	wall_emb.name = "LabWestWallAmberEmblem"
	wall_emb.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	add_child(wall_emb)

	# (b) Glowing Amber-Extraction Vat + Rising Bubble GPUParticles3D beside the West Revival Bench!
	var vat_p := _map_2d_to_3d(Vector2(-84.0, -34.0))
	HD2DEnvironment.add_box(self, Vector3(0.68, 0.36, 0.68), vat_p + Vector3(0.0, 0.18, 0.0), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.72, 0.06, 0.72), vat_p + Vector3(0.0, 0.38, 0.0), brass_mat)
	var vat_glass := StandardMaterial3D.new()
	vat_glass.albedo_color = Color(0.98, 0.72, 0.24, 0.56)
	vat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vat_glass.emission_enabled = true
	vat_glass.emission = Color("#FFA828")
	vat_glass.emission_energy_multiplier = 0.85
	vat_glass.roughness = 0.20
	var vat_cyl := MeshInstance3D.new()
	var vc := CylinderMesh.new()
	vc.top_radius = 0.26
	vc.bottom_radius = 0.26
	vc.height = 0.96
	vc.radial_segments = 14
	vat_cyl.mesh = vc
	vat_cyl.position = vat_p + Vector3(0.0, 0.88, 0.0)
	vat_cyl.material_override = vat_glass
	add_child(vat_cyl)
	HD2DEnvironment.add_box(self, Vector3(0.64, 0.08, 0.64), vat_p + Vector3(0.0, 1.38, 0.0), brass_mat)
	var vat_gpu := HD2DEnvironment.build_chimney_smoke_gpu(vat_p + Vector3(0.0, 0.56, 0.0), 0.42, true)
	vat_gpu.name = "AmberVatBubblesGPU"
	add_child(vat_gpu)
	HD2DEnvironment.add_omni_glow(self, vat_p + Vector3(0.0, 0.95, 0.28), Color("#FFB844"), 0.78, 3.4)

	# (c) Fossil-Cleaning Table with Basalt Nodules, Rock Hammer & Brushes (SW Wing)
	var ft_p := _map_2d_to_3d(Vector2(-112.0, 78.0))
	HD2DEnvironment.add_box(self, Vector3(1.18, 0.74, 0.72), ft_p + Vector3(0.0, 0.37, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.08, 0.78), ft_p + Vector3(0.0, 0.78, 0.0), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.38, 0.14, 0.30), ft_p + Vector3(-0.24, 0.88, 0.0), wall_stone_trim)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.05, 0.08), ft_p + Vector3(0.28, 0.85, 0.08), brass_mat, false, Vector3(0.0, 24.0, 0.0))
	HD2DEnvironment.add_box(self, Vector3(0.24, 0.06, 0.18), ft_p + Vector3(0.24, 0.86, -0.14), parchment_mat, false)

	# (d) Professor's Study Nook: Cluttered Mahogany Desk, Glowing Banker's Lamp & Pet Cushion!
	var sd_p := _map_2d_to_3d(Vector2(88.0, 78.0))
	HD2DEnvironment.add_box(self, Vector3(1.26, 0.76, 0.76), sd_p + Vector3(0.0, 0.38, 0.0), walnut)
	HD2DEnvironment.add_box(self, Vector3(1.34, 0.08, 0.84), sd_p + Vector3(0.0, 0.79, 0.0), wainscot_oak)
	# Banker's lamp (emerald shade + warm amber bulb) & stacked leather field tomes!
	var banker_green := HD2DEnvironment.make_emissive_mat(Color("#2E9A62"), 0.85)
	HD2DEnvironment.add_box(self, Vector3(0.09, 0.28, 0.09), sd_p + Vector3(0.42, 0.96, -0.14), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.28, 0.15, 0.18), sd_p + Vector3(0.42, 1.12, -0.14), banker_green, false)
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.04, 0.28), sd_p + Vector3(-0.14, 0.86, 0.04), parchment_mat, false)
	HD2DEnvironment.add_box(self, Vector3(0.24, 0.14, 0.22), sd_p + Vector3(-0.46, 0.90, -0.12), velvet_crimson)
	HD2DEnvironment.add_omni_glow(self, sd_p + Vector3(0.36, 1.24, 0.12), Color("#FFCF70"), 0.86, 3.8)
	# Plush Crimson Velvet Pet Cushion beneath the snoozing Lab Partner Creature (56, 82)!
	var cush_p := _map_2d_to_3d(Vector2(56.0, 82.0))
	var cush_mi := MeshInstance3D.new()
	var c_cyl := CylinderMesh.new()
	c_cyl.top_radius = 0.36
	c_cyl.bottom_radius = 0.40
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
	var dark_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.26, 0.23, 0.21), Vector3.ONE, 0.92, true)
	var bronze_rim := _make_carved_bronze_inlay_mat(false)
	HD2DEnvironment.add_box(self, Vector3(0.46, 0.22, 0.46), pos + Vector3(0.0, 0.11, 0.0), dark_stone)
	HD2DEnvironment.add_box(self, Vector3(0.54, 0.10, 0.54), pos + Vector3(0.0, 0.24, 0.0), bronze_rim)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color("#E87A24")
	ember_mat.emission_enabled = true
	ember_mat.emission = Color("#FF8E2C")
	ember_mat.emission_energy_multiplier = 0.92
	HD2DEnvironment.add_box(self, Vector3(0.30, 0.10, 0.30), pos + Vector3(0.0, 0.30, 0.0), ember_mat, false)
	add_child(HD2DEnvironment.build_amber_crystal_cluster(pos + Vector3(0.0, 0.34, 0.0), 0.38, true))
	var omni := OmniLight3D.new()
	omni.position = pos + Vector3(0.0, 0.95, 0.0)
	omni.light_color = Color("#FFB458")
	omni.light_energy = 1.15
	omni.omni_range = 4.8
	omni.omni_attenuation = 1.45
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

	var pit_dirt := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.56, 0.50, 0.42), Vector3(4.5, 5.5, 1.0), 0.94, true)
	var chasm_void := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.16, 0.14, 0.15), Vector3(3.0, 1.5, 1.0), 0.96, true)
	var cliff_rock := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.36, 0.34, 0.33), Vector3(3.5, 2.2, 1.0), 0.94, true)
	var masonry := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.52, 0.47, 0.41), Vector3(2.8, 1.8, 1.0), 0.92, true)
	var step_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.60, 0.55, 0.48), Vector3(2.4, 2.4, 1.0), 0.92, true)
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

	# Twin Carved Trial Statues flanking the Lobby Entrance (X = ±2.125m, Z = +5.56m)
	for sx in [-2.125, 2.125]:
		HD2DEnvironment.add_box(self, Vector3(0.76, 0.24, 0.76), Vector3(sx, 0.12, 5.56), basalt_trim)
		HD2DEnvironment.add_box(self, Vector3(0.60, 0.56, 0.60), Vector3(sx, 0.52, 5.56), masonry)
		HD2DEnvironment.add_box(self, Vector3(0.66, 0.10, 0.66), Vector3(sx, 0.84, 5.56), bronze_static)
		# Sculpted prehistoric fossil crest finial atop each Trial Statue
		HD2DEnvironment.add_box(self, Vector3(0.36, 0.44, 0.36), Vector3(sx, 1.10, 5.56), step_stone)
		HD2DEnvironment.add_box(self, Vector3(0.24, 0.14, 0.06), Vector3(sx, 0.52, 5.88), _make_recessed_amber_socket_mat(true), false)

	# [R] Reset Puzzle Carved Pedestal on Lobby East (X = +3.375m, Z = +4.75m)
	HD2DEnvironment.add_box(self, Vector3(0.66, 0.20, 0.66), Vector3(3.375, 0.10, 4.75), basalt_trim)
	HD2DEnvironment.add_box(self, Vector3(0.46, 0.46, 0.46), Vector3(3.375, 0.43, 4.75), masonry)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.10, 0.34), Vector3(3.375, 0.70, 4.75), _make_recessed_amber_socket_mat(true), false)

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

	# Carved Bronze & Warm Amber Basalt Emblem Crest on the North Sanctum Wall behind Warden Taro
	HD2DEnvironment.add_box(self, Vector3(0.92, 0.92, 0.14), Vector3(0.0, 2.25, -6.88), basalt_trim)
	HD2DEnvironment.add_box(self, Vector3(0.68, 0.68, 0.18), Vector3(0.0, 2.25, -6.85), bronze_static, false)
	HD2DEnvironment.add_box(self, Vector3(0.38, 0.38, 0.22), Vector3(0.0, 2.25, -6.82), _make_recessed_amber_socket_mat(true), false)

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

	# Live 3D Pushable Cracked Basalt Boulders synced 1:1 with ApexTrial1Interior.push_boulders!
	var boulder_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.44, 0.40, 0.36), Vector3.ONE, 0.90, true)
	for b_node in gym_boulders_raw:
		if not is_instance_valid(b_node) or not (b_node is Node2D):
			continue
		var b2d := b_node as Node2D
		var b3_root := Node3D.new()
		b3_root.name = "HD2DBoulder_" + str(b2d.name)
		var is_lk: bool = bool(b2d.get("is_locked")) if b2d.get("is_locked") != null else false
		var crack_mat := _make_recessed_amber_socket_mat(is_lk)
		# Multi-tiered faceted basalt boulder with glowing amber rune crack bands
		HD2DEnvironment.add_box(b3_root, Vector3(0.56, 0.44, 0.56), Vector3(0.0, 0.22, 0.0), boulder_stone)
		HD2DEnvironment.add_box(b3_root, Vector3(0.44, 0.14, 0.44), Vector3(0.0, 0.48, 0.0), step_stone)
		HD2DEnvironment.add_box(b3_root, Vector3(0.60, 0.06, 0.10), Vector3(0.0, 0.24, 0.0), crack_mat, false)
		HD2DEnvironment.add_box(b3_root, Vector3(0.10, 0.06, 0.60), Vector3(0.0, 0.24, 0.0), crack_mat, false)
		var bp3 := _map_2d_to_3d(b2d.position)
		b3_root.position = Vector3(bp3.x, -0.14 if is_lk else 0.0, bp3.z)
		add_child(b3_root)
		_gym_boulder_pairs.append({ "node2d": b2d, "node3d": b3_root, "crack_mat": crack_mat })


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
			var cmat := bp.get("crack_mat") as StandardMaterial3D
			if is_instance_valid(b2) and is_instance_valid(b3):
				var bpos := _map_2d_to_3d(b2.position)
				var is_lk: bool = bool(b2.get("is_locked")) if b2.get("is_locked") != null else false
				var want_y: float = -0.14 if is_lk else 0.0
				b3.position = Vector3(bpos.x, lerpf(b3.position.y, want_y, clampf(delta * 10.0, 0.0, 1.0)) if delta > 0.0 else want_y, bpos.z)
				if cmat != null:
					cmat.emission_energy_multiplier = 0.66 if is_lk else 0.24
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
			p3.y += 0.22
		var want_in_role := OverworldPlayer.resolve_active_player_role(false)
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
				_e_keycap_3d.position = Vector3(t3.x, base_y + 1.84 + sin(_anim_t * 5.0) * 0.06, t3.z)

		if is_instance_valid(camera):
			var bz := _player_2d.bench_camera_zoom_offset
			if room_kind == "valencius_lab":
				var target_cam := Vector3(clampf(p3.x * 0.24, -1.2, 1.2), 5.15 + p3.y * 0.42 + bz * 0.35, 9.55 + clampf(p3.z * 0.18, -0.5, 0.5) + bz)
				camera.position = camera.position.lerp(target_cam, clampf(delta * 5.0, 0.0, 1.0)) if delta > 0.0 else target_cam
				camera.look_at(Vector3(p3.x * 0.22, 1.48 + p3.y * 0.35, -0.75 + p3.z * 0.14), Vector3.UP)
			elif room_kind == "trial_arena":
				var cam_x := clampf(p3.x * 0.26, -1.65, 1.65)
				var cam_y := 5.85 + p3.y * 0.55 + bz * 0.35
				var cam_z := clampf(p3.z + 6.75, 0.35, 11.95) + bz
				var target_cam := Vector3(cam_x, cam_y, cam_z)
				camera.position = camera.position.lerp(target_cam, clampf(delta * 5.5, 0.0, 1.0)) if delta > 0.0 else target_cam
				camera.look_at(Vector3(p3.x * 0.22, 0.56 + p3.y * 0.62, clampf(p3.z - 1.45, -5.85, 4.75)), Vector3.UP)
			else:
				var base_y := float(_extended_cam_spec.get("base_y", 5.85)) if not _extended_cam_spec.is_empty() else (6.7 if room_kind == "trial_arena" else (6.25 if room_kind in ["med_bay_2f", "battle_dojo"] else (5.85 if room_kind == "house_f1" else (5.55 if room_kind in ["med_bay", "tech_mart"] else 5.25))))
				var base_z := float(_extended_cam_spec.get("base_z", 8.95)) if not _extended_cam_spec.is_empty() else (9.1 if room_kind == "trial_arena" else (9.75 if room_kind in ["med_bay_2f", "battle_dojo"] else (8.75 if room_kind in ["med_bay", "house_f1", "tech_mart"] else 7.65)))
				var look_y := float(_extended_cam_spec.get("look_y", 0.72)) if not _extended_cam_spec.is_empty() else (0.70 if room_kind in ["med_bay", "med_bay_2f", "battle_dojo"] else (0.62 if room_kind in ["house_f1", "tech_mart"] else 0.50))
				var clamp_x := float(_extended_cam_spec.get("clamp_x", 2.0)) if not _extended_cam_spec.is_empty() else (1.8 if room_kind in ["med_bay_2f", "battle_dojo"] else (1.6 if room_kind == "house_f1" else 1.5))
				var target_cam := Vector3(clampf(p3.x * 0.30, -clamp_x, clamp_x), base_y + bz * 0.35, base_z + clampf(p3.z * 0.22, -0.7, 0.8) + bz)
				camera.position = camera.position.lerp(target_cam, clampf(delta * 5.0, 0.0, 1.0)) if delta > 0.0 else target_cam
				camera.look_at(Vector3(p3.x * 0.26, look_y, p3.z * 0.18 - 0.25), Vector3.UP)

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
		var is_counter_npc: bool = room_kind == "med_bay_2f" and str(a2d.name) in ["KindleGuildClerk", "SparringRingAttendant", "TeaMasterNPC"]
		var is_dojo_master: bool = room_kind == "battle_dojo" and str(a2d.name) == "DojoMasterKenji"
		var meta_y: float = float(a2d.get_meta("hd2d_y_offset", 0.0))
		a3.y = get_lab_elevation_y(a2d.position) if room_kind == "valencius_lab" else (meta_y if meta_y > 0.001 else (0.24 if is_counter_npc else (0.18 if is_dojo_master else 0.0)))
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
	if pos_2d.y <= -132.0:
		return _warden_dais_y
	if pos_2d.y < -104.0:
		var t := clampf((-104.0 - pos_2d.y) / 28.0, 0.0, 1.0)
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


func _build_med_bay_diorama() -> void:
	## Cozy Pokémon Center × Paleo-Tech HD-2D Amber-Core Med-Bay 1F:
	##  - Warm sandstone & cedar floor with circular Amber-Core / Poké-Ball rug leading from entrance to counter
	##  - North-Center: Curved beveled horseshoe reception desk with recessed glowing amber-coral cross/crest,
	##    Med-Bay Nurse centered behind it, reusable HealingTray.tscn (6 two-tone Capture Orbs + sparkles) to her left
	##  - Left Wing: Classic Gen 5 BW2 Compact Tech-Mart Counter (blue-and-amber awning, stocked item shelves)
	##  - Right Wing: Beveled AmberBox PC Terminal (animated pixel screen) + Cozy Waiting Nook (cushioned bench,
	##    coffee table, potted ferns & Resting Scout NPC)
	##  - Back-Left Corner: Warm-lit 2F Lounge Lift with "2F LOUNGE & GUILD" plaque
	##  - Wainscoted walls, Kindle Isles Map poster, ceiling rafters & 3 warm OmniLight3D ceiling pendants!
	var floor_tile := HD2DEnvironment.make_pixel_mat("res://assets/interiors/medbay_soft_wood_floor.png", Color(0.92, 0.86, 0.78), Vector3(4.5, 3.2, 1.0), 0.88, true)
	var floor_trim := HD2DEnvironment.make_interior_wood_mat(Color(0.54, 0.36, 0.20), Vector3(4.0, 2.0, 1.0))
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.79, 0.72, 0.60))
	var wainscot_oak := HD2DEnvironment.make_interior_wood_mat(Color(0.50, 0.33, 0.19), Vector3(4.2, 1.2, 1.0))
	var cedar_dark := HD2DEnvironment.make_interior_wood_mat(Color(0.28, 0.18, 0.10), Vector3(2.4, 2.0, 1.0))
	var coral_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#CC4438"), Vector3(2.0, 1.0, 1.0), 0.80, false)
	var cushion_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B93B32"), Vector3(2.0, 2.0, 1.0), 0.90, false)
	var mart_blue := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#25629E"), Vector3(2.0, 1.0, 1.0), 0.80, false)
	var amber_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#DFA236"), Vector3(2.0, 1.0, 1.0), 0.65, false)
	var brass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.66, 0.32), Vector3(2.0, 2.0, 1.0), 0.42, true)
	brass_mat.metallic = 0.36
	var stone_counter := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.89, 0.84, 0.75), Vector3(2.2, 1.0, 1.0), 0.84, true)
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

	# 1. Floor, Circular Amber-Core Rug Inlay & Entrance Welcome Mat
	HD2DEnvironment.add_box(self, Vector3(9.4, 0.24, 6.8), Vector3(0.0, -0.12, 0.0), floor_tile)
	HD2DEnvironment.add_box(self, Vector3(9.5, 0.04, 0.22), Vector3(0.0, 0.02, -3.15), floor_trim, false)

	var med_mi := MeshInstance3D.new()
	var med_qm := QuadMesh.new()
	med_qm.size = Vector2(2.85, 2.85)
	med_mi.mesh = med_qm
	med_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	med_mi.position = Vector3(0.0, 0.022, 0.72)
	med_mi.material_override = _make_medbay_floor_medallion()
	med_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(med_mi)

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
	# Sculpted Brass Wall Clock mounted cleanly on the east wall above the bookcase!
	var med_clock := MeshInstance3D.new()
	var mc_cyl := CylinderMesh.new()
	mc_cyl.top_radius = 0.24
	mc_cyl.bottom_radius = 0.24
	mc_cyl.height = 0.06
	mc_cyl.radial_segments = 14
	med_clock.mesh = mc_cyl
	med_clock.position = Vector3(4.50, 2.18, -0.25)
	med_clock.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	med_clock.material_override = brass_mat
	add_child(med_clock)
	var med_face := MeshInstance3D.new()
	var mf_cyl := CylinderMesh.new()
	mf_cyl.top_radius = 0.18
	mf_cyl.bottom_radius = 0.18
	mf_cyl.height = 0.07
	mf_cyl.radial_segments = 12
	med_face.mesh = mf_cyl
	med_face.position = Vector3(4.48, 2.18, -0.25)
	med_face.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	med_face.material_override = stone_counter
	add_child(med_face)
	HD2DEnvironment.add_box(self, Vector3(0.04, 0.12, 0.03), Vector3(4.43, 2.23, -0.25), cedar_dark, false)
	HD2DEnvironment.add_box(self, Vector3(0.04, 0.03, 0.10), Vector3(4.43, 2.18, -0.20), coral_red, false)
	# Cozy brass desk lamp beside the AmberBox PC console!
	var med_pal := { "walnut": cedar_dark, "brass": brass_mat }
	ExtendedRooms._add_brass_desk_lamp(self, Vector3(3.12, 0.88, -1.26), med_pal, Color("#FFD278"))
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
	var seg_angles: Array[float] = [-64.0, -32.0, 0.0, 32.0, 64.0]
	for ang_deg in seg_angles:
		var rad := deg_to_rad(ang_deg)
		var seg_root := Node3D.new()
		seg_root.position = Vector3(arc_center.x + sin(rad) * arc_radius, 0.0, arc_center.z + cos(rad) * arc_radius)
		seg_root.rotation_degrees.y = ang_deg
		add_child(seg_root)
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
		var sz := arc_center.z + cos(srad) * arc_radius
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
		add_child(drum)
		var cap := MeshInstance3D.new()
		var ccyl := CylinderMesh.new()
		ccyl.top_radius = 0.305
		ccyl.bottom_radius = 0.305
		ccyl.height = 0.09
		ccyl.radial_segments = 14
		cap.mesh = ccyl
		cap.position = Vector3(sx, 0.86, sz)
		cap.material_override = cedar_dark
		add_child(cap)
	# Recessed glowing Amber-Coral Cross/Crest Emblem centered on the front face of the curved desk!
	var crest_z := arc_center.z + arc_radius + 0.245
	HD2DEnvironment.add_box(self, Vector3(0.54, 0.48, 0.05), Vector3(0.0, 0.44, crest_z), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.46, 0.40, 0.055), Vector3(0.0, 0.44, crest_z + 0.01), obsidian_recess)
	HD2DEnvironment.add_box(self, Vector3(0.11, 0.30, 0.06), Vector3(0.0, 0.44, crest_z + 0.02), cross_emissive, false)
	HD2DEnvironment.add_box(self, Vector3(0.30, 0.11, 0.06), Vector3(0.0, 0.44, crest_z + 0.02), cross_emissive, false)
	HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 0.48, crest_z + 0.30), Color("#F0764E"), 0.42, 2.2)

	# 3b. REUSABLE 6-SLOT HEALING TRAY (HealingTray.tscn) — starts EMPTY at idle until player heals!
	var tray_ps := ResourceLoader.load("res://scenes/props/HealingTray.tscn") as PackedScene
	if tray_ps != null:
		medbay_healing_tray = tray_ps.instantiate() as HealingTray
	else:
		medbay_healing_tray = HealingTray.new()
	medbay_healing_tray.name = "MedBayHealingTray"
	medbay_healing_tray.position = Vector3(-1.56, 0.0, -2.14)
	medbay_healing_tray.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	add_child(medbay_healing_tray)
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

	# 4. LEFT WING — CLASSIC GEN 5 BW2 COMPACT TECH-MART COUNTER (Clean Awning Clearance + Warm Walnut Shelves!)
	var mart_p := Vector3(-2.75, 0.0, 0.375)
	# Beveled sandstone & dark cedar sales counter facing +X
	HD2DEnvironment.add_box(self, Vector3(0.62, 0.14, 1.66), Vector3(mart_p.x, 0.07, mart_p.z), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.68, 0.72, 1.72), Vector3(mart_p.x, 0.48, mart_p.z), stone_counter)
	HD2DEnvironment.add_box(self, Vector3(0.70, 0.13, 1.74), Vector3(mart_p.x, 0.66, mart_p.z), mart_blue)
	HD2DEnvironment.add_box(self, Vector3(0.71, 0.05, 1.75), Vector3(mart_p.x, 0.57, mart_p.z), amber_trim)
	HD2DEnvironment.add_box(self, Vector3(0.78, 0.09, 1.82), Vector3(mart_p.x, 0.89, mart_p.z), cedar_dark)
	# Compact Blue-and-Amber Striped Awning Trim Overhead — trimmed back & nudged slightly forward/south so it sits 100% clear of the 2F Lift behind it!
	var awning_root := Node3D.new()
	awning_root.name = "TechMartAwning"
	add_child(awning_root)
	for az in [mart_p.z - 0.24, mart_p.z + 0.88]:
		var post := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.032
		pc.bottom_radius = 0.038
		pc.height = 0.94
		pc.radial_segments = 10
		post.mesh = pc
		post.position = Vector3(mart_p.x + 0.30, 1.38, az)
		post.material_override = brass_mat
		awning_root.add_child(post)
	for si in range(4):
		var stripe_z: float = mart_p.z - 0.12 + float(si) * 0.32
		var stripe_mat := mart_blue if (si % 2 == 0) else amber_trim
		var awn := HD2DEnvironment.add_box(awning_root, Vector3(0.62, 0.08, 0.31), Vector3(mart_p.x + 0.23, 1.88, stripe_z), stripe_mat)
		awn.rotation_degrees.z = -16.0
		HD2DEnvironment.add_box(awning_root, Vector3(0.07, 0.13, 0.31), Vector3(mart_p.x + 0.51, 1.74, stripe_z), stripe_mat)
	# Stocked pixel-art item shelves along West Wall in warm dark-stained walnut wood matching the right-hand bookshelf!
	var shelf_walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.45, 0.29, 0.17), Vector3(1.8, 2.0, 1.0))
	var stock_shelf_box := HD2DEnvironment.add_box(self, Vector3(0.46, 1.62, 1.72), Vector3(-4.26, 0.81, mart_p.z), shelf_walnut)
	stock_shelf_box.name = "TechMartStockShelf"
	HD2DEnvironment.add_box(self, Vector3(0.52, 0.10, 1.78), Vector3(-4.26, 1.66, mart_p.z), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.50, 0.10, 1.76), Vector3(-4.26, 1.75, mart_p.z), mart_blue)
	# Crisp +X room-facing pixel-art stocked-item front quad mounted squarely on the walnut shelving carcass
	var stock_face := MeshInstance3D.new()
	stock_face.name = "TechMartStockShelfFront"
	var sf_qm := QuadMesh.new()
	sf_qm.size = Vector2(1.58, 1.48)
	stock_face.mesh = sf_qm
	stock_face.position = Vector3(-4.02, 0.81, mart_p.z)
	stock_face.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	stock_face.material_override = _make_techmart_stock_shelf_mat()
	stock_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stock_face)
	# Display HD-2D Amber Capture Orb sitting on the Tech-Mart counter (ZERO SphereMesh!)
	var mart_orb := Sprite3D.new()
	mart_orb.name = "TechMartCounterOrbHD2D"
	mart_orb.set_meta("no_contact_shadow", true)
	mart_orb.texture = HD2DEnvironment.load_pixel_tex("res://assets/sprites/items/overworld_hd2d/item_ball_amber.png")
	mart_orb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mart_orb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	mart_orb.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	mart_orb.shaded = false
	mart_orb.pixel_size = 0.0085
	mart_orb.position = Vector3(mart_p.x + 0.06, 1.04, mart_p.z - 0.52)
	add_child(mart_orb)
	# Warm under-awning counter light illuminating the Tech-Mart Clerk, Capture Orb & warm walnut shelves!
	HD2DEnvironment.add_omni_glow(self, Vector3(mart_p.x - 0.48, 1.56, mart_p.z + 0.08), Color(1.0, 0.90, 0.68), 0.86, 3.6)

	# 5. RIGHT WING — BEVELED AMBERBOX PC KIOSK + COZY WAITING NOOK (Cushioned Bench, Coffee Table & Ferns!)
	var pc_p := Vector3(2.75, 0.0, -1.31)
	HD2DEnvironment.add_box(self, Vector3(0.92, 0.14, 0.68), Vector3(pc_p.x, 0.07, pc_p.z), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.86, 0.68, 0.62), Vector3(pc_p.x, 0.48, pc_p.z), obsidian_recess)
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.07, 0.72), Vector3(pc_p.x, 0.84, pc_p.z), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.72, 0.56, 0.16), Vector3(pc_p.x, 1.16, pc_p.z - 0.16), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.76, 0.06, 0.22), Vector3(pc_p.x, 1.46, pc_p.z - 0.14), brass_mat)
	_amberbox_pc_mat = _make_amberbox_pc_screen_mat()
	HD2DEnvironment.add_quad_screen(self, Vector2(0.58, 0.42), Vector3(pc_p.x, 1.16, pc_p.z - 0.07), _amberbox_pc_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(pc_p.x, 1.24, pc_p.z + 0.28), Color(0.28, 0.84, 0.94), 0.55, 2.6)

	# Cozy Waiting Nook on Right Wing (matching MedBayLoungeBench at (76, 22) -> (2.375, 0.6875)!)
	HD2DEnvironment.add_box(self, Vector3(2.58, 0.025, 2.10), Vector3(2.48, 0.014, 0.88), coral_red, false)
	HD2DEnvironment.add_box(self, Vector3(2.38, 0.028, 1.90), Vector3(2.48, 0.018, 0.88), floor_trim, false)
	# Cushioned Waiting Bench (oak frame + plush warm-red seat cushion + beveled backrest & armrests)
	HD2DEnvironment.add_box(self, Vector3(1.26, 0.10, 0.50), Vector3(2.375, 0.36, 0.6875), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(1.16, 0.09, 0.44), Vector3(2.375, 0.45, 0.70), cushion_red)
	HD2DEnvironment.add_box(self, Vector3(1.26, 0.40, 0.10), Vector3(2.375, 0.64, 0.46), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(1.18, 0.24, 0.06), Vector3(2.375, 0.64, 0.52), cushion_red)
	for lx in [1.80, 2.95]:
		HD2DEnvironment.add_box(self, Vector3(0.10, 0.56, 0.50), Vector3(lx, 0.28, 0.6875), cedar_dark)
	# Low Wooden Coffee Table with Glazed Teapot & Field Guide
	HD2DEnvironment.add_box(self, Vector3(0.98, 0.08, 0.52), Vector3(2.375, 0.36, 1.48), floor_trim)
	for clx in [1.98, 2.77]:
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.34, 0.44), Vector3(clx, 0.17, 1.48), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.24, 0.04, 0.18), Vector3(2.22, 0.42, 1.48), coral_red, false)
	var pot_tea := Sprite3D.new()
	pot_tea.name = "MedBayLoungeTeapotHD2D"
	pot_tea.set_meta("no_contact_shadow", true)
	pot_tea.texture = HD2DEnvironment.load_pixel_tex("res://assets/sprites/items/overworld_hd2d/item_copper_kettle.png")
	pot_tea.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pot_tea.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	pot_tea.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pot_tea.shaded = false
	pot_tea.pixel_size = 0.0082
	pot_tea.position = Vector3(2.58, 0.50, 1.44)
	add_child(pot_tea)

	# Care Bookshelf along the East Wall beside Waiting Nook
	HD2DEnvironment.add_box(self, Vector3(0.56, 1.56, 1.08), Vector3(4.24, 0.78, -0.25), _make_bookshelf_front_mat(0))
	HD2DEnvironment.add_box(self, Vector3(0.62, 0.10, 1.14), Vector3(4.24, 1.59, -0.25), cedar_dark)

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

	# 6. BACK-LEFT CORNER — WARM-LIT 2F LOUNGE LIFT / STAIRCASE ("2F LOUNGE & GUILD")
	var lift_p := Vector3(-3.62, 0.0, -2.62)
	var amber_glass := StandardMaterial3D.new()
	amber_glass.albedo_color = Color(0.86, 0.58, 0.22, 0.84)
	amber_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber_glass.emission_enabled = true
	amber_glass.emission = Color("#D88A24")
	amber_glass.emission_energy_multiplier = 0.52
	amber_glass.roughness = 0.28
	HD2DEnvironment.add_box(self, Vector3(1.26, 2.38, 0.62), Vector3(lift_p.x, 1.19, lift_p.z - 0.18), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(0.14, 2.36, 0.72), Vector3(lift_p.x - 0.56, 1.18, lift_p.z - 0.12), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.14, 2.36, 0.72), Vector3(lift_p.x + 0.56, 1.18, lift_p.z - 0.12), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(1.34, 0.24, 0.78), Vector3(lift_p.x, 2.38, lift_p.z - 0.12), cedar_dark)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.16, 0.76), Vector3(lift_p.x, 2.38, lift_p.z - 0.09), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(0.46, 1.98, 0.08), Vector3(lift_p.x - 0.24, 1.08, lift_p.z + 0.14), amber_glass, false)
	HD2DEnvironment.add_box(self, Vector3(0.46, 1.98, 0.08), Vector3(lift_p.x + 0.24, 1.08, lift_p.z + 0.14), amber_glass, false)
	HD2DEnvironment.add_box(self, Vector3(0.06, 2.02, 0.11), Vector3(lift_p.x, 1.08, lift_p.z + 0.15), brass_mat)
	# Brass Deco lift door crossbars so the glass reads crisply as a Paleo-Tech elevator!
	for ly in [0.68, 1.24, 1.76]:
		HD2DEnvironment.add_box(self, Vector3(0.98, 0.045, 0.10), Vector3(lift_p.x, ly, lift_p.z + 0.15), cedar_dark, false)
	HD2DEnvironment.add_box(self, Vector3(1.18, 0.08, 0.48), Vector3(lift_p.x, 0.04, lift_p.z + 0.36), stone_counter)
	HD2DEnvironment.add_omni_glow(self, Vector3(lift_p.x, 1.48, lift_p.z + 0.48), Color(1.0, 0.74, 0.28), 0.42, 2.6)
	# Crisp baked pixel-art Up-Stairs & Guild Crest icon plaque mounted cleanly on the 2F arch stonework (ZERO floating Label3D!)
	var stairs_crest_mat := StandardMaterial3D.new()
	var stairs_crest_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/medbay_2f_stairs_crest.png")
	if stairs_crest_tex != null:
		stairs_crest_mat.albedo_texture = stairs_crest_tex
	else:
		stairs_crest_mat.albedo_color = Color("#2C262B")
	stairs_crest_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	stairs_crest_mat.roughness = 0.65
	HD2DEnvironment.add_quad_screen(self, Vector2(0.84, 0.35), Vector3(lift_p.x, 2.38, lift_p.z + 0.305), stairs_crest_mat)

	# 7. Potted Prehistoric Cycad Ferns & Warm Wall Sconces
	var pot_positions: Array[Vector3] = [
		Vector3(-2.45, 0.0, -2.52),
		Vector3(4.02, 0.0, -2.55),
		Vector3(-4.02, 0.0, 2.32),
		Vector3(4.02, 0.0, 2.32),
	]
	for pp in pot_positions:
		var pot := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.24
		pcyl.bottom_radius = 0.18
		pcyl.height = 0.44
		pcyl.radial_segments = 12
		pot.mesh = pcyl
		pot.position = Vector3(pp.x, 0.22, pp.z)
		pot.material_override = coral_red
		pot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(pot)
		_spawn_potted_fern_sprite(Vector3(pp.x, 0.36, pp.z), 1.12)

	var sconce_glow := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.80, 0.40), 1.05)
	for sx in [-4.48, 4.48]:
		for sz in [-1.25, 1.35]:
			HD2DEnvironment.add_box(self, Vector3(0.14, 0.24, 0.16), Vector3(sx, 1.72, sz), sconce_glow, false)
			HD2DEnvironment.add_box(self, Vector3(0.18, 0.08, 0.22), Vector3(sx, 1.58, sz), brass_mat)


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
	var wall_plaster := HD2DEnvironment.make_interior_plaster_mat(wall_tint)
	var wainscot := HD2DEnvironment.make_interior_wood_mat(Color(0.48, 0.32, 0.18), Vector3(3.5, 1.2, 1.0))
	var walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.19, 0.11), Vector3(2.0, 2.0, 1.0))
	var rug_main := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", rug_col, Vector3(2.0, 2.0, 1.0), 0.94, false, Color.BLACK, 0.0, false)
	var quilt_amber := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", quilt_col, Vector3(2.0, 1.0, 1.0), 0.92, false, Color.BLACK, 0.0, false)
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
	HD2DEnvironment.add_box(self, Vector3(2.2, 0.018, 1.45), Vector3(2.05, 0.009, -1.96), kitchen_tile, false)
	ExtendedRooms._add_woven_rug(self, Vector3(0.0, 0.0, 0.35), Vector2(3.15, 2.05), res_full_pal, "crimson", "res://assets/interiors/house_1f/living_rug_red_orange.png")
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

	HD2DEnvironment.add_quad_screen(self, Vector2(1.44, 1.08), Vector3(0.18, 1.88, -2.59), curt_win_mat)
	HD2DEnvironment.add_omni_glow(self, Vector3(0.18, 1.72, -1.60), Color("#FFD890"), 0.68, 4.4)
	add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(0.18, 1.85, -1.65), 1.24, 3.1, Vector3(24.0, -18.0, 20.0), Color("#FFE2A4"), 0.14))

	var p_path := _poster_path_override if not _poster_path_override.is_empty() else "res://assets/interiors/posters/poster_triassic_volcano.png"
	HD2DEnvironment.add_box(self, Vector3(1.08, 0.82, 0.08), Vector3(-1.45, 1.86, -2.58), walnut)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.92, 0.68), Vector3(-1.45, 1.86, -2.53), HD2DEnvironment.make_framed_poster_mat(p_path))

	# 3. Furnished Props Synced 1:1 with BuildingInterior's Colliders + Simmering Hearth Cooking Steam!
	HD2DEnvironment.add_box(self, Vector3(1.02, 1.54, 0.52), Vector3(-2.625, 0.77, -1.50), _make_bookshelf_front_mat(2))
	HD2DEnvironment.add_box(self, Vector3(0.94, 0.76, 0.62), Vector3(-1.75, 0.38, -1.06), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.64, 0.46, 0.10), Vector3(-1.75, 1.02, -1.16), cast_iron)
	HD2DEnvironment.add_quad_screen(self, Vector2(0.52, 0.36), Vector3(-1.75, 1.02, -1.105), HD2DEnvironment.make_pc_screen_mat())
	HD2DEnvironment.add_box(self, Vector3(1.65, 0.86, 0.68), Vector3(2.05, 0.43, -2.18), stone_hearth)
	HD2DEnvironment.add_box(self, Vector3(1.72, 0.08, 0.74), Vector3(2.05, 0.88, -2.18), wainscot)
	# Simmering Cast-Iron Hearth Stew Pot + Gentle Pixel-Art Cooking Steam GPUParticles3D!
	HD2DEnvironment.add_box(self, Vector3(0.42, 0.24, 0.42), Vector3(1.76, 1.04, -2.16), cast_iron)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.05, 0.32), Vector3(1.76, 1.17, -2.16), HD2DEnvironment.make_emissive_mat(Color("#D87E34"), 0.55), false)
	var res_steam := HD2DEnvironment.build_chimney_smoke_gpu(Vector3(1.76, 1.24, -2.16), 0.75, true)
	res_steam.name = "ResidenceHearthSteamGPU"
	add_child(res_steam)
	ExtendedRooms._add_brass_desk_lamp(self, Vector3(2.48, 0.92, -2.14), res_full_pal, Color("#FFC85E"))
	HD2DEnvironment.add_omni_glow(self, Vector3(2.48, 1.24, -1.96), Color(1.0, 0.82, 0.44), 0.85, 4.4)
	# Warm Framed Side-Wall Posters & Glowing Brass Wall Sconces!
	ExtendedRooms._add_framed_art(self, Vector3(-3.62, 1.88, -0.35), Vector2(1.04, 0.76), "res://assets/interiors/house_2f/map_kindle_isles.png", res_full_pal, 90.0)
	ExtendedRooms._add_framed_art(self, Vector3(3.62, 1.88, 0.35), Vector2(1.04, 0.76), "res://assets/interiors/posters/poster_jurassic_canopy.png", res_full_pal, -90.0)
	ExtendedRooms._add_wall_sconce(self, Vector3(-3.62, 1.92, 1.25), 90.0, res_full_pal, Color("#FFD074"), true)
	ExtendedRooms._add_wall_sconce(self, Vector3(3.62, 1.92, 1.55), -90.0, res_full_pal, Color("#FFD074"), true)
	HD2DEnvironment.add_box(self, Vector3(0.58, 0.54, 0.54), Vector3(2.125, 0.27, -0.75), wainscot)
	HD2DEnvironment.add_box(self, Vector3(0.62, 0.08, 0.58), Vector3(2.125, 0.56, -0.75), brass)
	HD2DEnvironment.add_box(self, Vector3(1.30, 0.34, 0.90), Vector3(-2.375, 0.17, 0.75), walnut)
	HD2DEnvironment.add_box(self, Vector3(1.20, 0.22, 0.82), Vector3(-2.375, 0.42, 0.75), quilt_amber)
	HD2DEnvironment.add_box(self, Vector3(0.32, 0.14, 0.64), Vector3(-2.78, 0.54, 0.75), pillow_cream)
	HD2DEnvironment.add_box(self, Vector3(0.12, 0.82, 0.92), Vector3(-3.04, 0.41, 0.75), walnut)
	HD2DEnvironment.add_box(self, Vector3(1.04, 0.12, 0.44), Vector3(2.125, 0.40, 0.8125), wainscot)
	HD2DEnvironment.add_box(self, Vector3(1.04, 0.36, 0.09), Vector3(2.125, 0.62, 1.00), walnut)

	# 4. Resident Personality Signature Accents (zero new walkways blocked!)
	var theme_root := Node3D.new()
	theme_root.name = "ResidenceTheme_" + theme_key
	add_child(theme_root)
	if theme_key == "trainer_home":
		# PB Ranked Wall Trophy Shelf (gold/silver/bronze cups + crimson league banner above hearth)
		HD2DEnvironment.add_box(theme_root, Vector3(1.42, 0.09, 0.28), Vector3(2.05, 1.92, -2.52), walnut)
		var silver_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.86, 0.90), Vector3.ONE, 0.36, true)
		var bronze_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.76, 0.48, 0.26), Vector3.ONE, 0.42, true)
		HD2DEnvironment.add_box(theme_root, Vector3(0.18, 0.32, 0.18), Vector3(2.05, 2.12, -2.50), brass)
		HD2DEnvironment.add_box(theme_root, Vector3(0.15, 0.25, 0.15), Vector3(1.66, 2.08, -2.50), silver_mat)
		HD2DEnvironment.add_box(theme_root, Vector3(0.14, 0.22, 0.14), Vector3(2.44, 2.07, -2.50), bronze_mat)
		HD2DEnvironment.add_box(theme_root, Vector3(0.46, 0.82, 0.05), Vector3(3.58, 1.88, -0.95), rug_main)
		HD2DEnvironment.add_box(theme_root, Vector3(0.10, 0.84, 0.08), Vector3(3.58, 2.30, -0.95), brass)
	elif theme_key == "fossil_researcher":
		# Glowing Amber Fossil Display Case on East Wall + Cluttered Parchment Scrolls on Desk!
		var amber_glass := StandardMaterial3D.new()
		amber_glass.albedo_color = Color(0.95, 0.72, 0.26, 0.45)
		amber_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amber_glass.roughness = 0.24
		HD2DEnvironment.add_box(theme_root, Vector3(1.38, 0.10, 0.32), Vector3(2.05, 1.86, -2.50), walnut)
		HD2DEnvironment.add_box(theme_root, Vector3(0.42, 0.48, 0.28), Vector3(1.74, 2.15, -2.48), amber_glass, false)
		HD2DEnvironment.add_box(theme_root, Vector3(0.42, 0.48, 0.28), Vector3(2.36, 2.15, -2.48), amber_glass, false)
		theme_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(1.74, 1.94, -2.48), 0.22, true))
		theme_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(2.36, 1.94, -2.48), 0.20, true))
		# Parchment field notes scattered on desk
		HD2DEnvironment.add_box(theme_root, Vector3(0.28, 0.02, 0.22), Vector3(-1.42, 0.78, -0.96), pillow_cream, false)
	elif theme_key == "fisherman_cottage":
		# Hung Coastal Fishing Net on Back Wall, Wooden Rod & Prehistoric Coelacanth Plaque!
		var net_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.74, 0.64, 0.48), Vector3(3.0, 2.0, 1.0), 0.94, false)
		HD2DEnvironment.add_box(theme_root, Vector3(1.52, 0.88, 0.05), Vector3(2.05, 2.05, -2.60), net_mat, false)
		HD2DEnvironment.add_box(theme_root, Vector3(1.24, 0.56, 0.07), Vector3(2.05, 2.05, -2.56), walnut)
		HD2DEnvironment.add_box(theme_root, Vector3(0.92, 0.34, 0.08), Vector3(2.05, 2.05, -2.51), HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.26, 0.58, 0.66), Vector3.ONE, 0.62, false))
		# Fishing rod leaning against East wall + brass tackle box
		var rod := HD2DEnvironment.add_box(theme_root, Vector3(0.06, 1.72, 0.06), Vector3(3.52, 0.88, -1.68), wainscot)
		rod.rotation_degrees = Vector3(0.0, 0.0, 11.0)
		HD2DEnvironment.add_box(theme_root, Vector3(0.36, 0.22, 0.24), Vector3(3.32, 0.11, -1.52), brass)
	elif theme_key == "botanist_cottage":
		# Hanging Herb-Drying Rack, Glass Terrarium, Seed Jars & Lush Indoor Blossom Planters!
		var herb_green := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.26, 0.62, 0.34), Vector3.ONE, 0.86, false)
		var petal_pink := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.92, 0.52, 0.68), Vector3.ONE, 0.78, false)
		var terr_glass := StandardMaterial3D.new()
		terr_glass.albedo_color = Color(0.58, 0.94, 0.74, 0.42)
		terr_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		terr_glass.roughness = 0.18
		HD2DEnvironment.add_box(theme_root, Vector3(1.56, 0.08, 0.24), Vector3(2.05, 2.02, -2.52), wainscot)
		for hx in [1.55, 1.88, 2.22, 2.55]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.18, 0.44, 0.12), Vector3(hx, 1.76, -2.50), herb_green, false)
			HD2DEnvironment.add_box(theme_root, Vector3(0.12, 0.10, 0.14), Vector3(hx, 1.56, -2.49), petal_pink, false)
		# Tabletop sunlit botanical terrarium on East wall shelf
		HD2DEnvironment.add_box(theme_root, Vector3(0.76, 0.10, 0.46), Vector3(3.30, 1.12, -1.05), wainscot)
		HD2DEnvironment.add_box(theme_root, Vector3(0.58, 0.50, 0.36), Vector3(3.30, 1.42, -1.05), terr_glass, false)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(3.12, 1.44, -1.05), Color("#78F298"), 0.55, 3.0)
		_spawn_potted_fern_sprite(Vector3(-3.20, 0.32, 2.02), 0.92)
		_spawn_potted_fern_sprite(Vector3(3.26, 0.32, -2.08), 0.86)
	elif theme_key == "cartographer_studio":
		# Framed Kindle Isles Expedition Chart Board with Glowing Amber Pins & Brass Tabletop Astrolabe!
		var chart_parch := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.86, 0.79, 0.62), Vector3(2.0, 1.5, 1.0), 0.90, false)
		var pin_glow := HD2DEnvironment.make_emissive_mat(Color("#FFD25A"), 1.35)
		var blue_pin := HD2DEnvironment.make_emissive_mat(Color("#5AC8FF"), 1.25)
		HD2DEnvironment.add_box(theme_root, Vector3(1.64, 0.98, 0.08), Vector3(2.05, 1.98, -2.58), walnut)
		HD2DEnvironment.add_box(theme_root, Vector3(1.48, 0.82, 0.09), Vector3(2.05, 1.98, -2.55), chart_parch, false)
		for pt in [Vector3(1.62, 2.12, -2.49), Vector3(2.05, 1.94, -2.49), Vector3(2.44, 2.08, -2.49)]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.08, 0.08, 0.06), pt, pin_glow, false)
		HD2DEnvironment.add_box(theme_root, Vector3(0.08, 0.08, 0.06), Vector3(2.18, 1.76, -2.49), blue_pin, false)
		# Brass astrolabe ring stand on East wall ledge + rolled map tubes
		HD2DEnvironment.add_box(theme_root, Vector3(0.16, 0.42, 0.16), Vector3(3.38, 0.96, -1.18), brass)
		HD2DEnvironment.add_box(theme_root, Vector3(0.46, 0.46, 0.08), Vector3(3.38, 1.34, -1.18), brass)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(3.22, 1.38, -1.18), Color("#80B8FF"), 0.58, 3.2)
		for ti in range(3):
			HD2DEnvironment.add_box(theme_root, Vector3(0.12, 0.64, 0.12), Vector3(3.38, 0.32, -0.45 + float(ti) * 0.18), pillow_cream)
	elif theme_key == "hearth_bakery":
		# Brick Baking Oven with Glowing Ember Grate & Wooden Pastry Display Rack of Amber-Berry Loaves!
		var brick_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.68, 0.32, 0.22), Vector3(2.2, 2.0, 1.0), 0.88, true)
		var ember_glow := HD2DEnvironment.make_emissive_mat(Color("#FF7A28"), 1.55)
		var loaf_gold := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.86, 0.58, 0.24), Vector3.ONE, 0.82, false)
		var jar_honey := HD2DEnvironment.make_emissive_mat(Color("#F6B838"), 0.72)
		HD2DEnvironment.add_box(theme_root, Vector3(1.52, 1.24, 0.58), Vector3(2.05, 1.48, -2.32), brick_red)
		HD2DEnvironment.add_box(theme_root, Vector3(0.74, 0.46, 0.10), Vector3(2.05, 1.32, -2.02), ember_glow, false)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(2.05, 1.32, -1.78), Color("#FF9438"), 1.05, 4.4)
		# East-wall wooden bakery shelf stacked with berry loaves & amber honey jars
		HD2DEnvironment.add_box(theme_root, Vector3(0.42, 1.36, 1.48), Vector3(3.44, 0.68, -0.88), wainscot)
		for lz in [-1.32, -0.88, -0.44]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.28, 0.18, 0.32), Vector3(3.38, 1.45, lz), loaf_gold)
			HD2DEnvironment.add_box(theme_root, Vector3(0.16, 0.22, 0.16), Vector3(3.38, 0.96, lz), jar_honey, false)
	elif theme_key == "metropolis_office_tower":
		# Castelia / Jubilife Skyscraper Office: Dual Holo-Ticker Screens, Brass Clock Crest & Amber Conduit Pillars!
		var holo_cyan := HD2DEnvironment.make_emissive_mat(Color("#48E2FF"), 1.25)
		var holo_gold := HD2DEnvironment.make_emissive_mat(Color("#FFCA54"), 1.15)
		HD2DEnvironment.add_box(theme_root, Vector3(1.68, 0.96, 0.10), Vector3(2.05, 1.96, -2.56), cast_iron)
		HD2DEnvironment.add_box(theme_root, Vector3(1.52, 0.76, 0.12), Vector3(2.05, 1.96, -2.52), holo_cyan, false)
		HD2DEnvironment.add_box(theme_root, Vector3(1.24, 0.12, 0.14), Vector3(2.05, 2.12, -2.49), holo_gold, false)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(2.05, 1.96, -1.96), Color("#6CE6FF"), 0.72, 3.8)
		# East-wall illuminated corporate archive terminal + potted skyline ferns
		HD2DEnvironment.add_box(theme_root, Vector3(0.46, 1.48, 1.44), Vector3(3.44, 0.74, -0.92), cast_iron)
		HD2DEnvironment.add_box(theme_root, Vector3(0.10, 0.88, 1.20), Vector3(3.18, 1.04, -0.92), holo_gold, false)
	elif theme_key == "obsidian_foundry_smithy":
		# Oreburgh / Lavaridge Volcanic Forge & Apricorn Smithy: Glowing Magma Crucible, Iron Anvil & Apricorn Curing Rack!
		var forge_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#2C262C"), Vector3(2.0, 2.0, 1.0), 0.86, true)
		var magma_glow := HD2DEnvironment.make_emissive_mat(Color("#FF6822"), 1.65)
		var apricorn_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#C8382C"), Vector3.ONE, 0.56, false)
		var apricorn_blu := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#2874C8"), Vector3.ONE, 0.56, false)
		HD2DEnvironment.add_box(theme_root, Vector3(1.66, 1.32, 0.62), Vector3(2.05, 1.48, -2.30), forge_stone)
		HD2DEnvironment.add_box(theme_root, Vector3(0.84, 0.52, 0.12), Vector3(2.05, 1.32, -1.98), magma_glow, false)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(2.05, 1.36, -1.68), Color("#FF7A28"), 1.15, 4.8)
		# East-wall Apricorn Ball curing shelves + anvil display
		HD2DEnvironment.add_box(theme_root, Vector3(0.46, 1.34, 1.56), Vector3(3.44, 0.67, -0.88), walnut)
		for az_i in range(3):
			var az_pos := -1.32 + float(az_i) * 0.44
			HD2DEnvironment.add_box(theme_root, Vector3(0.22, 0.22, 0.22), Vector3(3.36, 1.44, az_pos), apricorn_red if az_i % 2 == 0 else apricorn_blu)
			HD2DEnvironment.add_box(theme_root, Vector3(0.20, 0.18, 0.20), Vector3(3.36, 0.96, az_pos), brass)
	elif theme_key == "maritime_museum_hall":
		# Slateport Oceanic & Pewter Fossil Museum: Illuminated Glass Relic Pedestals, Leviathan Banner & Brass Stanchions!
		var museum_glass := StandardMaterial3D.new()
		museum_glass.albedo_color = Color(0.56, 0.92, 1.0, 0.42)
		museum_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		museum_glass.roughness = 0.18
		var sea_banner := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#1C5882"), Vector3.ONE, 0.84, false)
		HD2DEnvironment.add_box(theme_root, Vector3(1.56, 0.92, 0.08), Vector3(2.05, 2.02, -2.56), sea_banner)
		HD2DEnvironment.add_box(theme_root, Vector3(1.36, 0.10, 0.10), Vector3(2.05, 2.48, -2.54), brass)
		# East-wall illuminated marine-fossil glass exhibit cases
		for ez in [-1.32, -0.44]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.54, 0.78, 0.54), Vector3(3.36, 0.39, ez), stone_hearth)
			HD2DEnvironment.add_box(theme_root, Vector3(0.46, 0.56, 0.46), Vector3(3.36, 1.06, ez), museum_glass, false)
			theme_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(3.36, 0.84, ez), 0.24, true))
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(3.05, 1.24, -0.88), Color("#7CE6FF"), 0.75, 3.6)
	elif theme_key == "nordic_longhouse":
		# Snowpoint / Frosthearth Thermal Longhouse: Carved Pine Beams, Glacial Crystal Lanterns & Alpine Shields!
		var frost_glow := HD2DEnvironment.make_emissive_mat(Color("#7CE4FF"), 1.30)
		var hearth_fire := HD2DEnvironment.make_emissive_mat(Color("#FF9234"), 1.45)
		HD2DEnvironment.add_box(theme_root, Vector3(1.56, 1.18, 0.48), Vector3(2.05, 1.48, -2.36), stone_hearth)
		HD2DEnvironment.add_box(theme_root, Vector3(0.74, 0.46, 0.10), Vector3(2.05, 1.32, -2.10), hearth_fire, false)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(2.05, 1.36, -1.80), Color("#FFA648"), 1.02, 4.4)
		# East-wall carved pine shields & frost crystal sconce
		for sz_n in [-1.30, -0.48]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.10, 0.56, 0.56), Vector3(3.56, 1.88, sz_n), wainscot)
			HD2DEnvironment.add_box(theme_root, Vector3(0.12, 0.28, 0.28), Vector3(3.52, 1.88, sz_n), brass)
		HD2DEnvironment.add_box(theme_root, Vector3(0.24, 0.44, 0.24), Vector3(3.36, 0.96, -0.88), frost_glow, false)
	elif theme_key == "canopy_treehouse":
		# Fortree / Cycad Spire Suspended Treehouse: Hanging Vine Curtains, Glowing Amber-Sap Lanterns & Woven Tapestry!
		var vine_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#286634"), Vector3.ONE, 0.88, false)
		var sap_glow := HD2DEnvironment.make_emissive_mat(Color("#FFB438"), 1.35)
		HD2DEnvironment.add_box(theme_root, Vector3(1.66, 0.12, 0.24), Vector3(2.05, 2.24, -2.52), wainscot)
		for vx in [1.46, 1.78, 2.12, 2.46]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.14, 0.72, 0.08), Vector3(vx, 1.84, -2.48), vine_mat, false)
		for sl_p in [Vector3(1.52, 1.48, -2.44), Vector3(2.52, 1.48, -2.44)]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.18, 0.24, 0.18), sl_p, sap_glow, false)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(2.05, 1.62, -2.02), Color("#FFCC64"), 0.84, 4.0)
		_spawn_potted_fern_sprite(Vector3(3.26, 0.32, -1.62), 0.96)
		_spawn_potted_fern_sprite(Vector3(3.26, 0.32, -0.32), 0.92)
	elif theme_key == "dragon_citadel_keep":
		# Blackthorn / Opelucid Dragon-Clan Hall: Crimson-Gold Sovereign Banners, Twin Stone Braziers & Ancient Scroll Rack!
		var banner_crim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#8C1E26"), Vector3.ONE, 0.84, false)
		var flame_gold := HD2DEnvironment.make_emissive_mat(Color("#FFB638"), 1.55)
		for dx in [1.56, 2.54]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.48, 1.18, 0.06), Vector3(dx, 1.98, -2.56), banner_crim)
			HD2DEnvironment.add_box(theme_root, Vector3(0.54, 0.10, 0.08), Vector3(dx, 2.58, -2.54), brass)
		# East-wall ceremonial dragon scroll rack + glowing amber brazier orb
		HD2DEnvironment.add_box(theme_root, Vector3(0.48, 1.42, 1.46), Vector3(3.44, 0.71, -0.90), walnut)
		for sz_d in [-1.32, -0.90, -0.48]:
			HD2DEnvironment.add_box(theme_root, Vector3(0.24, 0.12, 0.30), Vector3(3.34, 1.16, sz_d), pillow_cream)
		HD2DEnvironment.add_box(theme_root, Vector3(0.32, 0.32, 0.32), Vector3(3.36, 1.56, -0.90), flame_gold, false)
		HD2DEnvironment.add_omni_glow(theme_root, Vector3(2.92, 1.58, -0.90), Color("#FFAA38"), 0.88, 4.2)

	for fp in [Vector3(-3.26, 0.0, -2.18), Vector3(3.26, 0.0, 2.02)]:
		var pot := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.20
		pcyl.bottom_radius = 0.16
		pcyl.height = 0.38
		pcyl.radial_segments = 10
		pot.mesh = pcyl
		pot.position = Vector3(fp.x, 0.19, fp.z)
		pot.material_override = quilt_amber
		add_child(pot)
		_spawn_potted_fern_sprite(Vector3(fp.x, 0.34, fp.z), 0.96)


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
	var crimson_rug := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.68, 0.22, 0.18), Vector3(2.0, 2.0, 1.0), 0.92, false, Color.BLACK, 0.0, false)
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

	# 1. Warm Honey-Oak Floor, Sandstone Ring Apron & Cutaway Sandstone/Timber Walls
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.24, 7.6), Vector3(0.0, -0.12, 0.0), floor_wood)
	HD2DEnvironment.add_box(self, Vector3(4.5, 0.025, 4.1), Vector3(0.35, 0.012, -0.62), floor_stone, false)
	# Warm crimson & gold runner carpet from the Lift to the Sparring Ring & Tea Counter
	HD2DEnvironment.add_box(self, Vector3(2.95, 0.020, 0.96), Vector3(-2.65, 0.012, -0.35), gold_trim, false)
	HD2DEnvironment.add_box(self, Vector3(2.80, 0.024, 0.82), Vector3(-2.65, 0.014, -0.35), crimson_rug, false)

	HD2DEnvironment.add_box(self, Vector3(11.6, 3.7, 0.28), Vector3(0.0, 1.85, -3.55), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.7, 7.7), Vector3(-5.65, 1.85, 0.0), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(0.28, 3.7, 7.7), Vector3(5.65, 1.85, 0.0), wall_sandstone)
	HD2DEnvironment.add_box(self, Vector3(11.4, 0.94, 0.34), Vector3(0.0, 0.47, -3.48), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.94, 7.5), Vector3(-5.58, 0.47, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(0.34, 0.94, 7.5), Vector3(5.58, 0.47, 0.0), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(11.5, 0.16, 0.38), Vector3(0.0, 3.65, -3.48), walnut)
	for px in [-5.35, -3.20, 0.35, 3.00, 5.35]:
		HD2DEnvironment.add_box(self, Vector3(0.20, 3.65, 0.22), Vector3(px, 1.82, -3.42), walnut)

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
	holo_mat.emission = Color("#FFB020")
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

	# 2 Cozy Challenger Side Tables + Plush Crimson Booth Seating!
	for ct_p in [Vector3(-1.02, 0.0, 1.48), Vector3(2.38, 0.0, 1.42)]:
		HD2DEnvironment.add_box(self, Vector3(0.68, 0.07, 0.68), Vector3(ct_p.x, 0.56, ct_p.z), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.14, 0.54, 0.14), Vector3(ct_p.x, 0.27, ct_p.z), wainscot_oak)
		HD2DEnvironment.add_box(self, Vector3(0.12, 0.10, 0.12), Vector3(ct_p.x - 0.14, 0.64, ct_p.z), parchment, false)
		HD2DEnvironment.add_box(self, Vector3(0.10, 0.12, 0.10), Vector3(ct_p.x + 0.14, 0.65, ct_p.z + 0.08), copper_mat, false)
		# Plush crimson-and-walnut lounge booth bench tucked cleanly on the south side of each table
		HD2DEnvironment.add_box(self, Vector3(0.96, 0.30, 0.42), Vector3(ct_p.x, 0.15, ct_p.z + 0.62), walnut)
		HD2DEnvironment.add_box(self, Vector3(0.88, 0.12, 0.36), Vector3(ct_p.x, 0.34, ct_p.z + 0.60), crimson_rug)
		HD2DEnvironment.add_box(self, Vector3(0.96, 0.36, 0.10), Vector3(ct_p.x, 0.48, ct_p.z + 0.78), crimson_rug)

	# Cozy Crackling Stone Fireplace & Hearth along the North-East Wall (between Sparring Ring & Remote Arena!)
	var fp_p := Vector3(1.75, 0.0, -3.14)
	HD2DEnvironment.add_box(self, Vector3(1.36, 1.48, 0.56), Vector3(fp_p.x, 0.74, fp_p.z), floor_stone)
	HD2DEnvironment.add_box(self, Vector3(1.50, 0.12, 0.66), Vector3(fp_p.x, 1.52, fp_p.z), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.76, 0.62, 0.14), Vector3(fp_p.x, 0.38, fp_p.z + 0.24), dark_slate)
	HD2DEnvironment.add_box(self, Vector3(0.56, 0.34, 0.16), Vector3(fp_p.x, 0.28, fp_p.z + 0.26), HD2DEnvironment.make_emissive_mat(Color("#FF9234"), 1.35), false)
	HD2DEnvironment.add_omni_glow(self, Vector3(fp_p.x, 0.56, fp_p.z + 0.64), Color("#FFA442"), 0.85, 3.8)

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
	# Tall Relic Bookshelf along East Wall behind the desk
	HD2DEnvironment.add_box(self, Vector3(0.46, 1.82, 1.88), Vector3(5.30, 0.91, ap_desk.z), _make_bookshelf_front_mat(2))
	HD2DEnvironment.add_box(self, Vector3(0.52, 0.10, 1.94), Vector3(5.30, 1.86, ap_desk.z), walnut)

	# 7. SOUTH-WEST COZY AMBER-TEA COUNTER & 2 SITTABLE BAR STOOLS!
	# Open-top timber bar so the Guild Desk & 1F Lift stay 100% unobstructed, with hanging herbs & tea shelf on the West Wall!
	var tea_c := Vector3(-3.31, 0.0, 1.66)
	HD2DEnvironment.add_box(self, Vector3(2.12, 0.68, 0.46), Vector3(tea_c.x, 0.34, tea_c.z), wainscot_oak)
	HD2DEnvironment.add_box(self, Vector3(2.24, 0.08, 0.56), Vector3(tea_c.x, 0.72, tea_c.z), walnut)
	HD2DEnvironment.add_box(self, Vector3(2.14, 0.09, 0.48), Vector3(tea_c.x, 0.52, tea_c.z), gold_trim)
	# Wall-mounted herb rack & tea jars along the West Wall beside Tea Master (zero sightline blocking!)
	HD2DEnvironment.add_box(self, Vector3(0.22, 0.12, 1.56), Vector3(-5.36, 1.68, 1.38), walnut)
	for hb_z in [0.85, 1.20, 1.55, 1.90]:
		HD2DEnvironment.add_box(self, Vector3(0.10, 0.24, 0.14), Vector3(-5.30, 1.48, hb_z), herb_green, false)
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

	# 2 Sittable Wooden Bar Stools aligned 1:1 with TeaBarStool_0 (-120,68) & TeaBarStool_1 (-92,68)
	for sx in [-3.75, -2.875]:
		var seat := MeshInstance3D.new()
		var s_cyl := CylinderMesh.new()
		s_cyl.top_radius = 0.22
		s_cyl.bottom_radius = 0.20
		s_cyl.height = 0.08
		s_cyl.radial_segments = 12
		seat.mesh = s_cyl
		seat.position = Vector3(sx, 0.50, 2.125)
		seat.material_override = walnut
		add_child(seat)
		var leg := MeshInstance3D.new()
		var l_cyl := CylinderMesh.new()
		l_cyl.top_radius = 0.06
		l_cyl.bottom_radius = 0.12
		l_cyl.height = 0.48
		l_cyl.radial_segments = 8
		leg.mesh = l_cyl
		leg.position = Vector3(sx, 0.24, 2.125)
		leg.material_override = gold_trim
		add_child(leg)

	# 8. Potted Prehistoric Cycad Ferns & Warm Brass Wall Lanterns
	for fp in [Vector3(-5.05, 0.0, 0.15), Vector3(4.95, 0.0, -2.75), Vector3(4.95, 0.0, 2.55)]:
		var pot := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.24
		pcyl.bottom_radius = 0.18
		pcyl.height = 0.44
		pcyl.radial_segments = 10
		pot.mesh = pcyl
		pot.position = Vector3(fp.x, 0.22, fp.z)
		pot.material_override = crimson_rug
		pot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(pot)
		_spawn_potted_fern_sprite(Vector3(fp.x, 0.36, fp.z), 1.08)

	for lx in [-5.42, 5.42]:
		for lz in [-1.50, 1.50]:
			HD2DEnvironment.add_box(self, Vector3(0.14, 0.24, 0.16), Vector3(lx, 1.76, lz), sconce_glow, false)
			HD2DEnvironment.add_box(self, Vector3(0.18, 0.08, 0.22), Vector3(lx, 1.62, lz), gold_trim)
	HD2DEnvironment.add_omni_glow(self, Vector3(-3.8, 2.0, -0.2), Color(1.0, 0.85, 0.56), 0.65, 5.4)
	HD2DEnvironment.add_omni_glow(self, Vector3(3.8, 2.0, -0.2), Color(1.0, 0.85, 0.56), 0.65, 5.4)


func _build_battle_dojo_diorama() -> void:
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
	var crimson := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#A4342C"), Vector3.ONE, 0.90, false)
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

	# 2. CENTER SPARRING TATAMI MAT (Crisp Pixel-Art Woven Tatami with Arena Lines & Overhead Lanterns!)
	HD2DEnvironment.add_box(self, Vector3(5.26, 0.035, 3.56), Vector3(0.0, 0.017, 0.12), walnut, false)
	var tatami_mi := MeshInstance3D.new()
	var tqm := QuadMesh.new()
	tqm.size = Vector2(5.04, 3.36)
	tatami_mi.mesh = tqm
	tatami_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	tatami_mi.position = Vector3(0.0, 0.038, 0.12)
	var tmat := StandardMaterial3D.new()
	var ttex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/dojo_tatami_mat.png")
	if ttex != null:
		tmat.albedo_texture = ttex
	tmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	tmat.roughness = 0.90
	tatami_mi.material_override = tmat
	tatami_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tatami_mi)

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

	# Two Carved Oak Martial Training Dummies + Wooden Bo-Staff Rack along West Wall ((-132, -8) -> (-4.12, -0.25))
	var dummy_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/dojo_training_dummy.png")
	if dummy_tex != null:
		for dz in [-0.72, 0.24]:
			var dsp := Sprite3D.new()
			dsp.name = "DojoTrainingDummySprite"
			dsp.texture = dummy_tex
			dsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			dsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			dsp.alpha_scissor_threshold = 0.50
			dsp.shaded = true
			dsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			dsp.pixel_size = 1.44 / 48.0
			dsp.offset = Vector2(0.0, 23.0)
			dsp.position = Vector3(-4.18, 0.02, dz)
			add_child(dsp)
	# Hanging Canvas Punching Sandbag on Timber Frame (SW: (-134, 44) -> (-4.19, 1.38))
	HD2DEnvironment.add_box(self, Vector3(0.14, 2.24, 0.14), Vector3(-4.58, 1.12, 1.38), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.84, 0.12, 0.14), Vector3(-4.24, 2.20, 1.38), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.05, 0.42, 0.05), Vector3(-3.98, 1.96, 1.38), brass)
	var bag_mi := MeshInstance3D.new()
	var bag_cyl := CylinderMesh.new()
	bag_cyl.top_radius = 0.24
	bag_cyl.bottom_radius = 0.26
	bag_cyl.height = 1.18
	bag_cyl.radial_segments = 12
	bag_mi.mesh = bag_cyl
	bag_mi.position = Vector3(-3.98, 1.18, 1.38)
	bag_mi.material_override = canvas_bag
	bag_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(bag_mi)
	HD2DEnvironment.add_box(self, Vector3(0.54, 0.12, 0.54), Vector3(-3.98, 1.24, 1.38), crimson, false)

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

	# 6. EAST WALL VISUAL BALANCE (Bo-Staff & Training Equipment Rack + Hydration Water-Barrel/Towel Station + Discipline Scroll!)
	#    Mirrors the left punching-bag & wooden training dummy visual weight cleanly without obstructing walkways!
	var rack_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/dojo_equipment_rack.png")
	if rack_tex != null:
		var rack_sp := Sprite3D.new()
		rack_sp.name = "DojoEquipmentRackSprite"
		rack_sp.texture = rack_tex
		rack_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		rack_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		rack_sp.alpha_scissor_threshold = 0.50
		rack_sp.shaded = true
		rack_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		rack_sp.pixel_size = 1.52 / 56.0
		rack_sp.offset = Vector2(0.0, 27.0)
		rack_sp.position = Vector3(4.56, 0.02, -0.44)
		add_child(rack_sp)
		HD2DEnvironment.add_ground_shadow_decal(self, Vector3(4.56, 0.015, -0.44), Vector2(1.10, 0.72), 0.42)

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

	# Corner Potted Prehistoric Ferns
	for fp in [Vector3(-4.52, 0.0, 2.52), Vector3(4.52, 0.0, 2.52)]:
		HD2DEnvironment.add_box(self, Vector3(0.44, 0.40, 0.44), Vector3(fp.x, 0.20, fp.z), crimson)
		_spawn_potted_fern_sprite(Vector3(fp.x, 0.34, fp.z), 0.98)


func _build_tech_mart_diorama() -> void:
	## Authentic Pokémon Scarlet & Violet × Octopath HD-2D Trading Post / Tech-Mart Interior:
	##  - Softened honey-oak floor planks, golden-hour curtained windows with warm sunlight shafts,
	##    baked pixel-art Trading Post Crest plaque (ZERO Label3Ds!), woven welcome mat, and
	##  - 3 Distinct Stocked Visual Sections:
	##    1. Capture Orb Display (color-coded orb tiers gleaming behind illuminated glass)
	##    2. Medicine & Berry Counter (potions, revives & overflowing fresh fruit crates)
	##    3. Field Gear Corner (expedition backpacks, glowing Amber Lures & Repels)!
	var floor_wood := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color(0.92, 0.86, 0.78), Vector3(4.4, 3.2, 1.0), 0.88, true)
	var wall_cream := HD2DEnvironment.make_interior_plaster_mat(Color(0.78, 0.71, 0.59))
	var wainscot := HD2DEnvironment.make_interior_wood_mat(Color(0.46, 0.32, 0.18), Vector3(3.6, 1.2, 1.0))
	var walnut := HD2DEnvironment.make_interior_wood_mat(Color(0.28, 0.18, 0.11), Vector3(2.0, 2.0, 1.0))
	var brass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.30), Vector3.ONE, 0.42, true)
	brass.metallic = 0.36
	var teal_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#2672B2"), Vector3.ONE, 0.76, false)
	var cream_awning := HD2DEnvironment.make_interior_plaster_mat(Color(0.90, 0.85, 0.74))
	var slate_board := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color("#1C242C"), Vector3.ONE, 0.86, false)
	var curt_win := _make_curtained_sunset_window_mat()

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
	HD2DEnvironment.add_box(self, Vector3(2.25, 0.78, 0.56), Vector3(-1.75, 0.39, -0.78), wainscot)
	HD2DEnvironment.add_box(self, Vector3(2.34, 0.08, 0.64), Vector3(-1.75, 0.82, -0.78), walnut)
	HD2DEnvironment.add_box(self, Vector3(2.28, 0.12, 0.58), Vector3(-1.75, 0.62, -0.78), teal_trim)
	# Brass Shop Register & Sculpted Brass Banker's Counter Lamp + Classic Cobalt & Cream Shop Counter Awning!
	HD2DEnvironment.add_box(self, Vector3(0.36, 0.24, 0.28), Vector3(-1.25, 0.98, -0.78), brass)
	var mart_pal := { "walnut": walnut, "brass": brass }
	ExtendedRooms._add_brass_desk_lamp(self, Vector3(-2.45, 0.86, -0.78), mart_pal, Color("#FFD274"))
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
		add_child(pst)
	for asi in range(6):
		var ax := -2.62 + float(asi) * 0.35
		var amat := teal_trim if (asi % 2 == 0) else cream_awning
		var slp := HD2DEnvironment.add_box(self, Vector3(0.34, 0.07, 0.58), Vector3(ax, 1.94, -0.74), amat)
		slp.rotation_degrees.x = 16.0
		HD2DEnvironment.add_box(self, Vector3(0.34, 0.12, 0.06), Vector3(ax, 1.82, -0.46), amat, false)
	# Framed "Daily Specials" Chalkboard Menu mounted cleanly on the West Wall beside the checkout counter!
	HD2DEnvironment.add_box(self, Vector3(0.06, 0.64, 0.92), Vector3(-4.00, 1.82, -1.62), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.07, 0.52, 0.80), Vector3(-3.98, 1.82, -1.62), slate_board, false)
	for ch_y in [1.94, 1.82, 1.70]:
		HD2DEnvironment.add_box(self, Vector3(0.08, 0.04, 0.54), Vector3(-3.97, ch_y, -1.62), cream_awning, false)
	HD2DEnvironment.add_omni_glow(self, Vector3(-1.75, 1.55, -0.35), Color("#FFD27C"), 0.72, 4.2)

	# 3. SECTION A: CAPTURE ORB DISPLAY ((56, -40) -> (1.75, -1.25)) — Illuminated Glass Case + 3 Mini Orbs!
	var orb_mat := StandardMaterial3D.new()
	var orb_t := HD2DEnvironment.load_pixel_tex("res://assets/interiors/mart_orbs_shelf.png")
	if orb_t != null:
		orb_mat.albedo_texture = orb_t
	orb_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	orb_mat.roughness = 0.64
	HD2DEnvironment.add_box(self, Vector3(2.05, 1.24, 0.58), Vector3(1.75, 0.62, -1.25), walnut)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.92, 1.12), Vector3(1.75, 0.64, -0.952), orb_mat)
	# Gleaming HD-2D Poké Ball, Great Ball & Ultra Ball Sprite3D trio atop the Capture Orb Showcase (ZERO SphereMesh!)
	var mart_ball_specs: Array[Dictionary] = [
		{ "x": 1.22, "tex": "res://assets/sprites/items/overworld_hd2d/item_ball_pokeball.png", "name": "MartShowcasePokeball" },
		{ "x": 1.75, "tex": "res://assets/sprites/items/overworld_hd2d/item_ball_great.png",    "name": "MartShowcaseGreatball" },
		{ "x": 2.28, "tex": "res://assets/sprites/items/overworld_hd2d/item_ball_ultra.png",    "name": "MartShowcaseUltraball" },
	]
	for bspec in mart_ball_specs:
		var sp_ball := Sprite3D.new()
		sp_ball.name = str(bspec["name"])
		sp_ball.set_meta("no_contact_shadow", true)
		sp_ball.texture = HD2DEnvironment.load_pixel_tex(str(bspec["tex"]))
		sp_ball.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp_ball.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp_ball.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp_ball.shaded = false
		sp_ball.pixel_size = 0.0098
		sp_ball.position = Vector3(float(bspec["x"]), 1.38, -1.25)
		add_child(sp_ball)
	HD2DEnvironment.add_omni_glow(self, Vector3(1.75, 1.55, -0.65), Color("#B8E6FF"), 0.62, 3.4)

	# 4. SECTION B: MEDICINE & BERRY COUNTER ((56, 12) -> (1.75, 0.375)) — Potions, Revives & Fresh Fruit Crates!
	var med_mat := StandardMaterial3D.new()
	var med_t := HD2DEnvironment.load_pixel_tex("res://assets/interiors/mart_medicine_berries.png")
	if med_t != null:
		med_mat.albedo_texture = med_t
	med_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	med_mat.roughness = 0.86
	HD2DEnvironment.add_box(self, Vector3(2.05, 1.18, 0.58), Vector3(1.75, 0.59, 0.375), wainscot)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.92, 1.06), Vector3(1.75, 0.60, 0.672), med_mat)
	HD2DEnvironment.add_box(self, Vector3(2.12, 0.06, 0.64), Vector3(1.75, 1.21, 0.375), walnut)

	# 5. SECTION C: FIELD GEAR CORNER ((-84, 26) -> (-2.625, 0.8125)) — Packs, Glowing Amber Lures & Brass Lantern!
	var gear_mat := StandardMaterial3D.new()
	var gear_t := HD2DEnvironment.load_pixel_tex("res://assets/interiors/mart_field_gear.png")
	if gear_t != null:
		gear_mat.albedo_texture = gear_t
	gear_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gear_mat.roughness = 0.88
	HD2DEnvironment.add_box(self, Vector3(1.42, 1.18, 0.62), Vector3(-2.625, 0.59, 0.8125), walnut)
	HD2DEnvironment.add_quad_screen(self, Vector2(1.32, 1.06), Vector3(-2.625, 0.60, 1.132), gear_mat)
	ExtendedRooms._add_brass_desk_lamp(self, Vector3(-2.625, 1.18, 0.8125), mart_pal, Color("#FFC85E"))
	HD2DEnvironment.add_omni_glow(self, Vector3(-2.625, 1.56, 1.10), Color("#FFC85E"), 0.62, 3.2)

	# 6. Cozy Shopper Runner Rug, Framed Side-Wall Posters & Warm Brass Wall Sconces!
	var mart_full_pal := ExtendedRooms._palette()
	ExtendedRooms._add_woven_rug(self, Vector3(-0.08, 0.0, 0.82), Vector2(1.18, 2.35), mart_full_pal, "teal")
	ExtendedRooms._add_framed_art(self, Vector3(-4.00, 1.92, -0.45), Vector2(1.08, 0.78), "res://assets/interiors/house_2f/map_kindle_isles.png", mart_full_pal, 90.0)
	ExtendedRooms._add_framed_art(self, Vector3(4.00, 1.92, -0.45), Vector2(1.08, 0.78), "res://assets/interiors/lab_paleo_chart.png", mart_full_pal, -90.0)
	ExtendedRooms._add_wall_sconce(self, Vector3(-4.00, 1.96, 1.25), 90.0, mart_full_pal, Color("#FFD074"), true)
	ExtendedRooms._add_wall_sconce(self, Vector3(4.00, 1.96, 1.25), -90.0, mart_full_pal, Color("#FFD074"), true)

	# Corner Potted Ferns + Cozy Tiered Berry & Orb Bargain Display Island on right-front floor + Supply Crates!
	for fp in [Vector3(-3.55, 0.0, 2.25), Vector3(3.55, 0.0, 2.25)]:
		HD2DEnvironment.add_box(self, Vector3(0.42, 0.38, 0.42), Vector3(fp.x, 0.19, fp.z), teal_trim)
		_spawn_potted_fern_sprite(Vector3(fp.x, 0.34, fp.z), 0.92)
	# Tiered Wooden Berry & Potion Bargain Stand anchoring the open SE floor neatly clear of player walk path!
	var isl := Vector3(2.85, 0.0, 1.62)
	HD2DEnvironment.add_box(self, Vector3(1.12, 0.50, 0.74), isl + Vector3(0.0, 0.25, 0.0), wainscot)
	HD2DEnvironment.add_box(self, Vector3(1.20, 0.06, 0.82), isl + Vector3(0.0, 0.52, 0.0), walnut)
	HD2DEnvironment.add_box(self, Vector3(0.96, 0.10, 0.60), isl + Vector3(0.0, 0.58, 0.0), teal_trim, false)
	# Crisp HD-2D Berry Basket, Elixir Flask & Amber Capture Orb Sprite3Ds atop the Bargain Display Island (ZERO colored BoxMesh cubes!)
	var bargain_specs: Array[Dictionary] = [
		{ "off": Vector3(-0.32, 0.74, 0.04), "tex": "res://assets/sprites/items/overworld_hd2d/item_berry_basket.png", "px": 0.0115 },
		{ "off": Vector3(0.0,   0.76, 0.14), "tex": "res://assets/sprites/items/overworld_hd2d/item_potion_flask.png", "px": 0.0115 },
		{ "off": Vector3(0.32,  0.73, 0.04), "tex": "res://assets/sprites/items/overworld_hd2d/item_ball_amber.png",   "px": 0.0105 },
	]
	for bgi in range(bargain_specs.size()):
		var b_sp := Sprite3D.new()
		b_sp.name = "MartBargainItemHD2D_%d" % bgi
		b_sp.set_meta("no_contact_shadow", true)
		b_sp.texture = HD2DEnvironment.load_pixel_tex(str(bargain_specs[bgi]["tex"]))
		b_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		b_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		b_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		b_sp.shaded = false
		b_sp.pixel_size = float(bargain_specs[bgi]["px"])
		b_sp.position = isl + (bargain_specs[bgi]["off"] as Vector3)
		add_child(b_sp)
	# Brass Wall Clock on the East Wall cleanly spaced between the framed paleo chart & east wall sconce!
	var tm_clk := MeshInstance3D.new()
	var tmc_c := CylinderMesh.new()
	tmc_c.top_radius = 0.22
	tmc_c.bottom_radius = 0.22
	tmc_c.height = 0.06
	tmc_c.radial_segments = 12
	tm_clk.mesh = tmc_c
	tm_clk.position = Vector3(4.00, 2.24, 0.68)
	tm_clk.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	tm_clk.material_override = brass
	add_child(tm_clk)
	var tm_cf := MeshInstance3D.new()
	var tmcf_c := CylinderMesh.new()
	tmcf_c.top_radius = 0.16
	tmcf_c.bottom_radius = 0.16
	tmcf_c.height = 0.07
	tmcf_c.radial_segments = 12
	tm_cf.mesh = tmcf_c
	tm_cf.position = Vector3(3.98, 2.24, 0.68)
	tm_cf.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	tm_cf.material_override = cream_awning
	add_child(tm_cf)
	var clock_hand_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#D8463C"), Vector3.ONE, 0.76, false)
	HD2DEnvironment.add_box(self, Vector3(0.04, 0.11, 0.03), Vector3(3.93, 2.29, 0.68), walnut, false)
	HD2DEnvironment.add_box(self, Vector3(0.04, 0.03, 0.09), Vector3(3.93, 2.24, 0.72), clock_hand_red, false)
	add_child(HD2DEnvironment.build_3d_supply_crates(Vector3(-3.45, 0.0, -1.95), 14.0))
	var pen_cols: Array[Color] = [Color("#2CA6B8"), Color("#E89B34"), Color("#D44A42"), Color("#48B872")]
	for pni in range(7):
		var px_p: float = -2.70 + float(pni) * 0.90
		var pmat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", pen_cols[pni % pen_cols.size()], Vector3(1.0, 1.0, 1.0), 0.80, false)
		HD2DEnvironment.add_box(self, Vector3(0.32, 0.38, 0.04), Vector3(px_p, 2.86, -2.35), pmat, false)
	HD2DEnvironment.add_box(self, Vector3(6.2, 0.04, 0.04), Vector3(0.0, 3.06, -2.35), brass, false)
