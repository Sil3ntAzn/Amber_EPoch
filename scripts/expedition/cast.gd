extends RefCounted

# Keep the cast consistent on repeat visits, regardless of save or visit order.
# The existing gait supplies poses. Hair, clothes, collar and headwear belong
# to a person, while pairs of service staff retain a shared uniform trim.
const FABRIC=["267064","9c453e","374477","795276","466754","a6693c","1c628f","7c344c","77632d","485466","485284","007583","814b32","552b51","4b5f31","465276"]
const HAIR=["392531","754834","ae6535","493738","473942","ba996a","76503f","384051","6e3432","3a3536","b39280","633d50","735743","4f4744","785342","383337"]
const TRIM=["ffe89b","9feddb","ffa87c","aebdf7","d5e99f","f6cbf4","f8ece2","89d4ff"]
const CAST={"rory":"rival","rival rory":"rival","prof. von valencius":"professor","von valencius":"professor","professor von valencius":"professor","mum":"mom","mom":"mom","master cog":"master_cog"}
static var sheets={}
static var identities={}
static var by_source={}
static var stands={}

static func identity(person:Node,home:String="")->String:
	if not is_instance_valid(person):return home
	var label=""
	var tag=""
	if "trainer_id" in person:
		tag=str(person.trainer_id)
		if tag:return "trainer:"+tag
		label=str(person.get("display_name"))
	elif "npc_id" in person:
		tag=str(person.npc_id)
		label=str(person.npc_name) if "npc_name" in person else ""
	label=label.strip_edges().to_lower()
	if CAST.has(label):return "@"+CAST[label]
	if tag and tag not in ["npc","trainer","villager","town_walker","researcher"]:
		return tag if not label else tag+":"+label
	if home.is_empty():
		var node=person.get_parent()
		while node:
			if "zone_id" in node:
				home=str(node.zone_id)
				break
			node=node.get_parent()
	return home+":"+str(person.name)+":"+label

static func named(who:String,role:String,home:String)->Texture2D:
	var id=who.strip_edges().to_lower()
	if CAST.has(id):return BW2CharacterSprite.load_sheet(BW2CharacterSprite.resolve_sheet_path(CAST[id]))
	var usual={"salvage foreman":"korr","the last director":"vespera","museum clerk":"relic_appraiser","pip":"guild_clerk","diver nell":"yara","pearl":"ranger","pearl • tide keeper":"ranger","champion pearl":"ranger","scout toby":"guild_clerk","aunt dot":"villager_elder_f","nana nellie":"villager_elder_f","nellie":"villager_elder_f","the captain":"nursery_caretaker","the first ranger":"ranger","keeper otis":"villager_botanist","rory":"rival","mason inez":"apricorn_artisan","sky courier patty":"cartographer","kiln hand june":"mart_clerk","june":"mart_clerk","jam maker kit":"botanist","night clerk":"arcade_host","reception":"receptionist"}
	id={"pearl • tide keeper":"pearl","champion pearl":"pearl","june":"kiln hand june","nellie":"nana nellie"}.get(id,id)
	var part=usual.get(id,role)
	var source=BW2CharacterSprite.load_sheet(BW2CharacterSprite.resolve_sheet_path(part))
	return dress(source,"cast:"+id if id else home+":"+role)

static func dress(source:Texture2D,id:String,front_only:=false)->Texture2D:
	if source==null or id.is_empty():return source
	if id.begins_with("@") and CAST.values().has(id.substr(1)):
		return BW2CharacterSprite.load_sheet(BW2CharacterSprite.resolve_sheet_path(id.substr(1)))
	if front_only and stands.has(id):return stands[id]
	if sheets.has(id):
		var cached=sheets[id].get_ref()
		if cached:return cached
	var salt=absi(hash([id,7919]))
	# Broaden the staff used for jobs with many generic actors.
	var original=source
	var file=source.resource_path.get_file()
	if file.begins_with("player_") or file.begins_with("rival_") or file.begins_with("professor_"):
		var spare=["apricorn_artisan","guild_clerk","ranger","dojo_master","villager_botanist","mart_clerk","relic_appraiser","villager_lass"]
		source=BW2CharacterSprite.load_sheet(BW2CharacterSprite.resolve_sheet_path(spare[salt%spare.size()]))
	var options={
		"archetype_ruin_maniac_walk.png":["ruin_maniac","spectator_hiker","paleo_tech_guy","apricorn_artisan"],
		"archetype_trial_guide_walk.png":["trial_guide","spectator_scholar","lab_assistant_f","tea_master"],
		"lab_assistant_m_walk.png":["lab_assistant_m","spectator_scholar","splicer_geek","relic_appraiser"],
		"villager_lass_walk.png":["villager_lass","spectator_lass","lab_assistant_f","scout_female"],
		"ranger_walk.png":["ranger","spectator_cyclist","scout_male","ruin_maniac"],
		"guild_clerk_walk.png":["guild_clerk","relic_appraiser","mart_clerk","arcade_host"],
		"archetype_reef_diver_walk.png":["reef_diver","spectator_hiker","ranger","villager_botanist"],
	}
	if options.has(file) and not id.begins_with("cast:") and not id.begins_with("angler:"):
		source=BW2CharacterSprite.load_sheet(BW2CharacterSprite.resolve_sheet_path(options[file][(salt>>16)%4]))
	if not source:return original
	# Cache the actual pixels. Different resource paths can contain the same sheet.
	var path=source.resource_path if source.resource_path else str(source.get_instance_id())
	if not by_source.has(path):
		var original_pixels=source.get_image()
		if original_pixels==null:return original
		if original_pixels.is_compressed():original_pixels.decompress()
		original_pixels.convert(Image.FORMAT_RGBA8)
		by_source[path]=original_pixels
	var src:Image=by_source[path]
	var w=int(src.get_width()/4)
	var h=int(src.get_height()/4)
	if w<8 or h<8:return original
	var tex:Texture2D
	for retry in 12:
		var bits=absi(hash([salt,retry]))
		var coat=Color(FABRIC[(salt+retry)%FABRIC.size()])
		var hair=Color(HAIR[(bits>>8)%HAIR.size()])
		var trim=Color(TRIM[(bits>>14)%TRIM.size()])
		var variation=Color.from_hsv(float((bits>>3)%359)/360.,.61,.86)
		coat=coat.lerp(variation,.32)
		var cloth=src.get_region(Rect2i(0,0,src.get_width(),h)) if front_only else src.duplicate() as Image
		var palette={}
		for y in cloth.get_height():
			var v=float(y%h)/h
			var region=0 if v<.34 else (1 if v<.565 else (2 if v<.82 else 3))
			for x in src.get_width():
				var c=src.get_pixel(x,y)
				if c.a<.48 or c.v<.20:continue
				var u=float(x%w)/w
				var face=region==1 and u>.32 and u<.68 and y<3*h
				if face or (region==2 and c.r>c.g and c.g>c.b and c.v>.72 and u<.35):continue
				var key=c.to_rgba32()+region*4294967296
				if not palette.has(key):
					var tone=hair if region<2 else (coat if region==2 else coat.darkened(.27))
					var tint=Color.from_hsv(tone.h,clampf(tone.s+.13-.29*c.v,0,1),clampf(c.v*(.55+.73*tone.v),.12,1.))
					if c.s<.15 and c.v>.92 and region>=2:tint=c.lerp(trim,.14)
					palette[key]=Color(c.lerp(tint,.86),c.a)
				cloth.set_pixel(x,y,palette[key])
		# Accessories follow each cel's head and shoulders. No changes to the
		# source sprite, collision box or walk timing.
		for row in (1 if front_only else 4):
			for col in 4:
				var face_left=-1 if row==1 else (1 if row==2 else 0)
				var side=1 if salt%2 else -1
				var unit=maxi(1,roundi(w/40.))
				var lean=0 if col%2==0 else -1
				var crest=int((salt>>4)%6)
				var chin=int(.599*h)+lean
				var pin_x=int(.5*w)+side*int(.089*w)+face_left*unit*2
				for yy in range(-2*unit,3*unit):
					for xx in range(-2*unit,2*unit+1):
						if abs(xx)+abs(yy)>2*unit:continue
						var at=Vector2i(col*w+pin_x+xx,row*h+chin+yy)
						if cloth.get_pixelv(at).a<.6:continue
						cloth.set_pixelv(at,Color("302638") if abs(xx)+abs(yy)>unit else (Color.WHITE if yy<0 else trim))
				for j in range(int(w*.36),int(w*.64)):
					var t=float(j)/w
					var k=chin+int(h*(.041 if crest in [0,1] else .102))
					if crest in [2,3]:k=chin+int((t-.36)*h*.43)
					if crest==4:k=chin+int(absf(t-.5)*h*.46)
					for yy in unit:
						var at=Vector2i(col*w+j,row*h+k+yy)
						if cloth.get_pixelv(at).a>.7:cloth.set_pixelv(at,trim.darkened(.26 if row!=0 else .1))
				sew(cloth,col,row,w,h,salt,trim,coat)
		var stamp=hash(cloth.get_region(Rect2i(0,0,w,h)).get_data())
		if identities.has(stamp) and identities[stamp]!=id:continue
		identities[stamp]=id
		tex=ImageTexture.create_from_image(cloth)
		sheets[id]=weakref(tex)
		if front_only:
			if stands.size()>=128:stands.erase(stands.keys()[0])
			stands[id]=tex
		return tex
	push_error("Wardrobe exhausted for "+id)
	return original

# Pixel patterns are drawn in the same grid as the source cel. The attachment
# point follows the opaque crown in each pose, including the two footfalls.
const GEAR=[
	["......oaao...",".....oabbaoo.","....oaaabboo.","...oaaabbbo..","..oaabbboo...","..oaabbo.....",".oabboo......",".obbo........","ooo.........."],
	["...oo......oo...","..oaao....oaao..",".oabbaooooabbao.","oabccbaaaabccbao","obccccbbbbccccbo","obccccboobccccbo",".obbbbo..obbbbo.","..oooo....oooo.."],
	["...ooooo...",".ooaaaaboo.","oaabbbbbaao","obbaaaaabbo",".obbaaaabo.","..ooooooo.."],
	["..oooo.....","..oaaao....","...obaao...","....obaao..",".....obao..","..ooooobo..",".obccccbo..","obcaaacbbo.","obcaacbbbo.","obccccbbo..",".obbbbbo...","..ooooo...."],
	[".....oooo....","..oooaaaaooo.",".oaabbbbbbaao","obbbcccccbbbo","obccaaaaaccbo",".obccaaaccbo.","..obbbbbbbo..","...ooooooo..."],
	["..ooo..ooo..",".oaaaooaaao.","oabbaaaabbao","obbbaccabbbo","obbbaaaabbbo",".ooooaaoooo.","....obbo....","....oooo...."],
	["......oo.....",".....oaao....",".oo.oaaboo...","oaaobbbbaao..","obbbbaaabao..",".obaaaaaabo..","..obbbbbbo...","...oooooo...."],
	["..ooo.","..oco.","..obo.",".oabo.","oaaabo","obbbbo","obccbo","obccbo","obbbbo",".oooo."],
]
static func sew(cloth:Image,col:int,row:int,w:int,h:int,salt:int,trim:Color,coat:Color):
	var pattern=(salt>>5)%10
	if pattern>=GEAR.size():return
	var patch=GEAR[pattern]
	var unit=maxi(1,roundi(w/40.))
	var sign_x=1 if salt%2 else -1
	var side=-1 if row==1 else (1 if row==2 else 0)
	var offset=side*.091
	var y=0
	while y<int(h*.24) and cloth.get_pixel(col*w+w/2,row*h+y).a<.5:y+=1
	var at=int(w*(.5+offset+(.0 if pattern in [1,2,4] else sign_x*.19)))
	var base=y+int(h*(.134 if pattern in [1,4] else .073))
	if pattern in [7,3]:
		base=y+int(h*.211)
		at+=sign_x*unit*2
	if pattern==2:base=y+int(h*.038)
	if pattern in [0,5,6]:base+=unit*2
	var pigment={"a":trim,"b":coat.lightened(.13),"c":Color("a7ecf9") if pattern in [1,3,7] else coat.darkened(.24),"o":Color("291f30")}
	for iy in patch.size():
		var line=patch[iy]
		for ix in line.length():
			if line[ix]==".":continue
			var x=at+sign_x*(ix-line.length()/2)*unit
			var top=base+(iy-patch.size()/2)*unit
			if top<0 or top+unit>h or x<0 or x+unit>w:continue
			cloth.fill_rect(Rect2i(col*w+x,row*h+top,unit,unit),pigment[line[ix]])
