extends Control

# Field Kit is a world modal. It never replaces the active map during a dive.
const Habitat := preload("res://scripts/world/legendary_trail.gd")
const Hive := preload("res://scripts/world/hive_ship.gd")
const Surveys = preload("res://systems/field_surveys.gd")
var survey_groups := {}
var survey_group := ""
var departures := {}
var trailhead := ""
const STOPS := ["basalt_haven", "ochrebasin", "fernhollow", "sparkcrag", "ashcradle", "bogstilt", "tideglass_cove", "frosthearth", "cycad_spire", "drakeperch", "rimwatch_camp", "bellwick"]
const Trails := preload("res://scripts/quests/guardian_trails.gd")
var trail := ""
var sequence := ""
const Cup := preload("res://scripts/quests/mover_cup.gd")
const BELL := "side_last_ferry"
const REEF := [
	"#################",
	"#S...#..........#",
	"#.##.#.####.###.#",
	"#..#...#....#...#",
	"##.#####.####.#.#",
	"#..#.....#....#.#",
	"#.##.###.#.####.#",
	"#......#...#..B.#",
	"#################",
]
const GOLD := Color("#f5c36e")
const MINT := Color("#82edcc")
const MODULE_ART := {
	"coach":"amber_drive_sprocket", "fly":"amber_mosquito", "dive":"abyssal_tide_orb",
	"voyages":"amber_anchor", "cup":"amber_heart", "bike":"bicycle", "school":"ability_capsule",
	"trails":"amber_claw_fossil", "journal":"amber_cutter", "notes":"amber_nectar",
	"habitats":"accord_prism", "diary":"amber_gourd_pail", "expeditions":"amber_lure", "echoes":"adamant_crystal"
}
var module_art := {}
const PALE := Color("#fff1cf")
const INK := Color("#101d2c")
const START := Vector2i(1, 1)
const BELL_POS := Vector2i(14, 7)
var zone: OverworldZone2D
var page := "home"
var index := 0
var rows: Array = []
var note := ""
var pupil := -1
var technique := ""
var origin := ""
var diver := START
var recovered := false
var clock := 0.0
var font: Font
var busy := false
var transit: Dictionary = {}
var previous_pause := false
var layer: CanvasLayer


const Shore = preload("res://scripts/expedition/journey.gd")
const Book = ["voyages","crossings","districts","afterhours","court","crossing","matches","postline","requests"]
var book_cursor={}

func _voyage(key:String):
	var original=page
	var row=index
	book_cursor[page]=index
	if key in Book:
		show_page(key)
	elif key=="invite":
		show_page("voyages",Shore.set_tag())
	elif key=="rule" or key=="weather":
		var kind="rules" if key=="rule" else "sky"
		Shore.put(kind,(int(Shore.value(kind))+1)%(3 if kind=="rules" else 4),true)
		show_page("court")
		index=row
	elif key=="defend":
		if origin!="rimwatch_camp" or not Shore.done("hall") or not Shore.champion():
			AudioManager.play_sfx("ui_cancel")
			return
		if GameState.get_first_battle_ready_party_index()<0:
			show_page("court","Heal your team first.")
			return
		var ctx=Shore.defence()
		close()
		GameState.launch_battle(ctx,zone.player)
	elif key=="empty":
		return
	elif key=="replay":
		busy=true
		var reel=load("res://scripts/expedition/replay.gd").new()
		await reel.run(zone,rows[index][3])
		busy=false
	else:
		var id:String={"pasture":"ranch","outing":"prints"}.get(key,key)
		if not Shore.SITES.has(id) or Shore.lock(id,origin):
			AudioManager.play_sfx("ui_cancel")
			return
		busy=true
		visible=false
		var tour=preload("res://scripts/expedition/tour.gd").new()
		var ctx=await tour.visit(zone,id)
		visible=true
		busy=false
		if ctx:
			close()
			GameState.launch_battle(ctx,zone.player)
		else:
			show_page(original)
			for i in rows.size():
				if rows[i][0]==key:index=i


func open(host: OverworldZone2D) -> void:
	zone = host
	origin = "sparkcrag" if host.zone_id == "sparkcrag_city" else host.zone_id
	layer = CanvasLayer.new()
	layer.layer = 105
	layer.name = "FieldKit"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font = MesozoicUIStyle.get_pixel_font(ThemeDB.fallback_font)
	for id in MODULE_ART:
		module_art[id] = load("res://assets/ui/icons/" + MODULE_ART[id] + ".png")
	previous_pause = get_tree().paused
	MesozoicUIStyle.push_modal_overlay(self)
	get_tree().paused = true
	show_page("home")


func close() -> void:
	if is_queued_for_deletion() or layer.is_queued_for_deletion():
		return
	set_process_input(false)
	MesozoicUIStyle.pop_modal_overlay(self)
	get_tree().paused = previous_pause
	layer.queue_free()


func _process(delta: float) -> void:
	clock += delta
	if page == "reef" or page == "home" or page == "echoes":
		queue_redraw()


static func partner_for(move_id: String, include_fainted := false) -> int:
	for i in GameState.party.size():
		var member: Dictionary = GameState.party[i]
		if member.get("is_egg", false) or (not include_fainted and int(member.get("hp", 0)) <= 0):
			continue
		if member.get("moves", []).has(move_id) and int(member.level) >= GameState.move_training_level(move_id):
			return i
	return -1


static func partner_hint(move_id: String) -> String:
	var slot := partner_for(move_id, true)
	var move := move_id.capitalize()
	if slot >= 0:
		return "%s knows %s but has fainted. Use a Revive or visit a Med-Bay." % [GameState.party[slot].display_name, move]
	return "Teach %s to a compatible Lv.%d or higher partner. Keep it in the active four moves." % [move, GameState.move_training_level(move_id)]


static func candidates(town: String, flying: bool) -> Array:
	var list := []
	if flying:
		if partner_for("fly") < 0 or not GameState.is_trial_cleared("trial_03_garrick"):
			return list
	elif not STOPS.has(town):
		return list
	for node in OverworldManager.get_all_map_nodes():
		var id := str(node.node_id)
		if id == town or (not flying and not STOPS.has(id)):
			continue
		if not OverworldManager.can_fast_travel_to_node(id):
			continue
		var path := str(node.get("scene_path", ""))
		if not path.begins_with("res://scenes/overworld/") or path == "res://scenes/overworld/" + town + ".tscn":
			continue
		if ResourceLoader.exists(path):
			list.append([id, str(node.get("display_name", id.capitalize()))])
	return list


func _journey() -> String:
	var tracked := GameState.tracked_field_objective()
	if not tracked.is_empty():
		return "%s • %s" % [tracked.title, tracked.detail]
	var story := GameState.get_active_story_marker()
	if not story.is_empty() and (GameState.party.is_empty() or story.title == "RESCUE THE PROFESSOR" or GameState.get_cleared_trials_count() == 8):
		return story.detail
	if GameState.party.is_empty():
		return "Walk north to Route 1. Find the Professor, then return to his lab in Basalt Haven."
	for trial in GameState.APEX_TRIALS:
		if not GameState.is_trial_cleared(trial.trial_id):
			var move := str(trial.reward_item_id).trim_prefix("tm_")
			return "%s in %s. Earn %s and learn %s from Lv.%d." % [trial.warden_name, trial.location, trial.emblem_name, move.capitalize(), GameState.move_training_level(move)]
	if not GameState.is_prime_sovereign:
		return "Eight emblems. Take the north road to Camp Cretacea for the Council."
	if OperationSynapseManager.has_hive_mind_master_emblem():
		var left := OperationSynapseManager.get_mythic_rift_echoes(false).size()
		if left == 0: return Hive.report()
		var remaining := "One echo remains." if left == 1 else "%d echoes remain." % left
		return "Board the Hive Ship from Legendary habitats. " + remaining
	return "Champion • Visit Professor von Valencius in Basalt Haven for the Swarm survey. Look for amber footprints on unread tablets."


func _trail_menu() -> void:
	var t: Dictionary = Trails.TRAILS[trail]
	var step := Trails.stage(trail)
	var target := Trails.location(trail, step)
	var meta: Dictionary = TriCoreRegistry.TEN_TRIPLE_BOSS_SPECS[trail]
	var kit: Dictionary = GameState.TrioSkills.KITS[trail]
	var witness := GameState.format_story_text(t.npc)
	var boss := str(meta.boss_name)
	if step < 4 and target != origin:
		rows = [["pin", "Track trail" if step > 0 else "Back to list"]]
		note = "%s • %s\nOpen Guardian trails in %s." % [witness, t.title, Trails.town(target)]
		return
	match step:
		0:
			note = "%s • %s" % [witness, t.ask]
			rows = [["accept", "I'll help"], ["return", "Maybe later"]]
		1:
			note = t.scene
			rows = [["inspect", "Inspect " + t.landmark], ["pin", "Track trail"]]
		2:
			note = t.reveal
			rows = [["battle", "Battle  /  Lv.%s" % meta.level], ["pin", "Track trail"]]
			if GameState.get_cleared_trials_count() < 8:
				rows[0] = ["locked", "Requires 8 emblems"]
		3:
			note = "%s • %s" % [witness, t.end]
			rows = [["finish", "Record discovery"]]
		4:
			rows = [["training", "Tri-Core training"], ["memory", "Visit " + witness], ["return", "Back to list"]]
			note = "%s\n%s • Lv.%s\n%s\n%s" % [boss, kit.title, kit.level, str(kit.ability).capitalize(), GameState.get_ability_description(kit.ability)]


func _trail_choice(key: String) -> void:
	var t: Dictionary = Trails.TRAILS[trail]
	match key:
		"accept":
			if Trails.accept(trail, origin):
				show_page("trails", "Travel to %s. Open Guardian trails there to explore %s." % [Trails.town(t.site), t.landmark])
		"pin":
			if Trails.stage(trail) > 0:
				GameState.set_flag(GameState.TRACKED_QUEST, "guardian_" + trail, false)
				show_page("home")
			else:
				show_page("trails")
		"inspect":
			sequence = ""
			show_page("survey")
		"battle":
			if GameState.get_first_battle_ready_party_index() < 0:
				show_page("trails", "Heal your team before you challenge the guardian.")
				return
			var ctx := Trails.context(trail, origin)
			if not ctx.is_empty():
				close()
				GameState.launch_battle(ctx, zone.player)
		"finish":
			if Trails.finish(trail, origin):
				AudioManager.play_jingle("key_item")
				show_page("witness")
				var reward: Dictionary = GameState.TrioSkills.KITS[trail]
				var progress := "Splicer ready" if GameState.is_tricore_splicer_unlocked() else "%d / 3 shards" % GameState.get_tricore_shard_count()
				note = "%s\n%s • Lv.%s\n%s\n%s" % [progress, reward.title, reward.level, str(reward.ability).capitalize(), GameState.get_ability_description(reward.ability)]
		"locked":
			show_page("trails", "Earn all eight emblems, then return here. Your discovery is safe.")
		"memory":
			note = GameState.format_story_text(t.end) if origin == t.home else "Meet %s in %s." % [GameState.format_story_text(t.npc), Trails.town(t.home)]
			queue_redraw()
		"training": show_page("training")
		_: show_page("trails")


func _training() -> void:
	for i in GameState.party.size():
		var mon: Dictionary = GameState.party[i]
		var kit := GameState.TrioSkills.for_member(mon)
		if kit.is_empty():
			continue
		rows.append([i, str(kit.ability).capitalize(), kit, "trait"])
		rows.append([i, "%s • Lv.%s" % [kit.title, kit.level], kit, "skill"])
	if rows.is_empty():
		note = "Bring a trio. Guardian families need a finished trail. Three reports supply enough shards for a Tri-Core Splicer."


func _train(row: Array) -> void:
	pupil = row[0]
	var kit: Dictionary = row[2]
	var mon: Dictionary = GameState.party[pupil]
	if row[3] == "trait":
		if mon.ability == kit.ability:
			show_page("training", "Already equipped. Switch abilities with an Ability Capsule.")
			return
		show_page("trait", "Replace %s with %s on %s?" % [str(mon.ability).capitalize(), str(kit.ability).capitalize(), mon.display_name])
	elif int(mon.level) < kit.level:
		show_page("training", "Reach Lv.%s first." % kit.level)
	elif mon.moves.has(kit.move):
		show_page("training", "This move is already equipped.")
	else:
		technique = kit.move
		show_page("signature", "Choose a slot for %s. The old move stays in your history." % kit.title)


func show_page(next: String, message := "") -> void:
	page = next
	index = 0
	note = message
	rows = []
	match page:
		"home":
			rows = [["coach", "Jurassic Mover"], ["fly", "Fly"], ["dive", "Dive"], ["voyages","Island stories"], ["cup", "Mover Cup"], ["bike", "Paleo-Bike"], ["school", "Teach field moves"], ["trails", "Guardian trails"], ["journal", "Quest journal"], ["notes", "Field stories"], ["habitats", "Legendary habitats"], ["diary", "Travel diary"], ["expeditions", "Field surveys"]]
		"voyages","crossings","districts","afterhours","court","crossing","matches","postline","requests":
			rows=Shore.menu(page,origin)
		"expeditions":
			survey_groups = Surveys.catalog()
			var names := survey_groups.keys()
			names.sort()
			for group in names:
				var count := 0
				for record in survey_groups[group]:
					if GameState.is_species_caught(record[0]): count += 1
				rows.append([group, "%s   %d/%d" % [group, count, survey_groups[group].size()]])
		"tracks":
			rows = survey_groups[survey_group]
		"diary":
			rows = preload("res://scripts/quests/field_records.gd").entries()
		"habitats":
			departures.clear()
			# Existing world encounters keep their own quest/relic gates. Give
			# walking directions to the live object, including on side islands.
			if is_instance_valid(zone) and is_instance_valid(zone.player):
				var nearby := []
				for gate in get_tree().get_nodes_in_group("legendary_sanctuary_shrines"):
					if not zone.is_ancestor_of(gate): continue
					var local_id := Habitat.species_at(gate.chamber_scene_path)
					if local_id.is_empty(): continue
					var name_text := str(GameState.get_species_data(local_id).get("display_name",local_id.capitalize()))
					var distance: Vector2 = gate.global_position - zone.player.global_position
					var n := roundi(absf(distance.y)/16.0)
					var e := roundi(absf(distance.x)/16.0)
					var directions := ""
					if n: directions += "%d %s  " % [n, "north" if distance.y < 0 else "south"]
					if e: directions += "%d %s" % [e, "west" if distance.x < 0 else "east"]
					var status := str(gate.can_enter().reason)
					if GameState.is_species_caught(local_id): status = "Already recorded."
					nearby.append([local_id, name_text, "%s\n%s\n%s" % [Habitat.blueprint(local_id).domain_name, directions if directions else "Right here.", status if status else "Explore the marked entrance."]])
				if not nearby.is_empty():
					rows.append(["nearby", "On foot nearby"])
					departures.nearby = nearby
			for town in STOPS:
				departures[town] = []
			var listed := {}
			for tier in ChronoRiftManager.get_rift_tiers():
				var tid := str(tier.tier_id)
				for entry in ChronoRiftManager.get_available_rift_species(tid, false):
					var bp := Habitat.blueprint(entry.species_id)
					if not bp.has("departure"): continue
					listed[entry.species_id] = true
					departures[bp.departure].append([entry.species_id, ("+ " if entry.is_caught else "") + str(entry.display_name), tid, entry, bp])
			# Include the Lost trails in the same town index once the player can
			# lead a survey. Keep the rift tiers, story gates and nearby doors intact.
			if GameState.is_prime_sovereign or GameState.get_flag("champion_defeated", false):
				for info in Surveys.legendary_routes():
					var sid := str(info.species)
					if listed.has(sid) or not departures.has(info.departure): continue
					var mark := "+ " if GameState.is_species_caught(sid) else ""
					departures[info.departure].append([sid, mark + info.label, "field_survey", info, info])
			for town in STOPS:
				if departures[town].is_empty(): continue
				rows.append([town, ("> " if origin == town else "") + Trails.town(town)])
				if town == origin: index = rows.size()-1
			if GameState.is_prime_sovereign:
				rows.append(["caches", "Survey caches"])
			if OperationSynapseManager.is_swarmlord_resolved():
				rows.append(["echoes", "Hive Ship"])
		"caches":
			if GameState.is_prime_sovereign:
				for id in Habitat.EXTRAS:
					var bp := Habitat.blueprint(id)
					var done := GameState.has_flag("trail_cache_" + id)
					var marker := "+ " if done else ("> " if origin == bp.departure else "")
					rows.append([id, marker + str(Habitat.EXTRAS[id][0]), bp])
		"echoes":
			if OperationSynapseManager.is_swarmlord_resolved():
				for hunt in OperationSynapseManager.get_mythic_rift_echoes():
					rows.append([hunt.echo_id, ("+ " if hunt.is_resolved else "") + str(hunt.display_name), hunt])
		"sightings":
			rows = departures[trailhead]
		"trails":
			rows = [["training", "Tri-Core training"]]
			var done := 0
			for id in Trails.TRAILS:
				var step := Trails.stage(id)
				var tag := "Done  " if step == 4 else "> " if origin == Trails.location(id, step) else ""
				rows.append([id, tag + str(Trails.TRAILS[id].title)])
				if step == 4: done += 1
			if done == 10:
				rows.insert(1, ["ending", "One last recording"])
		"witness":
			_trail_menu()
		"survey":
			var t: Dictionary = Trails.TRAILS[trail]
			for i in t.pieces.size():
				if not sequence.contains(str(i)):
					rows.append([str(i), t.pieces[i]])
			note = "%s\n%d / %d" % [t.hint, sequence.length(), t.order.length()]
		"training":
			_training()
		"trait":
			rows = [["yes", "Equip ability"], ["no", "Keep current"]]
		"signature":
			var moves: Array = GameState.party[pupil].moves
			for i in mini(4, moves.size() + 1):
				rows.append([i, str(moves[i]).capitalize() if i < moves.size() else "Open slot"])
		"journal":
			var selected := str(GameState.get_flag(GameState.TRACKED_QUEST, ""))
			for entry in GameState.field_journal():
				var tag := "* " if entry.quest_id == selected else ""
				rows.append([entry.quest_id, tag + str(entry.title), entry])
			if rows.is_empty():
				note = "No active quests. Look for an amber footprint by a tablet or ask Pip about the ferry in Bogstilt."
		"cup":
			Cup.sync_progress()
			var i := Cup.stage()
			note = Cup.brief()
			if i < Cup.STAGES.size() and Cup.STAGES[i][0] == origin and i <= GameState.get_cleared_trials_count():
				var stage: Array = Cup.STAGES[i]
				note = "%s • %s" % [stage[1], stage[4]]
				rows = [["fight", "Battle   /   Lv.%d" % stage[2]], ["cancel", "Maybe later"]]
		"coach", "fly":
			rows = candidates(origin, page == "fly")
			if page == "coach":
				if not STOPS.has(origin):
					note = "Pip • I only stop in towns. My last shortcut through the reeds cost us a wheel."
				elif origin == "bogstilt" and GameState.get_flag("ferry_bell_found", false) and not QuestManager.is_quest_completed(BELL):
					QuestManager.complete_quest(BELL, false)
					note = "Pip • That's Mum's bell. Hear the second ring? That's her ferry answering. Your fare is paid for life."
					AudioManager.play_jingle("item_get")
				elif origin == "bogstilt" and not QuestManager.is_quest_completed(BELL):
					QuestManager.start_quest(BELL, false)
					note = "Pip • Mum's ferry sank at Port Nautilus. I hear its bell in my sleep. Dive for it there and bring it back here."
				elif rows.is_empty():
					note = "Pip • Walk to Ochre Town first. I'll carry your whole party home once you've found the stop."
				else:
					note = "Pip • I carry all six. Even the ones who eat the seat cushions. Pick a town you've visited."
			elif not GameState.is_trial_cleared("trial_03_garrick"):
				note = "Earn Hector's emblem in Kilnwick to take flight."
			elif partner_for("fly") < 0:
				note = partner_hint("fly")
			else:
				note = "Fly with %s to a discovered landing." % GameState.party[partner_for("fly")].display_name
		"school":
			rows = [["fly", "Fly   /   Lv.25"], ["dive", "Dive   /   Lv.17"]]
			note = "Hector teaches Fly. Agatha teaches Dive. Warden battle manuals are reusable from your Bag."
		"pupils":
			for i in GameState.party.size():
				var mon: Dictionary = GameState.party[i]
				if GameState.can_member_learn_tm(mon, technique) and not mon.moves.has(technique):
					rows.append([i, "%s  Lv.%d" % [mon.display_name, mon.level]])
			note = "Choose a partner to learn %s." % technique.capitalize()
			if rows.is_empty():
				note = "No new student. Check type, level and known moves. %s" % ("Try a Flying type at Lv.25." if technique == "fly" else "Try a Water type at Lv.17.")
		"replace":
			var mon: Dictionary = GameState.party[pupil]
			for i in mon.moves.size():
				rows.append([i, str(mon.moves[i]).capitalize()])
			note = "Choose a move to replace with %s. Esc cancels. Old moves stay in your partner's history." % technique.capitalize()
		"notes":
			rows = [["haven", "The borrowed dawn"], ["quarry", "The lunch thief"], ["cove", "The last ferry"], ["ice", "The quiet lantern"], ["cloud", "The sky orchard"]]
		"reef":
			diver = START
			recovered = false
	queue_redraw()


func details() -> String:
	if not note.is_empty():
		return note
	if page in Book:return rows[index][2]
	if page == "expeditions":
		return "Choose a survey list. + marks a catch. Use left or right to page through the tracks. Rift species are under Legendary habitats."
	if page == "tracks":
		var info: Dictionary = rows[index][2]
		var rule := Surveys.restriction(info, origin)
		return "%s  •  Lv.%s\n%s\n%s\n%s" % [info.types, info.level, info.domain_name, Trails.town(info.departure), rule if rule else "Follow the gold lights, then approach the lookout."]
	if page == "caches" and not rows.is_empty():
		var cache: Array = rows[index]
		var info: Dictionary = cache[2]
		var hint := "Cache opened." if GameState.has_flag("trail_cache_" + cache[0]) else ("E   Hike. Inspect both signs. Esc to return." if origin == info.departure else "Depart from " + Trails.town(info.departure) + ".")
		return "%s\n%s\n%s" % [str(cache[0]).capitalize(), info.domain_name, hint]
	if page == "echoes" and not rows.is_empty():
		var hunt: Dictionary = rows[index][2]
		return Hive.describe(hunt)
	if page == "diary": return rows[index][2]
	if page == "habitats" and not rows.is_empty():
		var town: String = rows[index][0]
		if town == "caches": return "Six trails. Find both signs to open a puzzle. You can return after a catch. No battles on survey trips."
		if town == "echoes": return Hive.report()
		if town == "nearby": return "Local tracks and directions in tiles from where you stand. Walk to the sign and press E."
		return "%d sightings. %s\n+ marks a catch." % [departures[town].size(), "Choose a local trail." if town == origin else "Check the list here. Start the hike from %s." % Trails.town(town)]
	if page == "sightings":
		if trailhead == "nearby": return rows[index][2]
		var row: Array = rows[index]
		var req := _departure_rule(row)
		return "%s   Lv.%d\n%s" % [row[4].domain_name, int(row[3].get("level",75)), req if req != "" else str(Habitat.PATHS[row[4].trail][4]) + " to find the trail."]
	if page == "trails":
		var id := str(rows[index][0])
		if id == "training":
			return "Equip family abilities and moves. Finish three trails for a splicer. A > marks a local lead."
		if id == "ending":
			return "Professor von Valencius left you a cylinder with ten songs on it."
		var step := Trails.stage(id)
		var t: Dictionary = Trails.TRAILS[id]
		return "%s • Lv.%s\n%s\n%s" % [TriCoreRegistry.TEN_TRIPLE_BOSS_SPECS[id].boss_name, TriCoreRegistry.TEN_TRIPLE_BOSS_SPECS[id].level, GameState.format_story_text(t.npc), "Training unlocked" if step == 4 else Trails.town(Trails.location(id, step))]
	if page == "training":
		var row: Array = rows[index]
		var kit: Dictionary = row[2]
		var mon: Dictionary = GameState.party[row[0]]
		var description := GameState.get_ability_description(kit.ability) if row[3] == "trait" else "%s  •  %s power\n%s" % [kit.type, kit.power, kit.opts.description]
		return "%s Lv.%d\n%s" % [mon.display_name, mon.level, description]
	if page == "journal":
		var task: Dictionary = rows[index][2]
		return "%d/%d  •  %s" % [task.progress, task.target, task.detail]
	if page == "notes":
		return [
			"Basalt Haven • Kindlony sleeps with its coal under one foot. On cold mornings the baker borrows the footprint to start her oven.",
			"Ochre Town • Rex blamed a ghost for his missing lunches. A Trilobug had been wearing his tin as a second shell.",
			"Bogstilt • Ask Pip at the Jurassic Mover about a drowned bell. Every foggy night a ferry docks with nobody on board.",
			"Whitecap Village • A lantern walks ahead of lost children. Leave it an ice chip. By morning it holds a tiny flame.",
			"Cycadia • Fruit ripens a day before it flowers. Basil makes jam on Tuesday and picks the berries on Wednesday.",
		][index]
	if page == "home" and not rows.is_empty():
		# Bind help to the command. Reordering rows must never shift the text.
		match str(rows[index][0]):
			"coach": return _journey()
			"fly": return "Travel from the field with a partner that knows Fly. First discover the landing on foot."
			"dive": return "Dive at Port Nautilus with a Water partner. Look for the old ferry bell and return to the buoy."
			"voyages": return "Three knocks starts in Basalt Haven. Browse local projects, the ranch and the Lost Continent. > marks a local trip."
			"cup": return Cup.brief()
			"bike": return "Help Master Cog at Wheelworks in Fernhollow. Ride outside and climb muddy ramps."
			"school": return "Teach a partner Fly or Dive. Your four battle slots and field moves are shared."
			"trails": return "Follow ten witnesses to their shrines. Train your trios here."
			"journal": return "See your active quests. Pin one here to keep its next step on the Field Kit home screen."
			"notes": return "Old stories, odd sightings, and a job for a swimmer."
			"habitats": return "Find a legendary by town. Follow its tracks to a distant habitat. The > marks your current stop."
			"diary": return "Read your field notes, review gym techniques and check what your equipment does."
			"expeditions": return "Track a species by habitat after the League. For rift encounters see Legendary habitats."
	return "No reachable destination right now."


func _teach(slot: int) -> void:
	busy = true
	var ok := await GameState.teach_tm_or_tutor_move(pupil, technique, font, "", slot)
	busy = false
	show_page("home", "%s learned %s!" % [GameState.party[pupil].display_name, technique.capitalize()] if ok else "Could not teach that move.")


func _departure_rule(row: Array) -> String:
	if row[2] == "field_survey": return Surveys.restriction(row[3], origin)
	if origin != trailhead: return "Depart from " + Trails.town(trailhead) + "."
	if not SideStoryManager.is_rift_tier_unlocked(row[2]):
		return "Complete the League or advance Echoes of the Accord." if row[2] == "canon_domains_rift" else "Advance Echoes of the Accord to unlock this trail."
	if not ChronoRiftManager.is_rift_entry_unlocked(row[3]): return "Finish the Accord and collect the remaining seals."
	if GameState.get_first_battle_ready_party_index() < 0: return "Rest your party first."
	if ChronoRiftManager.is_rift_legendary_caught(row[0]):
		if GameState.is_prime_sovereign and Habitat.EXTRAS.has(row[0]) and not GameState.has_flag("trail_cache_" + row[0]):
			return "Caught. Open Survey caches under Legendary habitats to revisit the trail."
		return "Already recorded. Rematches are available at the rift."
	return ""


func _hike(row: Array) -> void:
	if row[2] == "field_survey":
		await _track(row[3])
		return
	if not _departure_rule(row).is_empty():
		AudioManager.play_sfx("ui_cancel")
		return
	busy = true
	var path := Habitat.new()
	var arrived := await path.explore(zone, row[0])
	busy = false
	if not arrived or not _departure_rule(row).is_empty(): return
	var ctx := _trail_context(row)
	if not ctx.is_empty(): _depart(row[0], ctx)


func _trail_context(row: Array) -> Dictionary:
	var ctx := ChronoRiftManager.build_rift_battle_context(row[0], row[2])
	if ctx.is_empty(): return {}
	# Walking from a town ends in the domain. The Ossuary still offers
	# the direct corrupted-rift fight for the Accord storyline.
	if row[2] == "corrupted_rift" and ChronoRiftManager.has_canon_domain(row[0]):
		ctx.enter_canon_domain = true
	return ctx


func _track(info: Dictionary) -> void:
	if not Surveys.restriction(info, origin).is_empty():
		AudioManager.play_sfx("ui_cancel")
		return
	busy = true
	var path := Habitat.new()
	var arrived := await path.explore(zone, info.species, info)
	busy = false
	if not arrived or not Surveys.restriction(info, origin).is_empty(): return
	_depart(info.species, Surveys.battle(info))


func _depart(id: String, ctx: Dictionary) -> void:
	var scene := zone.scene_file_path
	var pos := zone.player.global_position
	var facing := zone.player.facing_dir
	close()
	GameState.pending_battle_context = ctx
	if ctx.get("enter_canon_domain", false):
		GameState.pending_legendary_level = ctx.enemy_level
		GameState.enter_canon_legendary_domain(id, scene, pos, facing)
	else:
		# A field survey or a corrupted rift battle returns to the departure point.
		GameState.snapshot_overworld_return_state(scene, pos, facing)
		GameState.transition_to_scene("res://scenes/arena_battle.tscn", "")


func choose() -> void:
	if busy or rows.is_empty():
		return
	var key: Variant = rows[index][0]
	if page in Book or (page=="home" and key=="voyages"):
		await _voyage(key)
		return
	match page:
		"expeditions":
			survey_group = key
			show_page("tracks")
		"tracks":
			await _track(rows[index][2])
		"habitats":
			trailhead = key
			show_page(key if key in ["echoes", "caches"] else "sightings")
		"caches":
			# Revisit a trail without reopening a captured guardian's encounter.
			if not GameState.is_prime_sovereign or rows[index][2].departure != origin or GameState.has_flag("trail_cache_" + key):
				AudioManager.play_sfx("ui_cancel")
				return
			busy = true
			var walk := Habitat.new()
			await walk.explore(zone, key)
			busy = false
			if GameState.has_flag("trail_cache_" + key):
				var previous := index
				show_page("caches")
				index = previous
			queue_redraw()
		"echoes":
			if not OperationSynapseManager.is_swarmlord_resolved(): return
			var hunt: Dictionary = rows[index][2]
			var id := str(hunt.species_id)
			if Hive.stage(id) < 2:
				busy = true
				var ship := Hive.new()
				var confront := await ship.explore(zone,id)
				busy = false
				queue_redraw()
				if not confront: return
				var guard := str(Hive.DECKS[id].guard)
				var fight := OperationSynapseManager.build_boss_encounter_payload(guard,int(hunt.level)-6,0,"",zone.scene_file_path)
				fight["hive_guard_for"] = id
				fight["battle_habitat"] = hunt.zone_id
				fight["zone_id"] = hunt.zone_id
				fight["is_legendary_encounter"] = false
				_depart(guard,fight)
				return
			var ctx := OperationSynapseManager.build_boss_encounter_payload(hunt.species_id, hunt.level, hunt.get("bonus_shiny_rolls", 2), key, zone.scene_file_path)
			ctx["hive_nest"] = id
			_depart(hunt.species_id, ctx)
		"sightings":
			if trailhead == "nearby":
				close()
			else:
				await _hike(rows[index])
		"home":
			if key == "bike":
				var p := zone.player
				close()
				var result := p.toggle_bicycle()
				if not result.ok:
					HUDToastManager.show_toast("Visit Wheelworks in Fernhollow for the Paleo-Bike." if not GameState.has_bicycle() else "Find open ground first.")
			elif key == "dive":
				if origin != "tideglass_cove":
					show_page("home", "Dive from Port Nautilus. Pip at the Bogstilt stop knows what lies beneath the pier.")
				elif not GameState.is_trial_cleared("trial_04_soren"):
					show_page("home", "Earn Agatha’s emblem in Bogstilt to unlock Dive.")
				elif partner_for("dive") < 0:
					show_page("home", partner_hint("dive"))
				else:
					QuestManager.start_quest(BELL, false)
					show_page("reef")
			else:
				show_page(key)
		"trails":
			if key == "training": show_page("training")
			elif key == "ending": show_page("trails", "Arthur • We played all ten calls. In the silence afterwards the fossil in my desk answered. I've left the window open.")
			else:
				trail = str(key)
				show_page("witness")
		"witness":
			_trail_choice(str(key))
		"survey":
			var t: Dictionary = Trails.TRAILS[trail]
			sequence += str(key)
			var wrong := not str(t.order).begins_with(sequence)
			if wrong:
				sequence = ""
			if Trails.solve(trail, origin, sequence):
				AudioManager.play_jingle("item_get")
				if Trails.stage(trail) == 3:
					show_page("trails", "Your earlier win counts. Report to %s in %s." % [GameState.format_story_text(t.npc), Trails.town(t.home)])
				else:
					show_page("witness")
			else:
				show_page("survey")
				if wrong: note = "Try again. " + note
		"training":
			_train(rows[index])
		"trait":
			if key == "yes":
				var mon: Dictionary = GameState.party[pupil]
				var kit := GameState.TrioSkills.for_member(mon)
				if not kit.is_empty():
					mon.ability = kit.ability
					mon.ability_id = kit.ability
					mon.active_ability = kit.ability
					GameState.party_changed.emit()
			show_page("training")
		"signature":
			var result := GameState.swap_creature_active_move(pupil, int(key), technique)
			show_page("training", "Move equipped." if result.ok else "Could not equip that move.")
		"journal":
			var pin := "" if key == GameState.get_flag(GameState.TRACKED_QUEST, "") else str(key)
			GameState.set_flag(GameState.TRACKED_QUEST, pin, false)
			show_page("home")
		"cup":
			if key == "cancel":
				show_page("home")
				return
			if GameState.get_first_battle_ready_party_index() < 0:
				show_page("home", "Heal your team before the match.")
				return
			var ctx := Cup.context(origin)
			if not ctx.is_empty():
				close()
				GameState.launch_battle(ctx, zone.player)
		"coach", "fly":
			var destination := str(key)
			if not OverworldManager.can_fast_travel_to_node(destination):
				show_page(page)
				return
			await _travel(destination)
		"school":
			technique = str(key)
			if not GameState.is_trial_cleared("trial_03_garrick" if technique == "fly" else "trial_04_soren"):
				show_page("school", "Win the %s trial first." % ("Kilnwick" if technique == "fly" else "Bogstilt"))
			else:
				show_page("pupils")
		"pupils":
			pupil = int(key)
			if GameState.party[pupil].moves.size() == 4:
				show_page("replace")
			else:
				await _teach(-1)
		"replace":
			await _teach(int(key))


func _travel(destination: String) -> void:
	busy = true
	var flying := page == "fly"
	var partner := partner_for("fly") if flying else GameState.get_first_battle_ready_party_index()
	var sprite: Texture2D
	if partner >= 0:
		sprite = BW2SpriteAtlas.get_species_texture(GameState.party[partner].species_id)
	var title := str(rows[index][1])
	var start := clock
	while clock - start < 1.35:
		transit = {"sky": flying, "t": (clock-start)/1.35, "sprite": sprite, "title": title}
		queue_redraw()
		await get_tree().process_frame
	close()
	OverworldManager.fast_travel_to_node(destination, zone)


func _draw_transit() -> void:
	var t := float(transit.t)
	var flying := bool(transit.sky)
	var bounds := Rect2(16, 52, 352, 138)
	for i in 46:
		draw_rect(Rect2(16, 52+i*3, 352, 3), Color("#24547a").lerp(Color("#f5a878"), i / 46.0))
	draw_circle(Vector2(296, 93), 19, PALE)
	for plane in 3:
		for x in range(0, 352, 2):
			var u := float(x) + t * (38 + 60 * plane)
			var ridge := 120 + plane*20 + floori(13*sin(u*0.046) + 7*sin(u*0.081 + plane) + 3*sin(u*0.19))
			draw_rect(Rect2(16+x, ridge, 2, 190-ridge), [Color("#827286"), Color("#464d6a"), Color("#243550")][plane])
	var pos := Vector2(68+roundi(t*246), 104-18*sin(t*PI) if flying else 137)
	if not flying:
		draw_rect(Rect2(bounds.position.x,161,352,4), GOLD)
		for i in range(17, 356, 14):
			draw_rect(Rect2(i,165,6,25), INK)
		for offset in [-25, 0, 25]:
			var hub := pos+Vector2(offset,16)
			draw_circle(hub, 9, INK)
			draw_circle(hub, 6, GOLD)
			draw_line(hub, hub + Vector2.from_angle(t*24)*5, INK, 2)
		draw_rect(Rect2(pos+Vector2(-40,-20),Vector2(80,31)), Color("#ab5239"))
		draw_rect(Rect2(pos+Vector2(-42,-23),Vector2(80,4)), GOLD)
		draw_rect(Rect2(pos+Vector2(-40,6),Vector2(80,3)), GOLD)
		# Brass rails frame the passenger window.
		draw_rect(Rect2(pos+Vector2(-38,-21),Vector2(71,2)), Color("#ffdc93"))
		for x in [-35, 16]:
			draw_rect(Rect2(pos+Vector2(x,-17),Vector2(14,20)), INK)
			draw_rect(Rect2(pos+Vector2(x+1,-16),Vector2(12,17)), Color("#3b6570"))
			draw_rect(Rect2(pos+Vector2(x+2,-15),Vector2(10,2)), MINT)
		draw_rect(Rect2(pos+Vector2(-17,-17),Vector2(29,21)), INK)
		draw_rect(Rect2(pos+Vector2(32,-34),Vector2(10,3)), GOLD)
		draw_rect(Rect2(pos+Vector2(38,-5),Vector2(4,6)), PALE)
		for x in range(-38,39,9):
			draw_rect(Rect2(pos+Vector2(x,9),Vector2(2,2)), PALE)
		var crank := Vector2.from_angle(t*24)*5
		draw_line(pos+Vector2(-25,16)+crank, pos+Vector2(25,16)+crank, PALE, 2)
		draw_rect(Rect2(pos+Vector2(34,-32),Vector2(6,22)), INK)
		for i in 4:
			var p := fmod(t*3.0 + i*0.25, 1.0)
			draw_circle(pos + Vector2(37-52*p,-35-22*p), 2+5*p, Color(1,0.95,0.82,1.0-p))
	else:
		for j in 5:
			var px := 20+fmod(340+j*69-t*320,320)
			draw_rect(Rect2(px,68+j*17,21,2), Color(1,1,1,0.55))
	if transit.sprite != null:
		var extent := 48 if flying else 22
		var offset := Vector2.ZERO if flying else Vector2(2,6)
		draw_texture_rect(transit.sprite, Rect2(pos - Vector2.ONE*extent*0.5 - offset, Vector2(extent,extent)), false)
	_text(Vector2(22, 216), ("FLY   /   " if flying else "JURASSIC MOVER   /   ") + str(transit.title), MINT, 335)


func swim(step: Vector2i) -> void:
	var next := diver + step
	if REEF[next.y][next.x] == "#":
		return
	diver = next
	if diver == BELL_POS and not recovered:
		recovered = true
		AudioManager.play_ui_sfx("confirm")
	elif diver == START and recovered:
		if not QuestManager.is_quest_completed(BELL):
			GameState.set_flag("ferry_bell_found", true, false)
			QuestManager.set_quest_progress(BELL, 1, 1, false)
			show_page("home", "A second bell rings below you. Take the first to Pip at the Bogstilt Jurassic Mover stop.")
		else:
			show_page("home", "Two bells answer across the water. The ferry knows its way home.")
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or busy:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not rows.is_empty():
		get_viewport().set_input_as_handled()
		index = wrapi(index + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, rows.size())
		if page in ["home", "trails", "training"] or page in Book: note = ""
		queue_redraw()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		var pos := get_local_mouse_position()
		if pos.y >= 209:
			_back()
		elif page != "reef" and pos.x < 182 and pos.y >= 54:
			var row := int((pos.y - 54) / ROW_HEIGHT) + _scroll()
			if row < rows.size() and pos.y < 198:
				index = row
				choose()
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() and page != "reef":
		return
	var code: int = event.keycode if event is InputEventKey else 0
	if event.is_action_pressed("ui_cancel") or code == KEY_H:
		_back()
		return
	var step := Vector2i.ZERO
	if code == KEY_W or event.is_action_pressed("ui_up", true): step = Vector2i.UP
	if code == KEY_S or event.is_action_pressed("ui_down", true): step = Vector2i.DOWN
	if code == KEY_A or event.is_action_pressed("ui_left", true): step = Vector2i.LEFT
	if code == KEY_D or event.is_action_pressed("ui_right", true): step = Vector2i.RIGHT
	if page == "reef":
		if step != Vector2i.ZERO: swim(step)
	elif page in ["tracks", "diary", "sightings"] and step.x != 0 and not rows.is_empty():
		index = clampi(index + step.x * VISIBLE_ROWS, 0, rows.size() - 1)
		queue_redraw()
	elif not rows.is_empty() and step.y != 0:
		index = wrapi(index + step.y, 0, rows.size())
		if page in ["home", "trails", "training"] or page in Book: note = ""
		queue_redraw()
	elif code == KEY_E or event.is_action_pressed("ui_accept"):
		choose()


func _back() -> void:
	if page in Book:
		var previous="home" if page=="voyages" else "voyages"
		show_page(previous)
		index=clampi(book_cursor.get(previous,0),0,rows.size()-1)
	elif page == "tracks":
		show_page("expeditions")
		for i in rows.size():
			if rows[i][0] == survey_group: index = i
	elif page in ["sightings", "echoes", "caches"]:
		show_page("habitats")
		for i in rows.size():
			if rows[i][0] == trailhead: index = i
	elif page == "survey":
		show_page("witness")
	elif page in ["signature", "trait"]:
		show_page("training")
	elif page in ["witness", "training"]:
		show_page("trails")
	elif page == "home":
		close()
	else:
		show_page("home")


const ROW_HEIGHT := 18
const VISIBLE_ROWS := 8


func _scroll() -> int:
	return clampi(index - VISIBLE_ROWS + 2, 0, maxi(0, rows.size() - VISIBLE_ROWS))


func _text(at: Vector2, value: String, color: Color, width: float, pt := 10) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, width, pt, color)


func _fit_label(label: String, width: float) -> String:
	if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= width:
		return label
	while label.length() > 1 and font.get_string_size(label + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > width:
		label = label.left(-1)
	return label + "…"


func _plate(x: float, y: float, w: float, h: float, cut: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(x+cut,y),Vector2(x+w,y),Vector2(x+w,y+h-cut),
		Vector2(x+w-cut,y+h),Vector2(x,y+h),Vector2(x,y+cut)]),tint)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 384, 240), Color(0.02, 0.04, 0.08, 0.65))
	var accent := Color("#f6a3cb") if page=="echoes" else MINT
	_plate(9,10,366,222,13,Color("#050c16e8"))
	_plate(10,9,364,220,12,Color("#b58753"))
	_plate(11,10,362,218,11,Color("#0b1927"))
	_plate(15,14,354,31,8,Color("#214254") if page!="echoes" else Color("#502642"))
	for i in 6:
		draw_line(Vector2(229+i*6,43),Vector2(247+i*6,15),Color(accent,0.08),3)
	_plate(265,18,100,22,5,Color("#0b1927"))
	draw_line(Vector2(23,45),Vector2(114,45),GOLD,2)
	for i in 8:
		draw_rect(Rect2(271+i*11,39,8,1),accent if i<GameState.get_cleared_trials_count() else Color("#466074"))
	var location_name := zone.display_name.strip_edges()
	if location_name.is_empty():
		location_name = str(OverworldManager.get_map_node(origin).get("display_name", origin.capitalize()))
	var place := "NAUTILUS" if page == "reef" else location_name.to_upper()
	var heading := "FIELD KIT   /   " + place
	# Keep both halves of a long map name clear of the emblem count.
	if font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > 242:
		_text(Vector2(24, 25), "FIELD KIT", MINT, 242, 9)
		_text(Vector2(24, 38), _fit_label(place, 242), GOLD, 242)
	else:
		_text(Vector2(24, 34), heading, GOLD, 242, 12)
	_text(Vector2(275, 33), "%d / 8  EMBLEMS" % GameState.get_cleared_trials_count(), MINT, 92)
	if not transit.is_empty():
		_draw_transit()
		return
	if page == "reef":
		_draw_reef()
		return
	for i in range(_scroll(), mini(rows.size(), _scroll() + VISIBLE_ROWS)):
		var y := 54 + ROW_HEIGHT * (i - _scroll())
		var active := index == i
		var art: Texture2D = module_art.get(rows[i][0])
		var width := 128 if art else 143
		_plate(21,y,158,ROW_HEIGHT-2,4,GOLD if active else Color("#192f41"))
		if active:
			draw_line(Vector2(26,y+1),Vector2(177,y+1),Color("#ffe9ab"),1)
			draw_rect(Rect2(18,y+4,2,9),accent)
			draw_colored_polygon(PackedVector2Array([Vector2(170,y+4),Vector2(175,y+8),Vector2(170,y+12)]),INK)
		if art:
			draw_texture_rect(art,Rect2(25,y+1,14,14),false)
		var label := _fit_label(str(rows[i][1]), width)
		_text(Vector2(43 if art else 26, y+12), label, INK if active else PALE, width)
	if rows.is_empty():
		_text(Vector2(27, 76), "See field notes" if page in ["cup", "pupils", "journal"] else "No departures", GOLD, 146)
	_plate(190,54,174,143,7,Color("#122638"))
	_plate(190,54,174,18,5,Color("#224151"))
	draw_line(Vector2(25,204),Vector2(359,204),Color("#3e535f"))
	if rows.size() > VISIBLE_ROWS:
		draw_rect(Rect2(183,54,2,142),Color("#213647"))
		var thumb := 142.0*VISIBLE_ROWS/rows.size()
		draw_rect(Rect2(183,54+(142-thumb)*_scroll()/(rows.size()-VISIBLE_ROWS),2,thumb),accent)
	if page=="home" and not rows.is_empty():
		var focus: Texture2D = module_art.get(rows[index][0])
		if focus:
			draw_arc(Vector2(330,165),25,clock,clock+5.0,32,Color(accent,0.13),1)
			draw_texture_rect(focus,Rect2(309,144,42,42),false,Color(1,1,1,0.17))
	_text(Vector2(201, 66), str({"home":"NEXT STOP","echoes":"HIVE SHIP","postline":"THREE KNOCKS","voyages":"ISLAND STORIES"}.get(page, page.to_upper())) + ("  %d/%d" % [index+1,rows.size()] if rows.size()>VISIBLE_ROWS else ""), accent, 155)
	draw_multiline_string(font, Vector2(201, 86), details(), HORIZONTAL_ALIGNMENT_LEFT, 154, 10, 8, PALE)
	var action := "Walk" if page == "sightings" and trailhead == "nearby" else "Confirm"
	if page == "diary":
		_text(Vector2(22, 219), "↑ ↓  Browse     Esc  Back", GOLD, 338)
		return
	if page == "journal" and not rows.is_empty():
		action = "Unpin" if rows[index][0] == GameState.get_flag(GameState.TRACKED_QUEST, "") else "Pin quest"
	_text(Vector2(22, 219), "↑ ↓  Select     E  %s     Esc  Back" % action, GOLD, 338)


func _draw_reef() -> void:
	for y in REEF.size():
		for x in REEF[y].length():
			var pos := Vector2(39 + x*18, 49 + y*16)
			var wall: bool = REEF[y][x] == "#"
			var deep := float(y) / 9.0
			draw_rect(Rect2(pos, Vector2(18,16)), Color("#176578").lerp(Color("#11254a"), deep))
			if wall:
				draw_rect(Rect2(pos, Vector2(18,16)), Color("#182434"))
				draw_rect(Rect2(pos, Vector2(18,3)), Color("#328485"))
				for j in 4:
					var h: int = 2 + (7*x + 3*y + j*5) % 9
					draw_rect(Rect2(pos + Vector2(1+j*4,15-h), Vector2(3,h)), Color("#255162"))
				if (x+y*5)%4 == 1:
					for j in 3:
						draw_rect(Rect2(pos + Vector2(4+j*3,3-j*2),Vector2(2,5+j*2)), Color("#ef9379"))
			elif (x+y)%3 == 0:
				draw_circle(pos+Vector2(8,12-fmod(clock*7+x,12)),1,Color("#6ed1cb"))
			if Vector2i(x,y) == START:
				draw_rect(Rect2(pos+Vector2(4,4),Vector2(10,8)), MINT)
				draw_rect(Rect2(pos+Vector2(7,1),Vector2(4,14)), PALE)
			if Vector2i(x,y) == BELL_POS and not recovered:
				draw_rect(Rect2(pos+Vector2(6,4),Vector2(6,7)),GOLD)
				draw_rect(Rect2(pos+Vector2(4,10),Vector2(10,2)),PALE)
				draw_circle(pos+Vector2(9,13),1,GOLD)
	var center := Vector2(48+diver.x*18,57+diver.y*16)
	draw_circle(center, 9, Color(0.35,0.9,0.96,0.42))
	var slot := partner_for("dive")
	if slot >= 0:
		var tex := BW2SpriteAtlas.get_species_texture(GameState.party[slot].species_id)
		if tex != null:
			draw_texture_rect(tex, Rect2(center - Vector2(10,10),Vector2(20,20)),false)
	_text(Vector2(24, 214), "WASD   •   " + ("Return to the mint buoy" if recovered else "Find the gold bell") + "   •   Esc  Surface", GOLD,338)
