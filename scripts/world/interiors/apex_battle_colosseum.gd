class_name ApexBattleColosseum
extends HubInteriorBase

## Building 1: Apex Battle Colosseum (res://scenes/interiors/ApexBattleColosseum.tscn).
## Grand Gen 5-style circular stone lobby anchored in Pteros Peak with:
##  - Left Desk: Battle Tower (BattleTowerManager endless streak + leaderboard plaque + BP Shop)
##  - Center Desk: Catch & Evolve Tournaments (bracketed 8-trainer registration desk)
##  - Right Desk: Battle Dojo (BattleDojoConsole EV/stat drills & boss rematches)
##  - Side Alcoves: Quick-Heal Amber Basin + AmberBox PC Terminal

signal party_healed_at_basin
signal desk_opened(desk_id: String)

const BATTLE_TOWER_SHOP_SCENE: String = "res://ui/BattleTowerShop.tscn"
const BATTLE_SCENE_PATH: String = "res://scenes/arena_battle.tscn"

var tower_npc: StaticBody2D = null
var tournament_npc: StaticBody2D = null
var dojo_npc: StaticBody2D = null
var heal_basin: StaticBody2D = null
var pc_terminal: StaticBody2D = null
var leaderboard_plaque: StaticBody2D = null


func _ready() -> void:
	interior_id = "apex_battle_colosseum"
	zone_id = "apex_battle_colosseum"
	display_name = "APEX BATTLE COLOSSEUM"
	habitat_subtitle = "TOWER, TOURNAMENTS & DOJO"
	habitat_id = "obsidian_badlands"
	room_size = Vector2(384, 256)
	wall_thickness = 40.0
	floor_primary = Color("#2C2A31")
	floor_secondary = Color("#36333C")
	wall_color = Color("#1B1920")
	trim_bronze = Color("#C49450")
	accent_gold = Color("#FFBE3B")
	allow_follower = true
	super._ready()
	_sync_dynamic_return_portal()


func _sync_dynamic_return_portal() -> void:
	if GameState == null or not GameState.has_last_building_exit():
		return
	var exit_scene := str(GameState.last_building_exit.get("scene_path", "")).strip_edges()
	var exit_portal := get_node_or_null("Warps/ExitPortal")
	if exit_portal == null or exit_scene.is_empty():
		return
	if exit_scene.contains("rimwatch_camp"):
		exit_portal.set("target_scene_path", "res://scenes/overworld/rimwatch_camp.tscn")
		exit_portal.set("target_zone_id", "rimwatch_camp")
		exit_portal.set("target_spawn_id", "RimwatchCampSpawn")
		exit_portal.set("zone_display_name", "CAMP CRETACEA")
		exit_portal.set("habitat_subtitle", "CALDERA RIM ENDGAME HUB")
		exit_portal.set("target_habitat_id", "obsidian_peak")


func _draw_room_architecture(canvas: CanvasItem, rect: Rect2, anim_time: float) -> void:
	super._draw_room_architecture(canvas, rect, anim_time)
	# Grand Gen 5 circular carved-stone arena lobby floor inlay
	var center := Vector2(0, 12)
	var outer_r := 76.0
	var mid_r := 54.0
	var inner_r := 26.0
	canvas.draw_circle(center, outer_r, Color("#242129"))
	canvas.draw_arc(center, outer_r, 0.0, TAU, 48, Color("#B8894A"), 2.0)
	canvas.draw_circle(center, mid_r, Color("#332D36"))
	canvas.draw_arc(center, mid_r, 0.0, TAU, 40, Color("#FFBE3B"), 1.0)
	canvas.draw_circle(center, inner_r, Color("#4D2329"))
	canvas.draw_arc(center, inner_r, 0.0, TAU, 32, Color("#D8A648"), 1.5)
	# Crimson grand runner from south door into the center medallion & north desks
	canvas.draw_rect(Rect2(-18, -52, 36, 178), Color("#6E222A"), true)
	canvas.draw_rect(Rect2(-16, -52, 32, 178), Color("#943038"), false, 1.0)
	canvas.draw_rect(Rect2(-132, -48, 264, 18), Color("#6E222A"), true)
	# Side alcove stone trim mats (West Heal Basin & East AmberBox PC)
	canvas.draw_rect(Rect2(-176, 16, 68, 56), Color("#242028"), true)
	canvas.draw_rect(Rect2(-176, 16, 68, 56), Color("#FFBE3B"), false, 1.0)
	canvas.draw_rect(Rect2(108, 16, 68, 56), Color("#202630"), true)
	canvas.draw_rect(Rect2(108, 16, 68, 56), Color("#48CAE4"), false, 1.0)
	# North gallery carved-bronze archway banners
	var banner_cols: Array[Color] = [Color("#D49B34"), Color("#C83440"), Color("#3298C8")]
	var banner_xs: Array[float] = [-108.0, 0.0, 108.0]
	for i in range(3):
		var bx := banner_xs[i]
		canvas.draw_rect(Rect2(bx - 24, rect.position.y + 6, 48, 26), Color("#282120"), true)
		canvas.draw_rect(Rect2(bx - 22, rect.position.y + 8, 44, 22), banner_cols[i].darkened(0.45), true)
		canvas.draw_rect(Rect2(bx - 24, rect.position.y + 6, 48, 26), banner_cols[i], false, 1.0)
	# Animated amber crown emblem at circle center
	var glow := 0.65 + 0.35 * sin(anim_time * 3.2)
	canvas.draw_rect(Rect2(-6, 6, 12, 12), Color(1.0, 0.78, 0.25, glow), true)
	canvas.draw_rect(Rect2(-3, 9, 6, 6), Color("#FFF8D6"), true)


func _populate_interior() -> void:
	var layout := preload("res://scripts/hd2d/frontier_plan.gd").lobby()
	# 1. Left Desk — Battle Tower (Commander Hal + Streak Leaderboard Plaque)
	add_hub_prop("BattleTowerDesk", layout.tower, Vector2(64, 16), "desk_tower", "BATTLE TOWER", open_battle_tower_desk)
	tower_npc = add_hub_npc("CommanderHal", layout.tower + Vector2.UP*20, "rowan", Vector2.DOWN, "TOWER DESK", open_battle_tower_desk)
	leaderboard_plaque = add_hub_prop("TowerLeaderboardPlaque", layout.plaque, Vector2(22, 18), "plaque_lit", "STREAK", inspect_leaderboard_plaque)

	# 2. Center Desk — Catch & Evolve Tournaments (Director Mireia)
	add_hub_prop("TournamentDesk", layout.cup, Vector2(72, 16), "desk_tournament", "TOURNAMENTS", open_tournament_desk)
	tournament_npc = add_hub_npc("DirectorMireia", layout.cup + Vector2.UP*20, "odessa", Vector2.DOWN, "CATCH & EVOLVE", open_tournament_desk)

	# 3. Right Desk — Battle Dojo (Master Kenji)
	add_hub_prop("BattleDojoDesk", layout.dojo, Vector2(64, 16), "desk_dojo", "BATTLE DOJO", open_battle_dojo_desk)
	dojo_npc = add_hub_npc("MasterKenji", layout.dojo + Vector2.UP*20, "dojo_master", Vector2.DOWN, "DOJO MASTER", open_battle_dojo_desk)

	# 4. Side Alcoves — Quick-Heal Amber Basin (West) & AmberBox PC Terminal (East)
	heal_basin = add_hub_prop("QuickHealAmberBasin", layout.basin, Vector2(32, 24), "amber_basin", "HEAL BASIN", use_quick_heal_basin)
	pc_terminal = add_hub_prop("ColosseumAmberBoxPC", layout.pc, Vector2(24, 24), "pc_terminal", "AMBERBOX PC", open_amber_box_pc)

	# 5. Four Carved-Bronze Lobby Braziers framing the circular arena floor
	add_hub_prop("BrazierNW", layout.lamps[0], Vector2(16, 14), "brazier", "")
	add_hub_prop("BrazierNE", layout.lamps[1], Vector2(16, 14), "brazier", "")
	add_hub_prop("BrazierSW", layout.lamps[2], Vector2(16, 14), "brazier", "")
	add_hub_prop("BrazierSE", layout.lamps[3], Vector2(16, 14), "brazier", "")

	# 6. Lively Colosseum Challengers & Companion Dinosaur energizing the Battle Frontier lobby!
	var vesp := add_hub_npc("ColosseumAceVesper", Vector2(-145, 31) if layout.camp else Vector2(-118, 12), "flint", Vector2.RIGHT, "TOWER ACE", func(_p: OverworldPlayer = null) -> void:
		show_dialogue("TOWER ACE VESPER", PackedStringArray([
			"Just cleared Floor 21 in the Battle Tower! Spend your BP at Commander Hal's desk on the left for rare Held Relics and Nature Mints!",
		]))
	)
	vesp.set("enable_stroll", true)
	vesp.set("stroll_axis", Vector2.DOWN)
	vesp.set("stroll_dist_px", 16.0)
	var nia := add_hub_npc("ColosseumTacticianNia", Vector2(145, 31) if layout.camp else Vector2(118, 12), "scout_female", Vector2.LEFT, "TACTICIAN", func(_p: OverworldPlayer = null) -> void:
		show_dialogue("TACTICIAN NIA", PackedStringArray([
			"The center desk hosts fast 3-round Catch & Evolve Tournaments — and Master Kenji on the right runs EV drills and Superboss rematches!",
		]))
	)
	nia.set("enable_stroll", true)
	nia.set("stroll_axis", Vector2.DOWN)
	nia.set("stroll_dist_px", 16.0)
	var pip := add_hub_npc("ColosseumRookiePip", Vector2(-46, 78), "youngster", Vector2.UP, "FAN PIP", func(_p: OverworldPlayer = null) -> void:
		show_dialogue("COLOSSEUM FAN PIP", PackedStringArray([
			"WHOA! Look at that glowing golden crown in the floor medallion! If your squad gets worn out, the Amber Heal Basin is right on the west side!",
		]))
	)
	pip.set("enable_stroll", true)
	pip.set("stroll_axis", Vector2.RIGHT)
	pip.set("stroll_dist_px", 14.0)
	var col_pet := AmbientTownCreature.new()
	col_pet.name = "ColosseumMascotSpinosurge"
	col_pet.species_id = "spinosurge"
	col_pet.display_name = "Colosseum Spinosurge"
	col_pet.behavior = "sniff"
	col_pet.sprite_height_m = 0.94
	col_pet.facing_flip_h = true
	col_pet.position = Vector2(54.0, 76.0)
	col_pet.flavor_lines = PackedStringArray([
		"A proud veteran Spinosurge flexes its glowing hydro-sail beside the Colosseum carpet, ready for its next Tower streak!",
	])
	ysort_entities.add_child(col_pet)
	_hub_ambient_creatures.append(col_pet)


func open_battle_tower_desk(_actor: OverworldPlayer = null) -> ColosseumDeskModal:
	desk_opened.emit("tower")
	var modal := ColosseumDeskModal.new("tower")
	modal.bp_shop_requested.connect(_open_bp_shop)
	open_modal(modal)
	return modal


func _open_bp_shop() -> void:
	if ResourceLoader.exists(BATTLE_TOWER_SHOP_SCENE):
		var ps := ResourceLoader.load(BATTLE_TOWER_SHOP_SCENE) as PackedScene
		if ps != null:
			open_modal(ps.instantiate())


func open_tournament_desk(_actor: OverworldPlayer = null) -> ColosseumDeskModal:
	desk_opened.emit("tournament")
	var modal := ColosseumDeskModal.new("tournament")
	open_modal(modal)
	return modal


func open_battle_dojo_desk(_actor: OverworldPlayer = null) -> BattleDojoConsole:
	desk_opened.emit("dojo")
	var console := BattleDojoConsole.new()
	console.bout_selected.connect(func(ctx: Dictionary) -> void:
		if GameState != null:
			var cur_path := str(scene_file_path)
			var p_pos := player.global_position if is_instance_valid(player) else Vector2.ZERO
			var p_dir: Vector2 = player.facing_dir if is_instance_valid(player) else Vector2.DOWN
			if not cur_path.is_empty():
				GameState.snapshot_overworld_return_state(cur_path, p_pos, p_dir)
			if GameState.has_method("set_pending_battle_context"):
				GameState.call("set_pending_battle_context", ctx)
			elif "pending_battle_context" in GameState:
				GameState.set("pending_battle_context", ctx)
		close_active_modal()
		if ResourceLoader.exists(BATTLE_SCENE_PATH) and get_tree() != null:
			get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
	)
	open_modal(console)
	return console


func use_quick_heal_basin(_actor: OverworldPlayer = null) -> void:
	if GameState != null:
		GameState.heal_full_party(false)
	if AudioManager != null:
		AudioManager.play_jingle("heal_party")
	party_healed_at_basin.emit()
	show_dialogue("AMBER HEALING BASIN", PackedStringArray([
		"Warm golden amber ripples across the carved stone basin...",
		"Your entire party's HP, cooldowns, and status conditions are fully restored!",
	]))


func open_amber_box_pc(_actor: OverworldPlayer = null) -> AmberBoxUI:
	desk_opened.emit("amber_box")
	if AudioManager != null:
		AudioManager.play_sfx("pc_boot")
	var box := AmberBoxUI.new()
	open_modal(box)
	return box


func inspect_leaderboard_plaque(_actor: OverworldPlayer = null) -> void:
	var best: int = GameState.tower_best_streak if GameState != null else 0
	var bp: int = GameState.battle_points if GameState != null else 0
	show_dialogue("BATTLE TOWER LEADERBOARD", PackedStringArray([
		"CHAMPION RECORD — Personal Best Streak: %d Floors | Active BP: %d." % [best, bp],
		"Reach Floor 7, 14, and 21 to challenge the Tower Tycoon for bonus Relic Shards!",
	]))
