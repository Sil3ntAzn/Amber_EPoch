extends RefCounted

# Tile rules are independent of presentation so we can replay routes in QA.
const ROOMS := [
	{
		"title": "The quarry lift", "color": Color("#d39b59"),
		"task": "Push the stone onto the brass ring. Collect both fossils and climb the north stairs.",
		"hint": "Work from below the stone. Step around the pillar to line it up sideways.",
		"grid": [
			"###############",
			"#.*...#E#.....#",
			"#.###.#.#.#.#.#",
			"#...#....o#.*.#",
			"###...#...###.#",
			"#...#...#.....#",
			"#.#...O...###.#",
			"#...#...#.....#",
			"###.#.#.#.#.###",
			"#.....#S#.....#",
			"###############",
		],
	},
	{
		"title": "Split current", "color": Color("#f9c752"),
		"task": "Step on + or - to change charge. A needs + and B needs -. Recover both fuses.",
		"hint": "Take the west fuse first. The central return gate needs a negative charge.",
		"grid": [
			"#################",
			"#*...#..E..#...*#",
			"####.###.###.####",
			"#-...#.#.#.#...+#",
			"#..#####B#####..#",
			"##.A...#.#...B.##",
			"#..###.....###..#",
			"#.##...#...-.##.#",
			"#....#.###.#....#",
			"####+#..S..#.####",
			"#################",
		],
	},
	{
		"title": "The kiln clock", "color": Color("#ff7542"),
		"task": "Rescue the eggs. Each step flips the steam vents. Cross dark vents only. E waits a beat.",
		"hint": "Wait on stone before a hot vent. Watch the next vent, not the last one.",
		"grid": [
			"#################",
			"#..*..t...T...*.#",
			"#.###.##E##.###.#",
			"#T#...#####...#t#",
			"#.#.###...###.#.#",
			"#.t..T..#..T..t.#",
			"###.##.###.##.###",
			"#...##T.#.t##...#",
			"#.####..#..####.#",
			"#.....t.S.T.....#",
			"#################",
		],
	},
	{
		"title": "The night garden", "color": Color("#b691e9"),
		"task": "Gather bark, dew and moss in recipe order. A wrong herb spoils the batch. Cross the marsh to the stairs.",
		"hint": "Dew (D) before moss (M). Bark (B) comes between them. A return visit to a picked herb is safe.",
		"grid": [
			"#################",
			"#M....#..E#....D#",
			"#.###.#.###.###.#",
			"#.#...#...#...#.#",
			"#.#.#####.###.#.#",
			"#...#...B...#...#",
			"###.#.##.##.#.###",
			"#...#..#.#..#...#",
			"#.####.#.#.####.#",
			"#......#S#......#",
			"#################",
		],
	},
	{
		"title": "Two tides", "color": Color("#37c8e9"),
		"task": "Turn valves V with E. Low tide opens sand (=). High tide floats rafts (~). Recover three pearls.",
		"hint": "Raise the water to reach the middle pearl. Drain the west bank to get back.",
		"grid": [
			"#################",
			"#*.V~~..E..==V~*#",
			"##.####.###.##~##",
			"#..#~~#~#...#.V.#",
			"#==#*~V.#.###.=.#",
			"#..##~###.V...#.#",
			"#V....#...###.#V#",
			"###.###==##..~..#",
			"#...=..V.#..###.#",
			"#..##...S...#...#",
			"#################",
		],
	},
	{
		"title": "Glacier gallery", "color": Color("#8cdfff"),
		"task": "Slide until you hit a wall or grip tile. Touch the three crystals on your way to the stairs.",
		"hint": "Use the studded tiles as brakes. A crystal stops your slide too.",
		"grid": [
			"#################",
			"#*....#..E....*.#",
			"#.##..#.#..##...#",
			"#....:..#....#..#",
			"###.#..###.#.#.##",
			"#...#.##*..#.:..#",
			"#.#...#....###..#",
			"#..:..###.#....##",
			"##..#.....#.#...#",
			"#...#..:S...#...#",
			"#################",
		],
	},
	{
		"title": "Sun orchard", "color": Color("#89cc59"),
		"task": "Light all five mirrors. Stand on a number and press E. Its immediate numbers flip too.",
		"hint": "They form a line from 1 to 5. The two ends each control just two mirrors.",
		"grid": [
			"#################",
			"#1....#..E#....4#",
			"#.###.#.###.##..#",
			"#..#..#..2..#..##",
			"##.#.###.####.#.#",
			"#..#.....#....#.#",
			"#.####.#.#.####.#",
			"#....#.#...#....#",
			"###5.#.###.#.3###",
			"#.......S.......#",
			"#################",
		],
	},
	{
		"title": "The folded keep", "color": Color("#c785ed"),
		"task": "Light the three seals in age order. Lettered arches lead to twins. Charge + for A, - for B.",
		"hint": "Claw C, fang F, horn H. Walk back through a twin arch to return.",
		"grid": [
			"###################",
			"#..C..#...E.#....H#",
			"#.###.###B###.###.#",
			"#..+..#..-..#..-..#",
			"###.###.###.###.###",
			"#..p..#...q.#..r..#",
			"###################",
			"#..q..#..p..#..r..#",
			"#.#.#.##.####.#.#.#",
			"#...#.A.+.-.B.#...#",
			"###.###.###.###.#.#",
			"#F..+.#..S..#...+.#",
			"###################",
		],
	},
]

var room: int
var grid: Array
var spec: Dictionary
var goal := 0
var tokens: Array[Vector2i] = []
var portals := {}
var start := Vector2i.ZERO
var socket := Vector2i.ZERO
var rock := Vector2i.ZERO
var code := ""


func _init(number: int) -> void:
	room = number
	spec = ROOMS[number - 1]
	grid = spec.grid
	code = "DBM" if room == 4 else "CFH" if room == 8 else ""
	for y in grid.size():
		for x in grid[y].length():
			var cell := Vector2i(x, y)
			var k := tile(cell)
			match k:
				"S": start = cell
				"O": rock = cell
				"o": socket = cell
				"*": tokens.append(cell)
				"p", "q", "r":
					if not portals.has(k): portals[k] = []
					portals[k].append(cell)
	goal = 31 if room == 7 else (1 << tokens.size()) - 1


func initial() -> Dictionary:
	return {"pos": start, "rock": rock, "bits": 10 if room == 7 else 0, "phase": false, "picked": 0}


func tile(pos: Vector2i) -> String:
	if pos.y < 0 or pos.y >= grid.size() or pos.x < 0 or pos.x >= grid[pos.y].length():
		return "#"
	return grid[pos.y][pos.x]


func ready_for_exit(s: Dictionary) -> bool:
	return s.bits == goal and s.picked == code.length() and (room != 1 or s.rock == socket)


func passable(k: String, s: Dictionary) -> bool:
	match k:
		"#": return false
		"A", "~", "T": return s.phase
		"B", "=", "t": return not s.phase
		"E": return ready_for_exit(s)
	return true


func step(state: Dictionary, dir: Vector2i) -> Dictionary:
	var s := state.duplicate()
	var k := tile(s.pos)
	if k == "E": return state
	if dir == Vector2i.ZERO:
		if room == 3 or k == "V":
			s.phase = not s.phase
		elif room == 7 and k.is_valid_int():
			var idx := int(k) - 1
			s.bits ^= (7 << idx) >> 1 & 31
		return s
	var next: Vector2i = s.pos + dir
	while passable(tile(next), s):
		if next == s.rock:
			var beyond := next + dir
			if tile(beyond) not in [".", "S", "o", "O"]:
				return state
			s.rock = beyond
		s.pos = next
		k = tile(next)
		if room == 3: s.phase = not s.phase
		if k == "+": s.phase = true
		if k == "-": s.phase = false
		if k == "*": s.bits |= 1 << tokens.find(next)
		if portals.has(k):
			var pair: Array = portals[k]
			s.pos = pair[1] if pair[0] == next else pair[0]
		var idx := code.find(k)
		if idx >= 0:
			if idx == s.picked: s.picked += 1
			elif idx > s.picked: s.picked = 0
		if room != 6 or k != ".": break
		next += dir
	return s
