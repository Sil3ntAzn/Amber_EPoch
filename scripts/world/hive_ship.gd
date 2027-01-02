extends "res://scripts/world/legendary_trail.gd"
## The shed hull, after the Rift Heart. Each deck feeds on a different
## signal from the islands. The two sampling sites can be visited in either order.
const DECKS := {
	"old_one_eye": {
		"title":"Keel • Fossil mill", "trail":"cave", "guard":"tyrant_guard",
		"routes":[[4,16,4,10,10,10,10,5,16,5,16,13,26,13,26,3],[10,10,10,15,20,15,20,9,26,9]],
		"brief":"Rory   /   Something ate the quarry winch. I know that squeak. My dad and I used to grease it every Sunday. Find where the chain comes out.",
		"clues":["Raise the claw before moving the chain.","The wheel must turn last or the teeth lock."],
		"keys":["Wheel","Claw","Chain"], "order":[1,2,0],
		"result":"The jaws part. Inside a ball of cable, a fossil egg is still warm. A Tyrant Guard blocks the chute."},
	"norn_emissary": {
		"title":"Crown • Listening organ", "trail":"rift", "guard":"maleceptor",
		"routes":[[15,17,15,12,6,12,6,4,15,4,15,8],[15,12,24,12,24,5,20,5,20,8,15,8]],
		"brief":"Rory   /   That's my voice on the observatory radio. I never said those words. Find the two ears before it learns yours.",
		"clues":["The highest note comes before the lowest.","The middle note is the final echo."],
		"keys":["Low","Middle","High"], "order":[2,0,1],
		"result":"The borrowed voices stop. One real sound remains. It's the three taps my hatchling makes when it's cold. A Maleceptor is listening."},
	"norn_assimilator": {
		"title":"Flank • Harpoon foundry", "trail":"foundry", "guard":"exocrine",
		"routes":[[3,15,3,9,9,9,9,3,22,3,22,9,27,9,27,15],[9,9,15,9,15,15,22,15,22,9]],
		"brief":"Rory   /   Those harpoons are made from our rescue rail. The train was empty. The insulation is still ticking. Get both gauges off that line.",
		"clues":["Cut power before the clamps release.","Open the vents before you cut power."],
		"keys":["Power","Vents","Clamps"], "order":[1,0,2],
		"result":"The rail drops clean. I can run a rescue cart along it. Get the Exocrine off the track and I'll pull you out."},
	"hierotitan": {
		"title":"Gut • Caldera lung", "trail":"crater", "guard":"toxicrene",
		"routes":[[4,16,12,16,12,11,5,11,5,4,15,4,15,8,26,8,26,2],[12,11,19,11,19,16,26,16,26,8]],
		"brief":"Prof. von Valencius   /   The caldera's ash falls in time with this lung. I've marked two valves. Read them before we try to cool it.",
		"clues":["Always draw water after the pressure drops.","A sealed valve traps steam. Seal last."],
		"keys":["Vent","Seal","Flood"], "order":[0,2,1],
		"result":"The vents cough up beach sand. This thing was breathing through the islands. Toxicrene is guarding the last clean air pocket."},
	"harridan": {
		"title":"Dorsal bay • Wind cradle", "trail":"tower", "guard":"neurotyrant",
		"routes":[[15,17,7,17,7,10,3,10,3,4,14,4,14,9,26,9,26,3],[15,17,23,17,23,13,14,13,14,9]],
		"brief":"Rory   /   I tied the rescue rope around my waist. That's the sensible part. Now I'm going to jump. Read both wind vanes and talk me in.",
		"clues":["Raise the sail after the tether is tight.","Fold the spines before you attach the rope."],
		"keys":["Sail","Tether","Spines"], "order":[2,1,0],
		"result":"Caught the rail with my boots. The cradle is full of eggs, all tapping. Get past the Neurotyrant and we can open the bay."}
}
var deck: Dictionary
var panel := "brief"
var selection := 0
var pressed: Array[int] = []
var mistake := false

static func stage(id: String) -> int:
	return int(GameState.get_flag("hive_deck_" + id,0))

static func describe(hunt: Dictionary) -> String:
	var id := str(hunt.species_id)
	var phase := stage(id)
	var how := "Board the ship" if phase == 0 else ("Face " + str(DECKS[id].guard).capitalize() if phase == 1 else "Confront the echo")
	var status := "Caught" if hunt.is_caught else ("Defeated" if hunt.is_resolved else "Active")
	return "%s\n%s\nLv.%d  •  %s\nE   %s" % [DECKS[id].title,hunt.location_name,hunt.level,status,how]

static func report() -> String:
	var done := 0
	var gates := 0
	for id in DECKS:
		if stage(id) == 2: gates += 1
		if GameState.has_flag("hive_rescued_" + id): done += 1
	if done == 5:
		return "Rory   /   Five nests safe. The hatchling knocked on the lab door today. Every egg in the room knocked back."
	return "Hive Ship  •  %d/5 gates\n%d/5 nests safe. Read both beacons, release each lock and clear the guard. Return here for its echo." % [gates,done]

func configure(id: String, _itinerary: Dictionary = {}) -> void:
	deck = DECKS[id]
	super.configure(id,{"trail":deck.trail, "domain_name":deck.title,"routes":deck.routes})
	organic = true
	if stage(id) == 1: panel = "guard"

func _process(delta: float) -> void:
	if not is_instance_valid(actor) or closed: return
	actor.visible = panel.is_empty()
	if panel.is_empty():
		super._process(delta)
	else:
		elapsed += delta
		camera = (foot - size * 0.5).clamp(Vector2(-10,-35),Vector2(105,96)).round()
		queue_redraw()

func _input(event: InputEvent) -> void:
	if closed or not event.is_pressed() or event.is_echo(): return
	get_viewport().set_input_as_handled()
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	var point := get_local_mouse_position()
	var accept: bool = event.is_action_pressed("ui_accept") or (event is InputEventKey and event.keycode == KEY_E)
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.keycode == KEY_H) or (click and point.y<22 and point.x>320):
		if panel == "lock":
			panel = ""
			pressed.clear()
			mistake = false
		else:
			_close(false)
		return
	if panel == "lock":
		if event.is_action_pressed("ui_left"): selection = wrapi(selection-1,0,3)
		if event.is_action_pressed("ui_right"): selection = (selection+1)%3
		if click and Rect2(54,138,276,27).has_point(point):
			selection = int((point.x-54)/92)
			accept = true
		if not accept: return
		mistake = false
		if selection in pressed: return
		pressed.append(selection)
		AudioManager.play_sfx("sfx_sonar_ping")
		if pressed.size() == 3:
			if pressed == deck.order:
				GameState.set_flag("hive_deck_" + species,1,true)
				panel = "guard"
			else:
				pressed.clear()
				mistake = true
		return
	if not panel.is_empty():
		if accept or (click and Rect2(40,70,304,115).has_point(point)):
			if panel == "guard": _close(true)
			else: panel = ""
		return
	if click:
		var dest := Vector2i(((point+camera)/TILE).round())
		accept = point.y >= 216 or (_near(dest) and (dest in marks or dest == goal))
	if accept:
		stride_end = Vector2i(-1,-1)
		queued = Vector2i.ZERO
		if _near(goal):
			if visited.size() == 2: panel = "lock"
			else: _hint("Two samples needed. Find the gold beacons.")
		elif survey():
			AudioManager.play_sfx("sfx_sonar_ping")
			for i in marks.size():
				if _near(marks[i]): _hint(deck.clues[i])
		else: _hint("Stand beside a beacon or the gate.")
		return
	super._input(event)

func _hint(line: String) -> void:
	message = line
	message_time = 4.0

func _draw_navigation() -> void:
	# Pulsing chitin ribs and paired nerves run along the navigable deck.
	for pos: Vector2i in spine:
		var p := Vector2(pos*TILE)-camera
		var pulse := 0.5+0.5*sin(3*elapsed-0.5*(pos.x+pos.y))
		for d in [Vector2i.RIGHT,Vector2i.DOWN]:
			if not spine.has(pos+d): continue
			var across := Vector2(d.y,d.x)
			for n in [-1,1]:
				var a: Vector2 = p+across*float(n)*6.0
				draw_line(a,a+Vector2(d)*16,Color("#3a152c"),2)
				draw_line(a,a+Vector2(d)*16,Color(light,0.2+0.55*pulse),1)
				draw_circle(a,2,Color("#542137"))
				draw_circle(a,1,light)
	_beacon(goal,light if visited.size()==2 else Color("#81738e"))
	_compass()
	draw_rect(Rect2(0,0,384,22), Color("#171024fa"))
	_label(place.to_upper(),Vector2(9,15),288,light)
	_label("Esc  Exit",Vector2(326,15),53,GOLD)
	draw_rect(Rect2(0,216,384,24),Color("#171024fa"))
	var hint := "%d/2 samples    •    E at gold beacons" % visited.size()
	if visited.size()==2: hint = "Follow the light. E to open the deck lock."
	if message_time > 0: hint = message
	if panel == "brief": hint = "Find both beacons. Use arrows or click a straight stretch."
	if panel == "lock": hint = "Use both readings to release the gate. Esc to step back."
	if panel == "guard": hint = "Catch or beat the guard. Return via Field Kit for the echo."
	_label(hint, Vector2(10,232),365,Color.WHITE)
	if panel.is_empty(): return
	draw_rect(Rect2(0,22,384,194), Color("#14041e86"))
	draw_rect(Rect2(36,43,312,154),Color("#160e22fa"))
	draw_rect(Rect2(36,43,312,154),light,false,1)
	draw_rect(Rect2(43,50,3,139),GOLD)
	_label("HIVE SHIP    /    " + ("SYNAPSE LOCK" if panel=="lock" else place.to_upper()),Vector2(54,66),281,GOLD)
	if panel=="lock":
		for i in 2: _label(deck.clues[i],Vector2(54,89+i*20),285,Color.WHITE)
		for i in 3:
			var chosen := pressed.find(i)
			draw_rect(Rect2(54+i*92,138,88,27),GOLD if selection==i else Color("#44294b"))
			var label := str(deck.keys[i])
			if chosen >= 0: label = str(chosen+1)+"  "+label
			_label(label,Vector2(62+i*92,156),76,deep if selection==i else Color.WHITE)
		_label("Wrong order. Try again." if mistake else "Choose all three in order.  ← →   E",Vector2(54,184),282,light)
	else:
		var line: String = deck.brief if panel == "brief" else deck.result
		draw_multiline_string(font,Vector2(54,88),line,HORIZONTAL_ALIGNMENT_LEFT,279,11,6,Color.WHITE)
		_label("E    Enter deck" if panel=="brief" else "Lock saved    /    E    Face guard", Vector2(54,183),280,light)
