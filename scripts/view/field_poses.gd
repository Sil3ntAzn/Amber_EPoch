extends RefCounted
## Original field poses, drawn on an 80 px grid. Both renderers share the
## same costume, hand positions, pedal phase and fixed tyre contact line.
const INK := Color("#171728")
const RUBBER := Color("#353449")
const BOOT := Color("#47455d")
const LIGHT := Color("#ffe7a8")
const BRASS := Color("#bc6032")
const AMBER := Color("#ffb438")
const STEEL := Color("#969baa")
const TEAL := Color("#5cf7eb")
const SKIN := Color("#ffbf90")
const SPOKES := Color("#716e82")
static var cache := {}
var cell: Image
var jacket: Color
var shade: Color
var scarf: Color
var mirror := false

static func sheet(role: String) -> Texture2D:
	if cache.has(role):
		return cache[role]
	var girl := role.begins_with("player_female")
	var walk: Texture2D = preload("res://assets/characters/bw2/player_female_walk.png") if girl else preload("res://assets/characters/bw2/player_male_walk.png")
	var artist := new()
	artist.jacket = Color("#15947f") if girl else Color("#337ade")
	artist.shade = Color("#144b53") if girl else Color("#243e87")
	artist.scarf = AMBER if girl else Color("#e53536")
	var result := artist._pose(walk.get_image(), role.ends_with("_bike"))
	cache[role] = result
	return result

func _pose(walk: Image, bike: bool) -> Texture2D:
	var atlas := Image.create(320,320,false,Image.FORMAT_RGBA8)
	if walk.is_compressed():
		walk.decompress()
	walk.convert(Image.FORMAT_RGBA8)
	for row in 4:
		for frame in 4:
			cell = Image.create(80,80,false,Image.FORMAT_RGBA8)
			mirror = row == 2
			var side := row == 1 or mirror
			var rear := row == 3
			var angle := float(frame) * PI * 0.5
			if side:
				_side(bike,angle)
			else:
				_axial(bike,rear,angle)
			# Use one steady portrait. Walking frames include swinging arms.
			var shift := (-3 if row == 1 else 3) if side and bike else 0
			cell.blend_rect(walk,Rect2i(0,row*80,80,41),Vector2i(shift,0 if bike else 6))
			atlas.blit_rect(cell,Rect2i(0,0,80,80),Vector2i(frame*80,row*80))
	return ImageTexture.create_from_image(atlas)

func _disk(p: Vector2, r: int, color: Color) -> void:
	var x := roundi(p.x)
	var y := roundi(p.y)
	if mirror: x = 79 - x
	for dy in range(-r,r+1):
		var w := floori(sqrt(float(r*r - dy*dy)))
		cell.fill_rect(Rect2i(x-w,y+dy,w*2+1,1),color)

func _line(a: Vector2, b: Vector2, r: int, color: Color) -> void:
	var steps := maxi(1,ceili(a.distance_to(b)))
	for i in range(steps+1):
		_disk(a.lerp(b,float(i)/steps),r,color)

func _tube(a: Vector2,b: Vector2,r: int,color: Color) -> void:
	_line(a,b,r+2,INK)
	_line(a,b,r,color)
	_line(a+Vector2.UP*r,b+Vector2.UP*r,0,LIGHT)

func _wheel(hub: Vector2,phase: float) -> void:
	for i in 6:
		var v := Vector2.from_angle(i*PI/3.0-phase*0.25)
		_line(hub,hub+v*10,0,SPOKES)
		if i == 0 or i == 3: _disk(hub+v*8,1,AMBER)
	for i in 76:
		var v := Vector2.from_angle(TAU*i/76)
		_disk(hub+v*11,2,INK)
	for i in 76:
		var v := Vector2.from_angle(TAU*i/76)
		_disk(hub+v*11,1,RUBBER)
		_disk(hub+v*9,0,STEEL if v.y>0 else LIGHT)
	_disk(hub,3,INK)
	_disk(hub,2,TEAL)

func _leg(hip: Vector2,knee: Vector2,foot: Vector2,near: bool,side: bool) -> void:
	var pants := BOOT if near else RUBBER
	_line(hip,knee,5,INK)
	_line(knee,foot,4,INK)
	_line(hip,knee,3,pants)
	_line(knee,foot,2,pants)
	_disk(knee,2,STEEL if near else BOOT)
	var toe := foot + (Vector2(-5,1) if side else Vector2(0,1))
	_line(foot,toe,4,INK)
	_line(foot,toe,2,BRASS if near else RUBBER)
	_line(foot+Vector2.UP,toe+Vector2.UP,1,LIGHT if near else STEEL)

func _arm(shoulder: Vector2,hand: Vector2,back := false) -> void:
	_line(shoulder,hand,5,INK)
	_line(shoulder,hand,3,shade if back else jacket)
	_disk(hand,4,INK)
	_disk(hand,2,shade if back else SKIN)

func _side(bike: bool,angle: float) -> void:
	var hip := Vector2(45,53) if bike else Vector2(42,59)
	var crank := Vector2(40,64)
	var pedal := Vector2.from_angle(-angle)*6
	if bike:
		_wheel(Vector2(16,64),angle)
		_wheel(Vector2(64,64),angle)
		_leg(hip,Vector2(33,55),crank-pedal,false,true)
		_tube(Vector2(64,64),hip,1,STEEL)
		_tube(Vector2(64,64),crank,1,STEEL)
		_tube(hip,crank,1,AMBER)
		_tube(Vector2(25,50),crank,2,AMBER)
		_tube(Vector2(16,64),Vector2(27,45),1,STEEL)
		_tube(Vector2(22,45),Vector2(29,45),1,RUBBER)
		_line(Vector2(41,55),Vector2(51,55),3,INK)
		_disk(crank,5,INK)
		_disk(crank,3,TEAL)
	else:
		_leg(hip,Vector2(27,60),Vector2(29,71),false,true)
	var neck := Vector2(37,39) if bike else Vector2(41,44)
	_line(hip,neck,10,INK)
	_line(hip,neck,8,shade)
	_line(hip-Vector2(3,0),neck,5,jacket)
	_line(neck+Vector2(6,1),hip+Vector2(9,-4),4,INK)
	_line(neck+Vector2(6,1),hip+Vector2(9,-4),2,BRASS)
	_line(neck-Vector2(5,0),neck+Vector2(8,0),3,scarf)
	if bike:
		_leg(hip,Vector2(32+pedal.x*0.45,54+pedal.y*0.65),crank+pedal,true,true)
		_arm(Vector2(42,42),Vector2(25,45))
	else:
		_leg(hip,Vector2(31,61),Vector2(33,73),true,true)
		_arm(Vector2(43,48),Vector2(33,56))

func _axial(bike: bool,rear: bool,angle: float) -> void:
	var drop := 0 if bike else 6
	if bike:
		_tube(Vector2(40,51),Vector2(40,72),3,BRASS)
		_tube(Vector2(24,68),Vector2(56,68),1,STEEL)
	for sign_x in [-1,1]:
		var s := float(sign_x)
		var lift := sin(angle)*s*6 if bike else 0.0
		_leg(Vector2(40+s*6,51+drop),Vector2(40+s*11,56+drop+lift*0.65),Vector2(40+s*12,65+drop+lift),not rear,false)
	_line(Vector2(34,45+drop),Vector2(46,45+drop),10,INK)
	_line(Vector2(34,45+drop),Vector2(46,45+drop),8,jacket)
	_line(Vector2(31,51+drop),Vector2(49,51+drop),2,shade)
	_line(Vector2(33,40+drop),Vector2(47,40+drop),3,scarf)
	if rear:
		_line(Vector2(36,46+drop),Vector2(44,46+drop),6,INK)
		_line(Vector2(36,46+drop),Vector2(44,46+drop),4,BRASS)
		_disk(Vector2(40,46+drop),2,AMBER)
	else:
		_line(Vector2(40,44+drop),Vector2(40,51+drop),1,LIGHT)
	if bike:
		_tube(Vector2(40,57),Vector2(40,73),3,RUBBER)
		for i in 4:
			_line(Vector2(38,57+4*i+cos(angle)*1.5),Vector2(42,57+4*i+cos(angle)*1.5),0,STEEL)
		_tube(Vector2(40,47),Vector2(40,58),2,AMBER)
		if not rear: _tube(Vector2(19,47),Vector2(61,47),1,STEEL)
		_disk(Vector2(40,55),5,INK)
		_disk(Vector2(40,55),3,Color("#ff4940") if rear else TEAL)
		_disk(Vector2(39,54),1,LIGHT)
	for sign_x in [-1,1]:
		var s := float(sign_x)
		_arm(Vector2(40+s*12,43+drop),Vector2(40+s*17,47) if bike else Vector2(40+s*10,57),rear)
