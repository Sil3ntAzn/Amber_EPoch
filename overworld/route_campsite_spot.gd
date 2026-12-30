class_name RouteCampsiteSpot
extends StaticBody2D

## Interactive Cozy Route Campsite Clearing (res://overworld/route_campsite_spot.gd).
## Placed along outdoor routes (e.g., Route 1 — Cycad Trail) so players can rest
## between wild battles, restore party HP, watch their active party creatures idling
## around the warm campfire in 3D HD-2D, and open CampBondingUI to boost friendship!

signal campsite_rested(campsite_id: String, healed_count: int, lead_friendship: int)
signal camp_ui_opened(camp_ui: CampBondingUI)

@export var campsite_id: String = "route1_cycad_campsite"
@export var campsite_name: String = "Cycad Trail Campsite"
@export var full_heal_on_rest: bool = true
@export var friendship_rest_bonus: int = 5
@export var open_bonding_ui: bool = true

var active_camp_ui: CampBondingUI = null
var _locked_player: OverworldPlayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 2
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("route_campsite_spots"):
		add_to_group("route_campsite_spots")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(28.0, 22.0)
		col.shape = sh
		add_child(col)
	queue_redraw()


func get_interact_prompt() -> String:
	return "Rest & Bond at %s" % campsite_name


func interact(player: OverworldPlayer = null) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }

	# 1. Warm campfire rest (respects shared GameState.camp_rest_cooldown_sec to prevent heal/bond spam!)
	var healed_count: int = 0
	var rest_on_cooldown: bool = GameState.camp_rest_cooldown_sec > 0.0
	if not rest_on_cooldown:
		for i in range(GameState.party.size()):
			var mon: Dictionary = GameState.party[i]
			if bool(mon.get("is_egg", false)):
				continue
			var max_hp := maxi(1, int(mon.get("max_hp", 1)))
			var cur_hp := int(mon.get("hp", 0))
			if full_heal_on_rest:
				if cur_hp < max_hp or not str(mon.get("status", "")).is_empty():
					healed_count += 1
				mon["hp"] = max_hp
				mon["status"] = ""
			else:
				var target_hp := mini(max_hp, cur_hp + maxi(1, int(ceil(float(max_hp) * 0.65))))
				if target_hp > cur_hp:
					healed_count += 1
				mon["hp"] = target_hp
				mon["status"] = ""

		if friendship_rest_bonus > 0 and not GameState.party.is_empty():
			GameState.add_party_friendship(friendship_rest_bonus, false)
			for pi in range(GameState.party.size()):
				KindleCampfire.check_party_friendship_evolution(pi, false)
		GameState.camp_rest_cooldown_sec = GameState.CAMP_REST_COOLDOWN_DURATION
		GameState.party_healed.emit()
		GameState.party_changed.emit()

		if AudioManager != null:
			AudioManager.play_jingle("heal")
		else:
			BattleSFX.play_cue("heal", self)

	var camp_lead_m := GameState.get_first_non_egg_party_member(false) if GameState != null else {}
	var lead_fr: int = int(camp_lead_m.get("friendship", 70)) if not camp_lead_m.is_empty() else 70
	campsite_rested.emit(campsite_id, healed_count, lead_fr)

	# 2. Launch CampBondingUI so the player can Pet / Toss Toy / Cook Stew with active party!
	var launched_ui: CampBondingUI = null
	if open_bonding_ui and is_inside_tree() and not is_instance_valid(active_camp_ui):
		_locked_player = player
		if is_instance_valid(_locked_player):
			_locked_player.set_movement_locked(true)
		launched_ui = CampBondingUI.new()
		launched_ui.name = "RouteCampsiteBondingUI"
		add_child(launched_ui)
		active_camp_ui = launched_ui
		if rest_on_cooldown and launched_ui.has_method("_set_status"):
			launched_ui.call("_set_status", "Your party already rested recently (%ds left — win battles to refresh rest!)." % int(ceil(GameState.camp_rest_cooldown_sec)))
		camp_ui_opened.emit(launched_ui)
		launched_ui.camp_closed.connect(func() -> void:
			if is_instance_valid(_locked_player):
				_locked_player.set_movement_locked(false)
			_locked_player = null
			active_camp_ui = null
		, CONNECT_ONE_SHOT)

	return {
		"ok": true,
		"campsite_id": campsite_id,
		"healed_count": healed_count,
		"rest_on_cooldown": rest_on_cooldown,
		"lead_friendship": lead_fr,
		"camp_ui": launched_ui,
	}


func _draw() -> void:
	# Crisp pixel-art stone fire-ring, crossed timber logs, layered flames & warm hearth glow
	draw_circle(Vector2(0.0, 2.0), 22.0, Color(1.0, 0.56, 0.14, 0.12))
	draw_circle(Vector2(0.0, 1.0), 14.0, Color(1.0, 0.62, 0.20, 0.18))
	# Ash bed
	var ash_pts := PackedVector2Array()
	for i in range(16):
		var a := float(i) * TAU / 16.0
		ash_pts.append(Vector2(cos(a) * 10.0, 2.0 + sin(a) * 6.5))
	draw_colored_polygon(ash_pts, Color("#241F1E"))
	# Ring of carved basalt cobblestones
	for i in range(10):
		var ang := float(i) * TAU / 10.0
		var rx := cos(ang) * 10.5
		var ry := 2.0 + sin(ang) * 6.8
		draw_rect(Rect2(rx - 2.5, ry - 2.0, 5.0, 4.0), Color("#363842"))
		draw_rect(Rect2(rx - 2.0, ry - 2.0, 3.0, 1.5), Color("#6A6D78"))
	# Crossed charred logs
	draw_line(Vector2(-7.0, 3.0), Vector2(7.0, -1.0), Color("#4A2B18"), 3.0)
	draw_line(Vector2(-7.0, -1.0), Vector2(7.0, 3.0), Color("#613A21"), 3.0)
	# Layered flickering campfire flame silhouette
	var outer_flame := PackedVector2Array([
		Vector2(-5.0, 1.0), Vector2(-6.0, -4.0), Vector2(-2.0, -10.0),
		Vector2(0.0, -14.0), Vector2(3.0, -9.0), Vector2(6.0, -4.0), Vector2(5.0, 1.0),
	])
	var mid_flame := PackedVector2Array([
		Vector2(-3.5, 1.0), Vector2(-4.0, -3.5), Vector2(0.0, -10.5),
		Vector2(4.0, -3.5), Vector2(3.5, 1.0),
	])
	var core_flame := PackedVector2Array([
		Vector2(-2.0, 0.5), Vector2(-1.5, -3.5), Vector2(0.0, -6.5),
		Vector2(1.5, -3.5), Vector2(2.0, 0.5),
	])
	draw_colored_polygon(outer_flame, Color("#DF4A1B"))
	draw_colored_polygon(mid_flame, Color("#F49B26"))
	draw_colored_polygon(core_flame, Color("#FFF19C"))
	# Floating ember motes
	draw_rect(Rect2(-4.0, -14.0, 1.5, 1.5), Color("#FFBE44"))
	draw_rect(Rect2(3.5, -16.0, 1.5, 1.5), Color("#F4A236"))
