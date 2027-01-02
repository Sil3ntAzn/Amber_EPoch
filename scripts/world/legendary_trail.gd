extends Control
## Footpaths from the islands to a sighting. The same cells drive the art,
## traversal, survey markers and the field tests. No scene change until arrival.
signal finished(arrived: bool)

const EXTRA := {
	"lapras": {"trail":"lagoon", "domain_name":"The Friday Pool"},
	"quetzalquaza": {"trail":"tower", "domain_name":"Solar Stair • Sun Dial"},
}
const OLD_GATES := {
	"sanctuary_abyssal_trench":"lapras", "sanctuary_caldera_arch":"tyranitar",
	"sanctuary_glacier_vault":"jirachi", "sanctuary_helix_atoll":"dragonite",
	"sanctuary_distortion_spire":"giratina", "sanctuary_umbra_crypt":"mewtwo",
	"shrine_quetzalquaza":"quetzalquaza",
}
# Each line runs from the starting bay through a fork and reunion to the
# lookout. The second line supplies the other walking route between them.
# Columns: trail texture, deep water/rock, ledge tint, light, survey action,
# arrival observation, main route, alternate route.
const PATHS := {
	"ice": ["stone_ruin_bw2","123554","b4e8ff","70ecff","Crack a vent","Cold air rushes through the opening. The ice sings back.",
		[15,17, 15,14, 6,14, 6,8, 14,8, 14,4, 23,4, 23,2], [15,14, 24,14, 24,10, 18,10, 18,8, 14,8]],
	"turbine": ["lab_obsidian_deck","10182b","93abbe","ffdc52","Reset a relay","A row of meters jumps. Current flows upstream.",
		[5,17, 5,13, 5,6, 14,6, 14,10, 24,10, 24,3], [5,13, 10,13, 10,15, 19,15, 19,10, 24,10]],
	"foundry": ["lab_obsidian_deck","351a29","e4ad84","ff994f","Turn a valve","A wheel the size of a house stirs beneath the grating.",
		[15,17, 15,13, 8,13, 8,5, 22,5, 22,9, 27,9, 27,3], [15,13, 22,13, 22,9]],
	"crater": ["ancient_basalt_arena","471d32","d08a75","ffb044","Tap a steam vent","Fresh black glass cracks underfoot. The heat is moving.",
		[6,16, 12,16, 12,10, 5,10, 5,4, 18,4, 18,7, 25,7, 25,2], [12,16, 24,16, 24,12, 18,12, 18,7]],
	"lagoon": ["mossy_cobble_hd2d","073a5e","a9dbc4","5bffec","Ring a buoy","The echo comes back through the stone under your feet.",
		[14,17, 14,14, 4,14, 4,9, 9,9, 9,5, 17,5, 17,2], [14,14, 20,14, 20,10, 26,10, 26,5, 17,5]],
	"mire": ["bridge_planks_bw2","143840","eba767","aeef8e","Test a reed pipe","The reed whistles. Something whistles back a little off key.",
		[7,17, 7,12, 14,12, 14,8, 23,8, 23,3], [7,12, 7,4, 17,4, 17,8]],
	"grove": ["lush_grass_hd2d","103c38","b5ef8b","ffe580","Brush a bloom","A cloud of pollen settles into little footprints.",
		[14,17, 14,13, 8,13, 8,8, 4,8, 4,4, 15,4, 15,2], [14,13, 23,13, 23,8, 26,8, 26,4, 15,4]],
	"tower": ["carved_masonry_hd2d","324565","e0d4bb","8df9ee","Strike a wind bell","The bell keeps ringing long after you let go.",
		[25,17, 25,13, 16,13, 16,16, 6,16, 6,6, 15,6, 15,2], [25,13, 25,6, 15,6]],
	"vault": ["stone_ruin_bw2","342439","eac481","ffcb65","Read a rubbing","The last line was carved from inside the sealed room.",
		[14,17, 14,14, 6,14, 6,5, 14,5, 14,2], [14,14, 22,14, 22,5, 14,5]],
	"cave": ["cliff_rock_bw2","201f36","c7a9ba","a9f4ff","Check a fault","The fresh break has a pulse. Even the gravel keeps time.",
		[14,17, 14,12, 7,12, 7,7, 14,7, 14,3, 23,3], [14,12, 23,12, 23,7, 14,7]],
	"lab": ["lab_obsidian_deck","121c35","d7eaff","59fed8","Read a terminal","The last entry is a release order. Nobody signed it.",
		[6,17, 6,11, 6,5, 14,5, 14,11, 24,11, 24,3], [6,11, 11,11, 11,15, 24,15, 24,11]],
	"caldera": ["mossy_cobble_hd2d","193444","c0e79f","b5ffff","Sound a crystal","The chime rises from the bottom of the crater.",
		[5,17, 5,13, 5,4, 25,4, 25,12, 15,12, 15,8], [5,13, 10,13, 10,16, 25,16, 25,12]],
	"rift": ["carved_masonry_hd2d","181533","bcaada","fea0ea","Touch a reflection","Your reflection steps out of the way before you do.",
		[16,17, 16,13, 10,13, 10,9, 5,9, 5,4, 15,4, 15,2], [16,13, 24,13, 24,7, 19,7, 19,4, 15,4]],
	"ruins": ["bridge_planks_bw2","241e30","d1a389","fed385","Lift a loose plank","A tuft of fur is caught on the underside. It's still warm.",
		[15,17, 15,13, 5,13, 5,6, 12,6, 12,3], [15,13, 24,13, 24,6, 12,6]],
}
const SIGNS := {
	"articuno":"A down feather is frozen upright in the current.",
	"zapdos":"The breakers are out. Why is the turbine still turning?",
	"moltres":"A single feather is keeping the entire slope snow-free.",
	"mewtwo":"Two boot prints stop dead. The next pair is on the ceiling.",
	"mew":"Every time you turn around there's one more paw print.",
	"rayquaza":"Wind pours down the broken stair in a long, slow breath.",
	"kyogre":"Water climbs the wall in time with a distant heartbeat.",
	"groudon":"The shore has moved six feet since the last survey.",
	"giratina":"A stone falls from your hand and vanishes into the sky.",
	"ochregeist":"A fossil jaw chatters in the rock. It's trying to laugh.",
	"fulguiraptor":"Claw marks bridge the gap where a fuse used to be.",
	"glaciopleur":"There's a wake beneath the ice. It turns when you do.",
	"kretaclaw":"Twin gouges in the anvil. The smiths keep them polished.",
	"mireloth":"The bubbles smell of tar. One holds a perfect tiny fern.",
	"sylvasaur":"A root curls around your boot, then gently lets you go.",
	"bronzolith":"There are five toes stamped in the first bronze ingot.",
	"ambrix":"A bead of resin magnifies a whole reef in miniature.",
	"pyrotitan":"The lava rises and falls like a sleeping chest.",
	"zephyrodon":"Each gust leaves a fresh scale caught in the bell cord.",
	"aetherwing":"Four generations of climbers signed this one feather.",
	"accordia":"Two fossils hum different notes. The grid answers in tune.",
	"chicxulux":"For one second every stone casts a second shadow.",
}
const ART := "res://assets/tiles/legendary_domains/"
const SCENERY := {
	"ice":["giant_chasm","glacial_iceberg","hanging_icicles"],
	"turbine":["kanto_power_plant","power_generator","electric_arc_gold"],
	"lab":["aether_conservation_lab","p2_cryo_tube","power_generator"],
	"foundry":["ancient_foundry","power_generator","steam_geyser_plume"],
	"grove":["ultra_forest","organic_canopy","gracidea_cluster"],
	"mire":["scarlet_bog","dead_gnarled_tree","southern_palm_frond"],
	"tower":["sky_pillar_summit","sky_floating_crag","sky_pillar_col"],
	"cave":["cerulean_cave","amethyst_cluster","psychic_rock_shard"],
	"vault":["regi_ancient_tomb","relic_hieroglyph_pillar","braille_tablet"],
	"caldera":["area_zero_crater_past","tera_hex_spire","meteorite_shard_cyan"],
	"ruins":["burned_tower_basement","burned_timber_pillar","spirit_flame_blue_orange"],
	"lagoon":["whirl_islands","waterfall_spray","southern_palm_frond"],
	"crater":["cave_of_origin_magma","magma_vent","steam_geyser_plume"],
	"rift":["distortion_world","distortion_crag","spatial_fracture"],
}
var background: Texture2D
var ornaments: Array[Texture2D] = []
var spine := {}
var to_lookout := {}
var trail_lights := {}
var organic := false
const TILE := 16
const GOLD := Color("#ffdc86")
var profile: Array
var kind: String
var species: String
var place: String
var cells := {}
var marks: Array[Vector2i] = []
var visited := {}
var start: Vector2i
var goal: Vector2i
var tile: Vector2i
var facing := Vector2i.UP
var foot: Vector2
var camera: Vector2
var slide := false
var elapsed := 0.0
var pause_before := false
var actor: BW2CharacterSprite
var font: Font
var stone: Texture2D
var deep: Color
var edge: Color
var light: Color
var closed := false
var queued := Vector2i.ZERO
var stride_end := Vector2i(-1,-1)
var message := ""
var message_time := 0.0


# A second reading opens a short optional puzzle. The ordinary lookout
# remains open after either reading, including when a puzzle is dismissed.
const EXTRAS = {
	"articuno":["The ice flute", "Slide to a wall. Sound all three reeds.", ["...*#", ".##.#","*.S..",".##.#","...*#"]],
	"zapdos":["Switchyard", "Feed the relays in numbered order.", ["S..2.",".##.#","1.#..","#.##.","....3"]],
	"moltres":["Kiln vents", "Cool every vent. Ash falls in behind you.", ["S...*",".###.","*..#.","..##.","....*"]],
	"rayquaza":["Wind shear", "Ride the gusts to all three bells.", ["*..<S",".###.","v.*..",".##.#","..>*#"]],
	"giratina":["The other shore", "Cross a seam to reverse the compass.", ["*..#S",".#.#.","..+..",".#.#.","*.#.*"]],
	"glaciopleur":["Under the glacier", "Follow the numbered tracks. The ice breaks.", ["..1..",".###.","S.#.2",".##.#","3...#"]]
}
var tracing := false
var tracer := Vector2i.ZERO
var taps := {}
var ash := {}
var reversed := false

func begin_trace():
	tracing = true
	queued = Vector2i.ZERO
	slide = false
	ash.clear()
	taps.clear()
	reversed = false
	var board: Array = EXTRAS[species][2]
	for y in board.size():
		if "S" in board[y]:
			tracer = Vector2i(board[y].find("S"), y)
	if actor: actor.hide()

func leave_trace():
	tracing = false
	if actor: actor.show()

func walk_trace(direction: Vector2i):
	var board: Array = EXTRAS[species][2]
	var dir := -direction if reversed else direction
	for i in 5:
		var next := tracer + dir
		if not Rect2i(0,0,5,5).has_point(next) or ash.has(next): break
		var mark: String = board[next.y][next.x]
		if mark == "#": break
		if species in ["moltres", "glaciopleur"]: ash[tracer] = true
		tracer = next
		if mark == "+": reversed = not reversed
		if mark == "*" or (mark.is_valid_int() and int(mark) == taps.size()+1): taps[next] = true
		if taps.size() == 3:
			leave_trace()
			var flag := "trail_cache_" + species
			if not GameState.has_flag(flag):
				GameState.add_item("ultra_ball", 2)
				GameState.set_flag(flag, true, true)
				AudioManager.play_sfx("sfx_sonar_ping")
			message = "Survey cache opened. You found two Ultra Balls."
			message_time = 4.0
			return
		if mark == "<": dir = Vector2i.LEFT
		elif mark == ">": dir = Vector2i.RIGHT
		elif mark == "v": dir = Vector2i.DOWN
		elif species != "articuno": break

func trace_input(event: InputEvent, key: int):
	if event.is_action_pressed("ui_cancel") or key == KEY_H: leave_trace()
	elif key == KEY_E or event.is_action_pressed("ui_accept"): begin_trace()
	elif key == KEY_W or event.is_action_pressed("ui_up"): walk_trace(Vector2i.UP)
	elif key == KEY_S or event.is_action_pressed("ui_down"): walk_trace(Vector2i.DOWN)
	elif key == KEY_A or event.is_action_pressed("ui_left"): walk_trace(Vector2i.LEFT)
	elif key == KEY_D or event.is_action_pressed("ui_right"): walk_trace(Vector2i.RIGHT)
	queue_redraw()

func draw_trace():
	draw_rect(Rect2(0,0,384,240),Color("0a1423ed"))
	var plan: Array = EXTRAS[species]
	_label(str(plan[0]).to_upper()+"   /   %d of 3"%taps.size(),Vector2(32,24),320,GOLD)
	_label("Compass reversed" if reversed else str(plan[1]), Vector2(32,43),320,light)
	for y in 5:
		for x in 5:
			var p := Vector2i(x,y)
			var q := Vector2(124+28*x,55+28*y)
			var mark: String = plan[2][y][x]
			if mark == "#" or ash.has(p): continue
			draw_rect(Rect2(q,Vector2(25,25)),deep)
			draw_rect(Rect2(q,Vector2(25,25)),Color(edge,.6),false)
			if taps.has(p): draw_circle(q+Vector2(12,12),6,light)
			elif mark == "*":draw_circle(q+Vector2(12,12),4,GOLD)
			elif mark not in ["S","."]:_label(mark,q+Vector2(9,17),16,GOLD)
			if p == tracer:
				draw_circle(q+Vector2(12,12),9,Color.WHITE,false,2)
				draw_circle(q+Vector2(12,12),2,Color.WHITE)
	_label("Arrows   Move     E   Reset     Esc   Return to trail",Vector2(32,219),324,Color.WHITE)


static func species_at(path: String) -> String:
	if not path.begins_with("res://overworld/sanctuaries/"):
		return ""
	var key := path.get_file().get_basename()
	return str(OLD_GATES.get(key, key.get_slice("_", 2)))


static func blueprint(id: String) -> Dictionary:
	if EXTRA.has(id):
		return EXTRA[id]
	return ChronoRiftManager.get_canon_domain_blueprint(id)


func configure(id: String, itinerary: Dictionary = {}) -> void:
	tracing = false
	species = id
	var bp := itinerary if not itinerary.is_empty() else blueprint(id)
	kind = bp.trail
	profile = PATHS[kind]
	if itinerary.has("routes"):
		profile = profile.duplicate()
		profile[6] = itinerary.routes[0]
		profile[7] = itinerary.routes[1]
	place = bp.domain_name
	deep = Color.from_string(profile[1], Color.BLACK)
	edge = Color.from_string(profile[2], Color.WHITE)
	light = Color.from_string(profile[3], GOLD)
	stone = load("res://assets/tiles/bw2/" + str(profile[0]) + ".png")
	var art := preload("res://scripts/world/legendary_backdrops.gd").for_species(id)
	var items: Array = SCENERY[kind]
	background = load(ART + str(art.get("file","bg_" + str(items[0]) + ".png")))
	ornaments.clear()
	for n in [1,2]:
		ornaments.append(load(ART + "prop_" + str(items[n]) + ".png"))
	cells.clear()
	spine.clear()
	trail_lights.clear()
	to_lookout.clear()
	organic = kind in ["grove","ice","cave","lagoon","mire","rift","caldera","crater"]
	visited.clear()
	marks.clear()
	# Mirror the approaches, keeping entry, landmarks and forks in sync.
	var mirror := not itinerary.has("routes") and id.hash() % 2 == 0
	# Move whole rows or columns together so bends stay connected.
	var skew := (int(id.hash() / 7) % 3) - 1 if id != "zapdos" else 0
	if itinerary.has("routes"): skew = 0
	for line in [profile[6], profile[7]]:
		var prev := Vector2i.ZERO
		for i in range(0, line.size(), 2):
			var point := Vector2i(30 - int(line[i]) if mirror else int(line[i]), line[i+1])
			if point.x >= 10 and point.x <= 20: point.x += skew
			if point.y >= 7 and point.y <= 11: point.y -= skew
			if i == 0:
				prev = point
			if line == profile[6]:
				if i == 0: start = point
				goal = point
			while prev != point:
				spine[prev] = true
				cells[prev] = true
				prev += (point - prev).sign()
			spine[point] = true
			for y in range(-1, 2):
				for x in range(-1, 2):
					cells[point + Vector2i(x,y)] = true
			if i == 4:
				marks.append(point)
	# Only the route onward lights up once a sign is found.
	var frontier := [goal]
	to_lookout[goal] = goal
	while not frontier.is_empty():
		var current: Vector2i = frontier.pop_front()
		for dir in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
			var neighbor: Vector2i = current + dir
			if spine.has(neighbor) and not to_lookout.has(neighbor):
				to_lookout[neighbor] = current
				frontier.append(neighbor)
	tile = start
	foot = Vector2(tile * TILE)


func explore(host: Node, id: String, itinerary: Dictionary = {}) -> bool:
	configure(id, itinerary)
	var layer := CanvasLayer.new()
	layer.layer = 115
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font = MesozoicUIStyle.get_pixel_font(ThemeDB.fallback_font)
	pause_before = get_tree().paused
	MesozoicUIStyle.push_modal_overlay(self)
	get_tree().paused = true
	actor = BW2CharacterSprite.new()
	actor.role_id = OverworldPlayer.resolve_active_player_role()
	actor.target_height_px = 24
	add_child(actor)
	var arrived: bool = await finished
	MesozoicUIStyle.pop_modal_overlay(self)
	get_tree().paused = pause_before
	layer.queue_free()
	return arrived


func _close(arrived: bool) -> void:
	if not closed:
		closed = true
		set_process_input(false)
		finished.emit(arrived)


func _near(p: Vector2i) -> bool:
	return (tile - p).length_squared() <= 2


func survey() -> bool:
	for p in marks:
		if _near(p):
			message = str(SIGNS.get(species, profile[5])) if visited.is_empty() else str(profile[5])
			message_time = 3.6
			visited[p] = true
			trail_lights.clear()
			var cursor := p
			while cursor != goal and to_lookout.has(cursor):
				trail_lights[cursor] = true
				cursor = to_lookout[cursor]
			return true
	return false


func _input(event: InputEvent) -> void:
	if closed or not event.is_pressed() or event.is_echo(): return
	get_viewport().set_input_as_handled()
	var key: int = event.keycode if event is InputEventKey else 0
	if tracing:
		trace_input(event,key)
		return
	stride_end = Vector2i(-1,-1)
	# A click chooses a point in the current straight corridor. Never turn
	# corners, walk across a gap, or interact with a landmark on the way.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point := get_local_mouse_position()
		if point.y <= 22 and point.x > 320:
			_close(false)
			return
		var dest := Vector2i(((point + camera)/TILE).round())
		if point.y >= 216 or (_near(dest) and (dest in marks or dest == goal)):
			key = KEY_E
		elif cells.has(dest) and (dest.x == tile.x or dest.y == tile.y):
			stride_end = dest
			return
	if event.is_action_pressed("ui_cancel") or key == KEY_H:
		_close(false)
	elif key == KEY_E or event.is_action_pressed("ui_accept"):
		if not visited.is_empty() and _near(goal):
			_close(true)
		elif survey():
			AudioManager.play_sfx("sfx_sonar_ping")
			if visited.size()==2 and EXTRAS.has(species) and not GameState.has_flag("trail_cache_"+species):
				begin_trace()
	elif key == KEY_W or event.is_action_pressed("ui_up"): queued = Vector2i.UP
	elif key == KEY_S or event.is_action_pressed("ui_down"): queued = Vector2i.DOWN
	elif key == KEY_A or event.is_action_pressed("ui_left"): queued = Vector2i.LEFT
	elif key == KEY_D or event.is_action_pressed("ui_right"): queued = Vector2i.RIGHT


func _process(delta: float) -> void:
	if not is_instance_valid(actor) or closed: return
	if tracing:
		queue_redraw()
		return
	elapsed += delta
	message_time -= delta
	if foot == Vector2(tile * TILE):
		var dir := queued
		queued = Vector2i.ZERO
		if slide and cells.has(tile + facing):
			dir = facing
		elif dir == Vector2i.ZERO:
			if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"): dir = Vector2i.UP
			elif Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"): dir = Vector2i.DOWN
			elif Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"): dir = Vector2i.LEFT
			elif Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"): dir = Vector2i.RIGHT
			elif stride_end.x >= 0 and stride_end != tile:
				dir = (stride_end-tile).sign()
				if not cells.has(tile+dir): stride_end = Vector2i(-1,-1)
		if tile == stride_end or slide: stride_end = Vector2i(-1,-1)
		slide = false
		if dir != Vector2i.ZERO:
			facing = dir
			if cells.has(tile + dir):
				tile += dir
				var side := Vector2i(dir.y, dir.x)
				slide = kind == "ice" and not cells.has(tile + side) and not cells.has(tile - side)
	var target := Vector2(tile * TILE)
	foot = foot.move_toward(target, delta * (161 if slide else 106))
	camera = (foot - size * 0.5).clamp(Vector2(-10,-35), Vector2(105,96)).round()
	actor.position = (foot - camera).round() + Vector2(0, 4)
	actor.update_locomotion(Vector2(facing), foot != target, false, delta)
	queue_redraw()

func _draw() -> void:
	if tracing:
		draw_trace()
		return
	if not actor: return
	draw_rect(Rect2(Vector2.ZERO, size), deep)
	var span := Vector2(470,300)
	draw_texture_rect(background, Rect2(Vector2(-12,-4) - camera*0.45,span), false, Color(0.88,0.92,1,0.86))
	draw_rect(Rect2(Vector2.ZERO,size), Color(deep,0.31))
	for i in 80:
		var phase := i * 0.47 + elapsed * 1.2
		var spot := Vector2((i * 131) % 530 - 16, (i*i*7 + i*17) % 370 - 40) - camera * 0.86
		spot.x += 4 * sin(phase)
		var length := 1 if kind in ["tower","rift","cave"] else 4 + (i % 12)
		draw_rect(Rect2(spot.round(), Vector2(length,1)), Color(light, 0.23 + 0.13 * cos(phase)))
	for cell in cells:
		var offset := Vector2(cell*TILE)-camera
		if organic:
			draw_circle(offset+Vector2(0,5),13,Color("#08102275"))
		else:
			draw_rect(Rect2(offset-Vector2(9,8),Vector2(18,26)),Color("#08102285"))
	for y in range(-1, 21):
		for x in range(-1, 32):
			var cell := Vector2i(x,y)
			var pos := Vector2(cell * TILE) - camera
			if not Rect2(-46,-22,478,340).has_point(pos): continue
			if cells.has(cell):
				_draw_ledge(cell, pos)
			elif not cells.has(cell + Vector2i.UP) and not cells.has(cell+Vector2i.UP*2) and absi(hash(Vector3i(x,y,species.hash()))) % 23 == 0:
				_scenery(pos, x + y * 11)
	for p in marks:
		_beacon(p, light if visited.has(p) else GOLD)
	_draw_navigation()


func _draw_navigation() -> void:
	_beacon(goal, light if not visited.is_empty() else Color("#808598"))
	_compass()
	draw_rect(Rect2(0,0,384,22), Color("#101925f5"))
	draw_rect(Rect2(0,21,384,1), Color(light,0.7))
	_label(place.to_upper(), Vector2(9,15), 319, light)
	_label("Esc  Exit", Vector2(328,15), 52, GOLD)
	var hint := "%s   •   E at either gold light" % profile[4]
	if not visited.is_empty():
		hint = "Follow the bright trail to the lookout."
		if EXTRAS.has(species) and not GameState.has_flag("trail_cache_"+species):
			hint = "Bright trail to lookout. Both lights open a side puzzle."
	if _near(goal) and not visited.is_empty(): hint = "E   Continue into " + place
	elif message_time > 0: hint = message
	draw_rect(Rect2(0,216,384,24), Color("#101925f5"))
	_label(hint, Vector2(9,232), 367, Color.WHITE)


func _label(value: String, pos: Vector2, width: int, color: Color) -> void:
	var fs := 11
	while fs > 7 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,width,fs,color)


func _draw_ledge(cell: Vector2i, pos: Vector2) -> void:
	var box := Rect2(pos - Vector2(8,8), Vector2(16,16))
	if organic:
		var shape := absi(hash(Vector3i(cell.x,cell.y,species.hash())))
		var tint := edge.darkened((shape%7)*0.013)
		if not cells.has(cell+Vector2i.DOWN):
			for i in [-6,-2,2,6]:
				var h: int = 6 + ((shape >> (6+i)) % 6)
				draw_circle(pos+Vector2(i,h),5, tint.darkened(0.47))
				draw_circle(pos+Vector2(i,h-2),4, tint.darkened(0.32))
		for direction in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
			if cells.has(cell+direction): continue
			for k in [-5,0,5]:
				var rim: Vector2 = pos + Vector2(direction)*(6+((shape >> (k+6))%3)) + Vector2(direction.y,direction.x)*k
				draw_circle(rim, 4, tint.lightened(0.19) if direction.y<0 else tint.darkened(0.14))
				draw_circle(rim, 3, tint)
	elif not cells.has(cell + Vector2i.DOWN):
		draw_rect(Rect2(box.position + Vector2(0,15),Vector2(16,8)), edge.darkened(0.64))
		for i in [1,6,12]:
			draw_rect(Rect2(box.position + Vector2(i,16),Vector2(2,5)), edge.darkened(0.49))
	draw_rect(box, edge)
	var src := Rect2(Vector2(posmod(cell.x,4),posmod(cell.y,4))*stone.get_size()/4,stone.get_size()/4)
	draw_texture_rect_region(stone, box, src, Color(edge,0.44))
	if organic:
		var n := absi(hash(cell))
		for j in range(3):
			var grain := Vector2((n >> (j*4))%14 - 7, (n >> (j*5))%13 - 6)
			draw_rect(Rect2(pos+grain,Vector2(2,1)),Color(deep,0.23))
		if kind == "ice" and n % 3 == 1:
			draw_line(pos+Vector2(-7,4),pos+Vector2(4,-7),Color(0.9,1,1,0.62))
			draw_line(pos+Vector2(-4,4),pos+Vector2(0,0),Color(0.9,1,1,0.62))
	for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var side := Vector2(dir.y,dir.x)
		if not cells.has(cell + dir):
			if organic: continue
			var rim := pos + Vector2(dir)*7
			draw_line(rim - side*8, rim + side*8, edge.lightened(0.2) if dir == Vector2i.UP else edge.darkened(0.35), 1)
		elif kind in ["turbine","lab","foundry"] and spine.has(cell) and spine.has(cell+dir):
			draw_line(pos, pos+Vector2(dir)*8, deep, 4)
			draw_line(pos, pos+Vector2(dir)*8, light if trail_lights.has(cell) else edge, 1)
		elif kind == "tower" and dir == Vector2i.UP:
			for offset in [-5,0,5]:
				draw_line(pos + Vector2(-7,offset), pos + Vector2(7,offset), edge.darkened(0.23))
	if trail_lights.has(cell):
		var step := Vector2(Vector2i(to_lookout[cell]) - cell)
		var v := (pos + step * roundf(fmod(elapsed*19.0,16.0)-7)).round()
		draw_circle(v, 2.5, deep)
		draw_circle(v, 1.5, GOLD)


func _scenery(p: Vector2, seed_id: int) -> void:
	var texture := ornaments[absi(seed_id)%2]
	if kind == "ice": texture = ornaments[0]
	var height := 28.0 + absi(seed_id*7)%18
	var width := minf(40.0, height * texture.get_width()/texture.get_height())
	draw_texture_rect(texture,Rect2((p - Vector2(width/2,height-4)).round(),Vector2(roundf(width),height)),false,Color(0.83,0.88,1.0,0.9))


func _beacon(cell: Vector2i, color: Color) -> void:
	var pos := Vector2(cell*TILE)-camera
	draw_circle(pos,11,deep)
	draw_arc(pos,9,0,TAU,20,color,2)
	var tip := pos - Vector2(0, 10 + roundf(2*sin(elapsed*3)))
	draw_circle(tip,10,Color(color,0.18))
	draw_colored_polygon(PackedVector2Array([tip+Vector2(-4,0),tip+Vector2(0,-7),tip+Vector2(4,0),tip+Vector2(0,6)]),color)
	draw_line(tip+Vector2(0,-4),tip+Vector2(-2,0),Color.WHITE)


func _compass() -> void:
	# The survey strip shows every passable tile, including both forks.
	draw_rect(Rect2(309,29,69,43),Color("#0b1320ec"))
	var offset := Vector2(313,31)
	for p in cells:
		draw_rect(Rect2(offset+Vector2(p)*2,Vector2(2,2)),Color(edge,0.58))
	for p in trail_lights:
		draw_rect(Rect2(offset+Vector2(p)*2,Vector2(2,2)),GOLD)
	for p in marks:
		draw_circle(offset+Vector2(p)*2,2,light if visited.has(p) else GOLD)
	draw_circle(offset+Vector2(goal)*2,2,light)
	draw_circle(offset+Vector2(tile)*2,2.5,Color.WHITE)
