extends Node
const Trails = preload("res://scripts/quests/guardian_trails.gd")
const Kit = preload("res://ui/field_kit.gd")
const Chamber = preload("res://scenes/gyms/chamber_view.gd")
const ROUTES = [
	"UULLURDRURRURRRRUULRDDLLLLDLLUUDLLUUUULLLRRRDDRRRLUU",
	"LLUULLDLLLUURUUURRUULLLRRRDDLLDDDLDDRRRURRURRRRURRRRUULLUURRRLLLDDRRDDLLLLDLLUUUUU",
	"RRUEUUURRRRRUEUUULLLLLLLLELLLLRRRRRD",
	"UUUURRRDDLDDRRRRRUULLUURRUUUUDDDDLLDDRRDDLLLLLUURUULLLLLLDDRDDLLLLLUURRUULLUUUUDDDDRRDDLLDDRRRRRUULUURRRRUULLUURR",
	"UUURURRRRURUEUURLLELLDDLLDDDLLDDLLLLUULUUUUULRRERRRRDDDLLLRRRUUUR",
	"LLULUDRDRURULRURL",
	"RRRRRUELDLLUUUURRRUURURUELLLLDDLLELLUURR",
	"LLUURUURUULLUURRLLDDRRDDLDDLLLUULLLRDDDDLLRRUUUULRRRDDRRRRRRRRUURRUURRUUDDLLDDLLDDLLLLLLLLUULLRUULLUUR",
]
const DIRS = {"L":Vector2i.LEFT, "R":Vector2i.RIGHT, "D":Vector2i.DOWN, "U":Vector2i.UP, "E":Vector2i.ZERO}
var failures := 0
var count := 0


func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		print("[FAIL] ", label)
		failures += 1


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	call_deferred("_run")


func shot(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://_visual_check/" + id + ".png")


func _run() -> void:
	GameState.reset_for_new_game(false)
	ZoneManager.auto_launch_roamer_battles = false
	var intros: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/triple_boss_intros.json"))
	for spec in intros.bosses.values():
		var targets: Array = TripleFusionBossController.BOSS_TEMPLATES[spec.canonical_id].heads
		for slot in 3:
			check(spec.head_species[slot] == targets[slot].head_id and spec.head_labels[slot] == str(targets[slot].species_name).to_upper(),
				"%s intro matches battle target %d" % [spec.canonical_id, slot])
	GameState.party = [GameState.create_creature("kindlony", 10)]
	for i in 8:
		var view := Chamber.new()
		view.open(self, i+1)
		check(not view.board.ready_for_exit(view.state), "No open exit %d" % i)
		await shot("chamber_%d" % (i + 1))
		for key in ROUTES[i]:
			view.move(DIRS[key])
		check(view.closed and view.board.tile(view.state.pos) == "E", "Route %d" % (i+1))
		if not view.closed: view._leave(false)
		await get_tree().process_frame
		print("Room ", i+1, " route ", ROUTES[i].length())
	for species in ["tidalyx","verdalo","pteravolt","tricerock","conduit_fossil","archaoplume","sapshell","resinmaw","cycadwing","monsoodon","gondwaroot","zephyrodon","glaciopleur","sylvasaur","aetherwing"]:
		var path := BW2SpriteAtlas.resolve_standalone_species_path(species)
		var tex := BW2SpriteAtlas.get_species_texture(species)
		check(path == "res://assets/sprites/cutouts/" + species + ".png" and tex != null and tex.get_size() == Vector2(96, 96), "Loaded art " + species)
		if tex != null:
			var bounds := tex.get_image().get_used_rect()
			check(bounds.has_area() and bounds.position.x > 0 and bounds.position.y > 0 and bounds.end.x < 96 and bounds.end.y < 96, "Sprite margin " + species)
	for pair in GameState.OLD_JURASSIC_NAMES:
		var old: String = GameState.OLD_JURASSIC_NAMES[pair]
		var mon := GameState.create_creature(pair, 46)
		print("Name ", pair, " ", mon.display_name)
		check(mon.display_name != old, "Renamed " + pair)
		mon.display_name = old
		var revised := GameState._normalize_creature_dict(mon.duplicate(true))
		check(revised.display_name != old, "Legacy name " + pair)
		mon.nickname = old
		check(GameState._normalize_creature_dict(mon).display_name == old, "Keep nickname " + pair)
	var kit := Kit.new()
	var host := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	host.zone_id = "basalt_haven"
	host.process_mode = PROCESS_MODE_DISABLED
	add_child(host)
	kit.open(host)
	kit.show_page("trails")
	await shot("guardian_trails")
	for id in Trails.TRAILS:
		var t: Dictionary = Trails.TRAILS[id]
		check(Kit.STOPS.has(t.site) and Kit.STOPS.has(t.home) and t.site != t.home, "Real stops " + id)
		check(not Trails.accept(id, t.site), "Wrong town " + id)
		kit.origin = t.home
		kit.trail = id
		kit.show_page("witness")
		kit.choose()
		check(Trails.stage(id)==1 and GameState.tracked_field_objective().zone_id == t.site, "Accepted " + id)
		kit.origin = t.site
		kit.show_page("witness")
		kit.choose()
		check(kit.page == "survey", "Site menu " + id)
		if id == "tri_epoch_sovereign": await shot("guardian_survey")
		check(not Trails.solve(id,t.site,"9999"), "Reject bad order " + id)
		for digit in t.order:
			for i in kit.rows.size():
				if kit.rows[i][0] == digit:
					kit.index = i
					kit.choose()
					break
		check(Trails.stage(id)==2, "Solved " + id)
		check(Trails.context(id,t.site).is_empty(), "Emblems required " + id)
	GameState.from_save_dict(GameState.to_save_dict())
	for trial in GameState.APEX_TRIALS:
		GameState.complete_apex_trial(trial.trial_id,false)
	for id in Trails.TRAILS:
		var t: Dictionary = Trails.TRAILS[id]
		var ctx := Trails.context(id,t.site)
		check(ctx.get("triple_boss_fusion_id","")==id and not ctx.has("return_scene") and ctx.get("uncatchable",false), "Battle " + id)
		check(FieldEffectManager.FIELD_CATALOG.has(ctx.field_effect_id), "Guardian terrain " + id)
		var boss := TripleFusionBossController.new()
		boss.configure_boss(id, 80)
		var full := boss.get_total_hp()
		boss.set_turn_health(false, DifficultyManager.DIFFICULTY_STORY, true)
		var story := boss.get_total_hp()
		boss.set_turn_health(false, DifficultyManager.DIFFICULTY_STANDARD, true)
		var standard := boss.get_total_hp()
		boss.set_turn_health(false, DifficultyManager.DIFFICULTY_HARD, true)
		check(story < standard and standard < full and boss.get_total_hp() == full, "Live trail curve " + id)
		boss.set_turn_health(false, DifficultyManager.DIFFICULTY_STANDARD)
		check(boss.get_total_hp() == full, "Museum rematch pool " + id)
		var fighter := ArenaBattler.new()
		fighter.is_player = false
		fighter.status_heads = boss
		fighter.max_hp = boss.get_total_max_hp()
		fighter.hp = fighter.max_hp
		for status in [ArenaBattler.StatusCondition.BURN, ArenaBattler.StatusCondition.POISON, ArenaBattler.StatusCondition.BADLY_POISONED]:
			var before := fighter.hp
			fighter.status = status
			fighter._tick_status_effects(ArenaBattler.STATUS_DOT_INTERVAL)
			check(fighter.hp < before and fighter.hp == boss.get_total_hp(), "Persistent status damage " + id)
			boss.apply_damage_to_targeted_head(1)
			check(boss.get_total_hp() == fighter.hp - 1, "Next move preserves chip " + id)
			fighter.hp = boss.get_total_hp()
		for weather in ["sand", "hail"]:
			var original := fighter.hp
			var chip := maxi(1, int(fighter.residual_max_hp() / 16))
			if weather == "sand": fighter._apply_sandstorm_tick()
			else: fighter._apply_hail_tick()
			check(fighter.hp == original - chip and boss.get_total_hp() == fighter.hp, weather + " on active head " + id)
		fighter.free()
		boss.free()
		check(not Trails.finish(id,t.home), "No payout before victory " + id)
		GameState.mark_triple_boss_defeated(id,false,false)
		check(Trails.stage(id)==3 and Trails.finish(id,t.home), "Report " + id)
		check(not Trails.finish(id,t.home), "Single reward " + id)
	check(GameState.is_tricore_splicer_unlocked(), "Splicer earned")
	var abilities := {}
	var signatures := {}
	for trio in TriCoreRegistry.get_all_trios():
		var skill := GameState.TrioSkills.unlocked(trio.trio_id)
		check(not skill.is_empty(), "Kit " + trio.trio_id)
		if skill.is_empty(): continue
		abilities[skill.ability] = true
		signatures[skill.move] = true
		var preview := GameState.compute_triple_fusion_stats(trio.species,skill.level)
		var low := GameState.compute_triple_fusion_stats(trio.species,skill.level-1)
		check(preview.moves.has(skill.move) and not low.move_pool.has(skill.move), "Skill milestone " + trio.trio_id)
		check(preview.ability == skill.ability and AbilityManager.has_ability_def(skill.ability), "Trait " + trio.trio_id)
		check(GameState.move_training_level(skill.move) <= skill.level and not GameState.TrioSkills.can_learn(GameState.party[0],skill.move), "No skill leak " + trio.trio_id)
	check(signatures.size()==19 and abilities.size()==19, "19 families")
	GameState.party = [GameState.create_creature("kindlony",55),GameState.create_creature("finnyx",55),GameState.create_creature("cycylo",55)]
	var splice := GameState.fuse_triple_party_members([0,1,2],[], "", "",false)
	check(splice.ok, "Playable starter")
	if splice.ok:
		GameState.from_save_dict(GameState.to_save_dict())
		var ace: Dictionary = GameState.party[0]
		check(ace.moves.has("first_footprints") and ace.ability == "nestmates", "Saved skill")
		kit.show_page("training")
		await shot("guardian_training")
		check(kit.rows.size()==2, "Management for existing trios")
	kit.close()
	print("TRAILS SUMMARY ",count," checks, ",failures," failures")
	get_tree().quit(1 if failures else 0)
