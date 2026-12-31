class_name StoryDirector
extends RefCounted

## Centralized 3-Act Narrative Script & Overworld Placement Director for Amber Epoch.
## Tone: Grounded, mature Pokémon Platinum / Black 2 & White 2 / Infinite Fusion writing.
## Concise 2-3 line boxes, zero cartoonish banter, real emotional stakes:
##  - Act 1 (Triassic Basin — Genesis): Bedroom TV tremors -> Mom gear -> Rory outside ->
##    Lab starter + Webb remote siphon tremor + Rory 1v1 + Ignisaur Prime roar ->
##    Route 1 Society Grunts + Rory warning -> Galvona March incognito #1 +
##    Warden Monty + Rory rematch -> Caldera Flats Ernest warning + Foreman Angus + Ignisaur Prime.
##  - Act 2 (Jurassic Canopy — Adaptation & The Twist): Canopy Basin March incognito #2 ->
##    Central Station von Valencius confession & Tri-Core logs -> Canopy / Storm-Glass Dr. Webb
##    draining Voltrax Prime -> Plot Twist Cutscene (March drops disguise, unveils Project K-Pg,
##    and reveals Rory's family partner was her first stasis test subject).
##  - Act 3 (Cretaceous Highlands — Extinction): Stormcrest Highlands / K-Pg Spire breach ->
##    2v2 Doubles with Rival Rory vs Foreman Angus & Dr. Webb -> 3-Phase SPECIMEN ZERO climax ->
##    Tri-Splicer shatters, 3 Titans separate safely, March quietly accepts defeat.
##  - Finale (Epoch Citadel): Ernest & Champion Rory twist at Apex Observatory.

const COLOR_VALENCIUS := Color(0.24, 0.90, 0.98)
const COLOR_VEX := Color(1.0, 0.58, 0.24)
const COLOR_VESPERA := Color(0.94, 0.72, 0.26)
const COLOR_KORR := Color(1.0, 0.42, 0.20)
const COLOR_SERA := Color(0.20, 0.92, 1.0)
const COLOR_TARO := Color(0.96, 0.64, 0.28)
const COLOR_AURELIUS := Color(0.92, 0.88, 0.76)
const COLOR_GRUNT := Color(0.86, 0.36, 0.36)
const COLOR_ALERT := Color(1.0, 0.32, 0.28)


static func get_bedroom_tv_alert_lines() -> PackedStringArray:
	return PackedStringArray([
		"PALEO-NET • A tremor shook Triassic Crater at dawn. Residents heard three knocks before the lights went out.",
		"The Grid was offline for eleven minutes. A fossil in the museum kept tapping the whole time.",
		"Prof. von Valencius asks anyone with a recording to bring it to Basalt Haven.",
	])


static func get_mom_intro_lines(player_name: String) -> PackedStringArray:
	return PackedStringArray([
		"Hear that, %s? Three little taps. I thought it was you asking to come in." % player_name,
		"It's coming from the stone under the floorboards. The Professor heard it too. He's gone north to Route 1.",
		"Take your RUNNING SHOES and PALEO-GEAR RIG. Hold [SHIFT] to run or use [CAPSLOCK] for Auto-Run. Find the Professor on Route 1!",
	])


static func get_lab_sera_tremor_lines() -> Array[Dictionary]:
	return [
		{
			"speaker": "CONTAINMENT ALERT",
			"portrait_id": "sera",
			"accent_color": COLOR_ALERT,
			"text": "RELAY 04  /  REMOTE SIPHON DETECTED     •     Audio input: three pulses.",
		},
		{
			"speaker": "DR. WEBB",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "One starter, two heartbeats. Yours just slowed to match its trainer's. Did you see that, Doctor?",
		},
		{
			"speaker": "DR. WEBB",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "I can do that for the whole basin. Nobody has to lose another partner. The Triassic relay is ours.",
		},
		{
			"speaker": "PROF. VON VALENCIUS",
			"portrait_id": "valencius",
			"accent_color": COLOR_VALENCIUS,
			"text": "Webb, wait! ...She's gone. Your partner picked that rhythm. The Society plans to pick it for every living thing on the Grid.",
		},
	]


static func get_act2_vespera_twist_dialogue() -> Array[Dictionary]:
	return [
		{
			"speaker": "DR. MARCH",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Lower your visor, Webb. They earned the truth—just as Arthur and I earned this ruin thirty years ago.",
		},
		{
			"speaker": "RIVAL RORY",
			"portrait_id": "vex",
			"accent_color": COLOR_VEX,
			"text": "Dr. Florence March? You were the woman in Galvona! You run the Society? Wait. How do you know Professor von Valencius?",
		},
		{
			"speaker": "DR. MARCH",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Arthur and I built the Amber Grid together. When its core began to rot, he walked away and called it 'natural.'",
		},
		{
			"speaker": "DR. MARCH",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Extinction is a slow violence, child. Amber does not hurt. Amber does not decay. Project K-Pg will preserve the Isles forever.",
		},
		{
			"speaker": "DR. MARCH",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "And Rory—your family's partner wasn't an accident. It was my first stable stasis proof. Still whole. Still painless.",
		},
		{
			"speaker": "RIVAL RORY",
			"portrait_id": "vex",
			"accent_color": COLOR_VEX,
			"text": "...You froze it on purpose?! You trapped an apex creature inside glass like a museum trophy and called it MERCY?!",
		},
		{
			"speaker": "DR. WEBB",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "Conduit Titan telemetry extracted. Specimen volatility nominal. Initiating transfer to K-Pg Spire.",
		},
	]


static func get_act3_chimera_climax_dialogue() -> Array[Dictionary]:
	return [
		{
			"speaker": "DR. MARCH",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Look out over the crater. Three eras, crumbling back into ash. Give me one honest reason to let them suffer again.",
		},
		{
			"speaker": "DR. WEBB",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "Director—wait! The Ignition, Conduit, and Extinction cores aren't syncing—the containment shell is cracking—!",
		},
		{
			"speaker": "DR. WEBB",
			"portrait_id": "sera",
			"accent_color": COLOR_ALERT,
			"text": "It's rewriting its own genetic code! My visor can't parse it—get back, it's NOT stable!!",
		},
		{
			"speaker": "RIVAL RORY",
			"portrait_id": "vex",
			"accent_color": COLOR_VEX,
			"text": "That thing is tearing itself apart, March! You didn't create an apex—you built an abomination! Don't get in my way—actually, scratch that... flank me and let's shatter it!",
		},
		{
			"speaker": "DR. MARCH",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "If pain is the price of permanence, let it burn through once and end forever. Awaken—SPECIMEN ZERO!",
		},
	]


static func populate_zone_story_actors(zone: OverworldZone2D) -> int:
	if not is_instance_valid(zone) or not is_instance_valid(zone.ysort_entities):
		return 0
	var spawned := 0
	var zid := zone.zone_id.strip_edges().to_lower()
	match zid:
		"basalt_haven":
			spawned += _populate_basalt_haven(zone)
		"route_1":
			spawned += _populate_route_1(zone)
		"ochrebasin":
			spawned += _populate_ochrebasin_live(zone)
		"fernhollow":
			spawned += _populate_fernhollow_live(zone)
		"sparkcrag_city":
			spawned += _populate_sparkcrag_city(zone)
		"ashcradle":
			spawned += _populate_ashcradle_live(zone)
		"bogstilt":
			spawned += _populate_bogstilt_live(zone)
		"tideglass_cove":
			spawned += _populate_tideglass_cove_live(zone)
		"frosthearth":
			spawned += _populate_frosthearth_live(zone)
		"cycad_spire":
			spawned += _populate_cycad_spire_live(zone)
		"caldera_flats":
			spawned += _populate_caldera_flats(zone)
		"amberlink_hub":
			spawned += _populate_amberlink_hub(zone)
		"fernwood_canopy":
			spawned += _populate_canopy_basin(zone)
		"storm_glass_lattice":
			spawned += _populate_stormcrest_highlands(zone)
		"kpg_central_spire":
			spawned += _populate_drakeperch_summit(zone)
		"drakeperch":
			spawned += _populate_drakeperch_live(zone)
		"rimwatch_camp":
			spawned += _populate_rimwatch_camp_live(zone)
		"epoch_citadel":
			spawned += _populate_epoch_citadel_approach(zone)
		"geyserwind_hall":
			spawned += _populate_geyserwind_hall_live(zone)
	return spawned


static func _add_story_npc(
	zone: OverworldZone2D,
	node_name: String,
	display_name: String,
	role_hint: String,
	pos: Vector2,
	accent: Color,
	dialogue_by_act: Dictionary,
	flag_overrides: Dictionary = {},
	flag_to_set: String = "",
	p_dialogue_id: String = ""
) -> DynamicLoreNPC:
	if zone.ysort_entities.get_node_or_null(node_name) != null:
		return null
	var npc := DynamicLoreNPC.new()
	npc.name = node_name
	npc.npc_id = p_dialogue_id if not p_dialogue_id.is_empty() else node_name.to_lower()
	npc.dialogue_id = p_dialogue_id
	npc.npc_name = display_name
	npc.prop_style = "npc"
	npc.character_role_hint = role_hint
	npc.accent_color = accent
	npc.position = pos
	npc.dialogue_by_act = dialogue_by_act.duplicate(true)
	npc.flag_override_dialogue = flag_overrides.duplicate(true)
	npc.flag_to_set_on_read = flag_to_set
	zone.ysort_entities.add_child(npc)
	return npc


static func _add_story_trigger(
	zone: OverworldZone2D,
	node_name: String,
	pos: Vector2,
	box_size: Vector2,
	event_flag: String,
	lines: Array[Dictionary],
	extra_flags: PackedStringArray = PackedStringArray(),
	required_flags: PackedStringArray = PackedStringArray(),
	launch_boss: bool = false,
	boss_id: String = "none",
	is_doubles: bool = false,
	hazard_preset: String = "",
	required_flags_or_min_trials: int = 0
) -> SyndicateEventTrigger:
	if zone.ysort_entities.get_node_or_null(node_name) != null:
		return null
	if not event_flag.is_empty() and bool(GameState.get_flag(event_flag, false)):
		return null
	var trig := SyndicateEventTrigger.new()
	trig.name = node_name
	trig.position = pos
	trig.cutscene_id = event_flag if not event_flag.is_empty() else node_name.to_lower()
	trig.allowed_zones = PackedStringArray([zone.zone_id])
	trig.is_syndicate_villain_event = true
	trig.event_flag_to_set = event_flag
	trig.extra_flags_to_set = extra_flags
	trig.required_flags = required_flags
	trig.required_flags_or_min_trials = required_flags_or_min_trials
	trig.dialogue_lines = lines
	trig.launch_boss_battle = launch_boss
	trig.boss_id = boss_id
	trig.is_doubles_battle = is_doubles
	trig.arena_hazard_preset = hazard_preset
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = box_size
	col.shape = sh
	trig.add_child(col)
	zone.ysort_entities.add_child(trig)
	return trig


static func _populate_basalt_haven(zone: OverworldZone2D) -> int:
	# Rival Rory walk-up encounters (RivalVexMorningGreeting + StoryNPC_VexBasaltHaven) are
	# mounted directly in scenes/overworld/basalt_haven.tscn so zero duplicate Rory sprites spawn!
	# Post-Champion Homecoming: Prof. von Valencius greets the new Epoch Champion right in front of his Lab!
	if GameState == null or (not GameState.is_prime_sovereign and not bool(GameState.get_flag("champion_defeated", false))):
		return 0
	var count := 0
	if _add_story_npc(
		zone,
		"StoryNPC_ValenciusHomecoming",
		"Prof. von Valencius",
		"valencius",
		Vector2(396.0, 286.0),
		COLOR_VALENCIUS,
		{
			1: [
				"Welcome home, Epoch Champion! The entire village watched your Hall of Epochs triumph over Rival Rory!",
				"Step inside my Lab immediately—our amber seismographs just spiked with strange purple synaptic tremors from Basalt Chasm, while the Fusion Archipelago ferry and 154 Canon Domains also await!",
			],
			3: [
				"Welcome home, Epoch Champion! The entire village watched your Hall of Epochs triumph over Rival Rory!",
				"Step inside my Lab for an urgent Operation Synapse briefing—and check your World Map [M] for the Fusion Archipelago, Caldera Observatory's sky breaches, and all 154 Canon Domains!",
			],
			4: [
				"Welcome home, Epoch Champion! Step inside my Lab anytime for Operation Synapse briefings or Rift Biomass evolution stone synthesis—and explore the Fusion Archipelago, Caldera Observatory, and Canon Domains!",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_route_1(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	if _add_story_npc(
		zone,
		"StoryNPC_Route1SyndicateGrunt",
		"Society Siphoner",
		"grunt",
		Vector2(cx - 42.0, cy - 28.0),
		COLOR_GRUNT,
		{
			1: [
				"Hands off the drill, kid! Dr. Webb wants the amber around these tracks left in one piece.",
				"See the little prints inside the big ones? Two animals, walking in step. We need the whole trail.",
			],
			2: [
				"Tch... our Triassic taps are dry anyway. Everything worth taking is already routed to the Jurassic Canopy.",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"The siphon rigs are dead. Guess March's 'mercy' ended up hurting more than it saved...",
			],
		},
		GameState.StoryFlags.ACT1_ROUTE1_GRUNTS_SEEN,
		"route1_syndicate_grunt"
	) != null:
		count += 1

	var r1_vex := _add_story_npc(
		zone,
		"StoryNPC_Route1VexWarning",
		"Rival Rory",
		"vex",
		Vector2(cx + 36.0, cy - 44.0),
		COLOR_VEX,
		{
			1: [
				"Three taps. My old partner used to knock like that to get me out of bed. Silly, huh? It's just a drill.",
				"Last one north to Warden Monty's Trial in Ochre Town gets to clean both our boots!",
			],
			2: [
				"I timed the drill. It always starts a beat AFTER the tapping. Something down there is calling first.",
			],
		},
		{},
		GameState.StoryFlags.ACT1_SYNDICATE_INTRO_SEEN,
		"route1_vex_warning"
	)
	if r1_vex != null:
		r1_vex.story_visibility_rule = "route1_vex_warning"
		r1_vex.refresh_story_visibility()
		count += 1
	return count


static func _populate_sparkcrag_city(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# 1. March Incognito near the Fossil Monument
	if _add_story_npc(
		zone,
		"StoryNPC_VesperaIncognito1",
		"Stranger in Obsidian",
		"vespera",
		Vector2(cx + 124.0, cy - 64.0),
		COLOR_VESPERA,
		{
			1: [
				"See the tiny foot beside its mother's? Sixty-six million years in amber. You can still count every scale.",
				"The storm that buried them took the rest of the herd. If you could have stopped time just here, would you?",
				"Think it over. I used to stand here with a young scientist who said he'd have given them one more step.",
			],
			2: [
				"We meet again. Remember what I asked you beside the Triassic stone.",
			],
		},
		{
			GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN: [
				"No more disguises, child. You know who I am now—and what Project K-Pg requires.",
			],
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"A child brought me a drawing of the next footprint. I think Arthur would like it.",
			],
		},
		GameState.StoryFlags.ACT1_VESPERA_INCOGNITO_1_SEEN
	) != null:
		count += 1

	# 2. Warden Monty (Seasoned Triassic Fossil-Smith — runs Ochre Town Basalt Stadium & Galvona Challenger Annex)
	if _add_story_npc(
		zone,
		"StoryNPC_WardenTaro",
		"Warden Monty",
		"taro",
		Vector2(cx + 58.0, cy - 26.0),
		COLOR_TARO,
		{
			1: [
				"Name's Monty—fossil-smith and Warden of the Basin's First Trial. Whether you face me at Ochre Town's Basalt Stadium or right here at Galvona's Triassic Annex, bring your sharpest squad.",
				"See that obsidian skyscraper looming over Galvona's plaza? Regional Chief Engineer Briggs calls it Society infrastructure, yet the basalt beneath our feet groans whenever their capacitors cycle.",
			],
			2: [
				"Good work earning the Basalt Emblem. Keep an eye on Preservation Society HQ right here in Galvona—Briggs's tower is feeding power straight up to Dr. Florence March's Project K-Pg.",
			],
			3: [
				"Stormcrest is glowing red on the horizon. Give March hell for all of us down in the basin.",
			],
			4: [
				"Epoch Champion, huh? Swing by the forge or your Basalt Haven Outpost cabin anytime—nothing beats testing steel against a champion.",
			],
		}
	) != null:
		count += 1

	# 3. Rival Rory Galvona Walk-Up Boulevard Rematch Encounter!
	if zone.ysort_entities.get_node_or_null("StoryNPC_VexSparkcrag") == null:
		var vex_sc := RivalVexOverworldEncounter.new()
		vex_sc.name = "StoryNPC_VexSparkcrag"
		vex_sc.encounter_mode = "sparkcrag_boulevard_rematch"
		vex_sc.position = Vector2(cx, cy + 72.0)
		vex_sc.trigger_box_size = Vector2(280.0, 84.0)
		vex_sc.actor_home_pos = Vector2(cx + 34.0, cy + 52.0)
		vex_sc.post_clear_pos = Vector2(cx + 34.0, cy + 52.0)
		zone.ysort_entities.add_child(vex_sc)
		count += 1
	return count


static func _populate_caldera_flats(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# 1. Grand Warden Ernest warning about the fracturing Grid
	if _add_story_npc(
		zone,
		"StoryNPC_AureliusCaldera",
		"Grand Warden Ernest",
		"aurelius",
		Vector2(cx - 64.0, cy + 20.0),
		COLOR_AURELIUS,
		{
			1: [
				"Listen to the basalt groan beneath your boots. The Tri-Era Amber Grid is fracturing along every fault line.",
				"Foreman Angus's relay is agitating Ignisaur Prime inside the crater. Calm the Titan before the basin tears open.",
			],
			2: [
				"Ignisaur Prime sleeps again, yet Angus fled with pure Ignition DNA. The Society is assembling something unnatural.",
			],
			3: [
				"Three Titans, forced into one vessel... May the Epochs steady your hand at Stormcrest.",
			],
			4: [
				"You and Rory both proved worthy of the Citadel's summit. Come spar at the Battle Dojo whenever you wish.",
			],
		},
		{},
		GameState.StoryFlags.ACT1_AURELIUS_WARNING_SEEN
	) != null:
		count += 1

	# 2. Foreman Angus (Scarred Volcanic-Armor Enforcer — fierce loyalty to March)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminKorrCaldera",
		"Foreman Angus",
		"korr",
		Vector2(cx + 48.0, cy - 32.0),
		COLOR_KORR,
		{
			1: [
				"Ten years ago this caldera collapsed on my crew. The Council wrote us off. Dr. March pulled me out of the magma herself.",
				"I owe her my life—and I'm taking Ignisaur Prime's Ignition DNA core whether you stand in my way or not!",
			],
			2: [
				"You calmed the Titan, kid, fine—but I still got the Ignition sample. You won't stop what's coming in the Canopy.",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"March surrendered without a word... I still owe her my breath, kid. Even if she was wrong about the Chimera.",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_amberlink_hub(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# Professor von Valencius honest confession about his past with March
	if _add_story_npc(
		zone,
		"StoryNPC_ValenciusAmberlink",
		"Prof. von Valencius",
		"valencius",
		Vector2(cx - 52.0, cy - 22.0),
		COLOR_VALENCIUS,
		{
			1: [
				"Central Station's relays are losing output every week. We're patching a thirty-year-old miracle with borrowed time.",
			],
			2: [
				"I should have told you sooner. March wasn't always my enemy—we built the Amber Grid side by side.",
				"When the Grid started failing, she proposed freezing living Titans in permanent stasis. I walked away... and left her alone with the blueprints.",
			],
			3: [
				"I found the decrypted logs—she's attempting a Tri-Core Splice at Stormcrest. Stop her before the Chimera tears itself apart!",
			],
			4: [
				"With March's schematics safely dismantled, we've stabilized clean Tri-Core resonance at Splice Port. Thank you for never giving up.",
			],
		},
		{},
		GameState.StoryFlags.ACT2_TRICORE_LOG_FOUND
	) != null:
		count += 1
	return count


static func _populate_canopy_basin(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# 1. March Incognito #2 — chilling hint about von Valencius abandoning their research
	if _add_story_npc(
		zone,
		"StoryNPC_VesperaIncognito2",
		"Stranger in Obsidian",
		"vespera",
		Vector2(cx - 60.0, cy + 28.0),
		COLOR_VESPERA,
		{
			2: [
				"How lovely the Jurassic canopy looks before a storm. Arthur von Valencius used to sketch these ferns while we calculated Grid decay.",
				"Did he tell you why he abandoned our research? He saw the ending clearly—he simply lacked the courage to stop the clock.",
			],
		},
		{
			GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN: [
				"Every species fears the meteor, child. Only I am willing to lock the sky in gold before it falls.",
			],
		},
		GameState.StoryFlags.ACT2_VESPERA_INCOGNITO_2_SEEN
	) != null:
		count += 1

	# 2. Dr. Webb draining Voltrax Prime (clinical, detached geneticist)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminSeraCanopy",
		"Dr. Webb",
		"sera",
		Vector2(cx + 52.0, cy - 28.0),
		COLOR_SERA,
		{
			2: [
				"Spare me the heroics. Voltrax Prime is an unstable biological capacitor—nothing more than noisy code waiting to be compiled.",
				"Conduit extraction is at 94%. Once Dr. March arrives, your little scout crusade ends here.",
			],
			3: [
				"...At the Spire, my visor readings shattered. That Chimera wasn't code. It looked right through me.",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"I told myself they were just numbers on a screen. I won't touch a splice array again.",
			],
		}
	) != null:
		count += 1

	# 3. Act 2 Plot Twist Cutscene Trigger (March drops disguise + Rory's family partner reveal!)
	if _add_story_trigger(
		zone,
		"StoryTrigger_Act2VesperaTwist",
		Vector2(cx, cy - 42.0),
		Vector2(76.0, 28.0),
		GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN,
		get_act2_vespera_twist_dialogue(),
		PackedStringArray([
			GameState.StoryFlags.ACT2_VEX_PARTNER_REVEAL_SEEN,
			GameState.StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED,
		]),
		PackedStringArray([GameState.StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED]),
		false,
		"none",
		false,
		"",
		3
	) != null:
		count += 1
	return count


static func _populate_stormcrest_highlands(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# 1. Rival Rory — prideful Act 3 alliance before the 2v2 Doubles clash with Angus & Webb (ONLY visible in Act 3!)
	var sc_vex := _add_story_npc(
		zone,
		"StoryNPC_VexStormcrest",
		"Rival Rory",
		"vex",
		Vector2(cx - 42.0, cy + 16.0),
		COLOR_VEX,
		{
			3: [
				"Hmph... after what March admitted in the Canopy, I almost stormed the Spire solo. Nobody puts a crown on stagnation and gets away with it.",
				"Angus and Webb are blocking the Tri-Splicer bridge ahead. Don't get the wrong idea—I'm letting you watch my flank only because you're the one scout on these Isles fast enough to keep up.",
			],
			4: [
				"We broke March's Tri-Splicer cleanly. Climb to the Epoch Citadel when you're ready—I'll claim the throne first and wait for you there.",
			],
		},
		{},
		GameState.StoryFlags.ACT3_SPIRE_BREACHED
	)
	if sc_vex != null:
		sc_vex.story_visibility_rule = "stormcrest_vex_act3"
		sc_vex.refresh_story_visibility()
		count += 1

	# 2. Dr. March at the K-Pg Spire overlook
	if _add_story_npc(
		zone,
		"StoryNPC_VesperaStormcrest",
		"Dr. March",
		"vespera",
		Vector2(cx + 42.0, cy - 44.0),
		COLOR_VESPERA,
		{
			3: [
				"Extinction is a slow violence, child. Amber does not hurt. Amber does not decay.",
				"The Ignition, Conduit, and Extinction cores are aligned inside the Tri-Splicer. Step forward if you still believe chaos is kinder than peace.",
			],
			4: [
				"The three Titans split of their own will and chose to live. Perhaps this fragile world is braver than I gave it credit for.",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_drakeperch_summit(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	if _add_story_npc(
		zone,
		"StoryNPC_AureliusDrakeperch",
		"Grand Warden Ernest",
		"aurelius",
		Vector2(cx - 48.0, cy - 28.0),
		COLOR_AURELIUS,
		{
			3: [
				"Beyond Pteros Peak lies the Epoch Citadel. First, end Project K-Pg at Stormcrest—the Council cannot stand while the sky bleeds amber.",
			],
			4: [
				"You shattered the Tri-Splicer and spared all three Titans. The Epoch Council awaits you across the north skybridge.",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_epoch_citadel_approach(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	if _add_story_npc(
		zone,
		"StoryNPC_ValenciusCitadel",
		"Prof. von Valencius",
		"valencius",
		Vector2(cx - 44.0, cy + 20.0),
		COLOR_VALENCIUS,
		{
			3: [
				"Four Epoch Councilors—Magnus, Pearl, Hugo, and Dot—stand between you and the Apex Observatory.",
				"Rory went through those doors twenty minutes ago. They looked calmer than I've ever seen them.",
			],
			4: [
				"Epoch Champion! Check your World Map [M]—the Fusion Archipelago, Caldera Observatory's sky breaches, and all 154 Canon Domains at the Bone Cathedral (including Megalo Tower's blinding prism signal!) now answer your call.",
				"Oh—and return to my Basalt Haven Lab soon! My amber seismographs just logged an alien telepathic tremor beneath Basalt Chasm... and rumor says legends like Alder, Cynthia, and a scholar named Volo have arrived across the Isles!",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_ochrebasin_live(zone: OverworldZone2D) -> int:
	var count := 0
	# 1. Prof. Buckland (Kindle Museum Curator & von Valencius's lifelong mentor — classic Oak/Elm pairing!)
	if _add_story_npc(
		zone,
		"StoryNPC_ProfGinkgoOchre",
		"Prof. Buckland",
		"relic_appraiser",
		Vector2(264.0, 286.0),
		COLOR_VALENCIUS,
		{
			1: [
				"Aha—one of Arthur von Valencius's new Basalt Haven scouts! I'm Professor Buckland, Curator of Kindle Museum and Arthur's old paleontology mentor.",
				"I run the museum restoration wing while Arthur monitors the Amber Grid. Once you earn Warden Monty's Basalt Emblem, bring any Ancient Fossils you unearth straight to Kindle Museum!",
			],
			2: [
				"Arthur sent word that the Preservation Society is tapping Jurassic amber conduits. Keep bringing restored fossils to Kindle Museum—history remembers who protected it.",
			],
			3: [
				"Dr. Florence March used to visit my fossil archives with Arthur thirty years ago. Never imagined she'd try freezing an entire region in stasis...",
			],
			4: [
				"Epoch Champion! Kindle Museum's Trophy Wing gleams brighter than ever—drop by anytime to inspect your Accord Seals or test your mettle against Archivist Basil's records!",
			],
		}
	) != null:
		count += 1

	# 2. Warden Monty welcoming challengers outside Basalt Stadium (classic Pokémon Gym Leader exterior greeting!)
	if _add_story_npc(
		zone,
		"StoryNPC_WardenTaroOchre",
		"Warden Monty",
		"taro",
		Vector2(262.0, 178.0),
		COLOR_TARO,
		{
			1: [
				"Welcome to Ochre Town, rookie! I'm Warden Monty of Basalt Stadium. Rival Rory already stormed through my quarry doors ten minutes ago.",
				"Rest up at the Med-Bay, grab berries by the oasis, and step inside Basalt Stadium whenever you're ready to test your mettle against Triassic Rock & Fire!",
			],
			2: [
				"Good fire in your eyes! With the Basalt Emblem on your rig, head south to Fernhollow for Warden Winnie's Hydro-Volt Trial—or west into Galvona City!",
			],
			3: [
				"All the Basin Wardens felt that tremor from Caldera. March north to Camp Cretacea once you hold all eight emblems—we'll be there to see you off!",
			],
		},
		{
			"cleared_trial_01_taro": [
				"You earned the Basalt Emblem cleanly, scout! Next up is Warden Winnie's Hydro-Volt Arena in Fernhollow—and watch your back around Galvona's Preservation Society HQ!",
			],
			"is_prime_sovereign": [
				"From rookie challenger at Basalt Stadium to Epoch Champion of the Kindle Isles! Swing by your Basalt Haven Outpost cabin anytime for a rematch chat!",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_fernhollow_live(zone: OverworldZone2D) -> int:
	var count := 0
	# 1. Warden Winnie (Trial #2 Hydro-Volt Warden greeting challengers on the North-Bank promenade!)
	if _add_story_npc(
		zone,
		"StoryNPC_WardenMireiFernhollow",
		"Warden Winnie",
		"warden_mirei",
		Vector2(410.0, 194.0),
		Color(0.98, 0.88, 0.24),
		{
			1: [
				"Welcome across the emerald river! I'm Warden Winnie, keeper of Fernhollow's Hydro-Volt Arena—Trial #2 of the Apex Circuit.",
				"Our river turbines channel Triassic water into crisp Electric & Steel resonance. Help Master Cog with his Paleo-Bike downstairs, then come challenge my circuit!",
			],
			2: [
				"That Volt Emblem suits you well! Keep your guard up in Kilnwick and Galvona—Preservation Society scouts were poking around our east bridge earlier.",
			],
			3: [
				"Project K-Pg won't freeze this river. Push on to Pteros Peak and show the Epoch Council what our Triassic circuit forged!",
			],
		},
		{
			"apex_trial_2_cleared": [
				"Sharp voltage control—you earned the Volt Emblem! The eastern bridge gate is open now, and Galvona City's metro towers await to the northwest.",
			],
		}
	) != null:
		count += 1

	# 2. Excavator Dot (Society Excavation Admin — Act 1 recon foreshadowing Galvona HQ & Kilnwick Foundry!)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminPetraFernhollow",
		"Excavator Dot",
		"admin_petra",
		Vector2(576.0, 288.0),
		Color(0.96, 0.64, 0.22),
		{
			1: [
				"Hmph... another Basalt Haven scout sniffing around Fernhollow? I'm Excavator Dot—Excavation Lead for the Preservation Society.",
				"Our Talon Unit handles street errands, while Regional Chief Engineer Briggs and I drill straight for the Basin's real Accord cores. Stay out of Galvona Sanctum and Kilnwick Foundry if you know what's good for you.",
			],
			2: [
				"Still chasing my drill rigs across the Triassic? Regional Chief Engineer Briggs already moved our Grand Synchronizer schematics up toward Kilnwick Foundry and Caldera!",
			],
			3: [
				"After what happened at Stormcrest and Caldera... maybe Chief Engineer Briggs and Dr. Florence March both pushed the bedrock too far.",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"The excavation rigs are powered down. Oh, and if you climb Steamworks—don't confuse me with Epoch Councilor Dot! Different woman, tougher wall.",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_ashcradle_live(zone: OverworldZone2D) -> int:
	var count := 0
	# 1. Grand Warden Ernest (Act 1->2 transition mentor warning about the fracturing Amber Grid)
	if _add_story_npc(
		zone,
		"StoryNPC_AureliusAshcradle",
		"Grand Warden Ernest",
		"aurelius",
		Vector2(364.0, 282.0),
		COLOR_AURELIUS,
		{
			1: [
				"Listen to Kilnwick's forge vents groaning beneath the magma moat. The Tri-Era Amber Grid is fracturing along every fault line.",
				"Conquer Warden Hector's Caldera Arena on the northwest ridge—and watch for Foreman Angus and Chief Engineer Briggs's crews tapping geothermal veins.",
			],
			2: [
				"Warden Hector's Caldera Emblem opens the marsh road north to Bogstilt. Seek Professor von Valencius there—he carries a truth about the Grid's founding you must hear.",
			],
			3: [
				"Both Briggs's Grand Synchronizer and March's Tri-Splicer threaten the entire archipelago. Steady your bond for the Cretaceous climb.",
			],
			4: [
				"Kilnwick's forge burns calm once more, Epoch Champion. The Accord holds thanks to you and Rival Rory.",
			],
		},
		{},
		GameState.StoryFlags.ACT1_AURELIUS_WARNING_SEEN
	) != null:
		count += 1

	# 2. Foreman Angus (Connecting Briggs's Foundry & March's Ignition DNA extraction!)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminKorrAshcradle",
		"Foreman Angus",
		"korr",
		Vector2(436.0, 266.0),
		COLOR_KORR,
		{
			1: [
				"Ten years ago this caldera collapsed on my crew, and only Dr. Florence March pulled me out of the ash.",
				"While Chief Engineer Briggs runs the Foundry's Grand Synchronizer, I'm securing pure Ignition DNA for March's Project K-Pg. Stay off our vents, kid!",
			],
			2: [
				"We already pulled the Ignition readings we needed from the caldera. Dr. Webb and Dr. March are waiting deeper in the Jurassic Basin!",
			],
			3: [
				"March's Spire is live above the highlands. If you try to stop Project K-Pg, you'll have to go through Webb and me together!",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"March laid down her coat without a word... I still owe her my breath, kid. Even if she was wrong about the Chimera.",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_bogstilt_live(zone: OverworldZone2D) -> int:
	var count := 0
	# Prof. von Valencius honest Act 2 confession about co-founding the Amber Grid with March!
	if _add_story_npc(
		zone,
		"StoryNPC_ValenciusBogstilt",
		"Prof. von Valencius",
		"valencius",
		Vector2(416.0, 276.0),
		COLOR_VALENCIUS,
		{
			1: [
				"Bogstilt's marsh relays are losing harmonic output every week. We're patching a thirty-year-old miracle on borrowed time.",
				"Face Warden Agatha across the north cypress pier, then push east toward Port Nautilus and Whitecap Village.",
			],
			2: [
				"I should have told you back in Basalt Haven. Dr. Florence March wasn't always my enemy—she and I built the Amber Grid side by side thirty years ago.",
				"When the Grid began decaying naturally, she proposed freezing the Titans in permanent stasis. I walked away... and left her alone with the Tri-Core blueprints. Watch yourself in Port Nautilus and Whitecap Village!",
			],
			3: [
				"I decrypted the remaining Tri-Core logs—March's forcing Ignition, Conduit, and Extinction together at Stormcrest while Briggs overloads Caldera! Stop them before the Isles fracture!",
			],
			4: [
				"With March's Tri-Splicer dismantled cleanly, clean harmonic splicing thrives at Splice Port. Thank you for proving ancient and modern species can endure together!",
			],
		},
		{},
		GameState.StoryFlags.ACT2_TRICORE_LOG_FOUND
	) != null:
		count += 1
	return count


static func _populate_tideglass_cove_live(zone: OverworldZone2D) -> int:
	var count := 0
	# Stranger in Obsidian (March Incognito #2 — eerie foreshadowing beside the Sea-Glass Fountain!)
	if _add_story_npc(
		zone,
		"StoryNPC_VesperaIncognitoTideglass",
		"Stranger in Obsidian",
		"vespera",
		Vector2(368.0, 296.0),
		COLOR_VESPERA,
		{
			1: [
				"Sea-glass is merely broken stone worn smooth by centuries of tide. Tell me... is erosion truly kinder than preservation?",
			],
			2: [
				"How bright Port Nautilus looks before a storm. Arthur von Valencius used to sketch these reefs while we calculated Amber Grid decay.",
				"Did he tell you why he abandoned our research? He saw the ending clearly—he simply lacked the resolve to stop the clock. We shall speak plainly in Whitecap Village.",
			],
			3: [
				"No more masks between us, child. Every era fears the meteor—only Project K-Pg has the will to lock the sky in gold before it falls.",
			],
		},
		{
			GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN: [
				"No more disguises, child. You know who I am now—and what Project K-Pg requires atop Stormcrest.",
			],
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"The harbor tides still roll in without my Spire. Perhaps endurance was never mine to freeze.",
			],
		},
		GameState.StoryFlags.ACT2_VESPERA_INCOGNITO_2_SEEN
	) != null:
		count += 1
	return count


static func _populate_frosthearth_live(zone: OverworldZone2D) -> int:
	var count := 0
	# 1. Dr. Webb (Clinical Society geneticist running Conduit telemetry in Whitecap Village!)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminSeraFrosthearth",
		"Dr. Webb",
		"sera",
		Vector2(384.0, 296.0),
		COLOR_SERA,
		{
			1: [
				"Whitecap Village's permafrost preserves amber conductivity at 99.4% efficiency. You're early, Basalt Haven scout.",
			],
			2: [
				"Spare me the heroics. The Conduit Titan is an unstable biological capacitor—noisy genetic code waiting to be compiled.",
				"Conduit extraction is at 94%. Step toward the central bonfire square and Dr. March will explain the rest herself.",
			],
			3: [
				"...At the Spire, my visor telemetry shattered. That Specimen Zero wasn't code. It looked straight through me.",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"I told myself they were just numbers on a visor screen. I won't touch another splice array.",
			],
		}
	) != null:
		count += 1

	# 2. UNMISSABLE Act 2 Plot Twist Cutscene Trigger on the live 12-town main path!
	# Shares ACT2_VESPERA_REVEAL_SEEN with Canopy Basin so it NEVER fires twice across both zones.
	if _add_story_trigger(
		zone,
		"StoryTrigger_Act2VesperaTwistFrosthearth",
		Vector2(416.0, 356.0),
		Vector2(96.0, 44.0),
		GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN,
		get_act2_vespera_twist_dialogue(),
		PackedStringArray([
			GameState.StoryFlags.ACT2_VEX_PARTNER_REVEAL_SEEN,
			GameState.StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED,
		]),
		PackedStringArray([GameState.StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED]),
		false,
		"none",
		false,
		"",
		3
	) != null:
		count += 1
	return count


static func _populate_cycad_spire_live(zone: OverworldZone2D) -> int:
	var count := 0
	# 1. Warden Basil (Trial VII Canopy Warden — explicitly notes cousin Archivist Basil at Kindle Museum!)
	if _add_story_npc(
		zone,
		"StoryNPC_WardenOrinCycad",
		"Warden Basil",
		"warden_orin",
		Vector2(576.0, 198.0),
		Color(0.32, 0.92, 0.46),
		{
			1: [
				"Welcome high into the Mother-Cycad boughs! I'm Warden Basil of Trial VII. People mix me up with my cousin Archivist Basil over at Kindle Museum—he studies dried fossils while I tend living Cretaceous canopy!",
			],
			2: [
				"My cousin Archivist Basil wrote from Kindle Museum saying a Basalt Haven scout has been lighting up the Accord Plaques. Climb into my Canopy Arena when you're ready for Trial VII!",
			],
			3: [
				"My cousin Archivist Basil sent warning from Kindle Museum—Engineer Watts's drones were scanning our Fuse Crucible Lab to the northwest. Earn my Canopy Emblem, then march south to Warden Ramona in Pteros Peak!",
			],
		},
		{
			"apex_trial_7_cleared": [
				"Well fought—the Canopy Emblem is yours! Also speak with Sun-Chronicler Itzel by the northern clearing if you wish to learn the legend of Quetzalquaza's Solar-Amber Ziggurat.",
			],
		}
	) != null:
		count += 1

	# 2. Engineer Watts (Society Grid Admin — Act 2/3 recon before Steamworks & Caldera Descent!)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminVossCycad",
		"Engineer Watts",
		"admin_voss",
		Vector2(304.0, 276.0),
		Color(0.30, 0.85, 1.0),
		{
			1: [
				"Storm-grid harmonics along Cycadia read 18% above baseline. Move along, scout.",
			],
			2: [
				"Engineer Watts, Preservation Society Storm-Grid Division. Cycadia's Fuse Crucible confirms our calculations—next stop is Steamworks's wind turbines for Chief Engineer Briggs's Grand Synchronizer.",
			],
			3: [
				"Every megawatt from Geyserwind feeds Caldera Descent. Bring Rival Rory if you like—neither of you will breach my Steel-Storm vanguard!",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"All capacitor relays stand offline. You dismantled both Chief Engineer Briggs's grid and March's Spire... impressive calculation.",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_rimwatch_camp_live(zone: OverworldZone2D) -> int:
	# Iconic Pokémon BW Gym Leader Send-Off once the player holds all 8 Apex Emblems!
	if GameState == null or (GameState.get_cleared_trials_count() < 8 and not bool(GameState.get_flag("epoch_citadel_unlocked", false))):
		return 0
	var count := 0
	if _add_story_npc(
		zone,
		"StoryNPC_WardenTaroSendoff",
		"Warden Monty",
		"taro",
		Vector2(354.0, 220.0),
		COLOR_TARO,
		{
			1: [
				"Eight Apex Emblems gleaming on your rig! From your first bout in Ochre Town to the rim of Steamworks—all eight Wardens are proud to send you up that ridge!",
			],
			3: [
				"Eight Apex Emblems gleaming on your rig! From your first bout in Ochre Town to the rim of Steamworks—all eight Wardens are proud to send you up that ridge!",
				"Rival Rory is waiting just ahead along the north pass before Inspector Hal's Accord Gate. Give 'em everything you've got!",
			],
			4: [
				"Epoch Champion! Seeing our first challenger conquer all four Epoch Councilors and Rival Rory made every Warden on the Isles cheer!",
			],
		}
	) != null:
		count += 1

	if _add_story_npc(
		zone,
		"StoryNPC_WardenDrakaSendoff",
		"Warden Ramona",
		"warden_draka",
		Vector2(478.0, 220.0),
		Color(1.0, 0.84, 0.30),
		{
			1: [
				"You broke my Dragon-Steel line in Pteros Peak and earned the eighth emblem. Now show Councilors Magnus, Pearl, Hugo, and Dot what true Apex resolve looks like!",
			],
			3: [
				"You broke my Dragon-Steel line in Pteros Peak and earned the eighth emblem. Now show Councilors Magnus, Pearl, Hugo, and Dot what true Apex resolve looks like!",
				"Heal at East Med-Bay and cook at the campfire before crossing Inspector Hal's gate—the Epoch Council accepts no shortcuts.",
			],
			4: [
				"You stand at the peak of the Kindle Isles, Epoch Champion. Next, seek the Sky-Spine Pillar in Pteros Peak and the Solar-Amber Ziggurat in Cycadia!",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_drakeperch_live(zone: OverworldZone2D) -> int:
	var count := 0
	if _add_story_npc(
		zone,
		"StoryNPC_AureliusDrakeperchLive",
		"Grand Warden Ernest",
		"aurelius",
		Vector2(416.0, 232.0),
		COLOR_AURELIUS,
		{
			1: [
				"Welcome to Pteros Peak, young challenger. Conquer Warden Ramona inside the Apex Arena to the northwest to claim your final Apex Emblem.",
			],
			2: [
				"Warden Ramona's Dragon & Steel vault tests every lesson from Basalt Haven to Cycadia. Claim her emblem, then march west to Camp Cretacea.",
			],
			3: [
				"Beyond Pteros Peak lies Camp Cretacea and Steamworks. Claim Warden Ramona's eighth Apex Emblem and prove you are ready for the Epoch Council!",
			],
		},
		{
			"epoch_citadel_unlocked": [
				"Eight Apex Emblems—magnificent! Cross west into Camp Cretacea and present your emblems to Inspector Hal at the north Accord Gate. The Epoch Council awaits you in the Steamworks!",
			],
			"is_prime_sovereign": [
				"Epoch Champion! Seeing you and Rory push each other past every limit has ushered in a brighter Epoch. Whenever you want a true rematch, find me in the Battle Dojo!",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_geyserwind_hall_live(zone: OverworldZone2D) -> int:
	var count := 0
	if _add_story_npc(
		zone,
		"StoryNPC_ValenciusGeyserwind",
		"Prof. von Valencius",
		"valencius",
		Vector2(422.0, 336.0),
		COLOR_VALENCIUS,
		{
			1: [
				"You made it all the way to the Steamworks! Four Epoch Councilors—Magnus, Pearl, Hugo, and Dot—stand inside the Apex League Chamber ahead.",
				"Rory went through those doors twenty minutes ago. They looked calmer and more focused than I've ever seen them.",
			],
			2: [
				"Heal at the East Summit Shrine and visit the West Accord Sanctum before stepping inside—once you challenge your first Councilor, the Med-Bay Nurse locks healing until your run finishes!",
			],
			3: [
				"Four Epoch Councilors—Magnus, Pearl, Hugo, and Dot—stand between you and the Apex Observatory inside the Steamworks.",
				"Rory went through those doors twenty minutes ago. They looked calmer than I've ever seen them. Give them everything you've learned since Basalt Haven!",
			],
		},
		{
			"is_prime_sovereign": [
				"Epoch Champion! Check your World Map [M]—the Fusion Archipelago, Caldera Observatory's sky breaches, and all 154 Canon Domains at the Bone Cathedral (including Megalo Tower!) now answer your call!",
				"Return to Basalt Haven soon—Mom and the whole village are waiting to celebrate, and legends like Cynthia, Red, Blue, Steven, Alder, and Volo now roam the Isles!",
			],
		}
	) != null:
		count += 1
	return count
