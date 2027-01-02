extends RefCounted
## Rasterize a pose at the game's native pixel grid. Paths interpolate x, y
## and thickness. A stroke can be a limb, a segment of a shell or a taper.
const INK := Color("171329")
const COLORS := {
	"ember":"4b1830 962333 e54620 ff9226 ffe877 fff9ca",
	"tide":"152354 174c89 157fbb 24c3dc 86f3ec f4ffff",
	"moss":"153037 195243 46843e 85bf40 d5ec72 fff4bb",
	"bloom":"591d47 a13061 db4172 ff8d9e ffd0af fffadf",
	"brass":"462036 88432b c17031 f7ab37 ffdd75 fff3c8",
	"iron":"22203d 343758 545e83 8599b3 c0d5d9 fff9df",
	"ice":"1a2867 3a5ba0 6e9fe0 a3eaf8 ccffff ffffff",
	"shade":"251a3e 39205c 653795 9451c2 c895e7 f9e3ff",
	"ghost":"142346 194064 1b7d93 24c8b4 88f8c1 e9ffd9",
	"bone":"412336 80524a ad7f63 d3ad86 ffe1af fff8d8",
	"bolt":"331b4e 732a89 c65881 f6af2f ffff68 fffff2",
	"pitch":"121223 221d33 382c43 65496a 936883 e6beb3",
}
const MATERIAL := {
	"fire":"ember", "wyrm":"tide", "wave":"tide", "root":"moss", "tree":"moss",
	"fox":"bone", "bloom":"bloom", "ice":"ice", "moon":"ice", "shade":"ghost",
	"gear":"brass", "claw":"iron", "blade":"iron", "stone":"bone", "storm":"bolt",
	"sun":"brass", "void":"shade", "swarm":"pitch", "coil":"shade", "mantle":"ember",
	"pack":"pitch", "star":"shade", "sail":"tide", "quake":"brass", "maw":"bone"
}
static var _paints := {}
var dst: Image
var donor: Image
var main: Array
var trim: Array
var pose: String
var detail: String
var seed_id: int
var flip: bool
var front := Vector2i.ZERO
var hip := Vector2i.ZERO
var center := Vector2i.ZERO
var span := Vector2i.ZERO
var foot := Vector2i.ZERO
var left := 0

static func colors(key: String) -> Array:
	if not _paints.has(key):
		var values := [INK]
		for s in str(COLORS.get(key, COLORS.brass)).split(" "):
			values.append(Color(s))
		_paints[key] = values
	return _paints[key]

# Only remove unattached pinpricks. Detached flames, tails, eyes and
# floating parts are intentional, so never keep just the biggest island.
static func clean(image: Image, ink_edges: bool = false) -> Image:
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()
	var h := image.get_height()
	var result := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var px := image.get_pixel(x, y)
			if px.a8 < 128:
				continue
			var n := 0
			var side := 0
			for j in range(maxi(0,y-1),mini(y+2,h)):
				for i in range(maxi(0,x-1),mini(x+2,w)):
					if image.get_pixel(i,j).a8 >= 128:
						n += 1
						if i == x or j == y:
							side += 1
			if n < 2:
				continue
			px.a = 1.0
			if ink_edges and side < 5:
				# Preserve bright interior eyes and highlights. Give continuous
				# contours a stronger ink value than diagonal tips and sparks.
				var edge := .46 if n >= 4 else .23
				px = px.lerp(INK,edge*smoothstep(.27,.83,px.v))
			result.set_pixel(x,y,px)
	return result

func _dot(x: int, y: int, r: float, c: Color) -> void:
	var k := roundi(r)
	for j in range(maxi(1,y-k), mini(95,y+k+1)):
		var reach := floori(sqrt(maxf(0.0, (r+0.22)*(r+0.22)-(y-j)*(y-j))))
		for i in range(maxi(1,x-reach), mini(x+reach+1,95)):
			dst.set_pixel(i,j,c)

func _chain(path: Array) -> Array[Vector3]:
	var control: Array[Vector3] = []
	for i in range(0, path.size(), 3):
		control.append(Vector3(path[i],path[i+1],path[i+2]))
	var out: Array[Vector3] = []
	for i in control.size()-1:
		var length := maxi(2,ceili(control[i].distance_to(control[i+1])*1.25))
		for j in length:
			out.append(control[i].cubic_interpolate(control[i+1],control[maxi(0,i-1)],control[mini(i+2,control.size()-1)],float(j)/length))
	out.append(control.back())
	return out

func _sweep(points: Array[Vector3], col: Color, scale: float, shift: float, delta: float = 0.0) -> void:
	for pt in points:
		var radius := maxf(0.0,pt.z*scale+delta)
		_dot(roundi(pt.x),roundi(pt.y+pt.z*shift),radius,col)

func limb(path: Array, pal: Array, band: bool = false) -> void:
	var pts := _chain(path)
	_sweep(pts, INK, 1.0, 0.0, 1)
	_sweep(pts, pal[1], 1.0, 0)
	_sweep(pts, pal[2], 0.84, -0.12)
	_sweep(pts, pal[3], 0.64, -0.26)
	_sweep(pts, pal[4], 0.39, -0.43)
	_sweep(pts, pal[5], 0.105, -0.61)
	if band:
		for i in range(4,pts.size()-2,7):
			var p := pts[i]
			if p.z < 2.0: continue
			var normal := Vector2(pts[i+1].y-pts[i-1].y,pts[i-1].x-pts[i+1].x).normalized()
			if normal.y < 0: normal = -normal
			for j in range(-int(p.z*0.5),int(p.z*0.86)):
				var d := normal*j + normal.orthogonal()*absf(j)*0.42
				_dot(roundi(p.x+d.x),roundi(p.y+d.y),0,pal[1])
				_dot(roundi(p.x+d.x)+1,roundi(p.y+d.y),0,pal[4])

func facet(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var box := Rect2i(Rect2(a,Vector2.ZERO).expand(b).expand(c).grow(1)).intersection(Rect2i(1,1,94,94))
	var v := b-a
	var w := c-a
	var cross := v.cross(w)
	if absf(cross)<0.001: return
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x,box.end.x):
			var p := Vector2(x,y)-a
			var u := p.cross(w)/cross
			var t := v.cross(p)/cross
			if u >= 0 and t >= 0 and u+t <= 1.001:
				dst.set_pixel(x,y,color)

func ray(a: Vector2,b: Vector2,c: Color) -> void:
	var n := maxi(1,ceili(a.distance_to(b)))
	for i in n+1:
		var p := a.lerp(b,float(i)/n)
		_dot(roundi(p.x),roundi(p.y),0,c)

func blade(x: int,y: int,dx: int,dy: int,width: float,pal: Array,curve := 0.0) -> void:
	var a := Vector2(x,y)
	var d := Vector2(dx,dy)
	var b := a+d
	var normal := d.normalized().orthogonal()
	if normal.y>0: normal = -normal
	var m := a+d*0.42 + normal*curve
	var u := m + normal*width
	var l := m - normal*width
	facet(a,u,m,pal[4])
	facet(m,u,b,pal[5])
	facet(a,m,l,pal[1])
	facet(m,l,b,pal[2])
	ray(a,u,INK)
	ray(u,b,INK)
	ray(b,l,INK)
	ray(l,a,INK)
	ray(a,m,pal[3])
	ray(m,b,pal[6])

func disk(x: int,y: int,r: int,pal: Array) -> void:
	_dot(x,y,r+1,INK)
	_dot(x,y,r,pal[1])
	_dot(x,y-1,maxi(1,r-1),pal[3])
	_dot(x-roundi(r*0.18),y-roundi(r*0.30),r*0.55,pal[4])
	_dot(x-roundi(r*0.25),y-roundi(r*0.45),r*0.18,pal[6])

func star(x: int,y: int,r: int,pal: Array) -> void:
	ray(Vector2(x,y-r),Vector2(x,y+r),pal[4])
	ray(Vector2(x-r+1,y),Vector2(x+r-1,y),pal[4])
	_dot(x,y,maxi(0,r-3),pal[6])

func blossom(x: int,y: int,r: int) -> void:
	var p := colors("bloom")
	for i in 5:
		var a := TAU*i/5.0
		disk(x+roundi(sin(a)*r),y-roundi(cos(a)*r),maxi(2,roundi(r*0.7)),p)
	disk(x,y,maxi(1,r/2),colors("brass"))

func fire(x: int,y: int,height: int,lean: int,p: Array) -> void:
	for i: int in [1,-1,0]:
		var h := height if i == 0 else roundi(height*0.66)
		var tip := x+lean+i*int(height/3.5)
		var ox := x+i*int(height/6.0)
		var pts := _chain([ox,y,h*0.20,ox+lean/4,y-h*0.36,h*0.19,tip-3,y-h*0.68,h*0.10,tip,y-h,0])
		_sweep(pts,p[1],1,0,0.7)
		_sweep(pts,p[3],1,0)
		_sweep(pts,p[4],0.72,0.05)
		_sweep(pts,p[5],0.34,0.12)
	_dot(x,y-3,2,p[6])

func gear(x: int,y: int,r: int,accent: Array) -> void:
	var p := colors("iron")
	for i in 10:
		var a := TAU*i/10
		var u := x+roundi(r*cos(a))
		var v := y+roundi(r*sin(a))
		_dot(u,v,3,INK)
		_dot(u,v,2,p[3])
		_dot(u,v-1,1,p[5])
	disk(x,y,r-1,p)
	_dot(x,y,r-3,INK)
	_dot(x,y,r-4,p[2])
	for i in 6:
		var a := TAU*i/6
		_dot(x+roundi((r-5)*cos(a)),y+roundi((r-5)*sin(a)),1,accent[5])
	disk(x,y,maxi(2,r/3),accent)

func arc(x: int,y: int,r: int,p: Array,phase: float,start: float,stop: float) -> void:
	var previous: Vector2
	for i in 65:
		var a := lerpf(start,stop,i/64.0)
		var spot := Vector2(x,y)+Vector2(cos(a)*r,sin(a)*r*0.39).rotated(phase)
		if i > 0:
			ray(previous,spot+Vector2.DOWN,p[1])
			ray(previous,spot,p[4])
		if i%16==8: star(roundi(spot.x),roundi(spot.y),3,p)
		previous = spot

# Each construction is drawn from back to front. The donor keeps its face
# and markings. Anchor the new anatomy to the actual trunk, never the canvas.
func render(img: Image, recipe: Array, id: String, reverse: bool, accents: Array = []) -> Image:
	pose = recipe[0]
	detail = recipe[1]
	seed_id = absi(id.hash())
	main = colors(MATERIAL[pose])
	trim = colors(detail).duplicate()
	if accents.size() >= 3:
		for i in range(2,5):
			trim[i] = trim[i].lerp(accents[i-2],0.65)
			trim[i].a = 1.0
	flip = reverse
	dst = Image.create(96,96,false,Image.FORMAT_RGBA8)
	img = clean(img)
	var bounds := img.get_used_rect()
	if not bounds.has_area(): return img
	donor = img.get_region(bounds)
	if flip: donor.flip_x()
	var replace := pose in ["wyrm","wave","root","coil","shade","gear","bloom","void","sail"]
	var biggest := 63 + seed_id%9
	if pose in ["pack","swarm"]: biggest = 54
	var scale := float(biggest)/maxi(bounds.size.x,bounds.size.y)
	span = Vector2i(maxi(6,roundi(bounds.size.x*scale)),maxi(6,roundi(bounds.size.y*scale)))
	donor.resize(span.x,span.y,Image.INTERPOLATE_NEAREST)
	var offset := -6 if pose in ["fire","fox","wave","mantle","sail","wyrm"] else 0
	left = 48+offset-span.x/2
	var top := maxi(7,(52 if replace else 56)-span.y/2)
	var cut := int(span.y*(0.71+0.035*(seed_id%4))) if replace else span.y
	# On thin or crescent bodies the midline can be transparent.
	var joint := mini(cut-1,roundi(span.y*0.63))
	var lo := span.x
	var hi := 0
	for y in range(maxi(0,joint-3),joint+1):
		for x in span.x:
			if donor.get_pixel(x,y).a > 0.5:
				lo=mini(lo,x)
				hi=maxi(hi,x)
	center=Vector2i(left+(lo+hi)/2,top+joint)
	front=Vector2i(left+mini(lo,span.x/2),top+joint)
	hip=Vector2i(left+maxi(hi,span.x/2)-4,top+joint)
	foot=Vector2i(center.x,top+cut-1)
	# Match the native contrast of the donor and keep markings legible.
	main = main.duplicate()
	for i in range(1,6):
		main[i] = main[i].lerp(trim[i],0.24)
		if i < 5: main[i] = main[i].lerp(main[1],0.15)
	_back()
	dst.blit_rect_mask(donor,donor,Rect2i(0,0,span.x,cut),Vector2i(left,top))
	_fore()
	if flip: dst.flip_x()
	return clean(dst,true)

func _back() -> void:
	var x:=hip.x
	var y:=hip.y
	var h:=seed_id%9
	var c:=center.x
	var f:=front.x
	match pose:
		"wyrm","wave","sail":
			limb([c,y-6,10,c+3,69,11,69,72,8,82,55,5,78-h,38,3],main,true)
			blade(78-h,41,-15,-17,6,trim,4)
			blade(78-h,41,10+h,-26,6,main,-5)
			if pose=="sail":
				for i in 5:blade(46+i*7,59+i*2,2+i*2,-46+i*5,9,trim,5)
		"tree","root","bloom":
			for s: int in [-1,1]:
				limb([c,y,8,48+19*s,42,6,48+32*s,29+h,3,48+37*s,15+h,0],colors("bone"),true)
				for i in 5:
					var u:=48+s*(14+i*5)
					var v:=35-i*4+(i%2)*7+h
					blade(u,v,11*s,-12,5,main if pose!="bloom" else colors("moss"),3)
					if pose=="bloom" or i%3==0: blossom(u,v,3+i%2)
			if pose=="tree":
				for i in 5:blade(30+i*9,39,(i-2)*10,-29-abs(i-2)*2,10,main,5)
		"fire","mantle","storm":
			for i in 3:
				var end:=25+i*17+h
				limb([c,y-9,6,64,48+i*6,6-i,80-i*3,end+9,5-i,91,end-6,0],main,i==1)
				if pose=="fire":fire(77-i*2,end+7,16,6,trim)
				if pose=="storm":blade(75,end+6,12,-18,5,trim)
		"fox":
			for i in 6:
				var a:=i*0.52-1.6
				var u:=51+roundi(35*cos(a))
				var v:=50+roundi(34*sin(a))
				limb([x-6,y,4,57+roundi(17*cos(a)),53+roundi(17*sin(a)),7,u,v,5,u-4,v-10,0],trim if i%2 else main)
				blade(u-1,v+2,-4,-15,4,colors("bone"),3)
		"pack","swarm":
			for s: int in [-1,1]:
				var part:=donor.duplicate() as Image
				if pose=="pack":
					part=part.get_region(Rect2i(0,0,maxi(8,int(span.x*.56)),maxi(8,int(span.y*.52))))
					var rect:=part.get_used_rect()
					if rect.has_area():part=part.get_region(rect)
				var size:=28+h if pose=="pack" else 23+s*3
				part.resize(size,mini(33,maxi(14,roundi(size*float(part.get_height())/part.get_width()))),0)
				if s>0: part.flip_x()
				var u:=48+26*s
				var v:=32+s*4+h
				if pose=="pack":limb([c,62,10,u,53,7,u,v,6],trim,true)
				dst.blit_rect_mask(part,part,Rect2i(Vector2i.ZERO,part.get_size()),Vector2i(u,v)-part.get_size()/2)
		"ice","stone","quake","blade":
			for i in 7:
				var u:=18+i*10
				var ang:=(i-3)*0.41
				var length:=31+((h+i*9)%22)
				blade(u,72-abs(i-3)*5,int(sin(ang)*17),-int(cos(ang)*length),8 if pose!="blade" else 4,main if i%3 else trim,h-4)
		"gear":
			gear(70,42,19,trim)
			limb([25,71,10,65,70,13],colors("iron"))
		"claw","maw","coil":
			for s: int in [-1,1]:
				limb([c,y,7,48+s*22,66,6,48+s*35,48,4,48+s*28,29-h,1],main,true)
				blade(48+s*34,45,-10*s,-21,6,trim,4)
		"shade","void":
			for s: int in [-1,1]:
				limb([c,y,10,48+26*s,66,7,48+36*s,44,4,48+27*s,18+h,0],main)
				fire(48+34*s,46,18,-6*s,trim)
		"star","moon","sun":
			if pose=="star":
				arc(48,50,43,trim,-0.45,PI,TAU)
				arc(48,47,39,main,0.77,0,TAU)
			else:
				limb([13,37,0,28,19,5,56,13,8,76,26,6,86,51,1],main,true)
				if pose=="sun":
					for i in 9:
						var a:=i*PI/8
						blade(48+int(30*cos(a)),51-int(31*sin(a)),int(13*cos(a)),-int(17*sin(a)),5,trim)
				else:star(23,28,7,trim)

func _fore() -> void:
	var x:=clampi(center.x,29,65)
	var y:=foot.y
	var h:=seed_id%7
	var u:=front.x
	var v:=front.y
	match pose:
		"wave","sail","wyrm":
			limb([x,y-2,7,x+8,76,8,36,81,6,18,75,4,16,65,2,23,64,0],main,true)
			if pose=="wave":
				for i in 4:
					limb([24+i*12,80,4,13+i*12,72+i%2*5,3,12+i*12,63,1,16+i*12,61,0],colors("ice"))
			else:
				for i in 3: blade(32+i*9,78,8,10,4,trim)
		"root","bloom","tree":
			for i: int in [-2,-1,1,2]:
				if pose=="tree" and absi(i)==1:continue
				var end:=48+i*17
				limb([x+i*4,y-8,4,x+i*9,74+h,3,end,82+i*2,2,end+i*3,80+i*3,0],colors("bone") if pose!="bloom" else main,true)
				if pose!="tree":blade(end,82,i*4,-11,5,colors("moss"),4)
			if pose=="bloom":
				blossom(x,y-1,6)
				blossom(x+14,y+3,4)
		"coil":
			for i: int in [-2,2,-1,1]:
				var s:=signi(i)
				var m:=47+i*17
				limb([x,y-3,8,x+i*8,73,6,m,85-h,4,m+s*8,68+h,2,m,65,0],main,true)
				for j in 3:disk(m-j*3*s,79-j*2,1,trim)
		"gear":
			gear(26,74,10,main)
			gear(66,71,14,main)
			gear(44,78,7,trim)
			blade(34,68,-25,-8,6,trim)
		"void","shade":
			limb([x,y-4,9,x+14,73,8,43,84,5,19,79,3,15,70,1,24,68,0],main,true)
			for i in 3:
				fire(32+i*13,78+i%2*4,11+h,(i-1)*7,trim)
			if pose=="void":arc(x,72,26,trim,.13,0,TAU)
		"stone","quake","claw","maw":
			for s: int in [-1,1]:
				var m:=48+s*29
				limb([m-s*4,67,3,m,74,5,m+s*6,66,5],main,true)
				if pose in ["claw","maw"]:
					blade(m,71,-s*8,-22,6,trim,4)
					blade(m+6*s,66,2*s,-25,5,main,-6)
				else:
					for j in 3:blade(m+s*j*4,72,j*3-4,-9-j*2,5,trim if j==1 else main)
		"blade","moon":
			var grip:=clampi(u+6,21,34)
			limb([grip+8,v-6,4,grip,v+3,4],main)
			limb([grip+8,v+12,1,grip-5,v-9,2],colors("bone"))
			blade(grip-3,v-5,-grip+6,-30-h,5,main,4)
			blade(grip-10,v+1,19,-10,4,trim,2)
			disk(grip,v,3,trim)
		"fox","mantle","pack","fire","storm","swarm":
			var p:=clampi(u+7,16,43)
			limb([p,v-5,3,p+12,v+1,4,x+9,v-5,2],trim,true)
			disk(p+8,v,3,main)
			if pose=="fire":
				fire(p,mini(82,y),12,6,main)
				fire(x+8,mini(81,y),10,4,trim)
			if pose=="swarm":gear(x+13,v+7,7,trim)
			if pose=="storm":blade(p,v, -p+4,17,5,trim)
		"star":
			arc(48,50,43,trim,-.45,0,PI)
			disk(22,76,5,main)
		"sun","ice":
			for i in range(3):
				blade(21+i*7,80,-11+i*6,-13-i%2*9,5,trim,h-3)
			disk(31,77,4,main)
