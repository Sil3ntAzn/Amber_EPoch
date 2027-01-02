extends RefCounted
## Dress the shell only. Furniture, rugs, puzzle floors, lifts and door triggers
## stay with their authored plans. The fitted corners occupy the back skirting.
const Env = preload("res://scripts/hd2d/hd2d_environment.gd")
const FLOOR = preload("res://shaders/epoch_joinery.gdshader")
const FACADE = preload("res://shaders/epoch_facade.gdshader")

static func cladding(source: Material) -> Material:
	if not source is StandardMaterial3D:
		return source
	var mat := source as StandardMaterial3D
	if mat.albedo_texture == null or mat.emission_enabled or not mat.uv1_triplanar:
		return source
	var path := mat.albedo_texture.resource_path.get_file()
	var roof := "shingles" in path or "thatch_roof" in path
	if not roof and not ("stucco" in path or "carved_masonry" in path or "hut_wall" in path or "temple_wall" in path):
		return source
	var skin := ShaderMaterial.new()
	skin.shader = FACADE
	skin.set_shader_parameter("original", mat.albedo_texture)
	skin.set_shader_parameter("paint", mat.albedo_color)
	skin.set_shader_parameter("metal", mat.metallic)
	skin.set_shader_parameter("tiling", mat.uv1_scale * 0.66)
	skin.set_shader_parameter("shingles", roof)
	return skin

static func install(stage: Node3D, kind: String, address: String) -> ShaderMaterial:
	var floor_mat: ShaderMaterial
	var key := kind + "/" + address
	var motif := float(key.hash() % 1009) / 1009.0
	var accent := Color("#217068") if motif < 0.32 else (Color("#813925") if motif < 0.66 else Color("#32465c"))
	var local := address.get_slice("_", 0)
	var style := "oak"
	if local in ["amberlink", "sparkcrag", "fusion", "splice", "stormcrest"] or kind == "valencius_lab":
		style = "relay"
		accent = Color("#236786")
	elif local in ["bellwick", "tideglass", "bogstilt", "cycad"]:
		style = "keel"
		accent = Color("#397877")
	elif local in ["ashcradle", "ochrebasin", "rimwatch"]:
		style = "kiln"
		accent = Color("#913c29")
	elif local in ["drakeperch", "citadel", "worldhearth", "frosthearth"]:
		style = "vault"
		accent = Color("#514472")
	var back := 0.0
	var half := 0.0
	var height := 0.0
	var window := INF
	var panels: Array[MeshInstance3D] = []
	for child in stage.get_children():
		if not child is MeshInstance3D:
			continue
		var part := child as MeshInstance3D
		if not part.material_override is StandardMaterial3D:
			continue
		var mat := part.material_override as StandardMaterial3D
		if part.mesh is QuadMesh and part.position.z < -1.8 and part.position.y > 1.35:
			if mat.albedo_texture and "window" in mat.albedo_texture.resource_path and absf(window) > absf(part.position.x):
				window = part.position.x
		if not part.mesh is BoxMesh or mat.emission_enabled or mat.albedo_texture == null:
			continue
		var size := (part.mesh as BoxMesh).size
		var top := part.position.y + size.y * 0.5
		if minf(size.x, size.z) > 4.8 and absf(top) < 0.012 and part.position.length() < 0.4:
			panels.append(part)
		elif size.y > 2.15 and maxf(size.x, size.z) > 4.7 and minf(size.x, size.z) < 0.42:
			if size.z < 0.42 and part.position.z < -2.0:
				height = top
				back = -part.position.z - size.z * 0.5
			if size.x < 0.42:
				half = maxf(half, absf(part.position.x) - size.x * 0.5)
			panels.append(part)
	for part in panels:
		var old := part.material_override as StandardMaterial3D
		var size := (part.mesh as BoxMesh).size
		var wall := size.y > 2.15
		var span := Vector2(maxf(size.x, size.z), size.y) if wall else Vector2(size.x, size.z)
		var face := ShaderMaterial.new()
		face.shader = FLOOR
		face.set_shader_parameter("original", old.albedo_texture)
		face.set_shader_parameter("paint", old.albedo_color)
		face.set_shader_parameter("tiles", Vector2(old.uv1_scale.x, old.uv1_scale.y) / span)
		face.set_shader_parameter("span", span * 0.5)
		face.set_shader_parameter("motif", motif)
		face.set_shader_parameter("workshop", ["oak","relay","keel","kiln","vault"].find(style))
		face.set_shader_parameter("accent", accent)
		face.set_shader_parameter("wall", wall)
		if not wall:
			floor_mat = face
			face.set_shader_parameter("oak", "oak_floor" in old.albedo_texture.resource_path)
			if kind == "residence_workshop":
				window = 0.12
			if is_finite(window):
				face.set_shader_parameter("window", window)
				face.set_shader_parameter("has_window", true)
		part.material_override = face
	if half > 2.8 and back > 2.0 and height > 2.5 and floor_mat:
		_bays(stage, half, back, height, accent, motif, style)
	return floor_mat

static func _bays(stage: Node3D, half: float, back: float, height: float, accent: Color, motif: float, style: String) -> void:
	var frame := Env.make_interior_wood_mat(Color("#513326"))
	var face := Env.make_interior_wood_mat(accent.lightened(0.16))
	var metal := Env.make_interior_wood_mat(Color("#d4a660"))
	var reach := lerpf(0.42, 0.71, motif)
	var rib := frame
	var glint := metal
	if style == "relay":
		rib = Env.make_pixel_mat("res://assets/tiles/bw2/lab_obsidian_deck.png", Color("#6489a6"))
		glint = Env.make_emissive_mat(Color("#71e4ef"), 0.68)
	elif style == "kiln":
		rib = Env.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color("#503f43"))
	elif style == "vault":
		rib = Env.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#93909c"))
	elif style == "keel":
		rib = Env.make_interior_wood_mat(Color("#805134"))
	for side: int in [-1, 1]:
		var bay := Node3D.new()
		bay.name = "WestReveal" if side < 0 else "EastReveal"
		bay.position = Vector3(side * (half - reach * 0.5), 0.0, -back + reach * 0.5)
		bay.rotation.y = -side * PI * 0.25
		stage.add_child(bay)
		var width := reach * sqrt(2.0)
		Env.add_box(bay, Vector3(width, height, 0.09), Vector3(0, height * 0.5, 0), frame)
		Env.add_box(bay, Vector3(width - 0.14, height - 0.37, 0.05), Vector3(0, height * 0.5, 0.053), face)
		for y: float in [0.17, 0.9, height - 0.17]:
			Env.add_box(bay, Vector3(width + 0.06, 0.063, 0.18), Vector3(0, y, 0.034), glint, false)
		for sign_x: int in [-1, 1]:
			Env.add_box(bay, Vector3(0.069, height, 0.19), Vector3((width * 0.5 - 0.046) * sign_x, height * 0.5, 0.03), rib)
			Env.add_box(bay, Vector3(0.038, 0.58, 0.055), Vector3(sign_x * 0.105, height - 0.52, 0.09), metal, false, Vector3(0, 0, -sign_x * 21))

		# Rib profiles extend inward from the rear posts, above the furnishings.
		var count := 5 if style == "keel" else (4 if style == "vault" else 2)
		var length := minf(half * 0.38, 1.98) if style != "kiln" else 0.83
		var origin := Vector3(side * (half - reach), height - 0.75, -back + 0.062)
		for j in count:
			var t := float(j + 1) / count
			var arc := sin(t * PI * 0.50) if style != "vault" else t * t
			var end := Vector3(side * (half - reach - length * t), height - 0.75 + arc * 0.64, origin.z)
			var mid := (end + origin) * 0.5
			var angle := rad_to_deg(atan2(end.y - origin.y, end.x - origin.x))
			var beam := Vector3(end.distance_to(origin) + 0.028, 0.12, 0.18)
			Env.add_box(stage, beam, mid, rib, false, Vector3(0, 0, angle))
			if style in ["relay", "vault", "keel"]:
				Env.add_box(stage, Vector3(beam.x, 0.021, 0.034), mid + Vector3.BACK * 0.092, glint, false, Vector3(0, 0, angle))
			origin = end


static func trial(stage: Node3D, trial_id: String) -> void:
	# Only static island tops. Lifts, plates, conduits and puzzle hints keep
	# their game-controlled materials and animation targets.
	var id := int(trial_id.get_slice("_", 1))
	var climate := float({2:3, 3:4, 5:0, 6:1, 7:2, 8:3}.get(id, 0))
	var color := Color("#59ccec") if id in [2, 5, 6] else Color("#e3934f")
	for child in stage.get_children():
		if not child is MeshInstance3D:
			continue
		var slab := child as MeshInstance3D
		if not slab.mesh is BoxMesh or not slab.material_override is StandardMaterial3D:
			continue
		var size := (slab.mesh as BoxMesh).size
		var old := slab.material_override as StandardMaterial3D
		if old.emission_enabled or minf(size.x, size.z) < 2.65 or absf(slab.position.y + size.y * 0.5) > 0.001:
			continue
		var mat := ShaderMaterial.new()
		if id == 4:
			mat.shader = preload("res://shaders/epoch_boardwalk.gdshader")
			mat.set_shader_parameter("timber", Color("#a07549"))
		else:
			mat.shader = preload("res://shaders/epoch_outcrop.gdshader")
			mat.set_shader_parameter("mineral", old.albedo_color.darkened(0.14))
			mat.set_shader_parameter("veins", color)
			mat.set_shader_parameter("district", climate)
			mat.set_shader_parameter("seed", id * 0.31)
			mat.set_shader_parameter("glow", 0.045)
		slab.material_override = mat
