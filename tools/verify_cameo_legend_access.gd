extends Node
## Headless integration regression. Run with isolated user data.
## Search from spawn using live player collision and real interactable targeting.
const STEP := 8.0
const DIRS := [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
var failures := 0
var trainers: Array[String] = []
var shrines := {}
var vaults := {}
var scans := 0
var portals := 0
var targets := 0
var tablets := 0

func _ready() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("[FAIL] " + label)

func _hits(p: OverworldPlayer, pos: Vector2) -> Array[String]:
	var col := p.get_node("CollisionShape2D") as CollisionShape2D
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = col.shape
	q.transform = Transform2D(0, pos + col.position)
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	var names: Array[String] = []
	for hit in p.get_world_2d().direct_space_state.intersect_shape(q):
		names.append(str(hit.collider.name))
	return names

func _paths(z: OverworldZone2D) -> Dictionary:
	var p := z.player
	var origin := p.global_position
	var reached := {origin: true}
	var queue: Array[Vector2] = [origin]
	var area := Rect2(Vector2.ZERO, Vector2(z.map_tiles_w, z.map_tiles_h) * OverworldZone2D.TILE_SIZE)
	var idx := 0
	while idx < queue.size():
		var pos := queue[idx]
		idx += 1
		for dir: Vector2 in DIRS:
			var dest := pos + dir * STEP
			if reached.has(dest) or not area.has_point(dest):
				continue
			if p.test_move(Transform2D(0, pos), dir * STEP):
				continue
			reached[dest] = true
			queue.append(dest)
	return reached

func _approach(p: OverworldPlayer, target: Node2D, reached: Dictionary) -> bool:
	var saved := p.global_position
	var anchor := saved + (target.global_position - saved).snapped(Vector2.ONE * STEP)
	for x in range(-5, 6):
		for y in range(-5, 6):
			var pos := anchor + Vector2(x,y) * STEP
			if not reached.has(pos) or not _hits(p,pos).is_empty():
				continue
			p.global_position = pos
			for dir: Vector2 in DIRS:
				p.set_facing(dir)
				if p.get_detected_interactable() == target:
					return true
	p.global_position = saved
	return false

func _portal(n: LegendarySanctuaryShrine, z: OverworldZone2D, label: String) -> void:
	portals += 1
	if n.sanctuary_id == "shrine_temporal_dialga":
		var clinic := z.find_child("ApexSanctumMedBay", true, false) as Node2D
		_check(clinic != null and n.global_position.x - clinic.global_position.x >= 96.0, label + " clear of clinic roof")
	if n.chamber_scene_path.contains("/sanctuaries/"):
		shrines[n.chamber_scene_path] = true
	n.perform_scene_change = false
	_check(ResourceLoader.exists(n.chamber_scene_path), label + " missing destination")
	var key := n.required_key_item.strip_edges().to_lower()
	var flag := n.required_flag.strip_edges()
	if n.sanctuary_id == "amber_preserve_sanctuary":
		var blocked := await n.interact(z.player)
		_check(not blocked.ok, label + " missing regional collection gate")
		for spec in GameState.PALEODEX_CATALOG:
			GameState.mark_species_caught(spec.id, false, false)
		_check(n.can_enter().ok, label + " refused completed regional collection")
	if flag != "":
		GameState.set_flag(flag, false, false)
		_check(not n.can_enter().ok, label + " ignored flag " + flag)
		GameState.set_flag(flag, true, false)
	if key != "":
		GameState.bag.erase(key)
		GameState.set_flag(key + "_unlocked", false, false)
		_check(not n.can_enter().ok, label + " ignored key " + key)
		GameState.set_flag("has_" + key,true,false)
		_check(n.can_enter().ok,label + " legacy flag rejected")
		GameState.set_flag("has_" + key,false,false)
		if key in ["cryo_shard","storm_glass_prism","apex_resonance_key","abyssal_tide_orb"]:
			GameState.is_prime_sovereign = false
			GameState.set_flag("champion_defeated",false,false)
			var before := await n.interact(z.player)
			_check(not before.ok and not GameState.bag.has(key),label + " premature scan")
			GameState.is_prime_sovereign = true
			var scan := await n.interact(z.player)
			_check(scan.get("relic") == key and GameState.bag.get(key,0)==1 and n.can_enter().ok,label + " failed relic scan")
			scans += 1
			print("[SCAN] " + key)
		else:
			GameState.bag[key] = 1
	var res := await n.interact(z.player)
	var bookmark := GameState.last_building_exit
	_check(res.get("ok",false) and bookmark.get("scene_path") == z.scene_file_path and bookmark.get("building_id") == n.sanctuary_id, label + " entry/bookmark failed")
	var pos: Vector2 = bookmark.get("exit_pos", Vector2.ZERO)
	var hits := _hits(z.player, pos)
	_check(hits.is_empty(), "%s return %s blocked by %s" % [label, pos, hits])
	GameState.last_building_exit = {}

func _probe(z: OverworldZone2D, n: Node2D, reached: Dictionary) -> void:
	targets += 1
	var label := "%s/%s %s" % [z.scene_file_path.get_file(), n.name, n.global_position]
	var p := z.player
	var origin := p.global_position
	var found := _approach(p,n,reached)
	if not found:
		var nearest := origin
		for pos: Vector2 in reached:
			if pos.distance_to(n.global_position) < nearest.distance_to(n.global_position):
				nearest = pos
		print("[NEAREST] %s: %s (%.1f px)" % [label,nearest,nearest.distance_to(n.global_position)])
	_check(found, label + " no player approach")
	print("[ACCESS] %s from %s" % [label, p.global_position])
	if n is LegendarySanctuaryShrine:
		await _portal(n,z,label)
	elif n is OverworldSuperbossNPC:
		n.perform_scene_change = false
		trainers.append(n.trainer_key)
		var res: Dictionary = n.interact(p,true)
		var ctx: Dictionary = res.get("battle_context", {})
		if n.trainer_key != "first_accord_champion":
			ctx = n.get_controller().choose_accept()
		_check(res.get("ok",false) and ctx.get("party_roster",[]).size() == 6 and ctx.get("return_scene_path") == z.scene_file_path, label + " invalid trainer challenge or return")
		GameState.pending_battle_context = {}
	elif n is RegiBrailleVault2D and n.vault_kind == "regi_vault":
		vaults[n.regi_species_id] = true
		var party := GameState.party
		GameState.party = []
		_check(not n.evaluate_ritual().ok, label + " empty party bypass")
		GameState.party = [GameState.create_creature("regigigas",90)]
		_check(n.evaluate_ritual().ok, label + " failed master ritual")
		n.perform_scene_change = false
		var unseal: Dictionary = await n.interact(p)
		_check(unseal.get("ok",false) and n.is_unsealed(),label + " unseal interaction")
		var exit_pos: Vector2 = n.global_position + n.exit_tile_offset
		var hits := _hits(p,exit_pos)
		_check(hits.is_empty(), "%s vault return %s blocked by %s" % [label,exit_pos,hits])
		GameState.party = party
	elif n is DynamicLoreNPC:
		tablets += 1
		var id: String = n.get_effective_dialogue_id()
		var result: Dictionary = n.interact(p)
		_check(not result.is_empty() and GameState.get_flag("lore_tablet_read_" + id, false), label + " scan failed")
		n._close_dialogue()
		var wallet := GameState.wallet
		DynamicLoreNPC.record_tablet_scan(id)
		_check(GameState.wallet == wallet and DynamicLoreNPC._count_discovered_lore_tablets() == tablets, "duplicate " + id)
	elif n is OverworldHomageEvent2D:
		n.perform_scene_change = false
		var res: Dictionary = n.interact(p,"accept")
		_check(res.get("started_battle",false), label + " challenge failed")
	p.global_position = origin

func _indoors() -> void:
	var villa := (load("res://scenes/pois/CynthiaVilla.tscn") as PackedScene).instantiate() as CynthiaVilla
	villa.perform_scene_change = false
	add_child(villa)
	await get_tree().process_frame
	_check(villa.trigger_villa_entry_ambush(true), "villa ambush failed")
	var ctx := villa.cynthia_npc.choose_accept()
	_check(ctx.get("party_roster",[]).size() == 6 and ctx.get("return_scene_path") == villa.scene_file_path, "villa challenge/return")
	_check(str(villa.get_exit_destination().get("scene_path","")).ends_with("/tideglass_cove.tscn"), "villa exit")
	GameState.pending_battle_context = {}
	villa.queue_free()
	await get_tree().process_frame
	var museum := (load("res://scenes/pois/KindleMuseum.tscn") as PackedScene).instantiate() as KindleMuseum
	museum.perform_scene_change = false
	add_child(museum)
	await get_tree().process_frame
	var result := museum.interact_volo("accept",false)
	_check(result.get("started_battle",false), "museum challenge failed after League")
	museum.queue_free()
	await get_tree().process_frame
	print("[INDOORS] Checked villa ambush and museum challenge")

func _pedestals() -> void:
	var count := 0
	for path: String in shrines:
		var chamber := (load(path) as PackedScene).instantiate() as LegendarySanctuaryChamber
		var key := chamber.required_key_item
		if key != "":
			chamber._ensure_encounter_data()
			var pedestal := StaticLegendaryInteractable.new()
			pedestal.encounter_data = chamber.encounter_data
			GameState.bag.erase(key)
			GameState.set_flag("has_" + key, false, false)
			GameState.set_flag(key + "_unlocked", false, false)
			_check(not chamber.can_access_sanctuary().allowed and not pedestal.has_required_key_item(),key + " pedestal bypass")
			for flag in ["has_" + key,key + "_unlocked"]:
				GameState.set_flag(flag,true,false)
				_check(chamber.can_access_sanctuary().allowed and pedestal.has_required_key_item(),key + " pedestal rejected " + flag)
				GameState.set_flag(flag,false,false)
			GameState.bag[key] = 1
			_check(chamber.can_access_sanctuary().allowed and pedestal.has_required_key_item(), key + " pedestal rejected item")
			pedestal.free()
			count += 1
		chamber.free()
	_check(count == 6, "expected six relic pedestals")
	print("[PEDESTALS] %d relic locks, legacy flags and inventory checks" % count)

func _rifts() -> void:
	GameState.side_story_progress["echoes_of_the_accord"] = 4
	var ui := (load("res://ui/ChronoRiftUI.tscn") as PackedScene).instantiate() as ChronoRiftUI
	ui.perform_scene_change = false
	add_child(ui)
	await get_tree().process_frame
	var tiers := ChronoRiftManager.get_rift_tiers()
	var available := 0
	var gated := 0
	var domains := 0
	for index in range(tiers.size()):
		var tid := str(tiers[index].tier_id)
		ui.set_tier(index)
		var entries := ChronoRiftManager.get_tier_legendaries(tid)
		_check(entries.size() == ui.get_visible_entries().size(), tid + " hidden encounters")
		for entry in entries:
			var species := str(entry.species_id)
			if not ui.select_species(species):
				_check(false, "unselectable rift " + species)
				continue
			var res := ui.challenge_selected(false)
			if not ChronoRiftManager.is_rift_entry_unlocked(entry):
				_check(res.get("reason") == "entry_locked", "missing rift prerequisite " + species)
				gated += 1
				if species != "arceus":
					_check(false,"unexpected gate " + species)
					continue
				for seal_id in GameState.TRIPLE_BOSS_RECORD_ORDER:
					GameState.grant_accord_fusion_seal(str(seal_id),false)
				_check(ui.challenge_selected(false).get("reason") == "entry_locked","Arceus missing story gate")
				GameState.side_story_progress["fractured_sky"] = 4
				res = ui.challenge_selected(false)
			_check(res.get("enemy_species_id") == species, "wrong rift challenge " + species)
			available += 1
			if res.get("enter_canon_domain",false):
				_check(CanonDomainAssembler.load_all_domain_blueprints().has(species), "missing domain " + species)
				domains += 1
	GameState.pending_battle_context = {}
	_check(gated == 1, "Arceus prerequisite test missing")
	print("[RIFTS] %d tiers, %d selectable challenges, %d initially gated, %d domain routes" % [tiers.size(),available,gated,domains])
	ui.queue_free()
	await get_tree().process_frame

func _run() -> void:
	AudioServer.set_bus_mute(0,true)
	ZoneManager.auto_launch_roamer_battles = false
	GameState.reset_for_new_game(false)
	_check(not GameState.is_volo_visible_in_museum(),"museum challenge open on new game")
	GameState.select_starter("kindlony",false)
	_check(not SecretSuperbossManager.is_summit_unlocked(),"summit open before League")
	for tid in ["trial_01_taro","trial_02_mirei","trial_03_garrick","trial_04_soren","trial_05_yara","trial_06_cael","trial_07_orin","trial_08_draka"]:
		GameState.complete_apex_trial(tid,false)
	GameState.is_prime_sovereign = true
	GameState.unlock_fusion_region(false)
	await _indoors()
	await _rifts()
	var tree := get_tree()
	var folder := "res://scenes/overworld"
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".tscn") or file == "CanonLegendaryDomain.tscn":
			continue
		var z := (load(folder.path_join(file)) as PackedScene).instantiate() as OverworldZone2D
		tree.root.add_child(z)
		tree.current_scene = z
		for i in range(3):
			await tree.physics_frame
		var reached := _paths(z)
		for n in z.ysort_entities.get_children():
			if (n is DynamicLoreNPC and n.prop_style == "lore_tablet") or n is LegendarySanctuaryShrine or n is OverworldSuperbossNPC or n is RegiBrailleVault2D or (n is OverworldHomageEvent2D and n.name in ["AlderBeachCottage","RedGyaradosLagoon"]):
				await _probe(z,n,reached)
		tree.current_scene = self
		z.queue_free()
		await tree.process_frame
		await tree.process_frame
	_pedestals()
	_check(tablets == 6 and QuestManager.is_quest_completed("side_fourth_footprint"),"six tablet investigation")
	_check(scans==4,"missing scan routes")
	for trainer in ["red","ash","n","blue","lance","steven","first_accord_champion"]:
		_check(trainers.has(trainer), "missing trainer " + trainer)
	_check(targets >= 67 and portals >= 45, "missing overworld interactions")
	_check(shrines.size()==25 and vaults.size()==12, "incomplete shrine or vault coverage")
	print("ACCESS SUMMARY: %d targets, %d portals, %d sanctuaries, %d trainers, %d vaults, %d failures" % [targets,portals,shrines.size(),trainers.size(),vaults.size(),failures])
	tree.quit(1 if failures else 0)
