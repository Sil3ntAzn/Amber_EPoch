extends Control

signal departed(solved: bool)
const Room := preload("res://scenes/gyms/inner_chamber.gd")
const GOLD := Color("#ffcf74")
const WHITE := Color("#fff4d5")
const DARK := Color("#0d1928")
const GREEN := Color("#82f1bc")
var board: Room
var state: Dictionary
var history: Array[Dictionary] = []
var hint := false
var msg := ""
var font: Font
const MATERIALS := ["ancient_ruin", "sky_pillar", "obsidian_magma", "abyssal_cave", "abyssal_cave", "permafrost_chasm", "ancient_ruin", "solar_ziggurat"]
var masonry: Texture2D
var wall_face: Texture2D
var avatar: Texture2D
var row := 3
var previous_pause := false
var closed := false
var layer: CanvasLayer
var step_count := 0


func open(host: Node, number: int) -> void:
	board = Room.new(number)
	masonry = load("res://assets/tiles/legendary_shrines/floor_%s.png" % MATERIALS[number - 1])
	wall_face = load("res://assets/tiles/legendary_shrines/altar_step_riser.png")
	state = board.initial()
	layer = CanvasLayer.new()
	layer.name = "InnerChamber"
	layer.layer = 109
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	previous_pause = get_tree().paused
	get_tree().paused = true
	font = MesozoicUIStyle.get_pixel_font(ThemeDB.fallback_font)
	var style := "female" if GameState.trainer_gender.to_lower() == "female" else "male"
	avatar = load("res://assets/characters/bw2/player_%s_walk.png" % style)
	MesozoicUIStyle.push_modal_overlay(self)
	queue_redraw()


func _leave(won: bool) -> void:
	if closed: return
	closed = true
	MesozoicUIStyle.pop_modal_overlay(self)
	get_tree().paused = previous_pause
	departed.emit(won)
	layer.queue_free()


func move(dir: Vector2i) -> void:
	if closed: return
	if dir != Vector2i.ZERO:
		row = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP].find(dir)
	var next := board.step(state, dir)
	msg = ""
	if next != state:
		history.append(state)
		if history.size() > 512: history.pop_front()
		step_count += 1
		if next.picked < state.picked: msg = "Order lost. Z undoes."
		if next.bits != state.bits or next.picked > state.picked:
			AudioManager.play_sfx("ui_confirm")
		state = next
		if board.tile(state.pos) == "E":
			AudioManager.play_jingle("item_get")
			_leave(true)
			return
	elif board.tile(state.pos + dir) == "E":
		msg = "The stair is sealed."
	elif dir == Vector2i.ZERO:
		msg = "No mechanism here."
	queue_redraw()


func _input(event: InputEvent) -> void:
	if closed or not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed(): return
	get_viewport().set_input_as_handled()
	var key: int = event.keycode if event is InputEventKey else KEY_NONE
	if event.is_action_pressed("ui_cancel") or key == KEY_ESCAPE:
		_leave(false)
	elif key == KEY_Z or key == KEY_BACKSPACE or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X):
		if not history.is_empty():
			state = history.pop_back()
			step_count = maxi(0, step_count-1)
			msg = "One step back."
	elif key == KEY_R:
		state = board.initial()
		step_count = 0
		history.clear()
		msg = "Room reset."
	elif key == KEY_H or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y):
		hint = not hint
	elif key == KEY_E or event.is_action_pressed("ui_accept"): move(Vector2i.ZERO)
	elif key == KEY_W or event.is_action_pressed("ui_up", true): move(Vector2i.UP)
	elif key == KEY_S or event.is_action_pressed("ui_down", true): move(Vector2i.DOWN)
	elif key == KEY_A or event.is_action_pressed("ui_left", true): move(Vector2i.LEFT)
	elif key == KEY_D or event.is_action_pressed("ui_right", true): move(Vector2i.RIGHT)
	queue_redraw()


func label(pos: Vector2, text: String, tint: Color, pt := 9, w := 341) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, w, pt, tint)


func _draw() -> void:
	if board == null: return
	var accent: Color = board.spec.color
	draw_rect(Rect2(0,0,384,240), DARK)
	draw_rect(Rect2(3,3,378,234), accent.darkened(0.4), false, 1)
	for x in [3,380]:
		for y in [3,236]:
			draw_rect(Rect2(x-2,y-2,5,5),accent.darkened(0.3))
			draw_rect(Rect2(x-1,y-1,3,3),GOLD)
	draw_rect(Rect2(6,6,372,21), accent.darkened(0.74))
	label(Vector2(12,20), "TRIAL %02d   /   %s" % [board.room, str(board.spec.title).to_upper()], GOLD, 11)
	label(Vector2(297,20), "%03d STEPS" % step_count, WHITE)
	var size := mini(16, int(262.0 / board.grid[0].length()))
	var start := Vector2i(9 + (262 - size * board.grid[0].length()) / 2, 32 + (177 - size * board.grid.size()) / 2)
	var clear := board.ready_for_exit(state)
	for y in board.grid.size():
		for x in board.grid[y].length():
			var cell := Vector2i(x,y)
			var k := board.tile(cell)
			var box := Rect2(Vector2(start + cell * size), Vector2.ONE * size)
			var mid := box.get_center()
			if k == "#":
				draw_rect(box, accent.darkened(0.64))
				draw_rect(box.grow(-1), accent.darkened(0.46 if (x+y)%2 else 0.53))
				var region := Rect2(32*(x%2),32*(y%2),32,32)
				draw_texture_rect_region(masonry, box, region, Color(1,1,1,0.68))
				draw_rect(Rect2(box.position + Vector2(1,1),Vector2(size-2,2)), accent.darkened(0.24))
				if board.tile(cell + Vector2i.DOWN) != "#":
					draw_texture_rect_region(wall_face, Rect2(box.position + Vector2(0,size-5),Vector2(size,5)),Rect2((x%4)*64,0,64,64),accent.lightened(0.4))
				continue
			draw_rect(box, Color("#273745") if (x+y)%2 else Color("#23313f"))
			if board.tile(cell + Vector2i.UP) == "#":
				draw_rect(Rect2(box.position,Vector2(size,3)),Color(0,0,0,0.35))
			if board.tile(cell + Vector2i.LEFT) == "#":
				draw_rect(Rect2(box.position,Vector2(2,size)),Color(0,0,0,0.21))
			var glyph := k
			var tone := accent
			match k:
				".", "S", "O":
					if board.room == 6 and k == ".":
						draw_rect(box.grow(-1), accent.darkened(0.4))
						draw_line(mid+Vector2(-3,2), mid+Vector2(2,-3), accent,1)
					continue
				"E":
					for i in 3:
						draw_rect(Rect2(mid+Vector2(-3-i*2,-5+i*4),Vector2(6+i*4,3)),GREEN if clear else Color("#f37463"))
					continue
				"*":
					if state.bits & (1 << board.tokens.find(cell)): continue
					draw_circle(mid,9,Color(1.0,0.7,0.2,0.12))
					draw_colored_polygon(PackedVector2Array([mid+Vector2(0,-6), mid+Vector2(5,0), mid+Vector2(0,6),mid+Vector2(-5,0)]),GOLD)
					draw_rect(Rect2(mid-Vector2(2,3), Vector2(2,3)), WHITE)
					continue
				"o":
					draw_arc(mid,5,0,TAU,16,GOLD,2)
					continue
				"A","B","T","t","~","=":
					if k == "B" and board.room == 4:
						tone = GREEN if state.picked >= 2 else GOLD
					else:
						tone = GREEN if board.passable(k,state) else Color("#fa7465")
						if k in ["t","T"]: glyph = "." if board.passable(k,state) else "X"
				"p","q","r":
					tone = [Color("#9cf1fb"), GOLD,Color("#f79be1")][["p","q","r"].find(k)]
				_:
					if k.is_valid_int(): tone = GREEN if state.bits & (1 << (int(k)-1)) else WHITE
					if board.code.contains(k): tone = GREEN if board.code.find(k) < state.picked else GOLD
			draw_rect(box.grow(-1),tone.darkened(0.68))
			draw_rect(box.grow(-1),tone,false,1)
			label(mid+Vector2(-3,4),glyph,tone,10)
	if board.room == 1:
		var center := Vector2(start + state.rock * size) + Vector2.ONE * size/2
		draw_circle(center,7,Color("#55423d"))
		draw_circle(center-Vector2(0,1),6,GREEN if state.rock == board.socket else Color("#be9274"))
		draw_circle(center-Vector2(2,3),2,WHITE)
	var avatar_size := avatar.get_size()/4
	var feet := Vector2(start + state.pos*size) + Vector2(size*0.5,size)
	draw_circle(feet-Vector2(0,2),5,Color(0,0,0,0.5))
	draw_texture_rect_region(avatar,Rect2(feet-Vector2(10,19),Vector2(20,20)),Rect2(Vector2(0,row*avatar_size.y),avatar_size))
	draw_rect(Rect2(274,32,101,176),Color("#172937"))
	label(Vector2(280,46),"CLYDE'S TIP" if hint else "OBJECTIVE",accent)
	draw_multiline_string(font,Vector2(280,61),board.spec.hint if hint else board.spec.task,HORIZONTAL_ALIGNMENT_LEFT,89,9,10,WHITE)
	var status := ""
	match board.room:
		2,8: status = "Charge   +" if state.phase else "Charge   -"
		3: status = "Heat   II" if state.phase else "Heat   I"
		4: status = "Recipe  " + board.code.left(state.picked)
		5: status = "High tide" if state.phase else "Low tide"
		7:
			status = "Lit   "
			for i in 5:
				if state.bits & (1 << i): status += str(i + 1) + " "
		_: status = "Stairs sealed"
	if board.room == 8: status += "   " + board.code.left(state.picked)
	if not board.tokens.is_empty():
		for i in board.tokens.size():
			var x := 289 + i * 19
			draw_circle(Vector2(x,161),5,GOLD if state.bits & (1<<i) else Color("#385062"))
			draw_arc(Vector2(x,161),6,0,TAU,12,GOLD,1)
	label(Vector2(280,181),"EXIT OPEN" if clear else status,GREEN if clear else GOLD,9,92)
	label(Vector2(280,198),msg,WHITE,8,92)
	label(Vector2(13,226),"Arrows  Move     E  Use     Z  Undo     R  Reset     H  Hint     Esc  Leave",GOLD,9,362)
