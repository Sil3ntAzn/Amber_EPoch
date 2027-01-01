class_name StadiumSpectatorManager
extends Node3D

## Authentic HD-2D Pixel-Art Stadium Crowd Manager for official competitive venues:
## Apex Trials (Gyms), Elite 4 / Circuit Council, Champion / Cup Finals, and
## Battle Tower / Dojo Exhibition matches.
##
## Features:
##  - Populates amphitheater bleachers using real chibi pixel-art NPC sheets
##    (`Sprite3D`, TEXTURE_FILTER_NEAREST, crisp 1px dark outlines, shaded=true)
##    pulled from the game's town villager / trainer sprite pool, plus occasional
##    tiny seated partner creatures from `res://assets/sprites/cutouts/`.
##  - Natural seated group composition (clusters of 2–4 fans with authentic seat
##    gaps & clear central aisle — never a wall-to-wall barcode).
##  - Subtle tier-based depth shading & warm stadium ambient tinting so the crowd
##    sits naturally behind the action without competing with fighters or top HUD.
##  - Gentle idle sway + synchronized wave-rippled cheer-hops + subtle crowd roar
##    (`SFX_AMBIENT`) on SUPER EFFECTIVE!, Critical hits, and KOs!

# Dedicated civilian Stadium Spectator Pool — 100% distinct silhouettes & palettes
# that NEVER duplicate the Player, Rival Vex, Wardens, Admins, or Route Trainers!
const NPC_SPECTATOR_ROLES: Array[String] = [
	"spectator_hiker",
	"spectator_lass",
	"spectator_youngster",
	"spectator_scholar",
	"spectator_cyclist",
	"spectator_elder",
]

const FALLBACK_CIVILIAN_ROLES: Array[String] = [
	"mom",
	"lab_assistant_f",
	"lab_assistant_m",
	"master_cog",
]

const PARTNER_CREATURE_IDS: Array[String] = [
	"microrapt",
	"sapshell",
	"trilobug",
	"amberglow",
	"velorix",
	"kindlony",
	"finnyx",
	"cycylo",
]

var _spectators: Array[Dictionary] = []
var _npc_count: int = 0
var _partner_count: int = 0
var _anim_t: float = 0.0
var _cheer_count: int = 0
var _is_cheering_active: bool = false
var _theme_id: String = "triassic_stadium"
var _used_npc_roles: Array[String] = []
var _used_npc_sheet_paths: Array[String] = []


func build_crowd(theme_id: String = "triassic_stadium", seed_val: int = 2026, excluded_roles_or_paths: Array[String] = []) -> void:
	clear_crowd()
	_theme_id = theme_id.strip_edges().to_lower()
	_anim_t = 0.0
	_cheer_count = 0
	_is_cheering_active = false

	# Build normalized set of excluded sheet paths (active Player + Opponent trainers + any player sheets!)
	var excluded_paths: Dictionary = {}
	for raw_ex in excluded_roles_or_paths:
		var ex_s := raw_ex.strip_edges()
		if ex_s.is_empty():
			continue
		if ex_s.begins_with("res://"):
			excluded_paths[ex_s.to_lower()] = true
		else:
			var resolved := BW2CharacterSprite.resolve_sheet_path(ex_s)
			if not resolved.is_empty():
				excluded_paths[resolved.to_lower()] = true
	# Strictly forbid BOTH protagonist sprites from ever sitting in the stadium crowd!
	excluded_paths[BW2CharacterSprite.resolve_sheet_path("player_male").to_lower()] = true
	excluded_paths[BW2CharacterSprite.resolve_sheet_path("player_female").to_lower()] = true

	# Assemble dedicated civilian Spectator Pool with ZERO overlap against active combatants!
	var role_pool: Array[String] = []
	for role_id in NPC_SPECTATOR_ROLES:
		var sp_path := BW2CharacterSprite.resolve_sheet_path(role_id)
		if sp_path.is_empty() or not ResourceLoader.exists(sp_path):
			continue
		if excluded_paths.has(sp_path.to_lower()):
			continue
		role_pool.append(role_id)
	if role_pool.size() < 4:
		for fb_role in FALLBACK_CIVILIAN_ROLES:
			var fb_path := BW2CharacterSprite.resolve_sheet_path(fb_role)
			if fb_path.is_empty() or not ResourceLoader.exists(fb_path):
				continue
			if excluded_paths.has(fb_path.to_lower()) or role_pool.has(fb_role):
				continue
			role_pool.append(fb_role)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Subtle tier-based depth shading & stadium ambient tinting so the background audience
	# reads warmly and organically without overpowering foreground fighters or top HUD!
	var tier_tints: Array[Color] = [
		Color(0.95, 0.92, 0.87, 1.0),
		Color(0.86, 0.83, 0.79, 1.0),
		Color(0.76, 0.74, 0.72, 1.0),
	]
	if _theme_id in ["storm_glass_deck", "epoch_observatory"]:
		tier_tints = [
			Color(0.88, 0.91, 0.96, 1.0),
			Color(0.78, 0.82, 0.89, 1.0),
			Color(0.68, 0.73, 0.81, 1.0),
		]

	var last_role := ""
	var partner_idx := 0

	# 1. Main North 3-Tier Grandstand (matches _build_tiered_stadium_bleachers bench geometry!)
	# Each tier spawns organic groups of 2–3 fans with authentic open seat gaps & clear center stairs (x in -2.7..+2.7).
	var north_tier_groups: Array[Array] = [
		# Tier 0 (Front row, y_bench_top = 1.24, z = -12.25) — clearest visibility right below top HUD!
		[
			[-15.2, -13.7, -12.3],
			[-8.8, -7.3],
			[-4.6, -3.3],
			[3.3, 4.7, 6.1],
			[9.6, 11.1],
			[14.0, 15.4],
		],
		# Tier 1 (Mid row, y_bench_top = 2.34, z = -14.40)
		[
			[-16.4, -14.9],
			[-11.4, -9.9, -8.5],
			[-5.1, -3.7],
			[3.7, 5.2],
			[8.6, 10.1, 11.5],
			[14.8, 16.3],
		],
		# Tier 2 (Upper row, y_bench_top = 3.44, z = -16.55)
		[
			[-15.5, -14.0],
			[-9.6, -8.1],
			[-4.2, -2.8],
			[2.9, 4.4],
			[8.4, 9.9],
			[13.8, 15.3],
		],
	]

	for tier in range(north_tier_groups.size()):
		var bench_y := 0.52 + float(tier) * 0.96 + 0.26
		var bench_z := -10.6 - float(tier) * 1.90 + 0.28
		var base_tint: Color = tier_tints[clampi(tier, 0, tier_tints.size() - 1)]
		var groups: Array = north_tier_groups[tier]

		for gi in range(groups.size()):
			var xs: Array = groups[gi]
			for xi in range(xs.size()):
				var sx := float(xs[xi]) + rng.randf_range(-0.14, 0.14)
				var sz := bench_z + rng.randf_range(-0.08, 0.08)
				var role := _pick_non_repeating_role(role_pool, last_role, rng)
				last_role = role
				var h_m := rng.randf_range(1.48, 1.62)
				var flip_h := rng.randf() < 0.45
				_spawn_npc_spectator(
					self,
					Vector3(sx, bench_y, sz),
					role,
					h_m,
					base_tint,
					flip_h,
					tier,
					rng
				)

			# Place an occasional tiny seated partner creature beside ~every 2nd/3rd front/mid group!
			if tier <= 1 and ((gi + tier) % 3 == 1) and not xs.is_empty():
				var edge_x := float(xs[xs.size() - 1]) + 0.96
				if absf(edge_x) > 2.60 and absf(edge_x) < 16.4:
					var sp_id: String = PARTNER_CREATURE_IDS[partner_idx % PARTNER_CREATURE_IDS.size()]
					partner_idx += 1
					_spawn_partner_creature(
						self,
						Vector3(edge_x, bench_y + 0.02, bench_z + 0.08),
						sp_id,
						rng.randf_range(0.92, 1.06),
						base_tint,
						edge_x > 0.0,
						tier,
						rng
					)

	# 2. Angled NW & NE Side Bleacher Wings (matches wing transforms in HD2DBattleStage!)
	for side_s in [-1.0, 1.0]:
		var wing_holder := Node3D.new()
		wing_holder.name = "SideSpectatorWing_%s" % ("W" if side_s < 0.0 else "E")
		wing_holder.position = Vector3(side_s * 18.6, 0.0, -6.6)
		wing_holder.rotation_degrees = Vector3(0.0, -side_s * 34.0, 0.0)
		add_child(wing_holder)

		var wing_tier_xs: Array[Array] = [
			[-3.5, -2.1, 1.5, 2.9],
			[-2.8, -1.4, 2.1],
		]
		for wt in range(wing_tier_xs.size()):
			var wy := 0.58 + float(wt) * 0.98 + 0.25
			var wz := -float(wt) * 1.85 + 0.24
			var wtint: Color = tier_tints[clampi(wt + 1, 0, tier_tints.size() - 1)]
			var wxs: Array = wing_tier_xs[wt]
			for wx_v in wxs:
				var wx := float(wx_v) + rng.randf_range(-0.12, 0.12)
				var role := _pick_non_repeating_role(role_pool, last_role, rng)
				last_role = role
				_spawn_npc_spectator(
					wing_holder,
					Vector3(wx, wy, wz),
					role,
					rng.randf_range(1.44, 1.56),
					wtint,
					side_s > 0.0,
					wt + 1,
					rng
				)
			if wt == 0:
				var sp_id: String = PARTNER_CREATURE_IDS[partner_idx % PARTNER_CREATURE_IDS.size()]
				partner_idx += 1
				_spawn_partner_creature(
					wing_holder,
					Vector3(0.05, wy + 0.02, wz + 0.08),
					sp_id,
					0.96,
					wtint,
					side_s > 0.0,
					1,
					rng
				)


func clear_crowd() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_spectators.clear()
	_npc_count = 0
	_partner_count = 0
	_is_cheering_active = false
	_used_npc_roles.clear()
	_used_npc_sheet_paths.clear()


func get_used_npc_roles() -> Array[String]:
	return _used_npc_roles.duplicate()


func get_used_npc_sheet_paths() -> Array[String]:
	return _used_npc_sheet_paths.duplicate()


func get_spectator_count() -> int:
	return _spectators.size()


func get_npc_spectator_count() -> int:
	return _npc_count


func get_partner_creature_count() -> int:
	return _partner_count


func is_cheering() -> bool:
	return _is_cheering_active


func get_cheer_trigger_count() -> int:
	return _cheer_count


func trigger_cheer(intensity: float = 1.0, reason: String = "hit") -> void:
	## Synchronized stadium-wave cheer-hop across all chibi pixel-art NPC spectators & seated partners,
	## paired with a subtle ambient stadium crowd roar on SFX_AMBIENT!
	if _spectators.is_empty():
		return
	var clamped_int := clampf(intensity, 0.65, 1.55)
	var is_ko := reason.strip_edges().to_lower() == "ko"
	var cheer_dur := 1.55 if is_ko else 1.10
	_cheer_count += 1
	_is_cheering_active = true

	for s in _spectators:
		var sp := s.get("sprite") as Sprite3D
		if not is_instance_valid(sp):
			continue
		var wx := absf(sp.global_position.x) if sp.is_inside_tree() else absf(float(s.get("base_x", 0.0)))
		var wave_delay := clampf(wx * 0.010, 0.0, 0.22)
		s["cheer_delay"] = wave_delay
		s["cheer_timer"] = cheer_dur
		s["cheer_max"] = cheer_dur
		s["cheer_intensity"] = clamped_int

	if AudioManager != null and AudioManager.has_method("play_stadium_crowd_roar"):
		AudioManager.play_stadium_crowd_roar(clamped_int, reason)


func _pick_non_repeating_role(pool: Array[String], last_role: String, rng: RandomNumberGenerator) -> String:
	if pool.is_empty():
		return "scout_male"
	for _tries in range(6):
		var pick: String = pool[rng.randi() % pool.size()]
		if pick != last_role or pool.size() <= 1:
			return pick
	return pool[0]


func _spawn_npc_spectator(
	parent_node: Node3D,
	local_pos: Vector3,
	role_id: String,
	height_m: float,
	tint: Color,
	flip_h: bool,
	tier_idx: int,
	rng: RandomNumberGenerator
) -> void:
	var path := BW2CharacterSprite.resolve_sheet_path(role_id)
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var raw_tex := ResourceLoader.load(path) as Texture2D
	if raw_tex == null:
		return

	var sp := Sprite3D.new()
	sp.name = "PixelSpectatorNPC_%s_%d" % [role_id, _npc_count]
	# Only the cheering row is needed here. Keep benchmates distinct even
	# when their seat assignments share a movement template.
	var fan_id := "stand:%s:%s:%d" % [_theme_id, role_id, _npc_count]
	sp.texture = preload("res://scripts/expedition/cast.gd").dress(raw_tex, fan_id, true)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.shaded = true
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.hframes = 4
	sp.vframes = 1
	sp.frame = 0 # Row 0 = front-facing toward the stadium pitch!
	sp.flip_h = flip_h
	var cell_h: float = maxf(1.0, float(raw_tex.get_height()) / 4.0)
	sp.pixel_size = height_m / cell_h
	# Slight seated anchor offset so NPCs sit comfortably on the bleacher bench!
	sp.offset = Vector2(0.0, cell_h * 0.44)
	sp.modulate = tint
	sp.position = local_pos
	parent_node.add_child(sp)

	# Grounded contact shadow anchoring the spectator cleanly onto the timber bench
	HD2DEnvironment.add_ground_shadow_decal(parent_node, local_pos + Vector3(0.0, 0.015, 0.0), Vector2(0.86, 0.56), 0.42)

	_npc_count += 1
	if not _used_npc_roles.has(role_id):
		_used_npc_roles.append(role_id)
	var path_lower := path.to_lower()
	if not _used_npc_sheet_paths.has(path_lower):
		_used_npc_sheet_paths.append(path_lower)
	_spectators.append({
		"sprite": sp,
		"is_npc": true,
		"role": role_id,
		"base_pos": local_pos,
		"base_x": local_pos.x,
		"tier": tier_idx,
		"phase": rng.randf_range(0.0, TAU),
		"sway_speed": rng.randf_range(1.85, 2.55),
		"hop_scale": rng.randf_range(0.92, 1.14),
		"cheer_delay": 0.0,
		"cheer_timer": 0.0,
		"cheer_max": 1.0,
		"cheer_intensity": 1.0,
	})


func _spawn_partner_creature(
	parent_node: Node3D,
	local_pos: Vector3,
	species_id: String,
	height_m: float,
	tint: Color,
	flip_h: bool,
	tier_idx: int,
	rng: RandomNumberGenerator
) -> void:
	var tex := BW2SpriteAtlas.get_species_texture(species_id)
	if tex == null:
		return

	var sp := Sprite3D.new()
	sp.name = "PixelSpectatorPartner_%s_%d" % [species_id, _partner_count]
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.shaded = true
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.flip_h = flip_h
	var th := maxf(1.0, float(tex.get_height()))
	sp.pixel_size = height_m / th
	sp.offset = Vector2(0.0, th * 0.48)
	sp.modulate = tint
	sp.position = local_pos
	parent_node.add_child(sp)

	HD2DEnvironment.add_ground_shadow_decal(parent_node, local_pos + Vector3(0.0, 0.015, 0.0), Vector2(0.68, 0.46), 0.36)

	_partner_count += 1
	_spectators.append({
		"sprite": sp,
		"is_npc": false,
		"role": species_id,
		"base_pos": local_pos,
		"base_x": local_pos.x,
		"tier": tier_idx,
		"phase": rng.randf_range(0.0, TAU),
		"sway_speed": rng.randf_range(2.6, 3.4),
		"hop_scale": rng.randf_range(1.05, 1.25),
		"cheer_delay": 0.0,
		"cheer_timer": 0.0,
		"cheer_max": 1.0,
		"cheer_intensity": 1.0,
	})


func _process(delta: float) -> void:
	if _spectators.is_empty():
		return
	_anim_t += delta
	var any_cheering := false

	for s in _spectators:
		var sp := s.get("sprite") as Sprite3D
		if not is_instance_valid(sp):
			continue
		var base_p: Vector3 = s["base_pos"] as Vector3
		var phase: float = float(s["phase"])
		var spd: float = float(s["sway_speed"])
		var is_npc: bool = bool(s["is_npc"])

		var delay: float = float(s["cheer_delay"])
		var c_timer: float = float(s["cheer_timer"])

		if delay > 0.0:
			s["cheer_delay"] = maxf(0.0, delay - delta)
			any_cheering = true
			c_timer = 0.0 # Wait for wave arrival before hopping
		elif c_timer > 0.0:
			c_timer = maxf(0.0, c_timer - delta)
			s["cheer_timer"] = c_timer
			any_cheering = true

		if c_timer > 0.0:
			var c_max: float = maxf(0.01, float(s["cheer_max"]))
			var prog: float = 1.0 - (c_timer / c_max)
			var env: float = clampf(1.0 - prog * 0.65, 0.25, 1.0)
			var c_int: float = float(s["cheer_intensity"]) * float(s["hop_scale"])
			var hops: float = 3.0 if c_max > 1.3 else 2.0
			var hop_y: float = absf(sin(prog * PI * hops)) * 0.28 * c_int * env
			sp.position = base_p + Vector3(0.0, hop_y, 0.0)
			sp.rotation_degrees.z = sin(prog * TAU * hops + phase) * 5.2 * env
			if is_npc:
				# Alternate arms-up stride frames (1 & 3) during excited stadium cheers!
				var beat := int(floor(prog * hops * 2.0)) % 2
				sp.frame = 1 if beat == 0 else 3
			else:
				var sq := 1.0 + sin(prog * PI * hops * 2.0) * 0.08 * env
				sp.scale = Vector3(1.0 / sq, sq, 1.0)
		else:
			# Calm gentle idle sway & occasional attentive lean
			var idle_bob := sin(_anim_t * spd + phase) * (0.024 if is_npc else 0.032)
			var idle_lean := sin(_anim_t * (spd * 0.55) + phase * 1.4) * 2.1
			sp.position = base_p + Vector3(0.0, maxf(0.0, idle_bob), 0.0)
			sp.rotation_degrees.z = idle_lean
			if is_npc:
				sp.frame = 0
			else:
				var breath := 1.0 + sin(_anim_t * spd + phase) * 0.035
				sp.scale = Vector3(1.0, breath, 1.0)

	_is_cheering_active = any_cheering
