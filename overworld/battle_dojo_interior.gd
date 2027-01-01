class_name BattleDojoInterior
extends BuildingInterior

## Walkable HD-2D Battle Dojo & Martial Training Hall (res://overworld/battle_dojo_interior.gd).
## Multi-zone Scarlet & Violet × Octopath Traveler interior:
##  - Center Sparring Mat: Woven tatami arena with crisp boundary lines & warm overhead lanterns.
##  - Equipment & Study Perimeter: Tactical Chalkboard (Type Triangle & EV/Pokérus spreads),
##    oak Training Dummies & hanging punching sandbags, folded towels rest bench, and steaming
##    Berry-Tea Hydration Station (GPUParticles3D kettle steam!).
##  - Trophy & Honor Wall: Baked pixel-art Dojo Crest plaque (ZERO Label3Ds!), framed Apex Trial
##    Emblems, swaying crimson/gold honor banners, seated Dojo Master Kenji (wired to BattleDojo),
##    and 2 sparring apprentice NPCs with their animated partner creatures!

const BATTLE_SCENE_PATH: String = "res://scenes/arena_battle.tscn"

var dojo_master: Node2D = null
var apprentice_npcs: Array[Node] = []
var partner_creatures: Array[AmbientTownCreature] = []
var chalkboard_prop: FlavorPropInteractable = null
var dummy_prop: FlavorPropInteractable = null
var banner_prop: FlavorPropInteractable = null
var tea_kettle_prop: FlavorPropInteractable = null
var anomaly_trophy_wall: Node2D = null


func _ready() -> void:
	interior_preset = "battle_dojo"
	room_size = Vector2(336.0, 216.0)
	allow_follower = true
	super._ready()
	if GameState != null and GameState.last_building_exit.is_empty():
		GameState.set_last_building_exit(
			"res://scenes/overworld/drakeperch_summit.tscn",
			Vector2(300.0, 360.0),
			Vector2.DOWN,
			"paleo_battle_dojo"
		)


func _populate_preset_contents() -> void:
	var props_root := Node2D.new()
	props_root.name = "PresetProps"
	entities_layer.add_child(props_root)
	apprentice_npcs.clear()
	partner_creatures.clear()

	# 1. Seated Dojo Master Kenji at North Honor Dais (wired to BattleDojo sparring drills!)
	var master := _DojoMasterNPC.new()
	master.name = "DojoMasterKenji"
	master.pixel_font = pixel_font
	var plan := ServicePlan.school(_resolve_active_building_id())
	_build_local_display(props_root, plan)
	if gallery:
		gallery.furnish(props_root, pixel_font)
	master.position = Vector2(0.0, -70.0)
	master.set_meta("character_role", "dojo_master")
	master.set_meta("base_facing", Vector2.DOWN)
	props_root.add_child(master)
	dojo_master = master
	apprentice_npcs.append(master)

	# 2. Two Sparring Apprentice NPCs flanking the Center Tatami Mat + Their Partner Creatures!
	var app_specs: Array[Dictionary] = [
		{
			"name": "DojoApprenticeRen",
			"title": "APPRENTICE REN",
			"role": "rowan",
			"pos": plan.ren,
			"facing": Vector2.RIGHT,
			"lines": PackedStringArray([
				"Master Kenji drilled us on 0.5s Manual Parries all morning — nail the timing on impact and your Guard resets instantly!",
				"My Velorix loves dashing across the tatami edges to bait ranged beams before lunging in.",
			]),
		},
		{
			"name": "DojoApprenticeKira",
			"title": "APPRENTICE KIRA",
			"role": "scout_female",
			"pos": plan.kira,
			"facing": Vector2.LEFT,
			"lines": PackedStringArray([
				"Check the Tactical Chalkboard on the west wall! Pairing EV drills with Amber-Strain Pokérus doubles stat growth!",
				"Grab a warm cup from the berry-tea kettle after a bout — nothing restores focus faster.",
			]),
		},
	]
	for spec in app_specs:
		var app := _DojoApprenticeNPC.new()
		app.name = str(spec["name"])
		app.speaker_title = str(spec["title"])
		app.dialogue_lines = spec["lines"] as PackedStringArray
		app.pixel_font = pixel_font
		app.position = spec["pos"] as Vector2
		app.set_meta("character_role", str(spec["role"]))
		app.set_meta("base_facing", spec["facing"] as Vector2)
		props_root.add_child(app)
		apprentice_npcs.append(app)

	# Partner Creatures cheering & warming up right beside the sparring apprentices!
	var p1 := AmbientTownCreature.new()
	p1.name = "DojoPartnerVelorix"
	p1.species_id = "velorix"
	p1.display_name = "Sparring Velorix"
	p1.behavior = "sniff"
	p1.sprite_height_m = 0.92
	p1.position = plan.first
	p1.flavor_lines = PackedStringArray([
		"Apprentice Ren's Velorix bounces on its toes beside the tatami mat, eager for the next sparring bell!",
	])
	props_root.add_child(p1)
	partner_creatures.append(p1)

	var p2 := AmbientTownCreature.new()
	p2.name = "DojoPartnerFinnyx"
	p2.species_id = "finnyx"
	p2.display_name = "Sparring Finnyx"
	p2.behavior = "sniff"
	p2.sprite_height_m = 0.88
	p2.facing_flip_h = true
	p2.position = plan.second
	p2.flavor_lines = PackedStringArray([
		"Apprentice Kira's Finnyx splashes a crisp mist arc across its whiskers, staying cool between drills!",
	])
	props_root.add_child(p2)
	partner_creatures.append(p2)

	# 3. Interactive Perimeter Equipment & Study Props ([E] FlavorPropInteractables!)
	chalkboard_prop = FlavorPropInteractable.new()
	chalkboard_prop.name = "DojoTacticalChalkboard"
	chalkboard_prop.prop_kind = "chalkboard"
	chalkboard_prop.position = Vector2(-116.0, -72.0)
	chalkboard_prop.collider_size = Vector2(44.0, 16.0)
	chalkboard_prop.pixel_font = pixel_font
	props_root.add_child(chalkboard_prop)

	dummy_prop = FlavorPropInteractable.new()
	dummy_prop.name = "DojoTrainingDummyRack"
	dummy_prop.prop_kind = "training_dummy"
	dummy_prop.position = Vector2(-132.0, -8.0)
	dummy_prop.collider_size = Vector2(22.0, 38.0)
	dummy_prop.pixel_font = pixel_font
	props_root.add_child(dummy_prop)

	banner_prop = FlavorPropInteractable.new()
	banner_prop.name = "DojoApexHonorWall"
	banner_prop.prop_kind = "apex_banners"
	banner_prop.position = Vector2(54.0, -76.0)
	banner_prop.collider_size = Vector2(36.0, 14.0)
	banner_prop.pixel_font = pixel_font
	props_root.add_child(banner_prop)

	# Anomaly Boss Trophy Room Plaques & Statues Wall (displays defeated/captured Rare Anomalies!)
	var trophy_wall := _DojoAnomalyTrophyWall.new()
	trophy_wall.name = "DojoAnomalyTrophyWall"
	trophy_wall.pixel_font = pixel_font
	trophy_wall.position = Vector2(92.0, -76.0)
	props_root.add_child(trophy_wall)
	anomaly_trophy_wall = trophy_wall

	tea_kettle_prop = FlavorPropInteractable.new()
	tea_kettle_prop.name = "DojoTeaStation"
	tea_kettle_prop.prop_kind = "tea_kettle"
	tea_kettle_prop.position = Vector2(124.0, -56.0)
	tea_kettle_prop.collider_size = Vector2(36.0, 22.0)
	tea_kettle_prop.pixel_font = pixel_font
	props_root.add_child(tea_kettle_prop)

	# Sittable Wooden Rest & Towels Bench on East Perimeter
	var rest_bench := BenchInteractable.new()
	rest_bench.name = "DojoTowelBench"
	rest_bench.bench_id = "dojo_towel_bench"
	rest_bench.position = Vector2(124.0, 48.0)
	rest_bench.bench_size = Vector2(28.0, 14.0)
	rest_bench.seat_facing = Vector2.LEFT
	rest_bench.stand_up_offset = Vector2(-22.0, 0.0)
	rest_bench.follower_seat_offset = Vector2(-18.0, 14.0)
	rest_bench.draw_2d_bench = false
	props_root.add_child(rest_bench)

	# Solid 1:1 Perimeter Prop Colliders (sandbag stand & corner potted ferns — keeps center tatami 100% open!)
	var dojo_cols := StaticBody2D.new()
	dojo_cols.name = "DojoFurnitureColliders"
	dojo_cols.collision_layer = 2
	dojo_cols.collision_mask = 0
	props_root.add_child(dojo_cols)
	for dbox in [
		Rect2(-146.0, 32.0, 24.0, 24.0), # SW punching sandbag stand
		Rect2(134.0, -24.0, 20.0, 48.0), # East bo-staff rack & hydration water-barrel station
		Rect2(-152.0, 74.0, 16.0, 16.0), # SW potted fern
		Rect2(136.0, 74.0, 16.0, 16.0),  # SE potted fern
	]:
		_add_wall_segment(dojo_cols, dbox)


func _setup_hd2d_interior_diorama(_room_kind_arg: String = "") -> void:
	if is_instance_valid(_void_backdrop):
		_void_backdrop.visible = false
	if is_instance_valid(_room_visual):
		_room_visual.visible = false
	if is_instance_valid(_exit_pad_visual):
		_exit_pad_visual.visible = false
	if is_instance_valid(entities_layer):
		entities_layer.modulate.a = 0.0
	if is_instance_valid(active_camera):
		active_camera.enabled = false
	_trial_hd2d_stage = HD2DInteriorStage.new()
	_trial_hd2d_stage.name = "HD2DInteriorStage_battle_dojo"
	add_child(_trial_hd2d_stage)
	_trial_hd2d_stage.setup_room("battle_dojo", player, null, {
		"follower": follower,
		"residence_id": _resolve_active_building_id(),
		"gallery": gallery,
		"assistants": apprentice_npcs,
		"ambient_creatures": partner_creatures,
	})


func get_anomaly_trophy_wall_summary() -> Dictionary:
	## Returns live Trophy Room statue/plaque showcase counts & titles for defeated/captured Anomaly Bosses.
	var trophies := GameState.get_anomaly_trophy_list() if GameState != null else []
	var plaques: Array[String] = []
	for t in trophies:
		plaques.append("%s (%s)" % [str(t.get("plaque", "")), str(t.get("status", "defeated")).to_upper()])
	return {
		"total_catalog": AnomalyVariantDB.ANOMALY_CATALOG.size(),
		"unlocked_count": trophies.size(),
		"plaques": plaques,
		"wall_ready": is_instance_valid(anomaly_trophy_wall),
	}


class _DojoAnomalyTrophyWall extends StaticBody2D:
	var pixel_font: Font
	var _overlay: CanvasLayer = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(30.0, 14.0)
		col.shape = sh
		add_child(col)

	func interact(_p: OverworldPlayer = null) -> Dictionary:
		var trophies := GameState.get_anomaly_trophy_list() if GameState != null else []
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.04, -3.0)
		var lines: PackedStringArray = PackedStringArray()
		if trophies.is_empty():
			lines.append("ANOMALY TROPHY GALLERY: 0/%d Statues & Plaques unlocked." % AnomalyVariantDB.ANOMALY_CATALOG.size())
			lines.append("Defeat or capture rare Eclipse, Primal Rift, Armored, and Crystal Anomalies to enshrine their trophies here!")
		else:
			lines.append("ANOMALY TROPHY GALLERY (%d/%d):" % [trophies.size(), AnomalyVariantDB.ANOMALY_CATALOG.size()])
			for tr in trophies:
				var vk := str(tr.get("variant", ""))
				lines.append("• %s %s — [%s]" % [
					AnomalyVariantDB.get_badge_text(vk),
					str(tr.get("plaque", tr.get("title", "Anomaly Trophy"))),
					str(tr.get("status", "defeated")).to_upper(),
				])
		var summary_text := "\n".join(lines)
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			_show_trophy_banner(summary_text)
		return {
			"ok": true,
			"speaker": "ANOMALY TROPHY GALLERY",
			"unlocked_count": trophies.size(),
			"text": summary_text,
		}

	func _show_trophy_banner(txt: String) -> void:
		if is_instance_valid(_overlay):
			_overlay.queue_free()
			_overlay = null
		HD2DDialogueBox.show_quick_dialogue(self, "ANOMALY TROPHY GALLERY", txt)


class _DojoMasterNPC extends StaticBody2D:
	var pixel_font: Font
	var _overlay: CanvasLayer = null
	var _active_player: OverworldPlayer = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(22.0, 16.0)
		col.shape = sh
		add_child(col)

	func interact(p: OverworldPlayer = null) -> Dictionary:
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		if DisplayServer.get_name() == "headless":
			return { "ok": true, "speaker": "DOJO MASTER KENJI", "drills_ready": true }
		_open_dojo_modal(p)
		return { "ok": true, "speaker": "DOJO MASTER KENJI", "drills_ready": true }

	func _open_dojo_modal(p: OverworldPlayer) -> void:
		if is_instance_valid(_overlay):
			return
		_active_player = p
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(true)
		var console_cls := load("res://ui/battle_dojo_console.gd") as GDScript
		var console: CanvasLayer = console_cls.new() as CanvasLayer
		_overlay = console
		console.connect("closed", _close_modal)
		console.connect("bout_selected", func(ctx: Dictionary) -> void:
			var ret_player := _active_player
			_close_modal()
			if GameState != null:
				if get_tree() != null and is_instance_valid(get_tree().current_scene):
					var cur_path := str(get_tree().current_scene.scene_file_path)
					var p_pos := ret_player.global_position if is_instance_valid(ret_player) else Vector2.ZERO
					var p_dir: Vector2 = ret_player.facing_dir if is_instance_valid(ret_player) else Vector2.DOWN
					if not cur_path.is_empty():
						GameState.snapshot_overworld_return_state(cur_path, p_pos, p_dir)
				GameState.pending_battle_context = ctx
			if get_tree() != null and ResourceLoader.exists(BATTLE_SCENE_PATH):
				get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
		)
		add_child(console)

	func _close_modal() -> void:
		if is_instance_valid(_overlay):
			_overlay.queue_free()
		_overlay = null
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		_active_player = null


class _DojoApprenticeNPC extends StaticBody2D:
	var speaker_title: String = "DOJO APPRENTICE"
	var dialogue_lines: PackedStringArray = PackedStringArray()
	var pixel_font: Font
	var is_walking: bool = false
	var current_facing: Vector2 = Vector2.RIGHT
	var _idx: int = 0
	var _banner: CanvasLayer = null
	var _home_pos: Vector2 = Vector2.ZERO
	var _dir_sign: float = 1.0
	var _timer: float = 1.4
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(16.0, 14.0)
		col.shape = sh
		add_child(col)
		_home_pos = position
		var bf: Variant = get_meta("base_facing", Vector2.RIGHT)
		current_facing = (bf as Vector2) if (bf is Vector2) else Vector2.RIGHT
		_rng.seed = absi((name + speaker_title + str(int(position.x))).hash()) + 6131
		_timer = _rng.randf_range(0.9, 2.2)

	func _process(delta: float) -> void:
		if (GameState != null and GameState.is_pause_menu_open) or (MesozoicUIStyle != null and MesozoicUIStyle.is_any_dialogue_open()):
			is_walking = false
			return
		var pl: OverworldPlayer = null
		if is_inside_tree() and get_tree() != null:
			var rp := get_tree().get_first_node_in_group("player")
			if rp is OverworldPlayer:
				pl = rp as OverworldPlayer
		if is_instance_valid(pl) and global_position.distance_to(pl.global_position) <= 34.0:
			is_walking = false
			var dp := pl.global_position - global_position
			if dp.length_squared() > 1.0:
				current_facing = Vector2.RIGHT if absf(dp.x) >= absf(dp.y) and dp.x >= 0.0 else (Vector2.LEFT if absf(dp.x) >= absf(dp.y) else (Vector2.DOWN if dp.y >= 0.0 else Vector2.UP))
			return
		if _timer > 0.0:
			_timer -= delta
			is_walking = false
			return
		var target := _home_pos + Vector2(0.0, _dir_sign * 14.0)
		var diff := target - position
		var dist := diff.length()
		if dist <= 2.0:
			position = target
			_dir_sign = -_dir_sign
			is_walking = false
			var bf: Variant = get_meta("base_facing", Vector2.RIGHT)
			current_facing = (bf as Vector2) if (bf is Vector2) else Vector2.RIGHT
			_timer = _rng.randf_range(1.6, 3.2)
			return
		var sd := diff / maxf(0.001, dist)
		position += sd * minf(dist, 22.0 * delta)
		is_walking = true
		current_facing = Vector2.DOWN if sd.y >= 0.0 else Vector2.UP

	func interact(p: OverworldPlayer = null) -> Dictionary:
		var line := dialogue_lines[_idx % dialogue_lines.size()] if not dialogue_lines.is_empty() else "Train hard every day!"
		_idx += 1
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -4.0)
		if is_inside_tree() and DisplayServer.get_name() != "headless":
			_show_toast(line, p)
		return { "ok": true, "speaker": speaker_title, "line": line }

	func _show_toast(line: String, p: OverworldPlayer = null) -> void:
		if is_instance_valid(_banner):
			_banner.queue_free()
			_banner = null
		HD2DDialogueBox.show_quick_dialogue(self, speaker_title, line, "", p)
