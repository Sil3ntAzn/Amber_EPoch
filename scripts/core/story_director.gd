class_name StoryDirector
extends RefCounted

## Centralized 3-Act Narrative Script & Overworld Placement Director for Amber Epoch.
## Tone: Grounded, mature Pokémon Platinum / Black 2 & White 2 / Infinite Fusion writing.
## Concise 2-3 line boxes, zero cartoonish banter, real emotional stakes:
##  - Act 1 (Triassic Basin — Genesis): Bedroom TV tremors -> Mom gear -> Vex outside ->
##    Lab starter + Sera remote siphon tremor + Vex 1v1 + Ignisaur Prime roar ->
##    Route 1 Syndicate Grunts + Vex warning -> Sparkcrag Vespera incognito #1 +
##    Warden Taro + Vex rematch -> Caldera Flats Aurelius warning + Admin Korr + Ignisaur Prime.
##  - Act 2 (Jurassic Canopy — Adaptation & The Twist): Canopy Basin Vespera incognito #2 ->
##    Amberlink Hub Von Valencius confession & Tri-Core logs -> Canopy / Storm-Glass Admin Sera
##    draining Voltrax Prime -> Plot Twist Cutscene (Vespera drops disguise, unveils Project K-Pg,
##    and reveals Vex's family partner was her first stasis test subject).
##  - Act 3 (Cretaceous Highlands — Extinction): Stormcrest Highlands / K-Pg Spire breach ->
##    2v2 Doubles with Rival Vex vs Admin Korr & Admin Sera -> 3-Phase TRI-CORE CHIMERA climax ->
##    Tri-Splicer shatters, 3 Titans separate safely, Vespera quietly accepts defeat.
##  - Finale (Epoch Citadel): Aurelius & Champion Vex twist at Apex Observatory.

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
		"BREAKING NEWS — PALEO-GRID MONITOR: Unscheduled amber-lightning tremors struck beneath Triassic Crater at dawn.",
		"Seismographs show energy siphoning along the southern basalt veins. Residents should avoid open conduit vents.",
		"Professor Von Valencius declined comment, stating only: \"The Grid is aging faster than anyone wants to admit.\"",
	])


static func get_mom_intro_lines(player_name: String) -> PackedStringArray:
	return PackedStringArray([
		"You felt that tremor from the Crater too, didn't you, %s? The whole house rattled." % player_name,
		"Von Valencius stopped by before sunrise. He looked exhausted—said he needs dependable scouts out on the Basin.",
		"Take your RUNNING SHOES & PALEO-GEAR RIG (hold [SHIFT] to sprint). Don't let the noise rattle you, okay?",
	])


static func get_lab_sera_tremor_lines() -> Array[Dictionary]:
	return [
		{
			"speaker": "CONTAINMENT ALERT",
			"portrait_id": "sera",
			"accent_color": COLOR_ALERT,
			"text": "[REMOTE SIPHON DETECTED — TRIASSIC CONDUIT #04] Lab lighting surges crimson as static cuts through the intercom.",
		},
		{
			"speaker": "ADMIN SERA",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "Bio-signature logged. Still handing teenagers raw specimens to patch a failing Grid, Dr. Valencius?",
		},
		{
			"speaker": "ADMIN SERA",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "Your sentimentality only drags out the decay. The Triassic relay is already ours. Try to keep up.",
		},
		{
			"speaker": "PROF. VON VALENCIUS",
			"portrait_id": "valencius",
			"accent_color": COLOR_VALENCIUS,
			"text": "...I won't lie to either of you. The Amber Grid really is fracturing, and the Syndicate wants what sleeps beneath it.",
		},
	]


static func get_act2_vespera_twist_dialogue() -> Array[Dictionary]:
	return [
		{
			"speaker": "DIRECTOR VESPERA",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Lower your visor, Sera. They earned the truth—just as Arthur and I earned this ruin thirty years ago.",
		},
		{
			"speaker": "RIVAL VEX",
			"portrait_id": "vex",
			"accent_color": COLOR_VEX,
			"text": "You...?! You're the woman from Sparkcrag—and the Syndicate's Director?! Wait... you know Professor Von Valencius?",
		},
		{
			"speaker": "DIRECTOR VESPERA",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Arthur and I built the Amber Grid together. When its core began to rot, he walked away and called it 'natural.'",
		},
		{
			"speaker": "DIRECTOR VESPERA",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Extinction is a slow violence, child. Amber does not hurt. Amber does not decay. Project K-Pg will preserve the Isles forever.",
		},
		{
			"speaker": "DIRECTOR VESPERA",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "And Vex—your family's partner wasn't an accident. It was my first stable stasis proof. Still whole. Still painless.",
		},
		{
			"speaker": "RIVAL VEX",
			"portrait_id": "vex",
			"accent_color": COLOR_VEX,
			"text": "...You froze it on purpose?! You locked a living creature inside glass and called it MERCY?!",
		},
		{
			"speaker": "ADMIN SERA",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "Conduit Titan telemetry extracted. Specimen volatility nominal. Initiating transfer to K-Pg Spire.",
		},
	]


static func get_act3_chimera_climax_dialogue() -> Array[Dictionary]:
	return [
		{
			"speaker": "DIRECTOR VESPERA",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "Look out over the crater. Three eras, crumbling back into ash. Give me one honest reason to let them suffer again.",
		},
		{
			"speaker": "ADMIN SERA",
			"portrait_id": "sera",
			"accent_color": COLOR_SERA,
			"text": "Director—wait! The Ignition, Conduit, and Extinction cores aren't syncing—the containment shell is cracking—!",
		},
		{
			"speaker": "ADMIN SERA",
			"portrait_id": "sera",
			"accent_color": COLOR_ALERT,
			"text": "It's rewriting its own genetic code! My visor can't parse it—get back, it's NOT stable!!",
		},
		{
			"speaker": "RIVAL VEX",
			"portrait_id": "vex",
			"accent_color": COLOR_VEX,
			"text": "That thing is in agony, Vespera! You didn't save anything—you built a nightmare! Stay behind me—no, fight WITH me!",
		},
		{
			"speaker": "DIRECTOR VESPERA",
			"portrait_id": "vespera",
			"accent_color": COLOR_VESPERA,
			"text": "If pain is the price of permanence, let it burn through once and end forever. Awaken—TRI-CORE CHIMERA!",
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
		"sparkcrag_city":
			spawned += _populate_sparkcrag_city(zone)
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
		"epoch_citadel":
			spawned += _populate_epoch_citadel_approach(zone)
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
	hazard_preset: String = ""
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
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# Rival Vex waiting outside Professor Von Valencius's Lab (Act 1)
	if _add_story_npc(
		zone,
		"StoryNPC_VexBasaltHaven",
		"Rival Vex",
		"vex",
		Vector2(488.0, 408.0),
		COLOR_VEX,
		{
			1: [
				"Professor Von Valencius is already waiting straight north of the plaza in the 2-story Lab—hurry up before he starts without us!",
			],
			2: [
				"Don't bother lecturing me about pacing. The Syndicate is already tapping Jurassic relays while the Council debates.",
			],
			3: [
				"I used to think nobody else cared what the amber took. Meet me up at Stormcrest—we finish this together.",
			],
			4: [
				"Basalt Haven feels quieter now. If you want a real rematch, you know where to find me at the Citadel.",
			],
		},
		{},
		GameState.StoryFlags.ACT1_VEX_OUTSIDE_SEEN,
		"rival_vex"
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
		"Syndicate Siphoner",
		"grunt",
		Vector2(cx - 42.0, cy - 28.0),
		COLOR_GRUNT,
		{
			1: [
				"Back off, kid! Admin Sera flagged these Route 1 amber seams for priority extraction.",
				"Director Vespera says every crystal we pull saves this basin from another collapse. Move or get cleared!",
			],
			2: [
				"Tch... our Triassic taps are dry anyway. Everything worth taking is already routed to the Jurassic Canopy.",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"The siphon rigs are dead. Guess Vespera's 'mercy' ended up hurting more than it saved...",
			],
		},
		GameState.StoryFlags.ACT1_ROUTE1_GRUNTS_SEEN,
		"route1_syndicate_grunt"
	) != null:
		count += 1

	if _add_story_npc(
		zone,
		"StoryNPC_Route1VexWarning",
		"Rival Vex",
		"vex",
		Vector2(cx + 36.0, cy - 44.0),
		COLOR_VEX,
		{
			1: [
				"Those Siphoners aren't small-time poachers. They're stripping wild amber conduits faster than anyone realizes.",
				"Head north to Ochrebasin and clear Warden Taro's Trial. You'll need the clearance before Caldera Flats.",
			],
			2: [
				"Every time we clear one relay, they open two more. Keep your team sharp.",
			],
		},
		{},
		GameState.StoryFlags.ACT1_SYNDICATE_INTRO_SEEN,
		"route1_vex_warning"
	) != null:
		count += 1
	return count


static func _populate_sparkcrag_city(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# 1. Vespera Incognito near the Fossil Monument
	if _add_story_npc(
		zone,
		"StoryNPC_VesperaIncognito1",
		"Stranger in Obsidian",
		"vespera",
		Vector2(cx + 124.0, cy - 64.0),
		COLOR_VESPERA,
		{
			1: [
				"Look closely at this fossil monument. Sixty-six million years old, yet every scale survived intact inside the amber.",
				"Tell me honestly, young trainer... if you watched a world you loved slowly rot away, wouldn't you preserve it forever if you could?",
				"No need to answer today. Carry that question with you to the caldera.",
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
				"The amber monument still stands, even without my Spire. Perhaps endurance was never mine to force.",
			],
		},
		GameState.StoryFlags.ACT1_VESPERA_INCOGNITO_1_SEEN
	) != null:
		count += 1

	# 2. Warden Taro (Seasoned Triassic Fossil-Smith)
	if _add_story_npc(
		zone,
		"StoryNPC_WardenTaro",
		"Warden Taro",
		"taro",
		Vector2(cx + 58.0, cy - 26.0),
		COLOR_TARO,
		{
			1: [
				"Name's Taro—fossil-smith and Warden of Ochrebasin's First Trial. Step into my forge-arena when you're ready.",
				"The basalt under this town has been humming wrong all week. A real trainer learns to read the ground before the quake hits.",
			],
			2: [
				"Good work earning the Basalt Emblem. Use that Sonic Breaker carefully—Caldera Flats doesn't forgive sloppy footing.",
			],
			3: [
				"Stormcrest is glowing red on the horizon. Give Vespera hell for all of us down in the basin.",
			],
			4: [
				"Prime Sovereign, huh? Swing by the forge anytime—nothing beats testing steel against a champion.",
			],
		}
	) != null:
		count += 1

	# 3. Rival Vex Sparkcrag Rematch Beat
	if _add_story_npc(
		zone,
		"StoryNPC_VexSparkcrag",
		"Rival Vex",
		"vex",
		Vector2(cx + 12.0, cy + 44.0),
		COLOR_VEX,
		{
			1: [
				"You beat Taro? Good. Don't let one emblem make you soft—Caldera Flats is crawling with Syndicate enforcers.",
				"I'm heading north alone. You still have a home waiting in Basalt Haven; I've got nothing left to lose.",
			],
			2: [
				"Tch... fine. Maybe you really can keep pace. Let's see if you survive Admin Korr.",
			],
		},
		{},
		GameState.StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE
	) != null:
		count += 1
	return count


static func _populate_caldera_flats(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# 1. Grand Warden Aurelius warning about the fracturing Grid
	if _add_story_npc(
		zone,
		"StoryNPC_AureliusCaldera",
		"Grand Warden Aurelius",
		"aurelius",
		Vector2(cx - 64.0, cy + 20.0),
		COLOR_AURELIUS,
		{
			1: [
				"Listen to the basalt groan beneath your boots. The Tri-Era Amber Grid is fracturing along every fault line.",
				"Admin Korr's relay is agitating Ignisaur Prime inside the crater. Calm the Titan before the basin tears open.",
			],
			2: [
				"Ignisaur Prime sleeps again, yet Korr fled with pure Ignition DNA. The Syndicate is assembling something unnatural.",
			],
			3: [
				"Three Titans, forced into one vessel... May the Epochs steady your hand at Stormcrest.",
			],
			4: [
				"You and Vex both proved worthy of the Citadel's summit. Come spar at the Battle Dojo whenever you wish.",
			],
		},
		{},
		GameState.StoryFlags.ACT1_AURELIUS_WARNING_SEEN
	) != null:
		count += 1

	# 2. Admin Korr (Scarred Volcanic-Armor Enforcer — fierce loyalty to Vespera)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminKorrCaldera",
		"Admin Korr",
		"korr",
		Vector2(cx + 48.0, cy - 32.0),
		COLOR_KORR,
		{
			1: [
				"Ten years ago this caldera collapsed on my crew. The Council wrote us off. Director Vespera pulled me out of the magma herself.",
				"I owe her my life—and I'm taking Ignisaur Prime's Ignition DNA core whether you stand in my way or not!",
			],
			2: [
				"You calmed the Titan, kid, fine—but I still got the Ignition sample. You won't stop what's coming in the Canopy.",
			],
		},
		{
			GameState.StoryFlags.PROJECT_KPG_STOPPED: [
				"Vespera surrendered without a word... I still owe her my breath, kid. Even if she was wrong about the Chimera.",
			],
		}
	) != null:
		count += 1
	return count


static func _populate_amberlink_hub(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# Professor Von Valencius honest confession about his past with Vespera
	if _add_story_npc(
		zone,
		"StoryNPC_ValenciusAmberlink",
		"Prof. Von Valencius",
		"valencius",
		Vector2(cx - 52.0, cy - 22.0),
		COLOR_VALENCIUS,
		{
			1: [
				"Amberlink Hub's relays are losing output every week. We're patching a thirty-year-old miracle with borrowed time.",
			],
			2: [
				"I should have told you sooner. Vespera wasn't always my enemy—we built the Amber Grid side by side.",
				"When the Grid started failing, she proposed freezing living Titans in permanent stasis. I walked away... and left her alone with the blueprints.",
			],
			3: [
				"I found the decrypted logs—she's attempting a Tri-Core Splice at Stormcrest. Stop her before the Chimera tears itself apart!",
			],
			4: [
				"With Vespera's schematics safely dismantled, we've stabilized clean Tri-Core resonance at Splice Port. Thank you for never giving up.",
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
	# 1. Vespera Incognito #2 — chilling hint about Von Valencius abandoning their research
	if _add_story_npc(
		zone,
		"StoryNPC_VesperaIncognito2",
		"Stranger in Obsidian",
		"vespera",
		Vector2(cx - 60.0, cy + 28.0),
		COLOR_VESPERA,
		{
			2: [
				"How lovely the Jurassic canopy looks before a storm. Arthur Von Valencius used to sketch these ferns while we calculated Grid decay.",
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

	# 2. Admin Sera draining Voltrax Prime (clinical, detached geneticist)
	if _add_story_npc(
		zone,
		"StoryNPC_AdminSeraCanopy",
		"Admin Sera",
		"sera",
		Vector2(cx + 52.0, cy - 28.0),
		COLOR_SERA,
		{
			2: [
				"Spare me the heroics. Voltrax Prime is an unstable biological capacitor—nothing more than noisy code waiting to be compiled.",
				"Conduit extraction is at 94%. Once Director Vespera arrives, your little scout crusade ends here.",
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

	# 3. Act 2 Plot Twist Cutscene Trigger (Vespera drops disguise + Vex's family partner reveal!)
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
		PackedStringArray([GameState.StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED])
	) != null:
		count += 1
	return count


static func _populate_stormcrest_highlands(zone: OverworldZone2D) -> int:
	var count := 0
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	# 1. Rival Vex — trusting you in Act 3 before the 2v2 Doubles clash with Korr & Sera
	if _add_story_npc(
		zone,
		"StoryNPC_VexStormcrest",
		"Rival Vex",
		"vex",
		Vector2(cx - 42.0, cy + 16.0),
		COLOR_VEX,
		{
			3: [
				"After what Vespera admitted in the Canopy, I almost rushed the Spire alone. I would've thrown everything away.",
				"Korr and Sera are holding the Tri-Splicer bridge up ahead. Watch my flank—for once, I'm asking for your help.",
			],
			4: [
				"We broke the Tri-Splicer together. Next time we battle, it won't be out of grief—meet me at the Epoch Citadel.",
			],
		},
		{},
		GameState.StoryFlags.ACT3_SPIRE_BREACHED
	) != null:
		count += 1

	# 2. Director Vespera at the K-Pg Spire overlook
	if _add_story_npc(
		zone,
		"StoryNPC_VesperaStormcrest",
		"Director Vespera",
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
		"Grand Warden Aurelius",
		"aurelius",
		Vector2(cx - 48.0, cy - 28.0),
		COLOR_AURELIUS,
		{
			3: [
				"Beyond Drakeperch lies the Epoch Citadel. First, end Project K-Pg at Stormcrest—the Council cannot stand while the sky bleeds amber.",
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
		"Prof. Von Valencius",
		"valencius",
		Vector2(cx - 44.0, cy + 20.0),
		COLOR_VALENCIUS,
		{
			3: [
				"Four Epoch Councilors—Kaelen, Lyra, Vance, and Petra—stand between you and the Apex Observatory.",
				"Vex went through those doors twenty minutes ago. They looked calmer than I've ever seen them.",
			],
			4: [
				"Prime Sovereign! The Fusion Archipelago ferry is cleared at Amberlink Hub, and Grand Warden Aurelius opened his Dojo challenge for you.",
			],
		}
	) != null:
		count += 1
	return count
