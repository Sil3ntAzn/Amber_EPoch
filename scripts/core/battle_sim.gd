class_name BattleSim
extends RefCounted

## Pure, node-free fixed-tick (60 Hz / dt=0.016667s) simulation core matching
## Pokemon: Amber Epoch's BATTLE_MECHANICS_EXPORT.md contract.
## Emits structured event dictionaries into `events` every tick; zero SceneTree coupling.

const FIXED_DT: float = 0.016667

var cfg: Dictionary = {}
var type_chart: Dictionary = {}
var events: Array[Dictionary] = []
var units: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var active_beam_clash: Dictionary = {}

var weather: String = "clear"
var weather_timer: float = 0.0
var elapsed: float = 0.0
var is_over: bool = false
var winner_team: int = -1

# Player manual state (Tab toggles manual/auto)
var manual_mode: bool = false
var manual_steer: Vector2 = Vector2.ZERO
var player_style: String = "balanced"
var style_cd: float = 0.0

func _init(combat_config: Dictionary = {}) -> void:
	cfg = combat_config

func load_default_config() -> void:
	if FileAccess.file_exists("res://data/combat.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/combat.json"))
		if parsed is Dictionary:
			cfg = parsed
	if FileAccess.file_exists("res://data/types.json"):
		var tp = JSON.parse_string(FileAccess.get_file_as_string("res://data/types.json"))
		if tp is Dictionary:
			type_chart = tp.get("chart", {})

func get_type_effectiveness(move_type: String, defender_types: Array) -> float:
	var norm_mv := move_type.strip_edges().capitalize()
	var row: Dictionary = type_chart.get(move_type, type_chart.get(norm_mv, {}))
	var mult := 1.0
	for dt in defender_types:
		var raw_dt := str(dt).strip_edges()
		var norm_dt := raw_dt.capitalize()
		var m := float(row.get(raw_dt, row.get(norm_dt, 1.0)))
		if weather == "delta_stream" and norm_dt == "Flying" and m > 1.0:
			m = 1.0
		mult *= m
	return mult

func add_unit(unit_id: String, team: int, species: Dictionary, pos: Vector2) -> Dictionary:
	var st: Dictionary = species.get("base_stats", {"hp": 80, "atk": 80, "def": 80, "spa": 80, "spd": 80, "spe": 80})
	var max_hp := int(st["hp"]) * 2 + 40
	var u := {
		"id": unit_id,
		"team": team,
		"name": species.get("name", unit_id),
		"types": species.get("types", ["Normal"]),
		"ability": species.get("ability", ""),
		"hp": max_hp,
		"max_hp": max_hp,
		"atk": int(st["atk"]),
		"def": int(st["def"]),
		"spa": int(st["spa"]),
		"spd": int(st["spd"]),
		"spe": int(st["spe"]),
		"stages": {"atk": 0, "def": 0, "spd": 0},
		"energy": float(cfg.get("energy", {}).get("start", 20.0)),
		"guard_meter": 100.0,
		"guard_active": false,
		"brace_timer": 0.0,
		"brace_cd": 0.0,
		"brace_bonus_window": 0.0,
		"dodge_timer": 0.0,
		"invuln_timer": 0.0,
		"dodge_cd": 0.0,
		"hurt_timer": 0.0,
		"spawn_timer": float(cfg.get("movement", {}).get("spawn_time", 0.4)),
		"attack_cd": 0.8,
		"melee_active_timer": 0.0,
		"pos": pos,
		"vel": Vector2.ZERO,
		"target_id": "",
		"retarget_timer": 0.0,
		"statuses": {}, # status_name -> {timer, tick_timer, stacks}
		"moves": species.get("moves", [
			{"name": "Basic Strike", "type": species.get("types", ["Normal"])[0], "kind": "melee", "power": 45, "energy_cost": 0, "cd": 1.6},
			{"name": "Coverage Shot", "type": "Rock", "kind": "projectile", "power": 60, "energy_cost": 0, "cd": 2.8},
			{"name": species.get("signature_move", {}).get("name", "Apex Beam"), "type": species.get("types", ["Normal"])[0], "kind": "beam", "power": 110, "energy_cost": 100, "cd": 4.5},
		]),
		"move_cds": [0.0, 0.0, 0.0, 0.0],
		"fainted": false,
	}
	units.append(u)
	_emit({"e": "ability", "unit": u["id"], "ability": u["ability"], "name": u["name"]})
	Abilities.on_switch_in(self, u)
	return u

func set_style(style_name: String) -> void:
	if style_cd > 0.0:
		return
	var presets: Dictionary = cfg.get("styles", {}).get("presets", {})
	if presets.has(style_name):
		player_style = style_name
		style_cd = float(cfg.get("styles", {}).get("switch_cooldown", 2.0))
		_emit({"e": "callout", "text": "STYLE: " + style_name.to_upper()})

func toggle_manual() -> void:
	manual_mode = not manual_mode
	_emit({"e": "callout", "text": "MANUAL CONTROL" if manual_mode else "AUTO TACTICS"})

func input_dash(unit_id: String, dir: Vector2) -> void:
	var u := _get_unit(unit_id)
	if u.is_empty() or u["fainted"] or u["dodge_cd"] > 0.0:
		return
	var dash_cfg: Dictionary = cfg.get("defense", {}).get("manual_dash", {"speed": 430.0, "invulnerable": 0.25, "cooldown": 1.5})
	u["dodge_cd"] = float(dash_cfg["cooldown"])
	u["invuln_timer"] = float(dash_cfg["invulnerable"])
	u["dodge_timer"] = 0.22
	var d := dir.normalized() if dir.length() > 0.05 else Vector2(-1, 0)
	u["vel"] = d * float(dash_cfg["speed"])
	_emit({"e": "dodge", "unit": unit_id, "pos": u["pos"]})

func input_brace(unit_id: String) -> void:
	var u := _get_unit(unit_id)
	if u.is_empty() or u["fainted"] or u["brace_cd"] > 0.0:
		return
	var bcfg: Dictionary = cfg.get("defense", {}).get("brace", {"window": 0.5, "cooldown": 2.4})
	u["brace_timer"] = float(bcfg["window"]) + float(u.get("brace_bonus_window", 0.0))
	u["brace_cd"] = float(bcfg["cooldown"])
	_emit({"e": "guard_up", "unit": unit_id, "kind": "brace"})

func input_call_move(unit_id: String, slot_idx: int) -> void:
	var u := _get_unit(unit_id)
	if u.is_empty() or u["fainted"] or slot_idx < 0 or slot_idx >= u["moves"].size():
		return
	var mv: Dictionary = u["moves"][slot_idx]
	if u["move_cds"][slot_idx] > 0.0:
		return
	var cost := float(mv.get("energy_cost", 0.0))
	if u["energy"] < cost:
		return
	_execute_move(u, slot_idx)

## Fixed 60 Hz tick entry point.
func step(dt: float = FIXED_DT) -> void:
	if is_over:
		return
	elapsed += dt
	style_cd = maxf(0.0, style_cd - dt)
	_step_weather(dt)
	_step_units(dt)
	_step_beam_clash(dt)
	_step_projectiles(dt)
	_check_victory()

func drain_events() -> Array[Dictionary]:
	var out := events.duplicate()
	events.clear()
	return out

func _emit(ev: Dictionary) -> void:
	events.append(ev)

func _get_unit(unit_id: String) -> Dictionary:
	for u in units:
		if u["id"] == unit_id:
			return u
	return {}

func _stage_mult(stage: int) -> float:
	var s := clampi(stage, -2, 2)
	if s >= 0:
		return 1.0 + s * 0.5
	return 1.0 / (1.0 + absf(float(s)) * 0.5)

func _step_weather(dt: float) -> void:
	if weather == "sandstorm" or weather == "snow":
		weather_timer += dt
		if weather_timer >= 3.0:
			weather_timer = 0.0
			var imm: Array = cfg.get("weather", {}).get(weather, {}).get("immune", [])
			for u in units:
				if u["fainted"]:
					continue
				var is_immune := false
				for t in u["types"]:
					if imm.has(t):
						is_immune = true
						break
				if not is_immune:
					u["hp"] = max(0, u["hp"] - max(1, int(u["max_hp"] * 0.04)))
					_emit({"e": "hit", "unit": u["id"], "src": weather, "amount": max(1, int(u["max_hp"] * 0.04)), "type": weather, "se": false, "weak": false, "crit": false, "guarded": false})

func _step_units(dt: float) -> void:
	var arena_w := float(cfg.get("arena", {}).get("width", 1360.0))
	var arena_h := float(cfg.get("arena", {}).get("height", 748.0))
	var energy_cfg: Dictionary = cfg.get("energy", {})
	var passive_e := float(energy_cfg.get("passive_per_sec", 14.0))
	var max_e := float(energy_cfg.get("max", 100.0))

	for u in units:
		if u["fainted"]:
			continue
		u["spawn_timer"] = maxf(0.0, u["spawn_timer"] - dt)
		u["hurt_timer"] = maxf(0.0, u["hurt_timer"] - dt)
		u["brace_timer"] = maxf(0.0, u["brace_timer"] - dt)
		u["brace_cd"] = maxf(0.0, u["brace_cd"] - dt)
		u["dodge_timer"] = maxf(0.0, u["dodge_timer"] - dt)
		u["invuln_timer"] = maxf(0.0, u["invuln_timer"] - dt)
		u["dodge_cd"] = maxf(0.0, u["dodge_cd"] - dt)
		u["melee_active_timer"] = maxf(0.0, u["melee_active_timer"] - dt)
		u["energy"] = minf(max_e, u["energy"] + passive_e * dt)
		for i in range(u["move_cds"].size()):
			u["move_cds"][i] = maxf(0.0, u["move_cds"][i] - dt)

		_step_statuses(u, dt)
		if u["statuses"].has("sleep") or u["statuses"].has("freeze"):
			continue

		# Target selection & movement
		var target := _find_nearest_enemy(u)
		if not target.is_empty():
			u["target_id"] = target["id"]
			var rooted: bool = u["statuses"].has("root")
			if not rooted:
				if manual_mode and u["team"] == 0 and u == units[0]:
					u["vel"] += manual_steer * 420.0 * dt
				else:
					var diff: Vector2 = target["pos"] - u["pos"]
					var dist := diff.length()
					var pref := 260.0
					if dist > pref + 30.0:
						u["vel"] += diff.normalized() * 210.0 * dt
					elif dist < pref - 40.0:
						u["vel"] -= diff.normalized() * 150.0 * dt
					# Strafe motion
					var perp := Vector2(-diff.y, diff.x).normalized()
					u["vel"] += perp * sin(elapsed * 2.0 + float(u["team"])) * 95.0 * dt

					# Auto attack logic
					u["attack_cd"] -= dt
					if u["attack_cd"] <= 0.0:
						for slot in [2, 1, 0]:
							if slot < u["moves"].size() and u["move_cds"][slot] <= 0.0 and u["energy"] >= float(u["moves"][slot].get("energy_cost", 0.0)):
								_execute_move(u, slot)
								u["attack_cd"] = 1.25
								break

		u["pos"] = (u["pos"] + u["vel"] * dt).clamp(Vector2(60, 80), Vector2(arena_w - 60, arena_h - 80))
		u["vel"] *= pow(0.08, dt)

func _step_statuses(u: Dictionary, dt: float) -> void:
	var to_end: Array[String] = []
	for s_name in u["statuses"].keys():
		var st: Dictionary = u["statuses"][s_name]
		st["timer"] -= dt
		if s_name == "burn" or s_name == "poison":
			st["tick_timer"] -= dt
			if st["tick_timer"] <= 0.0:
				st["tick_timer"] = 1.0 if s_name == "burn" else 1.2
				var dmg: int = int(st.get("stacks", 1))
				u["hp"] = max(0, u["hp"] - dmg)
				_emit({"e": "hit", "unit": u["id"], "src": s_name, "amount": dmg, "type": s_name, "se": false, "weak": false, "crit": false, "guarded": false})
				if u["hp"] <= 0:
					_faint_unit(u)
		if st["timer"] <= 0.0:
			to_end.append(s_name)
	for s_name in to_end:
		u["statuses"].erase(s_name)
		_emit({"e": "status_end", "unit": u["id"], "status": s_name})

func _execute_move(u: Dictionary, slot_idx: int) -> void:
	var mv: Dictionary = u["moves"][slot_idx]
	u["move_cds"][slot_idx] = float(mv.get("cd", 2.0))
	u["energy"] = maxf(0.0, u["energy"] - float(mv.get("energy_cost", 0.0)))
	var target := _get_unit(u["target_id"])
	if target.is_empty():
		return
	var dir: Vector2 = (target["pos"] - u["pos"]).normalized()
	var kind: String = str(mv.get("kind", "projectile"))
	_emit({"e": "release", "unit": u["id"], "move": mv["name"], "kind": kind, "type": mv["type"]})

	if kind == "melee" or kind == "dash":
		u["vel"] = dir * 420.0
		u["melee_active_timer"] = float(cfg.get("clashes", {}).get("melee_window", 0.14))
		# Simultaneous melee clash check
		if target["melee_active_timer"] > 0.0 and u["pos"].distance_to(target["pos"]) < 95.0:
			var kb := float(cfg.get("clashes", {}).get("melee_knockback", 34.0))
			u["vel"] = -dir * kb * 8.0
			target["vel"] = dir * kb * 8.0
			_emit({"e": "clash", "kind": "melee", "pos": (u["pos"] + target["pos"]) * 0.5, "hitstop": 0.11})
			return

	projectiles.append({
		"owner_id": u["id"],
		"team": u["team"],
		"move": mv,
		"kind": kind,
		"origin": u["pos"],
		"pos": u["pos"] + dir * 28.0,
		"vel": dir * (560.0 if kind == "beam" else 420.0),
		"life": 1.6 if kind == "beam" else 1.2,
	})
	_emit({"e": "beam" if kind == "beam" else "projectile", "unit": u["id"], "pos": u["pos"], "dir": dir, "type": mv["type"]})

func _step_beam_clash(dt: float) -> void:
	if active_beam_clash.is_empty():
		return
	active_beam_clash["timer"] -= dt
	var push := float(cfg.get("clashes", {}).get("beam_push", 0.3))
	var delta_pow: float = float(active_beam_clash["p0_power"]) - float(active_beam_clash["p1_power"])
	active_beam_clash["pos"].x += delta_pow * push * dt * 8.0
	if active_beam_clash["timer"] <= 0.0:
		var win_mult := float(cfg.get("clashes", {}).get("beam_win_mult", 1.2))
		var u0_wins: bool = active_beam_clash["p0_power"] >= active_beam_clash["p1_power"]
		var winner := _get_unit(active_beam_clash["u0"] if u0_wins else active_beam_clash["u1"])
		var loser := _get_unit(active_beam_clash["u1"] if u0_wins else active_beam_clash["u0"])
		var win_move: Dictionary = active_beam_clash["m0"] if u0_wins else active_beam_clash["m1"]
		if not winner.is_empty() and not loser.is_empty():
			_apply_hit(winner, loser, win_move, win_mult)
		active_beam_clash.clear()

func _step_projectiles(dt: float) -> void:
	var clash_r := float(cfg.get("clashes", {}).get("projectile_radius", 16.0))
	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		pr["pos"] += pr["vel"] * dt
		pr["life"] -= dt
		if pr["life"] <= 0.0:
			projectiles.remove_at(i)
			continue

		# Check opposing projectile / beam clash
		var clashed := false
		for j in range(i - 1, -1, -1):
			var other: Dictionary = projectiles[j]
			if other["team"] != pr["team"]:
				if pr["kind"] == "beam" and other["kind"] == "beam" and pr["pos"].distance_to(other["pos"]) < 64.0 and active_beam_clash.is_empty():
					active_beam_clash = {
						"u0": pr["owner_id"], "u1": other["owner_id"],
						"m0": pr["move"], "m1": other["move"],
						"p0_power": float(pr["move"].get("power", 90)),
						"p1_power": float(other["move"].get("power", 90)),
						"pos": (pr["pos"] + other["pos"]) * 0.5,
						"timer": float(cfg.get("clashes", {}).get("beam_duration", 1.5)),
					}
					_emit({"e": "beam_clash", "pos": active_beam_clash["pos"], "u0": pr["owner_id"], "u1": other["owner_id"]})
					projectiles.remove_at(i)
					projectiles.remove_at(j)
					clashed = true
					break
				elif pr["pos"].distance_to(other["pos"]) < clash_r * 2.0:
					_emit({"e": "clash", "kind": "projectile", "pos": (pr["pos"] + other["pos"]) * 0.5, "hitstop": 0.06})
					projectiles.remove_at(i)
					projectiles.remove_at(j)
					clashed = true
					break
		if clashed:
			break

		# Check unit impact
		for u in units:
			if u["fainted"] or u["team"] == pr["team"]:
				continue
			if pr["pos"].distance_to(u["pos"]) < 42.0:
				var src := _get_unit(pr["owner_id"])
				if not src.is_empty():
					_apply_hit(src, u, pr["move"], 1.0)
				projectiles.remove_at(i)
				break

func _apply_hit(src: Dictionary, tgt: Dictionary, mv: Dictionary, extra_mult: float) -> void:
	if tgt["invuln_timer"] > 0.0:
		_emit({"e": "dodge", "unit": tgt["id"], "pos": tgt["pos"]})
		return

	var mtype := str(mv.get("type", "Normal"))
	var type_mult := get_type_effectiveness(mtype, tgt["types"])
	if type_mult <= 0.0:
		_emit({"e": "immune", "unit": tgt["id"], "src": src["id"], "type": mtype})
		return

	# Weather boost / Primal weather nullification
	var w_cfg: Dictionary = cfg.get("weather", {}).get(weather, {})
	if w_cfg.get("nullify", []).has(mtype):
		_emit({"e": "immune", "unit": tgt["id"], "src": weather, "type": mtype})
		return
	var w_mult := float(w_cfg.get("boost", {}).get(mtype, w_cfg.get("weaken", {}).get(mtype, 1.0)))

	var dmg_cfg: Dictionary = cfg.get("damage", {})
	var power := float(mv.get("power", 50.0))
	var atk_val := float(src["atk"]) * _stage_mult(int(src["stages"]["atk"]))
	if src["statuses"].has("burn"):
		atk_val *= 0.75
	var def_val := maxf(1.0, float(tgt["def"]) * _stage_mult(int(tgt["stages"]["def"])))

	var stab := float(dmg_cfg.get("stab_mult", 1.5)) if src["types"].has(mtype) else 1.0
	var crit := randf() < float(dmg_cfg.get("crit_chance", 0.05))
	var crit_mult := float(dmg_cfg.get("crit_mult", 1.5)) if crit else 1.0
	var abil_mult := Abilities.attack_multiplier(self, src, mv) * Abilities.defense_multiplier(self, tgt, mv)

	var raw := ((power * (atk_val / def_val)) * 0.42 + 6.0) * stab * type_mult * w_mult * crit_mult * abil_mult * extra_mult
	var guarded := false
	if tgt["brace_timer"] > 0.0:
		guarded = true
		var red := float(cfg.get("defense", {}).get("brace", {}).get("damage_reduction", 0.65))
		raw *= (1.0 - red)
		_emit({"e": "brace_catch", "unit": tgt["id"], "pos": tgt["pos"]})
		Abilities.on_brace_catch(self, tgt)

	var final_dmg: int = maxi(int(dmg_cfg.get("minimum", 1)), int(round(raw * float(dmg_cfg.get("scale", 0.75)))))
	final_dmg = Abilities.check_lethal_survive(self, tgt, final_dmg)
	tgt["hp"] = max(0, tgt["hp"] - final_dmg)
	tgt["hurt_timer"] = float(cfg.get("movement", {}).get("hurt_time", 0.22))

	# Energy gain on hit dealt (+6) and hit taken (+10)
	var e_cfg: Dictionary = cfg.get("energy", {})
	var max_e := float(e_cfg.get("max", 100.0))
	src["energy"] = minf(max_e, src["energy"] + float(e_cfg.get("on_hit_dealt", 6.0)))
	tgt["energy"] = minf(max_e, tgt["energy"] + float(e_cfg.get("on_hit_taken", 10.0)))

	# Wake on hit from Sleep / thaw Freeze
	if tgt["statuses"].has("sleep"):
		tgt["statuses"].erase("sleep")
		_emit({"e": "status_end", "unit": tgt["id"], "status": "sleep"})
	if tgt["statuses"].has("freeze"):
		tgt["statuses"].erase("freeze")
		_emit({"e": "status_end", "unit": tgt["id"], "status": "freeze"})

	_emit({
		"e": "hit",
		"unit": tgt["id"],
		"src": src["id"],
		"amount": final_dmg,
		"type": mtype,
		"se": type_mult > 1.0,
		"weak": type_mult < 1.0,
		"crit": crit,
		"guarded": guarded,
		"kind": mv.get("kind", "projectile"),
	})
	if tgt["hp"] <= 0:
		_faint_unit(tgt)

func _faint_unit(u: Dictionary) -> void:
	if u["fainted"]:
		return
	u["fainted"] = true
	_emit({"e": "faint", "unit": u["id"], "name": u["name"]})

func _find_nearest_enemy(u: Dictionary) -> Dictionary:
	var best := {}
	var best_d := 1e9
	for o in units:
		if o["fainted"] or o["team"] == u["team"]:
			continue
		var d: float = u["pos"].distance_to(o["pos"])
		if d < best_d:
			best_d = d
			best = o
	return best

func _check_victory() -> void:
	var alive_0 := 0
	var alive_1 := 0
	for u in units:
		if not u["fainted"]:
			if u["team"] == 0:
				alive_0 += 1
			else:
				alive_1 += 1
	if alive_0 == 0 or alive_1 == 0:
		is_over = true
		winner_team = 0 if alive_0 > 0 else 1
		_emit({"e": "over", "winner": winner_team})
