class_name PBRealTimeBattleArena
extends Node2D

## Non-traditional PB Ranked-inspired Real-Time Action Arena Combat Manager.
## Features: Auto/Manual steering, 4 cooldown-based moves, traveling beams & projectiles,
## Mid-Arena Beam Clashes, 1.5s Dodge Dash, 0.5s Timed Guard Parry (-65% dmg + CD reset),
## Hitstop freeze frames, and Dynamic Camera Shake.

signal battle_ended(player_won: bool)
signal beam_clash_triggered(clash_position: Vector2)

@export var auto_mode: bool = true
@export var guard_window_sec: float = 0.50
@export var guard_damage_multiplier: float = 0.35
@export var dodge_cooldown_sec: float = 1.50

var player_pos := Vector2(96, 130)
var enemy_pos := Vector2(288, 130)
var player_vel := Vector2.ZERO
var enemy_vel := Vector2.ZERO

var player_hp: int = 120
var player_max_hp: int = 120
var enemy_hp: int = 120
var enemy_max_hp: int = 120

var player_guard_timer: float = 0.0
var player_guard_cd: float = 0.0
var player_dodge_timer: float = 0.0
var player_dodge_cd: float = 0.0
var hitstop_timer: float = 0.0

var move_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var active_projectiles: Array[Dictionary] = []
var active_clash: Dictionary = {}

func _process(delta: float) -> void:
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	player_guard_timer = maxf(0.0, player_guard_timer - delta)
	player_guard_cd = maxf(0.0, player_guard_cd - delta)
	player_dodge_timer = maxf(0.0, player_dodge_timer - delta)
	player_dodge_cd = maxf(0.0, player_dodge_cd - delta)
	for i in range(move_cooldowns.size()):
		move_cooldowns[i] = maxf(0.0, move_cooldowns[i] - delta)

	var guard_pressed := (InputMap.has_action("guard") and Input.is_action_just_pressed("guard")) or (InputMap.has_action("guard_dodge") and Input.is_action_just_pressed("guard_dodge"))
	if guard_pressed:
		trigger_guard()
	if InputMap.has_action("dodge") and Input.is_action_just_pressed("dodge"):
		trigger_dodge()

	_update_movement(delta)
	_update_projectiles_and_clashes(delta)
	queue_redraw()

func trigger_guard() -> void:
	if player_guard_cd <= 0.0:
		player_guard_timer = guard_window_sec
		player_guard_cd = 2.8

func trigger_dodge() -> void:
	if player_dodge_cd <= 0.0:
		player_dodge_cd = dodge_cooldown_sec
		player_dodge_timer = 0.25
		var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if dir.length() < 0.1:
			dir = Vector2(-1, 0)
		player_vel = dir.normalized() * 195.0

func fire_move(owner_id: String, kind: String, power: float, color: Color, slot_idx: int = 0, cooldown: float = 3.0) -> void:
	if owner_id == "player":
		if move_cooldowns[slot_idx] > 0.0:
			return
		move_cooldowns[slot_idx] = cooldown
	var origin := player_pos if owner_id == "player" else enemy_pos
	var target := enemy_pos if owner_id == "player" else player_pos
	var dir := (target - origin).normalized()
	active_projectiles.append({
		"owner": owner_id,
		"kind": kind, # "beam" | "proj" | "lunge"
		"origin": origin,
		"pos": origin + dir * 18.0,
		"vel": dir * (210.0 if kind == "beam" else 165.0),
		"power": power,
		"color": color,
		"life": 0.9,
	})

func _update_movement(delta: float) -> void:
	if not auto_mode:
		var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		player_vel += inp * 340.0 * delta
	player_pos = (player_pos + player_vel * delta).clamp(Vector2(40, 80), Vector2(344, 165))
	player_vel *= pow(0.08, delta)

func _update_projectiles_and_clashes(delta: float) -> void:
	for i in range(active_projectiles.size() - 1, -1, -1):
		var pr: Dictionary = active_projectiles[i]
		pr["pos"] += pr["vel"] * delta
		pr["life"] -= delta
		if pr["life"] <= 0.0:
			active_projectiles.remove_at(i)
			continue

		# Check Mid-Arena Beam Clash!
		if pr["kind"] == "beam" and active_clash.is_empty():
			for j in range(i - 1, -1, -1):
				var other: Dictionary = active_projectiles[j]
				if other["owner"] != pr["owner"] and other["kind"] == "beam":
					if pr["pos"].distance_to(other["pos"]) < 32.0:
						var mid: Vector2 = (pr["pos"] + other["pos"]) * 0.5
						active_clash = {
							"pos": mid,
							"p_power": pr["power"] if pr["owner"] == "player" else other["power"],
							"e_power": other["power"] if pr["owner"] == "player" else pr["power"],
							"timer": 1.0,
						}
						beam_clash_triggered.emit(mid)
						active_projectiles.remove_at(i)
						active_projectiles.remove_at(j)
						return

		# Check target impact
		var target_pos := enemy_pos if pr["owner"] == "player" else player_pos
		if pr["pos"].distance_to(target_pos) < 24.0:
			var dmg := int(pr["power"] * 0.28)
			if pr["owner"] == "enemy":
				if player_dodge_timer > 0.0:
					active_projectiles.remove_at(i)
					continue
				if player_guard_timer > 0.0:
					dmg = max(1, int(dmg * guard_damage_multiplier))
					if not auto_mode:
						player_guard_cd = 0.0 # Manual parry immediately refreshes Guard!
				player_hp = max(0, player_hp - dmg)
			else:
				enemy_hp = max(0, enemy_hp - dmg)
				hitstop_timer = 0.05
			active_projectiles.remove_at(i)
			if enemy_hp <= 0:
				battle_ended.emit(true)
			elif player_hp <= 0:
				battle_ended.emit(false)
