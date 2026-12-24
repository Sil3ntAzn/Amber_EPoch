class_name HealingTray
extends Node3D

## Iconic HD-2D 6-Slot Amber-Core Med-Bay Healing Tray (res://scenes/props/HealingTray.tscn).
## Fast, Modern Pokémon-Style Party Orb Healing Sequence (~1.8s total):
##   - Idle State: All 6 recessed sockets start EMPTY (orbs hidden) until healing is requested.
##   - Rapid Orb Placement (0.06s stagger per party member, 1..6): pops matching-tier two-tone
##     Capture Orbs onto the recessed brass sockets with crisp rising-pitch SFX_ORB_PLACE pops.
##   - Snappy Jingle & Synchronized Dual Pulse (~1.2s): all placed orbs flash warm golden-green
##     TWICE in sync with BOTH vital-sign monitors behind the counter + soft OmniLight3D bloom
##     and golden-green healing sparkles (GPUParticles3D).
##   - Instant Return (~1.8s total): smoothly clears all orbs back to empty sockets!

signal heal_sequence_started(orb_count: int)
signal orb_placed(slot_index: int, orb_tier: String)
signal heal_pulse_triggered(pulse_index: int)
signal heal_sequence_finished

const ORB_TOP_COLOR: Color = Color("#D94A38")
const ORB_TOP_HI: Color = Color("#F0684E")
const ORB_TOP_SHADE: Color = Color("#B53528")
const ORB_BAND_COLOR: Color = Color("#1E2028")
const ORB_BOTTOM_COLOR: Color = Color("#F2EDE2")
const ORB_BOTTOM_SHADE: Color = Color("#D8D1C2")
const CLASP_GLOW_COLOR: Color = Color("#FFF0A6")
const CLASP_IDLE_COLOR: Color = Color("#EDE6D3")
const PULSE_GOLD_GREEN: Color = Color("#A8FF72")
const PULSE_WARM_GOLD: Color = Color("#FFE46B")
const SPARKLE_GOLD_GREEN: Color = Color(0.76, 1.0, 0.56, 0.94)

const SLOT_COLS: int = 3
const SLOT_ROWS: int = 2
const SLOT_SPACING_X: float = 0.27
const SLOT_SPACING_Z: float = 0.23

const ORB_STAGGER_SEC: float = 0.06
const PULSE_START_SEC: float = 0.38
const PULSE_DURATION_SEC: float = 1.20
const PULSE_END_SEC: float = 1.58
const HEAL_SEQ_DURATION: float = 1.80

static var _shared_orb_shell_mat: StandardMaterial3D = null
static var _tier_orb_textures: Dictionary = {}
static var _shared_sparkle_tex: Texture2D = null

var _built: bool = false
var _orb_roots: Array[Node3D] = []
var _orb_shells: Array[MeshInstance3D] = []
var _orb_shell_mats: Array[StandardMaterial3D] = []
var _orb_base_y: Array[float] = []
var _clasp_mats: Array[StandardMaterial3D] = []
var _socket_mats: Array[StandardMaterial3D] = []
var _heal_light: OmniLight3D = null
var _sparkle_gpu: GPUParticles3D = null
var _screen_mat: StandardMaterial3D = null
var _linked_wall_monitor_mat: StandardMaterial3D = null

var _heal_seq_t: float = -1.0
var _active_orb_count: int = 0
var _placed_count: int = 0
var _pulse_emitted_count: int = 0
var _active_tiers: Array[String] = []
var _idle_t: float = 0.0
var _manual_pose_active: bool = false


func _ready() -> void:
	_ensure_built()
	# Idle state: 6 recessed sockets start EMPTY until the player requests healing!
	clear_tray()


func bind_secondary_vital_monitor(monitor_mat: StandardMaterial3D) -> void:
	## Links the North-Wall vital monitor behind the Nurse so BOTH dual vital-sign monitors
	## flash golden-green in exact synchronization with the Capture Orbs during healing!
	_linked_wall_monitor_mat = monitor_mat


func get_primary_vital_monitor_mat() -> StandardMaterial3D:
	return _screen_mat


func _ensure_built() -> void:
	if _built:
		return
	_built = true

	var stone_mat := HD2DEnvironment.make_medbay_counter_mat(Vector3(1.0, 1.0, 1.0))
	var walnut_mat := HD2DEnvironment.make_walnut_cabinet_mat(Color(0.76, 0.68, 0.60), Vector3(1.6, 1.4, 1.0))
	var brass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.80, 0.64, 0.30), Vector3(1.5, 1.5, 1.0), 0.40, true)
	brass_mat.metallic = 0.36
	var obsidian_well := StandardMaterial3D.new()
	obsidian_well.albedo_color = Color("#181B22")
	obsidian_well.roughness = 0.55

	# 1. Beveled Sandstone & Walnut Healing Machine Console
	HD2DEnvironment.add_box(self, Vector3(1.16, 0.90, 0.72), Vector3(0.0, 0.45, 0.0), stone_mat)
	HD2DEnvironment.add_box(self, Vector3(1.22, 0.10, 0.78), Vector3(0.0, 0.05, 0.0), walnut_mat)
	HD2DEnvironment.add_box(self, Vector3(1.24, 0.07, 0.80), Vector3(0.0, 0.92, 0.0), brass_mat)
	# Recessed dark obsidian healing tray plate on top
	HD2DEnvironment.add_box(self, Vector3(1.04, 0.03, 0.60), Vector3(0.0, 0.96, 0.04), obsidian_well)
	# Subtle beveled brass rim rails around tray
	HD2DEnvironment.add_box(self, Vector3(1.08, 0.05, 0.04), Vector3(0.0, 0.97, 0.35), brass_mat)
	HD2DEnvironment.add_box(self, Vector3(1.08, 0.05, 0.04), Vector3(0.0, 0.97, -0.27), brass_mat)

	# 2. Framed Paleo-Diagnostic Vital Monitor right behind the tray (crisp waveform, zero whiteout!)
	HD2DEnvironment.add_box(self, Vector3(1.04, 0.56, 0.12), Vector3(0.0, 1.26, -0.30), walnut_mat)
	HD2DEnvironment.add_box(self, Vector3(1.08, 0.06, 0.14), Vector3(0.0, 1.55, -0.30), brass_mat)
	_screen_mat = _make_vital_monitor_mat()
	var scr := MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.88, 0.42)
	scr.mesh = sqm
	scr.position = Vector3(0.0, 1.26, -0.23)
	scr.material_override = _screen_mat
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scr)

	# 3. 6 Recessed Brass Sockets + Per-Slot Two-Tone Capture Orbs (Crimson-Amber / Tier Variants)
	_orb_roots.clear()
	_orb_shells.clear()
	_orb_shell_mats.clear()
	_orb_base_y.clear()
	_clasp_mats.clear()
	_socket_mats.clear()

	var orb_sphere := SphereMesh.new()
	orb_sphere.radius = 0.088
	orb_sphere.height = 0.176
	orb_sphere.radial_segments = 16
	orb_sphere.rings = 10

	var band_ring := CylinderMesh.new()
	band_ring.top_radius = 0.090
	band_ring.bottom_radius = 0.090
	band_ring.height = 0.022
	band_ring.radial_segments = 16
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = ORB_BAND_COLOR
	band_mat.roughness = 0.42

	var clasp_bezel_mesh := CylinderMesh.new()
	clasp_bezel_mesh.top_radius = 0.032
	clasp_bezel_mesh.bottom_radius = 0.032
	clasp_bezel_mesh.height = 0.018
	clasp_bezel_mesh.radial_segments = 12

	var clasp_btn_mesh := SphereMesh.new()
	clasp_btn_mesh.radius = 0.021
	clasp_btn_mesh.height = 0.036
	clasp_btn_mesh.radial_segments = 10
	clasp_btn_mesh.rings = 6

	var socket_ring_mesh := CylinderMesh.new()
	socket_ring_mesh.top_radius = 0.105
	socket_ring_mesh.bottom_radius = 0.112
	socket_ring_mesh.height = 0.030
	socket_ring_mesh.radial_segments = 14

	for row in range(SLOT_ROWS):
		for col in range(SLOT_COLS):
			var ox: float = (float(col) - 1.0) * SLOT_SPACING_X
			var oz: float = 0.04 + (float(row) - 0.5) * SLOT_SPACING_Z

			# Recessed brass-and-obsidian socket ring
			var sock_mat := StandardMaterial3D.new()
			sock_mat.albedo_color = Color(0.28, 0.24, 0.18)
			sock_mat.metallic = 0.28
			sock_mat.roughness = 0.45
			sock_mat.emission_enabled = true
			sock_mat.emission = Color(0.96, 0.68, 0.24)
			sock_mat.emission_energy_multiplier = 0.08
			var sock := MeshInstance3D.new()
			sock.name = "OrbSocket_%d" % (row * SLOT_COLS + col)
			sock.mesh = socket_ring_mesh
			sock.position = Vector3(ox, 0.985, oz)
			sock.material_override = sock_mat
			add_child(sock)
			_socket_mats.append(sock_mat)

			# Per-slot orb shell material (supports tier swap + synchronized golden-green pulse emission!)
			var slot_shell_mat := StandardMaterial3D.new()
			slot_shell_mat.albedo_texture = get_orb_tier_texture("amber_orb")
			slot_shell_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			slot_shell_mat.roughness = 0.30
			slot_shell_mat.metallic = 0.08
			slot_shell_mat.emission_enabled = true
			slot_shell_mat.emission = PULSE_GOLD_GREEN
			slot_shell_mat.emission_energy_multiplier = 0.0

			# Two-tone Capture Orb root
			var orb_root := Node3D.new()
			orb_root.name = "CaptureOrb_%d" % (row * SLOT_COLS + col)
			var base_y: float = 1.072
			orb_root.position = Vector3(ox, base_y, oz)
			orb_root.rotation_degrees = Vector3(16.0, 0.0, 0.0)
			orb_root.visible = false
			add_child(orb_root)

			var shell := MeshInstance3D.new()
			shell.name = "OrbShell"
			shell.mesh = orb_sphere
			shell.material_override = slot_shell_mat
			shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			orb_root.add_child(shell)

			var band := MeshInstance3D.new()
			band.name = "ObsidianBand"
			band.mesh = band_ring
			band.material_override = band_mat
			orb_root.add_child(band)

			# Front dark obsidian clasp bezel facing the camera (+Z)
			var bezel := MeshInstance3D.new()
			bezel.name = "ClaspBezel"
			bezel.mesh = clasp_bezel_mesh
			bezel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			bezel.position = Vector3(0.0, 0.0, 0.082)
			bezel.material_override = band_mat
			orb_root.add_child(bezel)

			# Glowing center release button (pulses warm golden-green at 1.6..2.5+ during heal chime!)
			var clasp_mat := StandardMaterial3D.new()
			clasp_mat.albedo_color = CLASP_IDLE_COLOR
			clasp_mat.roughness = 0.25
			clasp_mat.emission_enabled = true
			clasp_mat.emission = CLASP_GLOW_COLOR
			clasp_mat.emission_energy_multiplier = 0.0
			var clasp := MeshInstance3D.new()
			clasp.name = "ClaspButton"
			clasp.mesh = clasp_btn_mesh
			clasp.position = Vector3(0.0, 0.0, 0.089)
			clasp.material_override = clasp_mat
			orb_root.add_child(clasp)

			_orb_roots.append(orb_root)
			_orb_shells.append(shell)
			_orb_shell_mats.append(slot_shell_mat)
			_orb_base_y.append(base_y)
			_clasp_mats.append(clasp_mat)

	# 4. Soft Healing Tray OmniLight3D + Warm Golden-Green Healing Sparkles (GPUParticles3D)
	_heal_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.38, 0.14), Color(1.0, 0.84, 0.56), 0.34, 3.1)

	_sparkle_gpu = GPUParticles3D.new()
	_sparkle_gpu.name = "HealingSparkleParticles"
	_sparkle_gpu.position = Vector3(0.0, 1.08, 0.06)
	_sparkle_gpu.amount = 30
	_sparkle_gpu.lifetime = 0.85
	_sparkle_gpu.one_shot = false
	_sparkle_gpu.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.46, 0.06, 0.24)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.gravity = Vector3(0.0, 0.38, 0.0)
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.78
	pm.scale_min = 0.55
	pm.scale_max = 1.20
	pm.color = SPARKLE_GOLD_GREEN
	_sparkle_gpu.process_material = pm

	var sp_quad := QuadMesh.new()
	sp_quad.size = Vector2(0.11, 0.11)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_texture = _get_sparkle_texture()
	sp_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.emission_enabled = true
	sp_mat.emission = PULSE_GOLD_GREEN
	sp_mat.emission_energy_multiplier = 1.45
	sp_quad.material = sp_mat
	_sparkle_gpu.draw_pass_1 = sp_quad
	add_child(_sparkle_gpu)


static func get_orb_tier_texture(tier_id: String = "amber_orb") -> Texture2D:
	## Crisp 64x32 TEXTURE_FILTER_NEAREST two-tone Capture Orb shell per orb tier!
	var key := tier_id.strip_edges().to_lower()
	if key.is_empty() or key in ["poke_ball", "pokeball", "capture_orb", "amber_orb", "standard"]:
		key = "amber_orb"
	elif key in ["great_ball", "great_orb", "chrono_orb"]:
		key = "great_orb"
	elif key in ["ultra_ball", "ultra_orb", "apex_orb"]:
		key = "ultra_orb"
	elif key in ["master_ball", "master_orb", "primal_orb"]:
		key = "master_orb"
	elif key in ["dusk_ball", "net_ball", "fossil_orb", "canopy_orb"]:
		key = "fossil_orb"
	else:
		key = "amber_orb"

	if _tier_orb_textures.has(key):
		return _tier_orb_textures[key] as Texture2D

	var top_hi := ORB_TOP_HI
	var top_mid := ORB_TOP_COLOR
	var top_sh := ORB_TOP_SHADE
	var accent_stripe := Color(0, 0, 0, 0)
	match key:
		"great_orb":
			top_hi = Color("#58A2F4")
			top_mid = Color("#2C72D4")
			top_sh = Color("#1C4D9C")
			accent_stripe = Color("#E24B3B")
		"ultra_orb":
			top_hi = Color("#424858")
			top_mid = Color("#242834")
			top_sh = Color("#161922")
			accent_stripe = Color("#F4C038")
		"master_orb":
			top_hi = Color("#A866E8")
			top_mid = Color("#7E3CC8")
			top_sh = Color("#542492")
			accent_stripe = Color("#FFB84D")
		"fossil_orb":
			top_hi = Color("#5CB88A")
			top_mid = Color("#388E68")
			top_sh = Color("#246248")
			accent_stripe = Color("#E8A838")

	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(64):
			var col: Color
			if y < 14:
				if y <= 5:
					col = top_hi
				elif y <= 11:
					col = top_mid
				else:
					col = top_sh
				if accent_stripe.a > 0.5 and y >= 4 and y <= 9 and ((x >= 10 and x <= 18) or (x >= 44 and x <= 52)):
					col = accent_stripe
			elif y <= 17:
				col = ORB_BAND_COLOR
			else:
				col = ORB_BOTTOM_COLOR if y <= 25 else ORB_BOTTOM_SHADE
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tier_orb_textures[key] = tex
	return tex


static func get_shared_capture_orb_material() -> StandardMaterial3D:
	## Classic crimson-amber two-tone Capture Orb shell material (used by Tech-Mart counter display too).
	if _shared_orb_shell_mat != null:
		return _shared_orb_shell_mat
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_orb_tier_texture("amber_orb")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.30
	mat.metallic = 0.08
	_shared_orb_shell_mat = mat
	return mat


static func _get_sparkle_texture() -> Texture2D:
	if _shared_sparkle_tex != null:
		return _shared_sparkle_tex
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var core := Color(1.0, 0.99, 0.84, 1.0)
	var halo := Color(0.66, 0.98, 0.50, 0.92)
	for i in range(1, 7):
		img.set_pixel(3, i, halo)
		img.set_pixel(4, i, halo)
		img.set_pixel(i, 3, halo)
		img.set_pixel(i, 4, halo)
	for y in [3, 4]:
		for x in [3, 4]:
			img.set_pixel(x, y, core)
	_shared_sparkle_tex = ImageTexture.create_from_image(img)
	return _shared_sparkle_tex


static func _make_vital_monitor_mat() -> StandardMaterial3D:
	## Crisp pixel-art dark-teal vital waveform & 6-orb status screen (never blows out to white!).
	var img := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	var bg := Color(0.06, 0.14, 0.18, 1.0)
	var grid := Color(0.10, 0.24, 0.28, 1.0)
	var wave := Color(0.32, 0.92, 0.78, 1.0)
	var amber := Color(0.98, 0.76, 0.28, 1.0)
	var coral := Color(0.94, 0.42, 0.38, 1.0)
	img.fill(bg)
	for y in range(24):
		for x in range(48):
			if (x % 8 == 0) or (y % 6 == 0):
				img.set_pixel(x, y, grid)
	var wave_ys: Array[int] = [14,14,14,14,13,12,14,16,9,6,11,17,15,14,14,14,14,13,11,14,14,14,14,14]
	for x in range(48):
		var wy: int = wave_ys[x % wave_ys.size()]
		img.set_pixel(x, wy, wave)
		if wy + 1 < 24:
			img.set_pixel(x, wy + 1, Color(0.18, 0.56, 0.52, 1.0))
	for i in range(6):
		var px := 6 + i * 6
		for dy in range(3, 6):
			for dx in range(3):
				img.set_pixel(px + dx, dy, amber if i < 3 else coral)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture = mat.albedo_texture
	mat.emission = Color(1.0, 1.0, 1.0)
	mat.emission_energy_multiplier = 0.78
	mat.roughness = 0.32
	return mat


func clear_tray() -> void:
	## Clears all 6 recessed sockets back to empty idle state (0 visible Capture Orbs).
	_ensure_built()
	_manual_pose_active = false
	_heal_seq_t = -1.0
	_active_orb_count = 0
	_placed_count = 0
	_pulse_emitted_count = 0
	for i in range(_orb_roots.size()):
		_orb_roots[i].visible = false
		_orb_roots[i].position.y = _orb_base_y[i]
		_orb_roots[i].scale = Vector3.ONE
		if i < _orb_shell_mats.size():
			_orb_shell_mats[i].emission_energy_multiplier = 0.0
		if i < _clasp_mats.size():
			_clasp_mats[i].emission_energy_multiplier = 0.0
		if i < _socket_mats.size():
			_socket_mats[i].emission = Color(0.96, 0.68, 0.24)
			_socket_mats[i].emission_energy_multiplier = 0.08
	if is_instance_valid(_sparkle_gpu):
		_sparkle_gpu.emitting = false
	if is_instance_valid(_heal_light):
		_heal_light.light_color = Color(1.0, 0.84, 0.56)
		_heal_light.light_energy = 0.34
	_apply_vital_monitor_pulse(0.0)


func sync_party_orbs(explicit_count: int = 0) -> int:
	## Explicitly sets visible orb count (defaults to 0 / empty at idle!).
	_ensure_built()
	if explicit_count <= 0:
		clear_tray()
		return 0
	_active_orb_count = clampi(explicit_count, 0, 6)
	for i in range(_orb_roots.size()):
		var show_orb: bool = i < _active_orb_count
		_orb_roots[i].visible = show_orb
		_orb_roots[i].position.y = _orb_base_y[i]
		_orb_roots[i].scale = Vector3.ONE
		if i < _orb_shell_mats.size():
			_orb_shell_mats[i].emission_energy_multiplier = 0.0
		if i < _clasp_mats.size():
			_clasp_mats[i].emission_energy_multiplier = 1.05 if show_orb else 0.0
		if i < _socket_mats.size():
			_socket_mats[i].emission_energy_multiplier = 0.32 if show_orb else 0.08
	return _active_orb_count


func play_heal_sequence(explicit_party_count: int = -1, orb_tiers: Array[String] = []) -> void:
	## Fast ~1.8s healing sequence:
	##  - Places exact party count (1..6) with 0.06s stagger + rising-pitch SFX_ORB_PLACE pops.
	##  - Flashes warm golden-green TWICE across placed orbs & BOTH vital-sign monitors (~1.2s).
	##  - Smoothly clears orbs back to empty idle sockets at 1.80s!
	_ensure_built()
	_manual_pose_active = false
	var cnt: int = explicit_party_count
	if cnt < 0:
		cnt = MedBayHealer.get_active_party_count()
		if cnt <= 0:
			cnt = clampi(GameState.party.size() if (GameState != null and not GameState.party.is_empty()) else 1, 1, 6)
	_active_orb_count = clampi(cnt, 1, 6)
	_active_tiers = orb_tiers.duplicate()
	if _active_tiers.is_empty():
		_active_tiers = MedBayHealer.get_party_orb_tiers()

	_heal_seq_t = 0.0
	_placed_count = 0
	_pulse_emitted_count = 0

	for i in range(_orb_roots.size()):
		_orb_roots[i].visible = false
		_orb_roots[i].position.y = _orb_base_y[i] + 0.13
		_orb_roots[i].scale = Vector3(0.65, 0.65, 0.65)
		if i < _orb_shell_mats.size():
			var tier_s := _active_tiers[i] if i < _active_tiers.size() else "amber_orb"
			_orb_shell_mats[i].albedo_texture = get_orb_tier_texture(tier_s)
			_orb_shell_mats[i].emission = PULSE_GOLD_GREEN
			_orb_shell_mats[i].emission_energy_multiplier = 0.0
		if i < _clasp_mats.size():
			_clasp_mats[i].emission = CLASP_GLOW_COLOR
			_clasp_mats[i].emission_energy_multiplier = 0.0
		if i < _socket_mats.size():
			_socket_mats[i].emission = Color(0.96, 0.68, 0.24)
			_socket_mats[i].emission_energy_multiplier = 0.10

	if is_instance_valid(_sparkle_gpu):
		_sparkle_gpu.emitting = true
	heal_sequence_started.emit(_active_orb_count)


func pose_mid_heal_state(orb_count: int = 3, orb_tiers: Array[String] = [], pulse_strength: float = 1.0) -> void:
	## Deterministic mid-heal showcase pose (used for visual inspection & automated screenshot capture):
	## places exact orb_count party orbs, lights golden-green dual pulse + both vital monitors + sparkles!
	_ensure_built()
	_manual_pose_active = true
	_heal_seq_t = -1.0
	_active_orb_count = clampi(orb_count, 1, 6)
	var p := clampf(pulse_strength, 0.0, 1.0)
	var glow_col := PULSE_GOLD_GREEN.lerp(PULSE_WARM_GOLD, 0.35)
	for i in range(_orb_roots.size()):
		var active := i < _active_orb_count
		_orb_roots[i].visible = active
		_orb_roots[i].position.y = _orb_base_y[i]
		_orb_roots[i].scale = Vector3.ONE
		if active:
			var tier_s := orb_tiers[i] if i < orb_tiers.size() else "amber_orb"
			_orb_shell_mats[i].albedo_texture = get_orb_tier_texture(tier_s)
			_orb_shell_mats[i].emission = glow_col
			_orb_shell_mats[i].emission_energy_multiplier = 0.14 + p * 0.28
			_clasp_mats[i].emission = glow_col
			_clasp_mats[i].emission_energy_multiplier = 1.65 + p * 0.85
			_socket_mats[i].emission = glow_col
			_socket_mats[i].emission_energy_multiplier = 0.90 + p * 0.75
		else:
			_orb_shell_mats[i].emission_energy_multiplier = 0.0
			_clasp_mats[i].emission_energy_multiplier = 0.0
			_socket_mats[i].emission = Color(0.96, 0.68, 0.24)
			_socket_mats[i].emission_energy_multiplier = 0.08
	if is_instance_valid(_heal_light):
		_heal_light.light_color = glow_col
		_heal_light.light_energy = 0.95 + p * 0.45
	if is_instance_valid(_sparkle_gpu):
		_sparkle_gpu.emitting = true
	_apply_vital_monitor_pulse(p)


func is_healing_active() -> bool:
	return _heal_seq_t >= 0.0


func get_visible_orb_count() -> int:
	var vis := 0
	for r in _orb_roots:
		if is_instance_valid(r) and r.visible:
			vis += 1
	return vis


func get_orb_nodes() -> Array[Node3D]:
	return _orb_roots


func _play_orb_place_sfx(slot_idx: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if AudioManager != null:
		var p := AudioManager.play_sfx("orb_pop", 0.0, -3.5, "SFX_WORLD")
		if is_instance_valid(p):
			p.pitch_scale = 0.94 + float(slot_idx) * 0.055


func _apply_vital_monitor_pulse(pulse_val: float) -> void:
	var p := clampf(pulse_val, 0.0, 1.0)
	# Multiply mode keeps the dark-teal screen crisp while boosting the waveform & status pips golden-green!
	var mon_col := Color(1.0, 1.0, 1.0).lerp(Color(0.82, 1.0, 0.62), p * 0.72)
	var mon_energy: float = 0.78 + p * 0.74
	if _screen_mat != null:
		_screen_mat.emission = mon_col
		_screen_mat.emission_energy_multiplier = mon_energy
	if _linked_wall_monitor_mat != null:
		_linked_wall_monitor_mat.emission = mon_col
		_linked_wall_monitor_mat.emission_energy_multiplier = mon_energy


func _process(delta: float) -> void:
	if not _built or _manual_pose_active:
		return
	_idle_t += delta

	if _heal_seq_t >= 0.0:
		_heal_seq_t += delta

		# Compute two crisp golden-green pulses across [PULSE_START_SEC .. PULSE_END_SEC] (~1.20s)
		var pulse_wave: float = 0.0
		if _heal_seq_t >= PULSE_START_SEC and _heal_seq_t <= PULSE_END_SEC:
			var u: float = clampf((_heal_seq_t - PULSE_START_SEC) / PULSE_DURATION_SEC, 0.0, 1.0)
			# Two distinct upbeat flashes: u in [0.0..0.5) = pulse 1, u in [0.5..1.0] = pulse 2
			var local_u := fmod(u * 2.0, 1.0)
			pulse_wave = pow(sin(local_u * PI), 1.35)
			var cur_pulse_idx: int = 1 if u < 0.5 else 2
			if cur_pulse_idx > _pulse_emitted_count:
				_pulse_emitted_count = cur_pulse_idx
				heal_pulse_triggered.emit(cur_pulse_idx)

		# Clear/exit fade across [PULSE_END_SEC .. HEAL_SEQ_DURATION] (~0.22s)
		var exit_frac: float = 0.0
		if _heal_seq_t > PULSE_END_SEC:
			exit_frac = clampf((_heal_seq_t - PULSE_END_SEC) / maxf(0.05, HEAL_SEQ_DURATION - PULSE_END_SEC), 0.0, 1.0)

		var glow_col := PULSE_GOLD_GREEN.lerp(PULSE_WARM_GOLD, 0.35 * pulse_wave)

		for i in range(_orb_roots.size()):
			if i >= _active_orb_count:
				_orb_roots[i].visible = false
				_orb_shell_mats[i].emission_energy_multiplier = 0.0
				_clasp_mats[i].emission_energy_multiplier = 0.0
				_socket_mats[i].emission_energy_multiplier = 0.08
				continue

			var drop_start := float(i) * ORB_STAGGER_SEC
			if _heal_seq_t >= drop_start:
				if not _orb_roots[i].visible and _placed_count <= i:
					_placed_count = i + 1
					var tier_s := _active_tiers[i] if i < _active_tiers.size() else "amber_orb"
					_play_orb_place_sfx(i)
					orb_placed.emit(i, tier_s)
				_orb_roots[i].visible = true

				if exit_frac > 0.0:
					# Quick snappy lift & shrink back into Nurse's hands before clearing empty
					_orb_roots[i].position.y = lerpf(_orb_base_y[i], _orb_base_y[i] + 0.14, exit_frac)
					var sc := lerpf(1.0, 0.35, exit_frac)
					_orb_roots[i].scale = Vector3(sc, sc, sc)
					_orb_shell_mats[i].emission_energy_multiplier = lerpf(0.35, 0.0, exit_frac)
					_clasp_mats[i].emission_energy_multiplier = lerpf(1.45, 0.0, exit_frac)
					_socket_mats[i].emission_energy_multiplier = lerpf(0.55, 0.08, exit_frac)
				else:
					var dp := clampf((_heal_seq_t - drop_start) / 0.085, 0.0, 1.0)
					var ease_out := 1.0 - pow(1.0 - dp, 2.0)
					_orb_roots[i].position.y = lerpf(_orb_base_y[i] + 0.12, _orb_base_y[i], ease_out)
					# Subtle pop-bounce settle
					var pop_sc := lerpf(0.72, 1.0, ease_out) + sin(dp * PI) * 0.12
					_orb_roots[i].scale = Vector3(pop_sc, pop_sc, pop_sc)

					if _heal_seq_t >= PULSE_START_SEC:
						_orb_shell_mats[i].emission = glow_col
						_orb_shell_mats[i].emission_energy_multiplier = 0.12 + pulse_wave * 0.30
						_clasp_mats[i].emission = glow_col
						_clasp_mats[i].emission_energy_multiplier = 1.65 + pulse_wave * 0.85
						_socket_mats[i].emission = glow_col
						_socket_mats[i].emission_energy_multiplier = 0.78 + pulse_wave * 0.78
					else:
						_orb_shell_mats[i].emission_energy_multiplier = 0.08
						_clasp_mats[i].emission = CLASP_GLOW_COLOR
						_clasp_mats[i].emission_energy_multiplier = 1.45
						_socket_mats[i].emission = Color(0.96, 0.68, 0.24)
						_socket_mats[i].emission_energy_multiplier = 0.48

		_apply_vital_monitor_pulse(pulse_wave * (1.0 - exit_frac))
		if is_instance_valid(_heal_light):
			_heal_light.light_color = Color(1.0, 0.84, 0.56).lerp(glow_col, clampf(0.45 + pulse_wave * 0.55, 0.0, 1.0))
			_heal_light.light_energy = (0.75 + pulse_wave * 1.15) * (1.0 - exit_frac * 0.65)

		if _heal_seq_t >= HEAL_SEQ_DURATION:
			clear_tray()
			heal_sequence_finished.emit()
	else:
		# Empty idle sockets: guarantee ALL Capture Orbs stay strictly hidden until an active heal!
		for i in range(_orb_roots.size()):
			if _orb_roots[i].visible:
				_orb_roots[i].visible = false
		var standby := 0.5 + 0.5 * sin(_idle_t * 1.8)
		for i in range(_socket_mats.size()):
			_socket_mats[i].emission = Color(0.96, 0.68, 0.24)
			_socket_mats[i].emission_energy_multiplier = 0.08 + standby * 0.04
		if is_instance_valid(_heal_light):
			_heal_light.light_color = Color(1.0, 0.84, 0.56)
			_heal_light.light_energy = 0.34
