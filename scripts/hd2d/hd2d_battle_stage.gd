class_name HD2DBattleStage
extends Node3D

## True 3D HD-2D PB Ranked Real-Time 1v1 & 2v2 Battle Arena Stage.
## Hosts up to 4 CharacterBody3D BattleFighterNode rigs (2 per side in 2v2 Doubles),
## shaded 96x96 Sprite3D fighters (TEXTURE_FILTER_NEAREST, ALPHA_CUT_DISCARD, real shadows),
## active Amber Focus Ring, Enemy Target-Lock Reticle, 3D Guard shield domes, Double Team
## physical pixel decoys, traveling projectiles, sustained beams, Spread AoE shockwaves,
## mid-air 3D Beam Clash plasma sphere, and Side View / Behind-Your-Fighter 3D / Calm Camera modes.

var camera: Camera3D = null
var player_fighters: Array[BattleFighterNode] = []
var enemy_fighters: Array[BattleFighterNode] = []

# Backwards-compatible billboard aliases pointing to slot 0 on each side
var player_billboard: HD2DSpriteBillboard:
	get:
		return player_fighters[0].billboard if not player_fighters.is_empty() and is_instance_valid(player_fighters[0]) else null
var enemy_billboard: HD2DSpriteBillboard:
	get:
		return enemy_fighters[0].billboard if not enemy_fighters.is_empty() and is_instance_valid(enemy_fighters[0]) else null

var _pb_engine: PBRankedArenaEngine = null
var _clash_sphere: MeshInstance3D = null
var _clash_light: OmniLight3D = null
var _sd_rim_light: OmniLight3D = null
var _vfx_root: Node3D = null
var _attack_nodes: Dictionary = {} # uid -> Node3D
var _decoy_nodes: Dictionary = {}  # uid -> HD2DSpriteBillboard
var _burst_nodes: Array[Dictionary] = []
var _shake_amp: float = 0.0
var _impact_zoom: float = 0.0
var _anim_t: float = 0.0


func setup_stage(habitat_id: String, engine: PBRankedArenaEngine) -> void:
	_pb_engine = engine
	var h := habitat_id.strip_edges().to_lower()
	var env_preset := "battle_route"
	if h.contains("caldera") or h.contains("volcan") or h.contains("magma") or h.contains("crater"):
		env_preset = "battle_caldera"
	elif h.contains("citadel") or h.contains("spire") or h.contains("observatory") or h.contains("council"):
		env_preset = "battle_citadel"

	HD2DEnvironment.build_world_env_and_sun(self, env_preset, 10.6)

	camera = Camera3D.new()
	camera.name = "HD2DBattleCamera"
	camera.fov = 38.0
	camera.position = Vector3(0.0, 5.4, 8.8)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.75, 0.0), Vector3.UP)
	camera.make_current()

	_build_arena_diorama(env_preset)

	# Pre-build 2 CharacterBody3D BattleFighterNode rigs per side (slot_0 always active; slot_1 active in 2v2 Doubles)
	player_fighters.clear()
	enemy_fighters.clear()
	for si in range(2):
		var pf := BattleFighterNode.new(0, si)
		pf.name = "HD2DPlayerFighter_%d" % si
		pf.visible = (si == 0)
		add_child(pf)
		player_fighters.append(pf)

		var ef := BattleFighterNode.new(1, si)
		ef.name = "HD2DEnemyFighter_%d" % si
		ef.visible = (si == 0)
		add_child(ef)
		enemy_fighters.append(ef)

	# Mid-Air Beam Clash Energy Core + Dynamic OmniLight3D
	_clash_sphere = MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.65
	cs.height = 1.30
	_clash_sphere.mesh = cs
	_clash_sphere.material_override = HD2DEnvironment.make_emissive_mat(Color(1.0, 0.92, 0.56), 3.6)
	_clash_sphere.visible = false
	add_child(_clash_sphere)

	_clash_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.0, 0.0), Color(1.0, 0.84, 0.36), 0.0, 7.5)
	_sd_rim_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 3.6, 0.0), Color(1.0, 0.24, 0.16), 0.0, 12.0)

	_vfx_root = Node3D.new()
	_vfx_root.name = "HD2DBattleVFX"
	add_child(_vfx_root)

	HD2DEnvironment.spawn_ambient_motes(self, Vector3(0.0, 1.8, 0.0), Vector3(7.0, 1.8, 4.2), Color(1.0, 0.90, 0.58, 0.75), 34)


func get_fighter_rigs(is_player_side: bool, count: int) -> Array[BattleFighterNode]:
	var src := player_fighters if is_player_side else enemy_fighters
	var out: Array[BattleFighterNode] = []
	for i in range(src.size()):
		var f := src[i]
		if i < count:
			f.visible = true
			out.append(f)
		else:
			f.visible = false
	return out


func sync_fighter_visuals(p_tex: Texture2D, e_tex: Texture2D) -> void:
	if not player_fighters.is_empty() and is_instance_valid(player_fighters[0]) and p_tex != null:
		player_fighters[0].set_sprite_texture(p_tex, 1.72)
	if not enemy_fighters.is_empty() and is_instance_valid(enemy_fighters[0]) and e_tex != null:
		enemy_fighters[0].set_sprite_texture(e_tex, 1.72)


func sync_all_fighter_visuals(p_textures: Array[Texture2D], e_textures: Array[Texture2D]) -> void:
	var h_m: float = 1.56 if (_pb_engine != null and _pb_engine.is_doubles()) else 1.72
	for i in range(mini(player_fighters.size(), p_textures.size())):
		if is_instance_valid(player_fighters[i]) and p_textures[i] != null:
			player_fighters[i].set_sprite_texture(p_textures[i], h_m)
	for i in range(mini(enemy_fighters.size(), e_textures.size())):
		if is_instance_valid(enemy_fighters[i]) and e_textures[i] != null:
			enemy_fighters[i].set_sprite_texture(e_textures[i], h_m)


func add_shake(amount: float) -> void:
	if TrainerSettings != null and (not TrainerSettings.screen_shake_enabled or TrainerSettings.calm_camera):
		_shake_amp = 0.0
		return
	_shake_amp = maxf(_shake_amp, amount)


func add_impact_zoom(amount: float = 0.45) -> void:
	if TrainerSettings != null and TrainerSettings.calm_camera:
		_impact_zoom = 0.0
		return
	_impact_zoom = maxf(_impact_zoom, clampf(amount, 0.0, 0.9))


func spawn_impact_burst(xz: Vector2, color: Color, radius: float = 0.75) -> void:
	if _vfx_root == null:
		return
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius * 0.28
	sph.height = radius * 0.56
	mi.mesh = sph
	mi.position = Vector3(xz.x, 0.82, xz.y)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	bmat.emission_enabled = true
	bmat.emission = color
	bmat.emission_energy_multiplier = 1.65
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = bmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_root.add_child(mi)
	_burst_nodes.append({ "node": mi, "t": 0.0, "dur": 0.22 })


func _build_arena_diorama(preset: String) -> void:
	var grass_tint := Color(0.36, 0.82, 0.36) if preset == "battle_route" else (Color(0.36, 0.24, 0.22) if preset == "battle_caldera" else Color(0.20, 0.30, 0.46))
	var grass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", grass_tint, Vector3(14.0, 10.0, 1.0), 0.90)
	var dirt_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.46, 0.48, 0.54) if preset != "battle_route" else Color(0.76, 0.64, 0.44), Vector3(6.0, 4.0, 1.0), 0.84, true)
	var rim_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.26, 0.28, 0.38), Vector3(8.0, 1.5, 1.0), 0.86, true)
	var accent_amber := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.72, 0.16), 2.3)
	var accent_cyan := HD2DEnvironment.make_emissive_mat(Color(0.08, 0.92, 1.0), 2.3)

	# Outer lush prehistoric meadow / caldera valley floor
	var outer := MeshInstance3D.new()
	var op := PlaneMesh.new()
	op.size = Vector2(48.0, 36.0)
	outer.mesh = op
	outer.position = Vector3(0.0, -0.06, -1.5)
	outer.material_override = grass_mat
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outer)

	# Raised Sculpted 3D Oval Battle Stadium Floor (spacious enough for 1v1 & 2v2!)
	var floor_cyl := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 6.20
	fc.bottom_radius = 6.60
	fc.height = 0.26
	fc.radial_segments = 36
	floor_cyl.mesh = fc
	floor_cyl.scale = Vector3(1.06, 1.0, 0.68)
	floor_cyl.position = Vector3(0.0, -0.11, 0.0)
	floor_cyl.material_override = dirt_mat
	add_child(floor_cyl)

	# Glowing Paleo-Tech Arena Perimeter Ring + Centerline Conduit Veins
	var ring_m := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 6.02
	tor.outer_radius = 6.20
	tor.rings = 36
	tor.ring_segments = 10
	ring_m.mesh = tor
	ring_m.scale = Vector3(1.06, 0.22, 0.68)
	ring_m.position = Vector3(0.0, 0.035, 0.0)
	ring_m.material_override = accent_amber if preset != "battle_citadel" else accent_cyan
	ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_m)

	# Center Amber-Orb Stadium Medallion & Cyan/Amber Conduit Cross-Lines
	var mid_ring := MeshInstance3D.new()
	var mtor := TorusMesh.new()
	mtor.inner_radius = 1.08
	mtor.outer_radius = 1.18
	mid_ring.mesh = mtor
	mid_ring.scale = Vector3(1.0, 0.16, 1.0)
	mid_ring.position = Vector3(0.0, 0.035, 0.0)
	mid_ring.material_override = accent_cyan
	mid_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mid_ring)
	HD2DEnvironment.add_box(self, Vector3(0.12, 0.02, 7.6), Vector3(0.0, 0.03, 0.0), accent_cyan, false)
	HD2DEnvironment.add_box(self, Vector3(12.2, 0.02, 0.10), Vector3(0.0, 0.03, 0.0), accent_amber, false)

	# Iconic Giant Fossil Ribcage Arch framing the far north rim of the battle stadium!
	add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(0.0, 0.0, -6.2), 6.2, 4.3))

	# Hexagonal Basalt Columns studded with Glowing Golden Amber Crystals around the arena!
	for bp in [
		Vector3(-7.4, 0.0, -3.8), Vector3(7.4, 0.0, -3.8),
		Vector3(-8.8, 0.0, 0.9), Vector3(8.8, 0.0, 0.9),
	]:
		add_child(HD2DEnvironment.build_hex_basalt_cluster(bp, 1.05, true))
	for ac in [
		Vector3(-6.2, 0.0, -4.8), Vector3(6.2, 0.0, -4.8),
		Vector3(-6.8, 0.0, 3.2), Vector3(6.8, 0.0, 3.2),
	]:
		add_child(HD2DEnvironment.build_amber_crystal_cluster(ac, 0.95, true))

	# Amber-Conduit Stadium Streetlamps, Fences, Flower Beds, Giant Cycad Palms & Mesozoic Ferns!
	add_child(HD2DEnvironment.build_3d_streetlamp(Vector3(-5.6, 0.0, -4.6)))
	add_child(HD2DEnvironment.build_3d_streetlamp(Vector3(5.6, 0.0, -4.6)))
	for fx in [-4.2, 4.2]:
		add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(fx, 0.0, -5.6), 2.4))
		add_child(HD2DEnvironment.build_flower_bed(Vector3(fx, 0.0, -4.8), Vector2(2.2, 0.9)))

	for cp in [
		Vector3(-9.4, 0.0, -5.8), Vector3(-5.2, 0.0, -8.2), Vector3(5.2, 0.0, -8.2),
		Vector3(9.4, 0.0, -5.8), Vector3(-10.0, 0.0, -1.2), Vector3(10.0, 0.0, -1.2),
	]:
		add_child(HD2DEnvironment.build_cycad_palm(cp, 1.25))
	for fp in [
		Vector3(-7.8, 0.0, -1.8), Vector3(7.8, 0.0, -1.8),
		Vector3(-6.0, 0.0, 3.4), Vector3(6.0, 0.0, 3.4),
	]:
		add_child(HD2DEnvironment.build_3d_fern_or_tree(fp, false, 1.28))

	# Distant Volcanic Caldera Ridge Silhouettes with Glowing Lava Veins (catches tilt-shift bokeh!)
	HD2DEnvironment.add_box(self, Vector3(13.0, 6.2, 4.8), Vector3(-11.2, 3.0, -14.5), rim_mat)
	HD2DEnvironment.add_box(self, Vector3(15.0, 7.6, 5.2), Vector3(10.6, 3.7, -15.2), rim_mat)
	HD2DEnvironment.add_box(self, Vector3(10.0, 5.0, 4.4), Vector3(0.4, 2.4, -16.6), rim_mat)
	HD2DEnvironment.add_box(self, Vector3(0.42, 4.6, 0.42), Vector3(8.2, 3.4, -12.4), HD2DEnvironment.make_emissive_mat(Color(1.0, 0.44, 0.12), 2.5), false)


func _process(delta: float) -> void:
	_anim_t += delta
	if _pb_engine == null or not is_instance_valid(_pb_engine):
		return

	# 1. Sync every active BattleFighterNode visual rig (1v1 or 2v2!)
	var focused_p := _pb_engine.get_focused_player_fighter()
	var targeted_e := _pb_engine.get_targeted_enemy_fighter()

	for pf in _pb_engine.player_fighters:
		if is_instance_valid(pf):
			var look_xz := targeted_e.arena_pos_xz if is_instance_valid(targeted_e) else Vector2(2.6, 0.0)
			pf.update_visuals(delta, _anim_t, pf == focused_p, false, look_xz)
	for ef in _pb_engine.enemy_fighters:
		if is_instance_valid(ef):
			var look_xz := focused_p.arena_pos_xz if is_instance_valid(focused_p) else Vector2(-2.6, 0.0)
			ef.update_visuals(delta, _anim_t, false, ef == targeted_e, look_xz)

	# 2. Sync live 3D projectiles, sustained beams, close lunges, Spread AoE waves, and Double Team decoys
	_sync_attack_vfx()
	_sync_decoy_vfx()

	# 3. Sync dramatic Mid-Air 3D Beam Clash plasma sphere
	var has_clash := not _pb_engine.active_beam_clash.is_empty()
	if is_instance_valid(_clash_sphere):
		_clash_sphere.visible = has_clash
		if has_clash:
			var cpos: Vector2 = _pb_engine.active_beam_clash["pos"] as Vector2
			var pulse := 1.0 + sin(_anim_t * 28.0) * 0.22
			_clash_sphere.position = Vector3(cpos.x, 0.92, cpos.y)
			_clash_sphere.scale = Vector3(pulse, pulse, pulse)
			if is_instance_valid(_clash_light):
				_clash_light.position = Vector3(cpos.x, 1.15, cpos.y)
				_clash_light.light_energy = 4.2
		elif is_instance_valid(_clash_light):
			_clash_light.light_energy = 0.0

	# 4. Sudden Death crimson arena glow pulse
	if is_instance_valid(_sd_rim_light):
		_sd_rim_light.light_energy = (1.6 + sin(_anim_t * 7.0) * 0.6) if _pb_engine.is_sudden_death else 0.0

	# 5. Update transient impact bursts
	for i in range(_burst_nodes.size() - 1, -1, -1):
		var b := _burst_nodes[i]
		b["t"] = float(b["t"]) + delta
		var ratio := float(b["t"]) / maxf(0.01, float(b["dur"]))
		var nd := b["node"] as Node3D
		if ratio >= 1.0 or not is_instance_valid(nd):
			if is_instance_valid(nd):
				nd.queue_free()
			_burst_nodes.remove_at(i)
		else:
			var sc := lerpf(0.7, 2.3, ratio)
			nd.scale = Vector3(sc, sc, sc)

	# 6. Dynamic HD-2D Camera Modes (Side View auto-wide in 2v2 | Behind-Your-Fighter 3D | Calm Camera)
	_update_battle_camera(delta, focused_p, targeted_e)


func _update_battle_camera(delta: float, focused_p: BattleFighterNode, targeted_e: BattleFighterNode) -> void:
	if not is_instance_valid(camera):
		return

	var cam_mode: String = TrainerSettings.battle_camera_mode if TrainerSettings != null else "side"
	var calm: bool = TrainerSettings != null and TrainerSettings.calm_camera

	if _impact_zoom > 0.005:
		_impact_zoom = maxf(0.0, _impact_zoom - delta * 2.4)
	if calm:
		_shake_amp = 0.0
		_impact_zoom = 0.0

	var desired_pos := Vector3(0.0, 5.4, 8.8)
	var look_at_pt := Vector3(0.0, 0.85, 0.0)

	if cam_mode == "behind" and is_instance_valid(focused_p) and is_instance_valid(targeted_e):
		# Behind-Your-Fighter 3D View: elevated over-the-shoulder perspective giving full silhouette clearance above the bottom HUD!
		var p3 := Vector3(focused_p.arena_pos_xz.x, 0.0, focused_p.arena_pos_xz.y)
		var e3 := Vector3(targeted_e.arena_pos_xz.x, 0.0, targeted_e.arena_pos_xz.y)
		var to_e := (e3 - p3)
		to_e.y = 0.0
		var fwd := to_e.normalized() if to_e.length_squared() > 0.01 else Vector3.RIGHT
		var right_v := Vector3(-fwd.z, 0.0, fwd.x)
		var back_dist: float = (6.6 if _pb_engine.is_doubles() else 5.6) - _impact_zoom * 0.7
		var cam_h: float = 3.80 if _pb_engine.is_doubles() else 3.35
		desired_pos = p3 - fwd * back_dist + right_v * 1.10 + Vector3(0.0, cam_h, 0.0)
		look_at_pt = p3.lerp(e3, 0.55) + Vector3(0.0, 0.68, 0.0)
	else:
		# Classic PB Ranked Side View (automatically pulls back slightly further in 2v2 Doubles!)
		var min_x := 999.0
		var max_x := -999.0
		var min_z := 999.0
		var max_z := -999.0
		var alive_cnt := 0
		for f in _pb_engine.get_all_fighters():
			if f.is_alive():
				min_x = minf(min_x, f.arena_pos_xz.x)
				max_x = maxf(max_x, f.arena_pos_xz.x)
				min_z = minf(min_z, f.arena_pos_xz.y)
				max_z = maxf(max_z, f.arena_pos_xz.y)
				alive_cnt += 1
		var mid := Vector3((min_x + max_x) * 0.5, 0.0, (min_z + max_z) * 0.5) if alive_cnt > 0 else Vector3.ZERO
		var span := maxf(2.6, Vector2(max_x - min_x, max_z - min_z).length()) if alive_cnt > 1 else 4.5
		var doubles_extra_z := 1.75 if _pb_engine.is_doubles() else 0.0
		var doubles_extra_y := 0.85 if _pb_engine.is_doubles() else 0.0
		var t_span := clampf((span - 2.6) / 7.5, 0.0, 1.0)
		var zoom_z := lerpf(7.9, 10.7, t_span) + doubles_extra_z - _impact_zoom * 0.8
		var zoom_y := lerpf(4.7, 6.2, t_span) + doubles_extra_y - _impact_zoom * 0.35
		desired_pos = Vector3(mid.x * 0.42, zoom_y, mid.z * 0.32 + zoom_z)
		look_at_pt = Vector3(mid.x * 0.52, 0.85, mid.z * 0.34)

	if _shake_amp > 0.01 and not calm:
		_shake_amp = maxf(0.0, _shake_amp - delta * 2.2)
		desired_pos += Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp), 0.0)

	var lerp_spd: float = 4.2 if calm else 6.8
	camera.position = camera.position.lerp(desired_pos, clampf(delta * lerp_spd, 0.0, 1.0))
	camera.look_at(look_at_pt, Vector3.UP)


func _sync_attack_vfx() -> void:
	var seen: Dictionary = {}
	for atk in _pb_engine.active_attacks:
		var uid: int = int(atk["uid"])
		seen[uid] = true
		var kind: String = str(atk["kind"])
		var nd: Node3D = _attack_nodes.get(uid) as Node3D
		if not is_instance_valid(nd):
			nd = _create_attack_mesh(kind, atk["color"] as Color)
			_vfx_root.add_child(nd)
			_attack_nodes[uid] = nd
		var pos2: Vector2 = atk["pos"] as Vector2
		var dir2: Vector2 = atk["dir"] as Vector2
		if kind == "beam":
			var orig2: Vector2 = atk["origin"] as Vector2
			var mid2 := (orig2 + pos2) * 0.5
			var beam_len := maxf(0.6, orig2.distance_to(pos2))
			nd.position = Vector3(mid2.x, 0.88, mid2.y)
			nd.rotation.y = -atan2(dir2.y, dir2.x)
			nd.scale = Vector3(beam_len, 1.0, 1.0)
		elif kind == "spread":
			var r_m: float = maxf(0.6, float(atk.get("radius", 1.5)))
			nd.position = Vector3(pos2.x, 0.14, pos2.y)
			nd.scale = Vector3(r_m, 1.0, r_m)
			nd.rotation.y += 0.05
		else:
			nd.position = Vector3(pos2.x, 0.88, pos2.y)
			nd.rotation.y = -atan2(dir2.y, dir2.x)

	for old_uid in _attack_nodes.keys():
		if not seen.has(old_uid):
			var old_nd := _attack_nodes[old_uid] as Node3D
			if is_instance_valid(old_nd):
				old_nd.queue_free()
			_attack_nodes.erase(old_uid)


func _sync_decoy_vfx() -> void:
	var seen: Dictionary = {}
	for dec in _pb_engine.active_decoys:
		var uid: int = int(dec["uid"])
		seen[uid] = true
		var bb: HD2DSpriteBillboard = _decoy_nodes.get(uid) as HD2DSpriteBillboard
		if not is_instance_valid(bb):
			bb = HD2DSpriteBillboard.new()
			bb.name = "DoubleTeamDecoy_%d" % uid
			var owner := dec.get("owner") as BattleFighterNode
			var tex: Texture2D = null
			if is_instance_valid(owner) and is_instance_valid(owner.billboard) and owner.billboard.sprite != null:
				tex = owner.billboard.sprite.texture
			if tex == null:
				tex = BW2SpriteAtlas.get_species_texture(str(dec.get("species_id", "kindlony")))
			if tex != null:
				bb.set_creature_texture(tex, 1.48, not bool(dec["is_player"]), false)
			bb.base_modulate = Color(0.55, 0.94, 1.0, 0.58) if bool(dec["is_player"]) else Color(1.0, 0.78, 0.48, 0.58)
			_vfx_root.add_child(bb)
			_decoy_nodes[uid] = bb
		var dpos: Vector2 = dec["pos"] as Vector2
		bb.position = Vector3(dpos.x, 0.0, dpos.y)

	for old_uid in _decoy_nodes.keys():
		if not seen.has(old_uid):
			var old_bb := _decoy_nodes[old_uid] as HD2DSpriteBillboard
			if is_instance_valid(old_bb):
				old_bb.queue_free()
			_decoy_nodes.erase(old_uid)


func _create_attack_mesh(kind: String, col: Color) -> Node3D:
	var root := Node3D.new()
	var mat := HD2DEnvironment.make_emissive_mat(col, 3.2)
	var core := HD2DEnvironment.make_emissive_mat(col.lightened(0.55), 3.8)
	if kind == "beam":
		# Sleek tapered elemental energy beam cylinder + bright inner core (no flat boxy slab!)
		var outer_cyl := MeshInstance3D.new()
		var oc := CylinderMesh.new()
		oc.top_radius = 0.20
		oc.bottom_radius = 0.14
		oc.height = 1.0
		oc.radial_segments = 12
		outer_cyl.mesh = oc
		outer_cyl.rotation.z = PI * 0.5
		var omat := StandardMaterial3D.new()
		omat.albedo_color = Color(col.r, col.g, col.b, 0.62)
		omat.emission_enabled = true
		omat.emission = col
		omat.emission_energy_multiplier = 1.85
		omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		outer_cyl.material_override = omat
		outer_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(outer_cyl)

		var inner_cyl := MeshInstance3D.new()
		var ic := CylinderMesh.new()
		ic.top_radius = 0.08
		ic.bottom_radius = 0.06
		ic.height = 1.02
		ic.radial_segments = 10
		inner_cyl.mesh = ic
		inner_cyl.rotation.z = PI * 0.5
		inner_cyl.material_override = HD2DEnvironment.make_emissive_mat(col.lightened(0.45), 2.2)
		inner_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(inner_cyl)
	elif kind == "lunge":
		HD2DEnvironment.add_box(root, Vector3(0.85, 0.22, 0.95), Vector3.ZERO, core, false)
	elif kind == "spread":
		# Wide expanding AoE ground shockwave ring + translucent elemental wave disc!
		var ring_mi := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.82
		tor.outer_radius = 1.00
		tor.rings = 28
		tor.ring_segments = 8
		ring_mi.mesh = tor
		ring_mi.scale = Vector3(1.0, 0.28, 1.0)
		ring_mi.material_override = mat
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring_mi)

		var disc_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.92
		cyl.bottom_radius = 0.96
		cyl.height = 0.06
		disc_mi.mesh = cyl
		var d_mat := StandardMaterial3D.new()
		d_mat.albedo_color = Color(col.r, col.g, col.b, 0.34)
		d_mat.emission_enabled = true
		d_mat.emission = col
		d_mat.emission_energy_multiplier = 2.0
		d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		disc_mi.material_override = d_mat
		disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(disc_mi)
	else:
		# Fiery multi-layered glowing orb + translucent colored aura + comet tail streak
		var core_m := MeshInstance3D.new()
		var s_core := SphereMesh.new()
		s_core.radius = 0.20
		s_core.height = 0.40
		core_m.mesh = s_core
		core_m.material_override = core
		root.add_child(core_m)

		var aura_m := MeshInstance3D.new()
		var s_aura := SphereMesh.new()
		s_aura.radius = 0.34
		s_aura.height = 0.68
		aura_m.mesh = s_aura
		var aura_mat := StandardMaterial3D.new()
		aura_mat.albedo_color = Color(col.r, col.g, col.b, 0.68)
		aura_mat.emission_enabled = true
		aura_mat.emission = col
		aura_mat.emission_energy_multiplier = 2.6
		aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		aura_m.material_override = aura_mat
		root.add_child(aura_m)

		HD2DEnvironment.add_box(root, Vector3(0.72, 0.16, 0.16), Vector3(-0.38, 0.0, 0.0), aura_mat, false)
		HD2DEnvironment.add_omni_glow(root, Vector3.ZERO, col, 2.1, 3.8)
	return root
