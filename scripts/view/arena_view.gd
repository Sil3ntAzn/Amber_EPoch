class_name ArenaView
extends Node2D

## Complete visual presentation & HUD layer for BattleSim matching BATTLE_MECHANICS_EXPORT.md.
## Renders:
##   - Scaled 1360x748 volcanic jungle arena onto the 384x240 DS viewport
##   - Sliced Mesozoic/Legendary sprites + energy auras & guard shield bubbles
##   - Traveling projectiles, glowing beams, and 1.5s Mid-Arena Beam Clashes
##   - Beveled top HP bars with warm-white 0.35s/0.45s lag trail + Energy bars
##   - B2W2 slide-in Ability Callout plaques
##   - Bottom beveled move cards ([1]–[3] + effectiveness pills & ★ READY!)
##   - Anti-overlap floating damage numbers (74px X / 22px Y nudge +24px)

var sim: BattleSim
var _accum: float = 0.0
var _hitstop: float = 0.0
var _shake: float = 0.0
var _floating_labels: Array[Dictionary] = []
var _hp_trails: Dictionary = {}
var _ability_plaques: Array[Dictionary] = []
var _sprite_textures: Dictionary = {}

const ARENA_SCALE_X := 384.0 / 1360.0
const ARENA_SCALE_Y := 178.0 / 748.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	GameState.reset_battle_rewards()
	GameState.clear_weather()
	GameState.clear_terrain()
	GameState.reset_battle_hazards()
	if not GameState.party_leveled_up.is_connected(_on_party_leveled_up):
		GameState.party_leveled_up.connect(_on_party_leveled_up)
	if not GameState.party_evolution_prevented.is_connected(_on_party_evolution_prevented):
		GameState.party_evolution_prevented.connect(_on_party_evolution_prevented)
	sim = BattleSim.new()
	sim.load_default_config()
	_demo_spawn_from_mesozoic_dex()


func _exit_tree() -> void:
	if GameState.party_leveled_up.is_connected(_on_party_leveled_up):
		GameState.party_leveled_up.disconnect(_on_party_leveled_up)
	if GameState.party_evolution_prevented.is_connected(_on_party_evolution_prevented):
		GameState.party_evolution_prevented.disconnect(_on_party_evolution_prevented)


func _on_party_leveled_up(_party_index: int, new_level: int, _stat_gains: Dictionary) -> void:
	_spawn_floating_text("player_0", "LEVEL UP! LV.%d!" % new_level, Color(0.50, 0.98, 0.78))


func _on_party_evolution_prevented(_party_index: int, reason: String) -> void:
	var msg := "EVERSTONE STOPPED EVO!" if reason == "everstone" else "EVO PREVENTED!"
	_spawn_floating_text("player_0", msg, Color(0.85, 0.88, 0.96))

func _demo_spawn_from_mesozoic_dex() -> void:
	var dex_path := "res://data/mesozoic_dex_151.json"
	if not FileAccess.file_exists(dex_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(dex_path))
	if not (parsed is Dictionary):
		return
	var list: Array = parsed.get("species", [])
	if list.size() >= 147:
		# Showcase Quetzalquaza (#147 Ancient Primal Rayquaza) vs Aurevoir (#146 Primal Gardevoir)!
		var p_sp: Dictionary = list[146] # #147 Quetzalquaza
		var e_sp: Dictionary = list[145] # #146 Aurevoir
		sim.add_unit("player_0", 0, p_sp, Vector2(360, 420))
		sim.add_unit("enemy_0", 1, e_sp, Vector2(980, 420))
		_sprite_textures["player_0"] = BW2SpriteAtlas.get_species_texture("quetzalquaza")
		_sprite_textures["enemy_0"] = BW2SpriteAtlas.get_species_texture("aurevoir")
		if _sprite_textures["player_0"] == null:
			_try_load_sprite("player_0", "res://assets/sprites/quetzalquaza.png")
		if _sprite_textures["enemy_0"] == null:
			_try_load_sprite("enemy_0", "res://assets/sprites/aurevoir.png")

func _try_load_sprite(uid: String, path: String) -> void:
	if ResourceLoader.exists(path):
		_sprite_textures[uid] = load(path)

func _process(delta: float) -> void:
	_forward_inputs()
	if _hitstop > 0.0:
		_hitstop = maxf(0.0, _hitstop - delta)
		return

	_accum += delta
	while _accum >= BattleSim.FIXED_DT:
		sim.step(BattleSim.FIXED_DT)
		_accum -= BattleSim.FIXED_DT

	for ev in sim.drain_events():
		_handle_event(ev)

	_update_polish(delta)
	queue_redraw()

func _forward_inputs() -> void:
	if Input.is_action_just_pressed("ui_focus_next"):
		sim.toggle_manual()
	sim.manual_steer = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if InputMap.has_action("dodge") and Input.is_action_just_pressed("dodge"):
		sim.input_dash("player_0", sim.manual_steer)
	if (InputMap.has_action("guard") and Input.is_action_just_pressed("guard")) or (InputMap.has_action("guard_dodge") and Input.is_action_just_pressed("guard_dodge")):
		sim.input_brace("player_0")
	if Input.is_key_pressed(KEY_1):
		sim.input_call_move("player_0", 0)
	elif Input.is_key_pressed(KEY_2):
		sim.input_call_move("player_0", 1)
	elif Input.is_key_pressed(KEY_3):
		sim.input_call_move("player_0", 2)

func _handle_event(ev: Dictionary) -> void:
	match ev.get("e", ""):
		"ability":
			_ability_plaques.append({"text": "%s's %s!" % [ev.get("name", ""), ev.get("ability", "")], "life": 2.4})
		"hit":
			if ev.get("crit", false):
				_hitstop = 0.055
				_shake = 6.0
				_spawn_floating_text(ev.get("unit", ""), "CRIT! -" + str(ev["amount"]), Color.GOLD)
			elif ev.get("se", false):
				_hitstop = 0.05
				_shake = 5.0
				_spawn_floating_text(ev.get("unit", ""), "SUPER! -" + str(ev["amount"]), Color.ORANGE_RED)
			else:
				_shake = 2.5
				_spawn_floating_text(ev.get("unit", ""), "-" + str(ev["amount"]), Color.WHITE)
		"brace_catch":
			_hitstop = 0.05
			_spawn_floating_text(ev.get("unit", ""), "PERFECT BRACE!", Color.GOLD)
		"beam_clash":
			_hitstop = 0.07
			_shake = 7.0
			_spawn_floating_text("", "BEAM CLASH!", Color.YELLOW)
		"clash":
			_hitstop = float(ev.get("hitstop", 0.06))
			_shake = 4.5
		"over":
			if int(ev.get("winner", -1)) == 0:
				var exp_res := GameState.award_party_exp(0, 120, true)
				var exp_total: int = int(exp_res.get("total", 0))
				if exp_total > 0:
					var exp_lbl := "+%d EXP (x1.5!)" % exp_total if bool(exp_res.get("boosted", false)) else "+%d EXP" % exp_total
					_spawn_floating_text("player_0", exp_lbl, Color.GOLD)
				GameState.award_battle_prize(250, true)
			else:
				if not GameState.party.is_empty():
					GameState.party[0]["hp"] = 0
				if GameState.is_party_wiped():
					GameState.trigger_white_out("res://scenes/overworld.tscn")

func _spawn_floating_text(unit_id: String, text: String, col: Color) -> void:
	var pos := Vector2(192, 90)
	for u in sim.units:
		if u["id"] == unit_id:
			pos = _to_screen(u["pos"]) + Vector2(0, -24)
			break
	for lbl in _floating_labels:
		if absf(lbl["pos"].x - pos.x) < 74.0 and absf(lbl["pos"].y - pos.y) < 22.0:
			pos.y -= 24.0
	_floating_labels.append({"pos": pos, "text": text, "color": col, "life": 1.0})

func _update_polish(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 24.0)
	for i in range(_floating_labels.size() - 1, -1, -1):
		_floating_labels[i]["life"] -= delta
		_floating_labels[i]["pos"].y -= delta * 18.0
		if _floating_labels[i]["life"] <= 0.0:
			_floating_labels.remove_at(i)
	for i in range(_ability_plaques.size() - 1, -1, -1):
		_ability_plaques[i]["life"] -= delta
		if _ability_plaques[i]["life"] <= 0.0:
			_ability_plaques.remove_at(i)

	for u in sim.units:
		var uid: String = u["id"]
		if not _hp_trails.has(uid):
			_hp_trails[uid] = {"trail": float(u["hp"]), "hold": 0.0}
		var tr: Dictionary = _hp_trails[uid]
		if float(u["hp"]) < tr["trail"]:
			if tr["hold"] <= 0.0:
				tr["hold"] = 0.35
			else:
				tr["hold"] = maxf(0.0, tr["hold"] - delta)
				if tr["hold"] <= 0.0:
					tr["trail"] = move_toward(tr["trail"], float(u["hp"]), (float(u["max_hp"]) / 0.45) * delta)
		else:
			tr["trail"] = float(u["hp"])

func _to_screen(p: Vector2) -> Vector2:
	return Vector2(p.x * ARENA_SCALE_X, 24.0 + p.y * ARENA_SCALE_Y)

func _draw() -> void:
	var shake_off := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	# Background sky + Mesozoic jungle arena floor
	draw_rect(Rect2(0, 0, 384, 96), Color(0.07, 0.25, 0.28))
	draw_rect(Rect2(0, 96, 384, 92), Color(0.19, 0.44, 0.22))
	draw_rect(Rect2(24, 104, 336, 72), Color(0.42, 0.34, 0.24, 0.7))

	# Draw Units
	for u in sim.units:
		if u["fainted"]:
			continue
		var sp := _to_screen(u["pos"]) + shake_off
		draw_circle(sp + Vector2(0, 14), 16.0, Color(0, 0, 0, 0.35))
		if _sprite_textures.has(u["id"]):
			var tex: Texture2D = _sprite_textures[u["id"]]
			draw_texture_rect(tex, Rect2(sp - Vector2(26, 28), Vector2(52, 46)), false, Color.WHITE if u["hurt_timer"] <= 0.0 else Color(2, 2, 2, 1))
		else:
			draw_circle(sp, 14.0, Color.ORANGE if u["team"] == 0 else Color.MEDIUM_PURPLE)
		if u["brace_timer"] > 0.0:
			draw_arc(sp, 22.0, 0, TAU, 24, Color.GOLD, 2.0)

	# Draw Projectiles & Beams
	for pr in sim.projectiles:
		var p1 := _to_screen(pr["pos"]) + shake_off
		if pr["kind"] == "beam":
			var p0 := _to_screen(pr["origin"]) + shake_off
			draw_line(p0, p1, Color.GOLD, 6.0)
			draw_line(p0, p1, Color.WHITE, 2.0)
		else:
			draw_circle(p1, 5.0, Color.ORANGE_RED)
			draw_circle(p1, 2.5, Color.WHITE)

	# Draw 1.5s Beam Clash!
	if not sim.active_beam_clash.is_empty():
		var cp := _to_screen(sim.active_beam_clash["pos"]) + shake_off
		draw_circle(cp, 14.0, Color.YELLOW)
		draw_circle(cp, 7.0, Color.WHITE)

	# Top Beveled HP + Warm-White Trail + Energy HUD
	var font := ThemeDB.fallback_font
	for idx in range(mini(2, sim.units.size())):
		var u: Dictionary = sim.units[idx]
		var x := 8.0 if idx == 0 else 224.0
		draw_rect(Rect2(x, 6, 152, 30), Color(0.08, 0.07, 0.06, 0.92))
		draw_rect(Rect2(x, 6, 152, 30), Color(0.85, 0.55, 0.12), false, 1.0)
		draw_string(font, Vector2(x + 6, 16), "%s" % u["name"], HORIZONTAL_ALIGNMENT_LEFT, 140, 9, Color(0.99, 0.95, 0.78))
		var max_hp := maxf(1.0, float(u["max_hp"]))
		var hp_r := clampf(float(u["hp"]) / max_hp, 0.0, 1.0)
		var tr_r := clampf(float(_hp_trails.get(u["id"], {}).get("trail", u["hp"])) / max_hp, 0.0, 1.0)
		draw_rect(Rect2(x + 6, 20, 140, 6), Color(0.18, 0.16, 0.15))
		draw_rect(Rect2(x + 6, 20, 140.0 * tr_r, 6), Color(0.98, 0.94, 0.88)) # Warm white lag trail!
		var hp_col := Color(0.14, 0.78, 0.36) if hp_r > 0.5 else (Color(0.95, 0.62, 0.1) if hp_r > 0.22 else Color(0.92, 0.24, 0.24))
		draw_rect(Rect2(x + 6, 20, 140.0 * hp_r, 6), hp_col)
		# Energy Bar (0-100)
		var e_r := clampf(float(u["energy"]) / 100.0, 0.0, 1.0)
		draw_rect(Rect2(x + 6, 29, 140, 4), Color(0.12, 0.15, 0.2))
		draw_rect(Rect2(x + 6, 29, 140.0 * e_r, 4), Color.GOLD if e_r >= 1.0 else Color.DEEP_SKY_BLUE)

	# Bottom Move Cards Strip ([1]–[3] + Energy Ready Indicator)
	draw_rect(Rect2(0, 188, 384, 52), Color(0.06, 0.05, 0.05, 0.96))
	draw_line(Vector2(0, 188), Vector2(384, 188), Color(0.9, 0.6, 0.1), 2.0)
	if sim.units.size() > 0:
		var pu: Dictionary = sim.units[0]
		for mi in range(mini(3, pu["moves"].size())):
			var mv: Dictionary = pu["moves"][mi]
			var cx := 8.0 + mi * 124.0
			var ready: bool = pu["move_cds"][mi] <= 0.0 and pu["energy"] >= float(mv.get("energy_cost", 0.0))
			draw_rect(Rect2(cx, 194, 118, 38), Color(0.14, 0.13, 0.12))
			draw_rect(Rect2(cx, 194, 118, 38), Color.GOLD if ready else Color(0.35, 0.33, 0.3), false, 1.5 if ready else 1.0)
			draw_string(font, Vector2(cx + 5, 208), "[%d] %s" % [mi + 1, mv["name"]], HORIZONTAL_ALIGNMENT_LEFT, 108, 9, Color.WHITE)
			var tag := "★ READY!" if (ready and float(mv.get("energy_cost", 0)) > 0) else ("%s" % mv["type"])
			draw_string(font, Vector2(cx + 5, 224), tag, HORIZONTAL_ALIGNMENT_LEFT, 108, 8, Color.GOLD if tag.begins_with("★") else Color.LIGHT_GRAY)

	# B2W2 Slide-In Ability Callout Plaque
	if _ability_plaques.size() > 0:
		var pl: Dictionary = _ability_plaques[0]
		draw_rect(Rect2(8, 42, 168, 16), Color(0.08, 0.1, 0.14, 0.92))
		draw_rect(Rect2(8, 42, 4, 16), Color.GOLD)
		draw_string(font, Vector2(16, 53), pl["text"], HORIZONTAL_ALIGNMENT_LEFT, 156, 8, Color.GOLD)

	# Active Weather Badge (GameState.active_weather)
	if GameState.active_weather != GameState.Weather.NONE:
		var w_label := GameState.get_weather_label()
		if not w_label.is_empty():
			draw_rect(Rect2(162, 6, 60, 14), Color(0.08, 0.09, 0.14, 0.94))
			draw_rect(Rect2(162, 6, 60, 14), Color.GOLD, false, 1.0)
			draw_string(font, Vector2(162, 16), w_label, HORIZONTAL_ALIGNMENT_CENTER, 60, 7, Color.GOLD)

	# Anti-Overlap Floating Damage Numbers
	for lbl in _floating_labels:
		draw_string(font, lbl["pos"], lbl["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, 10, lbl["color"])
