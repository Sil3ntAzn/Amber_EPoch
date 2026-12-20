class_name ChallengerBeacon
extends RefCounted

## Challenger Beacon (KEY_CHALLENGER_BEACON — VS Seeker equivalent) (res://scripts/core/challenger_beacon.gd).
## Charges every 100 overworld steps (persisted in GameState.challenger_beacon_steps).
## Activating it on any route pulses an expanding amber sonar ring around the player;
## nearby defeated OverworldTrainers ready for a rematch bounce with a pulsing '!!' icon
## and scale up their teams (+4 levels/trial) & gold payouts (+25%/trial) based on
## the player's current cleared Apex Trial count!

const KEY_CHALLENGER_BEACON: String = "challenger_beacon"
const CHARGE_STEPS_REQUIRED: int = 100
const LEVEL_BONUS_PER_TRIAL: int = 4
const PAYOUT_BONUS_PER_TRIAL: float = 0.25
const SONAR_RANGE_PX: float = 420.0


static func grant_beacon(auto_save: bool = false) -> bool:
	if GameState == null:
		return false
	GameState.set_flag(StoryFlags.HAS_CHALLENGER_BEACON, true, false)
	GameState.bag[KEY_CHALLENGER_BEACON] = maxi(1, int(GameState.bag.get(KEY_CHALLENGER_BEACON, 0)))
	GameState.challenger_beacon_steps = CHARGE_STEPS_REQUIRED
	if AudioManager != null:
		AudioManager.play_jingle("item_get")
	if auto_save:
		GameState.save_game()
	return true


static func has_beacon() -> bool:
	if GameState == null:
		return false
	return bool(GameState.get_flag(StoryFlags.HAS_CHALLENGER_BEACON, false)) or int(GameState.bag.get(KEY_CHALLENGER_BEACON, 0)) > 0


static func get_charge_steps() -> int:
	if GameState == null:
		return 0
	return clampi(GameState.challenger_beacon_steps, 0, CHARGE_STEPS_REQUIRED)


static func get_charge_pct() -> float:
	return float(get_charge_steps()) / float(CHARGE_STEPS_REQUIRED)


static func is_charged() -> bool:
	return get_charge_steps() >= CHARGE_STEPS_REQUIRED


static func add_charge_steps(step_count: int) -> int:
	if GameState == null or not has_beacon():
		return 0
	GameState.challenger_beacon_steps = mini(CHARGE_STEPS_REQUIRED, maxi(0, GameState.challenger_beacon_steps) + maxi(0, step_count))
	return GameState.challenger_beacon_steps


static func compute_rematch_scaling(base_level: int, base_prize: int, trials_override: int = -1) -> Dictionary:
	var trials := trials_override if trials_override >= 0 else (GameState.get_cleared_trials_count() if GameState != null else 0)
	trials = clampi(trials, 0, 8)
	var scaled_lv := clampi(base_level + trials * LEVEL_BONUS_PER_TRIAL, 5, 88)
	var payout_mult := 1.0 + float(trials) * PAYOUT_BONUS_PER_TRIAL
	var scaled_prize := maxi(base_prize, int(round(float(base_prize) * payout_mult)))
	return {
		"trials": trials,
		"level_bonus": trials * LEVEL_BONUS_PER_TRIAL,
		"scaled_level": scaled_lv,
		"payout_multiplier": payout_mult,
		"scaled_prize": scaled_prize,
	}


static func activate_in_zone(zone: Node, player: OverworldPlayer = null) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	if not has_beacon():
		return { "ok": false, "reason": "no_beacon", "message": "You don't own the Challenger Beacon yet." }
	if not is_charged():
		var left := CHARGE_STEPS_REQUIRED - get_charge_steps()
		return {
			"ok": false,
			"reason": "not_charged",
			"steps_remaining": left,
			"message": "Challenger Beacon needs %d more steps to charge (%d/%d)." % [left, get_charge_steps(), CHARGE_STEPS_REQUIRED],
		}

	GameState.challenger_beacon_steps = 0
	var trials := GameState.get_cleared_trials_count()
	if AudioManager != null:
		AudioManager.play_sfx("conduit_arrive", 0.04, -1.5)
		AudioManager.play_sfx("ui_confirm", 0.08, -2.0)

	# Spawn expanding amber sonar ring VFX around the player!
	var sonar_spawned := false
	var origin := player.global_position if is_instance_valid(player) else Vector2.ZERO
	if is_instance_valid(zone) and zone is Node2D and zone.is_inside_tree():
		var sonar := _AmberSonarRingVFX.new()
		sonar.name = "ChallengerBeaconSonarRing"
		sonar.global_position = origin
		zone.add_child(sonar)
		sonar_spawned = true

	# Scan all OverworldTrainers in this zone and ignite rematch '!!' cues on defeated trainers!
	var activated: Array[String] = []
	if is_instance_valid(zone):
		var stack: Array[Node] = [zone]
		while not stack.is_empty():
			var cur := stack.pop_back() as Node
			if cur is OverworldTrainer:
				var tr := cur as OverworldTrainer
				var in_range := (not is_instance_valid(player)) or tr.global_position.distance_to(origin) <= SONAR_RANGE_PX
				if in_range and tr.is_defeated() and not tr.is_apex_trial:
					tr.set_challenger_beacon_rematch(true, trials)
					activated.append(tr.trainer_id)
			for ch in cur.get_children():
				stack.append(ch)

	var msg := (
		"Challenger Beacon pulsed! %d trainer(s) bounced with '!!' for a scaled rematch!" % activated.size()
		if not activated.is_empty()
		else "Challenger Beacon pulsed... No defeated trainers nearby responded."
	)
	if is_instance_valid(zone) and zone.has_method("show_ecosystem_toast"):
		zone.call("show_ecosystem_toast", msg, Color(1.0, 0.78, 0.24), 3.0)

	return {
		"ok": true,
		"activated_trainers": activated,
		"trials_cleared": trials,
		"sonar_spawned": sonar_spawned,
		"message": msg,
	}


class _AmberSonarRingVFX extends Node2D:
	var _t: float = 0.0
	const DURATION: float = 0.85

	func _ready() -> void:
		z_index = 48

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var p := clampf(_t / DURATION, 0.0, 1.0)
		var a := (1.0 - p) * 0.92
		var r1 := lerpf(8.0, 150.0, p)
		var r2 := lerpf(4.0, 102.0, clampf(p * 1.15, 0.0, 1.0))
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 40, Color(1.0, 0.76, 0.22, a), 2.4, true)
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 32, Color(1.0, 0.94, 0.56, a * 0.75), 1.4, true)
