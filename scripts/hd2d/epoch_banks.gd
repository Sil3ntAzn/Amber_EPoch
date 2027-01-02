extends RefCounted
## Small relief follows actual shore and trail edges. All geometry is decorative.
## Local randomness keeps scene loads independent of encounter rolls.
const SIDES := [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]
var rng := RandomNumberGenerator.new()
var grass := SurfaceTool.new()
var stone := SurfaceTool.new()
var has_grass := false
var has_stone := false

func draw(stage: Node3D, zone: OverworldZone2D, roads: Dictionary, deck: Dictionary, habitat: String) -> void:
	if zone.ground_layer == null:
		return
	rng.seed = zone.zone_id.hash()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var water := {}
	for at in zone.ground_layer.get_used_cells():
		if zone.ground_layer.get_cell_atlas_coords(at) == OverworldZone2D.ATLAS_TILE_WATER:
			water[at] = true
	var leaf := Color("#75a337")
	var shale := Color("#71675a")
	var density := 1.0
	match habitat:
		"marsh":
			leaf = Color("#639e68")
			shale = Color("#555453")
		"ochre":
			leaf = Color("#cc9947")
			shale = Color("#aa6f41")
		"volcanic":
			shale = Color("#54404a")
			density = 0.0
		"snow":
			shale = Color("#b2c3d0")
			leaf = Color("#95b6ae")
			density = 0.22
		"basalt":
			shale = Color("#5c6475")
			leaf = Color("#62906f")
			density = 0.28
	for wet in [true, false]:
		var cells := water if wet else roads
		for at: Vector2i in cells:
			if deck.has(at) or (wet and roads.has(at)):
				continue
			for step: Vector2i in SIDES:
				var next := at + step
				if water.has(next) or roads.has(next) or deck.has(next):
					continue
				var dir := Vector3(step.x, 0, step.y)
				var along := Vector3(dir.z, 0, -dir.x)
				var mid := Vector3(at.x + 0.5, 0, at.y + 0.5) + dir * 0.5
				if wet:
					# Banks are built up around a low, dark shelf of water-worn stone.
					var n := rng.randi_range(3, 6)
					for j in n:
						var root := mid + along * ((j + 0.5) / n - 0.5) + dir * rng.randf_range(-0.07, 0.13)
						var radius := rng.randf_range(0.105, 0.252)
						_cobble(root, radius, shale, leaf, density)
						if rng.randf() < 0.35:
							_cobble(root - dir * radius, radius * 0.58, shale, leaf, 0.0)
				elif rng.randf() < 0.34:
					continue
				if rng.randf() > density:
					continue
				var tufts := 10 if wet else rng.randi_range(4, 8)
				var hue := leaf.lerp(Color("#bed35e"), 0.27 * rng.randf())
				for j in tufts:
					var root := mid + along * rng.randf_range(-0.58, 0.58) + dir * rng.randf_range(0.03, 0.36)
					_tuft(root, hue, rng.randf_range(0.15, 0.36) if wet else rng.randf_range(0.095, 0.21))
	if has_grass:
		_emit(stage, grass, "WildSedges", preload("res://shaders/riverside.gdshader"))
	if has_stone:
		_emit(stage, stone, "ShaleBanks", preload("res://shaders/epoch_shale.gdshader"))

# The same fractured stone along freeform coasts. Sample the signed shore
# field in metres rather than laying a row of boulders on a grid.
func tideline(stage: Node3D, field: Image, id: String, biome: String) -> void:
	rng.seed = id.hash() + 561
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pale := biome in ["lagoon","snow","deep"]
	var rock := Color("aa987c") if pale else Color("76634d")
	for i in 11500:
		var p := Vector2(rng.randf_range(-13,13),rng.randf_range(-12,11))
		var ix := Vector2i((p*5.).round())+Vector2i(77,77)
		var d := field.get_pixelv(ix).r*7.-1.04
		if d < -.36 or d > .32:
			continue
		var size := rng.randf_range(.07,.29)*(.98+.38*sin(p.x*2.7+p.y))
		var center := Vector3(p.x,clampf(-.4-d,-.57,-.16),p.y)
		_cobble(center,size,rock,Color("7d9b42"),.08 if pale else .68)
		if i%4 == 0:
			_cobble(center+Vector3(.08,-.11,-.1),size*1.64,rock,Color("586d37"),.47)
	if has_stone:
		_emit(stage, stone, "IntertidalShale", preload("res://shaders/epoch_shale.gdshader"))

func _emit(stage: Node3D, tool: SurfaceTool, label: String, shader: Shader) -> void:
	var patch := MeshInstance3D.new()
	patch.name = label
	var mat := ShaderMaterial.new()
	mat.shader = shader
	patch.mesh = tool.commit()
	patch.material_override = mat
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tool == grass else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	stage.add_child(patch)

func _tuft(root: Vector3, tint: Color, length: float) -> void:
	has_grass = true
	for j in 8:
		var t := rng.randf() * TAU
		var v := Vector3(cos(t), 0, sin(t))
		var stem := root + v * rng.randf_range(0.0, 0.081)
		var w := Vector3(0.014, 0, rng.randf_range(-0.013, 0.013))
		grass.set_color(tint.darkened(rng.randf_range(0.0, 0.21)).srgb_to_linear())
		grass.set_normal(Vector3.UP)
		grass.set_uv(Vector2.ZERO)
		grass.add_vertex(stem - w)
		grass.add_vertex(stem + w)
		grass.set_uv(Vector2.ONE)
		grass.add_vertex(stem + (Vector3.UP * rng.randf_range(0.48, 1.0) + v * 0.45) * length)

func _cobble(p: Vector3, r: float, rock: Color, moss: Color, growth: float) -> void:
	has_stone = true
	var start := rng.randf() * TAU
	var high := r * rng.randf_range(0.44, 1.14)
	var top := p + Vector3(0.12 * r, high, -0.19 * r)
	var tint := rock.darkened(rng.randf_range(0.04, 0.42))
	var lichen := tint.lerp(moss, growth * rng.randf_range(0.0, 0.69))
	var ring := PackedVector3Array()
	for j in 6:
		var t := start + TAU * j / 6.0
		ring.append(Vector3(cos(t), 0.0, sin(t)) * r * rng.randf_range(0.8, 1.13))
	for j in 6:
		var a := p + ring[j]
		var b := p + ring[(j + 1) % 6]
		var c := a.lerp(top, 0.32) + Vector3.UP * high * 0.44
		var d := b.lerp(top, 0.32) + Vector3.UP * high * 0.44
		_face(a, b, c, tint)
		_face(c, b, d, tint)
		_face(c, d, top, lichen)

func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	stone.set_normal((c - a).cross(b - a).normalized())
	stone.set_color(tint.srgb_to_linear())
	stone.add_vertex(a)
	stone.add_vertex(b)
	stone.add_vertex(c)
