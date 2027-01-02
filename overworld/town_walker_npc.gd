class_name TownWalkerNPC
extends DynamicLoreNPC

## Lightweight B2W2/HGSS-style Roaming Town NPC (res://overworld/town_walker_npc.gd).
## Walks a short, non-blocking 2-4 waypoint patrol path (or playfully chases a target dino)
## with idle pauses, directional facing, and instant yielding when OverworldPlayer approaches
## or interacts ([E]). Also supports GameState-reactive dialogue commenting on the player's
## Apex Crest count and/or current OverworldFollowerDinosaur species!

@export_group("Patrol & Yielding")
@export var patrol_waypoints: PackedVector2Array = PackedVector2Array()
@export var walk_speed_px: float = 28.0
@export var idle_pause_min: float = 1.6
@export var idle_pause_max: float = 3.2
@export var yield_radius_px: float = 34.0
@export var is_running_playfully: bool = false
@export var chase_target_name: String = ""
@export var chase_follow_dist_px: float = 24.0

@export_group("Reactive Dialogue (GameState)")
@export_enum("none", "crests", "follower", "both") var reactive_mode: String = "none"
@export_enum("none", "splicer_researcher", "curious_kid", "skeptical_elder", "lore_keeper") var reaction_persona: String = "none"
@export var lore_myth_id: String = ""
@export var reactive_town_label: String = "Kindle Isles"
@export var custom_intro_line: String = ""

var facing_dir: Vector2 = Vector2.DOWN
var is_yielding_to_player: bool = false

var _waypoint_idx: int = 0
var _pause_timer: float = 0.8
var _glance_timer: float = 1.4
var _stuck_timer: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _owner_zone: OverworldZone2D = null
var _chase_target: Node2D = null
var _waypoints_validated: bool = false


func _uses_custom_walker_patrol() -> bool:
	return true


func has_idle_movement_active() -> bool:
	return true


func get_resolved_archetype_id() -> String:
	var raw_h := archetype_id if not archetype_id.strip_edges().is_empty() else character_role_hint
	return CharacterArchetypeRegistry.resolve_archetype_id(raw_h, reaction_persona, npc_name)


func _ready() -> void:
	z_index = 0
	prop_style = "npc"
	super._ready()
	_rng.seed = absi((npc_id + name + str(int(position.x))).hash()) + 4099
	_pause_timer = _rng.randf_range(0.4, idle_pause_min)
	_last_pos = position
	if patrol_waypoints.is_empty():
		patrol_waypoints = PackedVector2Array([position])
	_owner_zone = _find_owner_zone()
	if _owner_zone != null and _owner_zone.is_node_ready():
		validate_patrol_waypoints(_owner_zone)


func _find_owner_zone() -> OverworldZone2D:
	var cur := get_parent()
	while cur != null:
		if cur is OverworldZone2D:
			return cur as OverworldZone2D
		cur = cur.get_parent()
	return null


func validate_patrol_waypoints(zone: OverworldZone2D = null) -> bool:
	## Ensures start position and all patrol waypoints sit on unobstructed walkable tiles clear of buildings/doors.
	var z: OverworldZone2D = zone if is_instance_valid(zone) else _find_owner_zone()
	_owner_zone = z
	if z == null:
		return true
	if z.is_point_blocked_for_creature_spawn(position, self, 8.0):
		position = z.find_nearest_walkable_ground_pos(position, self)
	var clean := PackedVector2Array()
	for wp in patrol_waypoints:
		var pt := wp
		if z.is_point_blocked_for_creature_spawn(pt, self, 8.0):
			pt = z.find_nearest_walkable_ground_pos(pt, self)
		if clean.is_empty() or clean[clean.size() - 1].distance_to(pt) > 6.0:
			clean.append(pt)
	if clean.is_empty():
		clean.append(position)
	patrol_waypoints = clean
	_waypoint_idx = clampi(_waypoint_idx, 0, maxi(0, patrol_waypoints.size() - 1))
	_waypoints_validated = true
	return true


func _process(delta: float) -> void:
	super._process(delta)
	if _owner_zone == null:
		_owner_zone = _find_owner_zone()
	if not _waypoints_validated and _owner_zone != null and _owner_zone.is_node_ready():
		validate_patrol_waypoints(_owner_zone)

	var p_node: OverworldPlayer = _owner_zone.player if is_instance_valid(_owner_zone) else null
	var ui_paused: bool = (
		is_talking
		or (GameState != null and GameState.is_pause_menu_open)
		or MesozoicUIStyle.is_any_dialogue_open()
	)
	var player_near := is_instance_valid(p_node) and position.distance_to(p_node.global_position) <= yield_radius_px
	is_yielding_to_player = player_near or ui_paused

	if is_yielding_to_player:
		is_walking = false
		if is_instance_valid(p_node) and position.distance_to(p_node.global_position) <= yield_radius_px + 20.0:
			facing_dir = _cardinalize(p_node.global_position - position)
		_sync_2d_sprite(delta)
		return

	if not chase_target_name.is_empty():
		_tick_playful_chase(delta)
		_sync_2d_sprite(delta)
		return

	if patrol_waypoints.size() <= 1:
		is_walking = false
		_glance_timer -= delta
		if _glance_timer <= 0.0:
			_glance_timer = _rng.randf_range(2.2, 4.4)
			var dirs: Array[Vector2] = [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]
			facing_dir = dirs[_rng.randi() % dirs.size()]
		_sync_2d_sprite(delta)
		return

	if _pause_timer > 0.0:
		_pause_timer -= delta
		is_walking = false
		_sync_2d_sprite(delta)
		return

	var target: Vector2 = patrol_waypoints[_waypoint_idx]
	var diff: Vector2 = target - position
	var dist: float = diff.length()
	if dist <= 3.0:
		position = target
		_waypoint_idx = (_waypoint_idx + 1) % patrol_waypoints.size()
		_pause_timer = _rng.randf_range(idle_pause_min, idle_pause_max)
		is_walking = false
		_stuck_timer = 0.0
		_sync_2d_sprite(delta)
		return

	var step_dir: Vector2 = diff / maxf(0.001, dist)
	var step_px: float = minf(dist, walk_speed_px * delta)
	var next_pos: Vector2 = position + step_dir * step_px

	# Safety guard: never step into player or into a building wall
	if is_instance_valid(p_node) and next_pos.distance_to(p_node.global_position) < yield_radius_px * 0.85:
		is_walking = false
		facing_dir = _cardinalize(p_node.global_position - position)
		_sync_2d_sprite(delta)
		return
	if is_instance_valid(_owner_zone) and _owner_zone.is_point_blocked_for_creature_spawn(next_pos, self, 4.0):
		_waypoint_idx = (_waypoint_idx + 1) % patrol_waypoints.size()
		_pause_timer = _rng.randf_range(0.8, 1.6)
		is_walking = false
		_sync_2d_sprite(delta)
		return

	position = next_pos
	facing_dir = _cardinalize(step_dir)
	is_walking = true

	if position.distance_to(_last_pos) < 0.05:
		_stuck_timer += delta
		if _stuck_timer > 1.2:
			_waypoint_idx = (_waypoint_idx + 1) % patrol_waypoints.size()
			_stuck_timer = 0.0
	else:
		_stuck_timer = 0.0
	_last_pos = position
	_sync_2d_sprite(delta)


func _tick_playful_chase(delta: float) -> void:
	if not is_instance_valid(_chase_target) and get_parent() != null:
		_chase_target = get_parent().get_node_or_null(chase_target_name) as Node2D
	if not is_instance_valid(_chase_target):
		is_walking = false
		return
	var diff: Vector2 = _chase_target.position - position
	var dist: float = diff.length()
	if dist <= chase_follow_dist_px:
		is_walking = false
		facing_dir = _cardinalize(diff)
		return
	var dir: Vector2 = diff / maxf(0.001, dist)
	var next_pos: Vector2 = position + dir * minf(dist - chase_follow_dist_px * 0.8, walk_speed_px * delta)
	if is_instance_valid(_owner_zone) and _owner_zone.is_point_blocked_for_creature_spawn(next_pos, self, 4.0):
		is_walking = false
		return
	position = next_pos
	facing_dir = _cardinalize(dir)
	is_walking = true


func _sync_2d_sprite(delta: float) -> void:
	if is_instance_valid(_char_sprite):
		_char_sprite.update_locomotion(facing_dir, is_walking, is_running_playfully and is_walking, delta)


func _cardinalize(v: Vector2) -> Vector2:
	if v.length_squared() < 0.0001:
		return facing_dir
	if absf(v.x) >= absf(v.y):
		return Vector2.RIGHT if v.x >= 0.0 else Vector2.LEFT
	return Vector2.DOWN if v.y >= 0.0 else Vector2.UP


func interact(player_node: OverworldPlayer = null) -> Dictionary:
	is_walking = false
	if is_instance_valid(player_node):
		facing_dir = _cardinalize(player_node.global_position - position)
		_sync_2d_sprite(0.0)
	return super.interact(player_node)


# A return visit should tell us what changed here. Keep rare fusion reactions
# and dedicated lore keepers on their own dialogue paths.
const NEIGHBOR_STORIES := {
	"BasaltNeighborNora": ["side_fourth_footprint", "I set out two bowls each dawn. One for the alley stray, one for that little print on the old tablet. Follow the amber tracks.", "Six tablets, one family. This morning both bowls were empty."],
	"BasaltCoveNeighbor": ["side_last_ferry", "A ferry used to call here long after the last boat was sold. Ask Pip aboard the Jurassic Mover in Bogstilt.", "The ferry stopped last night. I waved a white cloth and somebody waved back."],
	"Route1BenchHiker": ["trainer_r1_kian", "That scout's been introducing himself to a tree for half an hour. Give him a minute.", "Toby came sprinting past. Said he'd finally had a real battle. He was grinning so hard he swallowed a bug."],
	"OchreGuildDiggerA": ["trainer_r1_rex", "Rex lost another lunch tin. If you see one scuttling along Route 1, don't put your fingers near the latch.", "Trilobug brought back the tins. It kept the spoons. Fair trade."],
	"OchreMuseumVisitor": ["mover_cup_0", "Bea runs the mill and the first Mover Cup match. Press H here. If you see a cloud of flour, you're in the right place.", "We're dusting the exhibit with Bea's flour. Look where the prints turn back. A big one waited for the little one."],
	"FernhollowGardener": ["mover_cup_1", "Otis's birds stole the starter for my sourdough. He says they're nesting on it.", "Six buns hatched this morning. I put a little butter on one and it flew away."],
	"FernhollowBikeFan": ["bike", "I learned to ride on mud. Nice soft landings. Wheelworks here in Fernhollow could use a hand if you're after a bike.", "There's dried mud on your spokes! Press B outside to ride. Take the ramps straight on."],
	"SparkcragEngineer": ["side_fourth_footprint", "The new grid clicks three times a night. There's a fourth click in the old stone under my workshop.", "I put a gap in the timer. Now the stone gets the last word. The lights haven't flickered in weeks."],
	"AshcradleCalderaScout": ["trial_03_garrick", "See that updraft? I threw my hat in there on my first patrol. I retire next week. Still waiting.", "Hector cleared you for Fly. Teach a flying partner at level 25 with H. If you see my hat, it answers to Gladys."],
	"AshcradleSmithHelper": ["mover_cup_2", "June wants me to test her new kiln bread. I'm fetching the rock hammer.", "I broke a tooth yesterday. Today she made the softest loaf I've ever had. She finally lets the dough rest."],
	"BogstiltBoardwalkStroller": ["side_last_ferry", "Pip waits here after the last run, listening for his mother's bell. Open the Jurassic Mover with H. Ask him why.", "Pip went home before dusk. First night in years. I stayed to wave the ferry through."],
	"BogstiltBayouFisher": ["trial_04_soren", "Agatha taught my partner to dive. First thing she hauled up was my wedding ring. Second was somebody else's.", "Agatha opened Dive in your Field Kit. Train a Water partner to level 17, then dive at Port Nautilus."],
	"TideglassPierSailor": ["side_last_ferry", "Down on the reef, the gold glint is the bell. Come back to the mint buoy. Don't follow any lights that move.", "No more lights beneath the pier. Except on Sundays. She still takes the old crew fishing."],
	"TideglassMuseumGuest": ["side_fourth_footprint", "I've measured the fossil tracks. Parents walk slower here. I wonder which little one fell behind.", "You found the last slab. See that tiny scuff beside the giant heel? They caught up."],
	"FrosthearthMountaineerA": ["mover_cup_5", "Lost in a whiteout, I followed a lantern home. All the way down I could hear a child humming.", "Nellie knows the tune. I taught it to her when she was little. She was carrying the lamp for me."],
	"CycadTreehouseLocal": ["mover_cup_6", "Basil's orchard ripens backwards. Kit's already sold out of tomorrow's jam. Try the Mover Cup for a taste.", "Your jar arrived yesterday. I ate it next week. I owe you an apology sometime last spring."],
	"DrakeperchDragonTamer": ["mover_cup_7", "I send a postcard from every stop. Patty keeps the ones that come back. I never asked why.", "She stitched them into a map for me. Every last stop, right down to the bench on Route 1."],
	"RimwatchTournamentFan": ["side_mover_cup", "A scout in worn boots saved nine seats in the front row. I asked who they're for. He said I'd see.", "A miller, a diver, a conductor... all that way to watch two kids who first met on a dirt road."],
	"SpliceBattleTourist": ["side_mover_cup", "I used to think you could splice two champions and skip all the losing. My first partner knows better.", "I took Velorix back to that tree on Route 1. This time I remembered every word."],
}


func _neighbor_story() -> String:
	var story: Array = NEIGHBOR_STORIES.get(str(name), [])
	if story.is_empty():
		return ""
	var event := str(story[0])
	var resolved := false
	if event.begins_with("side_"):
		resolved = QuestManager.is_quest_completed(event)
	elif event.begins_with("trial_"):
		resolved = GameState.is_trial_cleared(event)
	elif event == "bike":
		resolved = GameState.has_bicycle()
	else:
		resolved = GameState.is_trainer_defeated(event)
	if not resolved and event == "side_last_ferry" and GameState.get_flag("ferry_bell_found", false):
		return "That bell! Hurry to Bogstilt and open the Jurassic Mover with H. Pip will know it by the sound."
	return str(story[2 if resolved else 1])


# Give the opening call a lead in town. Preserve the existing quest hints
# and keep the ferry bell hand-in urgent while it is in the player's bag.
func _night_mail() -> String:
	const Mail = preload("res://scripts/expedition/journey.gd")
	if GameState.party.is_empty():return ""
	match str(name):
		"BasaltNeighborNora":
			if Mail.done("hush"):return "Someone left a stamp in the little bowl. I think I’ve been paid."
			if not Mail.done("rattle"):return "I heard three knocks before breakfast. Patty’s looking for help. Press H and look under Island stories for Three knocks."
			if not Mail.done("postbag"):return "I sewed that seat myself. Forty-eight years and nobody thought to look in the lining."
		"TideglassPierSailor":
			if GameState.get_flag("ferry_bell_found",false) and not QuestManager.is_quest_completed("side_last_ferry"):return ""
			if Mail.done("hush"):return "First boat out carried three hatchlings. Each one tried to pay with the same stamp."
			if Mail.done("postbag"):
				if Mail.done("treaty"):return "Pearl has the second key. Open Three knocks here and take A quiet crossing. Leave the siren off."
				return "Two locks on that nursery. You’ll need the second key from the Open Court on the Lost Continent."
			if Mail.done("rattle"):
				if GameState.get_cleared_trials_count()<5:return "Five emblems for the night post. I’d lend you mine, but they’re sewn to my good trousers."
				return "Nell’s been waiting for the mail. Press H and open Island stories. The night post is under Three knocks."
	return ""


func resolve_active_dialogue() -> Dictionary:
	# 1. Reflective Era / Caldera / Accord Lore Keepers (Whitecap Village, Pteros Peak, Camp Cretacea)
	if reaction_persona == "lore_keeper" and not lore_myth_id.strip_edges().is_empty():
		var lore_entry := DialogueDatabase.get_era_lore_entry(lore_myth_id)
		var lore_lines := PackedStringArray()
		var raw_l: Variant = lore_entry.get("lines", [])
		if raw_l is Array:
			for ln in (raw_l as Array):
				var s := str(ln).strip_edges()
				if not s.is_empty():
					lore_lines.append(s)
		var follower_info_lk := _get_active_follower_info()
		if bool(follower_info_lk.get("is_triple_fused", false)):
			lore_lines.append("Wait... a harmonized Tri-Core partner walks beside you! Truly, the spirit of The Accord endures in your hands.")
		elif bool(follower_info_lk.get("is_fused", false)):
			lore_lines.append("I see your %s carries Crucible resonance born of trust—even the ancient Wardens would smile." % str(follower_info_lk.get("name", "partner")))
		if not lore_lines.is_empty():
			return {
				"source": "lore_keeper:%s" % lore_myth_id,
				"dialogue_id": get_effective_dialogue_id(),
				"speaker": str(lore_entry.get("speaker", npc_name)),
				"role_hint": get_resolved_archetype_id(),
				"stage": "lore",
				"triggers_battle": false,
				"battle_id": "",
				"lines": lore_lines,
				"act": GameState.get_current_story_act() if GameState != null else 1,
			}

	# 2. Dedicated Infinite Fusion-style Splicer Researchers, Curious Kids & Skeptical Elders
	if reaction_persona in ["splicer_researcher", "curious_kid", "skeptical_elder"] and GameState != null:
		var follower_info_p := _get_active_follower_info()
		var fusion_lines := DialogueDatabase.build_fusion_reaction_lines(reaction_persona, follower_info_p, reactive_town_label)
		if not fusion_lines.is_empty():
			var tier_tag := "triple_fusion" if bool(follower_info_p.get("is_triple_fused", false)) else ("double_fusion" if bool(follower_info_p.get("is_fused", false)) else "standard")
			return {
				"source": "fusion_persona:%s:%s" % [reaction_persona, tier_tag],
				"dialogue_id": get_effective_dialogue_id(),
				"speaker": npc_name,
				"role_hint": get_resolved_archetype_id(),
				"stage": tier_tag,
				"triggers_battle": false,
				"battle_id": "",
				"lines": fusion_lines,
				"act": GameState.get_current_story_act(),
			}

	if GameState != null and NEIGHBOR_STORIES.has(str(name)):
		var partner := _get_active_follower_info()
		if not partner.get("is_fused", false) and not partner.get("is_triple_fused", false):
			var stories:=PackedStringArray([_neighbor_story()])
			var mail:=_night_mail()
			if mail:stories.append(mail)
			return {
				"source": "reactive:%s:%s" % [reactive_mode, npc_id],
				"dialogue_id": get_effective_dialogue_id(), "speaker": npc_name,
				"role_hint": get_resolved_archetype_id(), "stage": "reactive",
				"triggers_battle": false, "battle_id": "",
				"lines": stories,
				"act": GameState.get_current_story_act(),
			}

	if reactive_mode == "none" or GameState == null:
		return super.resolve_active_dialogue()
	var lines := PackedStringArray()
	if not custom_intro_line.strip_edges().is_empty():
		lines.append(custom_intro_line.strip_edges())

	var crests: int = _get_apex_crest_count()
	var follower_info := _get_active_follower_info()

	if reactive_mode in ["crests", "both"]:
		lines.append(_build_crest_reaction_line(crests))
	if reactive_mode in ["follower", "both"]:
		if bool(follower_info.get("is_fused", false)) or bool(follower_info.get("is_triple_fused", false)):
			var gen_f := DialogueDatabase.build_fusion_reaction_lines("general", follower_info, reactive_town_label)
			if not gen_f.is_empty():
				for fln in gen_f:
					lines.append(fln)
			else:
				lines.append(_build_follower_reaction_line(follower_info))
		else:
			lines.append(_build_follower_reaction_line(follower_info))

	if lines.is_empty():
		return super.resolve_active_dialogue()
	return {
		"source": "reactive:%s:%d" % [reactive_mode, crests],
		"dialogue_id": get_effective_dialogue_id(),
		"speaker": npc_name,
		"role_hint": get_resolved_archetype_id(),
		"stage": "reactive",
		"triggers_battle": false,
		"battle_id": "",
		"lines": lines,
		"act": GameState.get_current_story_act(),
	}


func _get_apex_crest_count() -> int:
	if GameState == null:
		return 0
	var count: int = 0
	if "cleared_trials" in GameState and GameState.cleared_trials is Array:
		count = (GameState.cleared_trials as Array).size()
	for i in range(1, 9):
		if bool(GameState.get_flag("apex_trial_%d_cleared" % i, false)):
			count = maxi(count, i)
	return clampi(count, 0, 8)


func _species_display_name(sp_id: String) -> String:
	var key := sp_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	if GameState != null and GameState.SPECIES_BASE_DATA.has(key):
		return str((GameState.SPECIES_BASE_DATA[key] as Dictionary).get("name", key.capitalize()))
	return key.capitalize()


func _get_active_follower_info() -> Dictionary:
	var sp_id: String = ""
	var disp_name: String = ""
	var types: Array = []
	var is_fused: bool = false
	var is_triple: bool = false
	var head_id: String = ""
	var body_id: String = ""
	var third_id: String = ""
	var is_shiny: bool = false
	var hp: int = 20
	var max_hp: int = 20
	var status: String = ""
	if is_instance_valid(_owner_zone) and is_instance_valid(_owner_zone.follower):
		if "species_id" in _owner_zone.follower:
			sp_id = str(_owner_zone.follower.get("species_id")).strip_edges().to_lower()
	if GameState != null:
		var lead: Dictionary = {}
		for m_v in GameState.party:
			if not (m_v is Dictionary):
				continue
			var md: Dictionary = m_v as Dictionary
			if bool(md.get("is_egg", false)):
				continue
			if int(md.get("hp", 0)) > 0:
				lead = md
				break
			if lead.is_empty():
				lead = md
		if not lead.is_empty():
			if sp_id.is_empty():
				sp_id = str(lead.get("species_id", "")).strip_edges().to_lower()
			disp_name = str(lead.get("nickname", lead.get("display_name", lead.get("name", "")))).strip_edges()
			if lead.has("types") and lead["types"] is Array:
				types = (lead["types"] as Array).duplicate()
			is_triple = bool(lead.get("is_triple_fused", false))
			is_fused = bool(lead.get("is_fused", false)) or is_triple
			head_id = str(lead.get("head_species_id", lead.get("head_id", ""))).strip_edges().to_lower()
			body_id = str(lead.get("body_species_id", lead.get("body_id", ""))).strip_edges().to_lower()
			if is_triple and lead.get("triple_species_ids") is Array:
				var tids: Array = lead["triple_species_ids"] as Array
				if tids.size() >= 1 and head_id.is_empty():
					head_id = str(tids[0]).strip_edges().to_lower()
				if tids.size() >= 2 and body_id.is_empty():
					body_id = str(tids[1]).strip_edges().to_lower()
				if tids.size() >= 3:
					third_id = str(tids[2]).strip_edges().to_lower()
			is_shiny = bool(lead.get("is_shiny", lead.get("shiny", false)))
			hp = int(lead.get("hp", 20))
			max_hp = maxi(1, int(lead.get("max_hp", 20)))
			status = str(lead.get("status", "")).strip_edges().to_lower()
	if disp_name.is_empty() and not sp_id.is_empty() and GameState != null and GameState.SPECIES_BASE_DATA.has(sp_id):
		var sd: Dictionary = GameState.SPECIES_BASE_DATA[sp_id] as Dictionary
		disp_name = str(sd.get("name", sp_id.capitalize()))
		if types.is_empty() and sd.has("types") and sd["types"] is Array:
			types = (sd["types"] as Array).duplicate()
	if disp_name.is_empty():
		disp_name = sp_id.capitalize() if not sp_id.is_empty() else "partner"
	var ptype: String = str(types[0]) if not types.is_empty() else "Mesozoic"
	return {
		"species_id": sp_id,
		"name": disp_name,
		"type": ptype,
		"types": types,
		"is_fused": is_fused,
		"is_triple_fused": is_triple,
		"head_id": head_id,
		"head_name": _species_display_name(head_id) if not head_id.is_empty() else disp_name,
		"body_id": body_id,
		"body_name": _species_display_name(body_id) if not body_id.is_empty() else "partner",
		"third_id": third_id,
		"third_name": _species_display_name(third_id) if not third_id.is_empty() else "core",
		"is_shiny": is_shiny,
		"hp": hp,
		"max_hp": max_hp,
		"status": status,
	}


func _build_crest_reaction_line(crests: int) -> String:
	if GameState != null and GameState.is_prime_sovereign:
		return "Wait—you're the Epoch Champion of the Kindle Isles! Seeing all 8 Apex Crests shining in %s is unforgettable!" % reactive_town_label
	if crests >= 8:
		return "All 8 Apex Crests gleaming on your case?! %s is rooting for you atop Steamworks!" % reactive_town_label
	if crests >= 5:
		return "%d Apex Crests already! Word travels fast across the Volcanic Ring—you're practically ready for the Cretaceous cliffs!" % crests
	if crests >= 2:
		return "Whoa, %d Apex Crests! %s folk love watching challengers climb the Kindle Isles circuit!" % [crests, reactive_town_label]
	if crests == 1:
		return "You've got your first Apex Crest from Warden Monty! Keep that momentum rolling through %s!" % reactive_town_label
	return "Just starting out on the Kindle Isles circuit? Visit the Med-Bay and check our Town Notice Board before challenging the local Warden!"


func _build_follower_reaction_line(info: Dictionary) -> String:
	var sp: String = str(info.get("species_id", ""))
	var nm: String = str(info.get("name", "partner"))
	var ptype: String = str(info.get("type", "Mesozoic"))
	match sp:
		"kindlony", "pyrodon":
			return "Oh! Your %s's tail embers look so cozy and bright—everybody in %s adores fiery theropods!" % [nm, reactive_town_label]
		"finnyx", "tidalyx":
			return "Look how smoothly your %s glides beside you! That coastal sheen really suits %s's breeze." % [nm, reactive_town_label]
		"cycylo", "verdalo":
			return "What a sturdy leafy frill on your %s! It looks right at home around %s's ancient ferns." % [nm, reactive_town_label]
		"trilobug":
			return "A lucky %s following right behind you! Quarry crews say Trilobug can sniff out buried amber veins from paces away." % nm
		"tricerock", "ankylith":
			return "Whoa—your %s's basalt armor looks rock-solid! Nothing on the trail is knocking you two off balance." % nm
		"velorix":
			return "Your %s has razor-sharp eyes! You two must fly through route encounters at top speed." % nm
		"pteravolt":
			return "Crackling wings on your %s! Even Galvona's wind-wheels hum louder when a storm-glider strolls by." % nm
		_:
			return "Your %s looks super bonded with you! A %s-type partner always draws smiles walking through %s." % [nm, ptype, reactive_town_label]
