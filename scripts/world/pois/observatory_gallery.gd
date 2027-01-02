extends RefCounted
## The west instrument gallery, central orrery and east signal desk share a floor.
## Prop footprints below also drive the walking bounds and inspection prompts.

const FURNITURE := "res://assets/sprites/furniture_hd2d/"
const SKY := "res://assets/tiles/legendary_domains/bg_wishmaker_hill.png"
const SCOPE := Vector2(-7.55, -2.55)
const DESK := Vector2(6.98, -2.65)
const CASE := Vector2(-8.45, 0.45)
const ARCHIVE := Vector2(8.45, 0.45)
const WEST := Vector2(-4.58, 0.91)
const EAST := Vector2(4.58, 0.91)
const STATIONS := {
	"telescope": SCOPE, "console": DESK, "fossil": CASE, "register": ARCHIVE,
	"meteorite": WEST, "breach": EAST, "astrolabe": Vector2(0, -2.35)
}
const NOTES := {
	"telescope": ["WEST TELESCOPE", "TRACKING A FALL", "Salma’s pencil marks follow a streak above the ridge. Three sparks fell behind the dome. Use [Q] to bring up the astrolabe readings."],
	"console": ["SIGNAL DESK", "RORY’S FIELD NOTES", "If the lens turns violet, put the Beast Balls on top of your bag. Five times the grip on an Ultra Beast. Barely any grip on anything else."],
	"fossil": ["THE OLDEST STAR CHART", "AMMONITE FROM CALDERA FLATS", "Each pale stripe in this shell marks a tide. Salma counted them to work out how long a month lasted when the caldera lay under the sea."],
	"register": ["NIGHT REGISTER", "IN THE MARGIN", "‘If the scope shakes at midnight, it’s the last Mover crossing the bridge.’ Underneath, in fresh pencil, ‘It shook at 11. I’m staying.’"]
}
var obstacles: Array[Rect2] = []
var _stage: LandmarkStageBase
var _root: Node3D
var _brass: Material
var _dark: Material
var _glass: Material
var _gold: Material
var _floor: Material
var _sky: MeshInstance3D
var _scope: Node3D


func build(stage: LandmarkStageBase) -> void:
	_stage = stage
	_root = stage.stage_root
	_brass = stage.make_pixel_preset_mat("bronze_riveted_band", Color("#e4b777"), Vector3(3, 1, 1), true)
	_dark = stage.make_pixel_preset_mat("obsidian_chasm_tiles", Color("#91a2bf"), Vector3(2, 1, 1))
	var slate := ShaderMaterial.new()
	slate.shader = preload("res://scripts/world/pois/observatory_slate.gdshader")
	_floor = slate
	_glass = stage.make_px_mat("", Color("#50878e"), Vector3.ONE, 0.1, Color("#63f6ff"), 0.8)
	_gold = stage.make_px_mat("", Color("#e99e36"), Vector3.ONE, 0.2, Color("#ffb444"), 1.45)

	# The curved railing cuts across the distant valley. The panorama moves
	# more slowly than the pillars as the camera follows a walk across the hall.
	_sky = MeshInstance3D.new()
	_sky.name = "CalderaNightSky"
	var quad := QuadMesh.new()
	quad.size = Vector2(45.0, 25.3)
	_sky.mesh = quad
	var sky := StandardMaterial3D.new()
	sky.albedo_texture = load(SKY)
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sky.disable_fog = true
	_sky.material_override = sky
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_sky)
	place_sky()
	var floor_disc := stage.add_cyl(_root, 12.4, 12.5, 0.36, 64, Vector3(0,-0.19,0), _floor)
	floor_disc.scale.z = 0.56
	for radius in [4.78, 5.02, 10.95, 11.06]:
		var ring := MeshInstance3D.new()
		var trim := TorusMesh.new()
		trim.inner_radius = radius - 0.04
		trim.outer_radius = radius + 0.04
		trim.rings = 88
		trim.ring_segments = 6
		ring.mesh = trim
		ring.scale = Vector3(1, 0.22, 0.56 if radius > 10 else 1.0)
		ring.material_override = _brass
		_root.add_child(ring)
	for side in [-1.0, 1.0]:
		_wing(side)
	_build_scope()
	_prop("lab_fossil_vitrine", CASE, 1.98, 0.63)
	_prop("bookshelf_oak_grand", ARCHIVE, 2.22, 0.8)
	_prop("lab_revival_console", DESK, 1.54, 0.87)
	_prop("lab_server_mainframe", DESK + Vector2(1.42, 0.13), 2.25, 0.52)
	_prop("lab_cryo_ammonite", CASE + Vector2(-0.95, 0.4), 1.4, 0.42)
	_prop("study_desk_oak", ARCHIVE + Vector2(-0.8, 0.88), 1.02, 0.63)
	for x in [-6.9, 6.9]:
		_prop("potted_cycad_fern", Vector2(x, 3.12), 1.38, 0.46)
		_stage.add_omni(_root, Vector3(x, 1.7, 2.0), Color("#efae66"), 1.4, 4.2)
	for pos: Vector2 in [WEST, EAST]:
		_block(pos, 0.66, 0.57)
	_block(SCOPE, 0.88, 0.62)
	_block(STATIONS.astrolabe, 1.28, 0.69)


func _block(pos: Vector2, half_x: float, half_z: float) -> void:
	var extent := Vector2(half_x, half_z)
	obstacles.append(Rect2(pos - extent, extent * 2))


func _prop(id: String, pos: Vector2, height: float, radius: float) -> void:
	var point := Vector3(pos.x, 0.03, pos.y)
	_stage.add_pixel_prop_sprite(_root, load(FURNITURE + id + ".png"), point, height)
	_stage._attach_contact_shadow(point, radius).scale.z = 0.55
	_block(pos, radius, 0.5)


func place_sky() -> void:
	var cam := _stage.camera
	_sky.rotation = cam.rotation
	_sky.position = cam.position + cam.basis * Vector3(-cam.position.x * 0.52, 1.9, -32.0)


func _strut(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var beam := _stage.add_box(_root, Vector3(width, width, a.distance_to(b) + 0.02), (a+b)*0.5, mat)
	beam.look_at(b, Vector3.UP)


func _wing(side: float) -> void:
	var prev := Vector3(0, 0, -6.45)
	for i in range(1, 15):
		var angle := float(i) * PI / 24.0
		var pos := Vector3(side * 11.6 * sin(angle), 0, -6.45 * cos(angle))
		_strut(prev + Vector3.UP * 0.18, pos + Vector3.UP * 0.18, 0.39, _dark)
		for level in [0.42, 0.93]:
			_strut(prev + Vector3.UP * level, pos + Vector3.UP * level, 0.085, _brass)
		_stage.add_cyl(_root, 0.05, 0.11, 0.66, 8, pos + Vector3.UP*0.62, _brass)
		if i % 3 == 0:
			# The curved bronze window mullions lean inward as they climb.
			_stage.add_cyl(_root, 0.33, 0.44, 1.08, 8, pos + Vector3.UP*0.54, _dark)
			for y in [0.38, 0.95, 1.6]:
				_stage.add_cyl(_root, 0.34, 0.34, 0.08, 10, pos + Vector3.UP*y, _brass)
			_stage.add_cyl(_root, 0.22, 0.26, 0.54, 8, pos + Vector3.UP*1.29, _gold)
			_stage.add_cyl(_root, 0.08, 0.27, 0.3, 8, pos + Vector3.UP*1.8, _brass)
			_stage.add_omni(_root, pos + Vector3(0, 1.32, 0.31), Color("#ffae58"), 0.85, 4.45)
			var foot := pos * 1.056
			var joint := foot
			for k in range(1, 7):
				var t := float(k) / 6.0
				var tip := foot * cos(t * 1.45) + Vector3.UP * 9.0 * sin(t * 1.45)
				_strut(joint, tip, 0.18, _brass)
				if k == 2 or k == 3:
					var other := Vector3(side*11.6*sin(angle-PI/8.0),0,-6.45*cos(angle-PI/8.0))
					_strut(tip, tip + (other*1.056-foot)*cos(t*1.45), 0.08, _brass)
				joint = tip
		prev = pos


func _build_scope() -> void:
	var base := Vector3(SCOPE.x,0,SCOPE.y)
	for i in range(3):
		var out := Vector3(0.61,0,0).rotated(Vector3.UP, TAU*i/3)
		_strut(base + out, base + Vector3.UP*1.25, 0.12, _brass)
	_stage.add_cyl(_root, 0.23,0.33,0.35,12,base+Vector3.UP*1.24,_dark)
	_scope = Node3D.new()
	_scope.name = "BrassRefractor"
	_scope.position = base + Vector3.UP*1.62
	_scope.rotation_degrees = Vector3(-19,0,58)
	_root.add_child(_scope)
	_stage.add_cyl(_scope, 0.32,0.13,2.6,16,Vector3.ZERO,_brass)
	for i in [-1.26, -0.64, 0.0, 0.91, 1.26]:
		var r := 0.28 + float(i)*0.074
		_stage.add_cyl(_scope,r,r,0.11,16,Vector3.UP*i,_dark)
	_stage.add_cyl(_scope,0.31,0.31,0.025,16,Vector3.UP*1.33,_glass)
	_stage.add_cyl(_scope,0.082,0.09,0.35,12,Vector3.DOWN*1.44,_dark)
