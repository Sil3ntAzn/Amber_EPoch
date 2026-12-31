extends RefCounted

# Each field survey starts and ends with the same witness. Town IDs are real
# overworld entrances. The landmark is the excursion available at that stop.
const TRAILS := {
	"fossil_tricore_sovereign": {
		"title": "Three Little Knocks",
		"npc": "Prof. von Valencius",
		"home": "basalt_haven",
		"site": "rimwatch_camp",
		"ask": "I taught the drill to ignore three taps. We called it a fault. Listen to this old cylinder. That's a hatchling asking to come out.",
		"scene": "The drill replies in reverse. At the camp dig, play back the nest's answer. Leave the drill off.",
		"hint": "Shell first. Then bone. Last, the heart in the amber. The drill answers for you if you let it.",
		"pieces": ["Bone","Drill","Shell","Heart"],
		"order": "203",
		"reveal": "Three fossils lift their heads. A smaller set of prints runs between them. They were guarding a nursery.",
		"end": "I put a microphone where the drill was. The children come to listen. Yesterday one of them knocked back.",
		"landmark": "Epoch Citadel dig",
	},
	"tri_epoch_sovereign": {
		"title": "The Empty Bowl",
		"npc": "Rory",
		"home": "ochrebasin",
		"site": "fernhollow",
		"ask": "I left three bowls at the overlook. In the morning one was empty. I accused the smallest of stealing. Help me watch tonight?",
		"scene": "Three tracks circle one bowl. The tired one always eats last. Rebuild the supper before dark.",
		"hint": "The coal warms the water. Water softens the seed. No lid. The little one can't lift it.",
		"pieces": ["Coal","Water","Seed","Lid"],
		"order": "012",
		"reveal": "The smallest carries the last mouthful up to a stranger with a broken beak. Three shadows rise as one.",
		"end": "I used to count wins. Tonight I counted mouths. I brought a fourth bowl, just in case.",
		"landmark": "Accord Overlook",
	},
	"zapmolcuno": {
		"title": "Dead Air",
		"npc": "Radio Host Dotty",
		"home": "basalt_haven",
		"site": "sparkcrag",
		"ask": "Every storm, my station plays a lullaby. My dad used to whistle it up the mast. The mast came down twelve years ago.",
		"scene": "The old aerial has grown three nests. The sky couriers are tuning it. Give them a clear channel.",
		"hint": "Cool the hot coil before feeding it current. Warm the aerial last. Never ground a singing line.",
		"pieces": ["Earth","Heat","Spark","Ice"],
		"order": "321",
		"reveal": "Three calls overlap. Under the static, a man softly counts the birds in from the rain.",
		"end": "We broadcast the weather in whistles now. Last night every bird on the wire turned to face home.",
		"landmark": "Sky Spire",
	},
	"enraicune": {
		"title": "One More Loaf",
		"npc": "Kiln Hand June",
		"home": "bogstilt",
		"site": "ashcradle",
		"ask": "The fire took our bakery. Three tracks came out of it, and hot rolls still turn up on the sill. My brother won't eat one.",
		"scene": "A paw print dents the dough. Run the old oven once and see who comes for the crust.",
		"hint": "Steam first needs water on cold stone. Strike the spark, pull the damper, then ring for supper.",
		"pieces": ["Damper","Water","Bell","Spark"],
		"order": "1302",
		"reveal": "Three wet noses push the shutter up. Burn marks on the floor spell out the way to the old fire escape.",
		"end": "He ate two rolls. Then he asked for the burnt bit. It was always his favourite. We kept the escape clear.",
		"landmark": "Ember Ruins",
	},
	"regiregi": {
		"title": "Weight of a Name",
		"npc": "Mason Inez",
		"home": "ochrebasin",
		"site": "basalt_haven",
		"ask": "My gran built the sea wall. Her name is missing. The council says the old stone men built it alone. Gran had a very good chisel.",
		"scene": "A child's hand fits a hollow in the foundation. Set the missing stones so the wall can lift its own weight.",
		"hint": "Set the wide feet. Raise both pillars. Lay the beam. The name stone goes on top.",
		"pieces": ["Pillars","Beam","Feet","Name"],
		"order": "2013",
		"reveal": "The giants kneel. Their backs bear a list of masons, cooks, and children who carried water.",
		"end": "Gran signed last. I found her under the bread lady. We're cutting all the names onto the public side.",
		"landmark": "Sealed Vault",
	},
	"mewlebichi": {
		"title": "Jam for Yesterday",
		"npc": "Jam Maker Kit",
		"home": "fernhollow",
		"site": "cycad_spire",
		"ask": "Someone wished for endless summer. My pears are stuck at half past ripe. If I sell one more empty jar, I'll have to call it air.",
		"scene": "The orchard runs backward. The only way to undo the wish is to unmake one entire jar of jam.",
		"hint": "Start at the table. Peel off the label. The jam turns to pears, then flowers, then a bud.",
		"pieces": ["Label","Flower","Bud","Pear"],
		"order": "0312",
		"reveal": "Three tiny hands catch the last bud. In its reflection a child is wishing for one more day with her dog.",
		"end": "That was my wish. I kept his collar. This morning it smelled like wet grass. You can keep the jar.",
		"landmark": "Sky Orchard",
	},
	"mewdeosect": {
		"title": "Return Address",
		"npc": "Technician Ruth",
		"home": "sparkcrag",
		"site": "rimwatch_camp",
		"ask": "We sent a probe with a recording of my laugh. The reply was my laugh with a question mark. The lab wants to send weapons.",
		"scene": "The observatory receiver is spliced into living tissue. Answer as a visitor, without waking the targeting array.",
		"hint": "Cut the sight. Open the ear. Offer your voice. Wait for an answer before you move.",
		"pieces": ["Voice","Ear","Wait","Sight"],
		"order": "3102",
		"reveal": "The reply has three voices. They are trying to pronounce the word for home. The probe folds its weapons away.",
		"end": "I sent coordinates for the beach where I grew up. If they come, I'm taking a picnic. And a very large umbrella.",
		"landmark": "Caldera Observatory",
	},
	"kyodonquaza": {
		"title": "A Mile of Salt",
		"npc": "Diver Nell",
		"home": "tideglass_cove",
		"site": "ashcradle",
		"ask": "I found seashells in the kiln ash. My dad says the mountain once stood up and walked out of the sea. His knees hurt when it rains.",
		"scene": "A salt line climbs the rim. Read the layers from oldest to newest before the next tremor.",
		"hint": "Shells lie under lava. Ash buried the lava. A raindrop pitted the ash last.",
		"pieces": ["Ash","Shell","Lava","Rain"],
		"order": "1203",
		"reveal": "Sea, land and sky strain against each other. The seam in the rock is breathing. This is how an island is born.",
		"end": "Dad was right about the mountain. I didn't tell him about the knees. He'd start charging for forecasts.",
		"landmark": "Great Caldera Rim",
	},
	"paldiatina": {
		"title": "The Missing Stop",
		"npc": "Conductor Pip",
		"home": "bogstilt",
		"site": "drakeperch",
		"ask": "The timetable lists a stop between two ticks of the same minute. Every trip, a little girl gets off there. Today she left her coat.",
		"scene": "At the spire, a platform hangs upside down. Put the journey in order from the passenger's point of view.",
		"hint": "She stepped off before she arrived. The whistle followed the wheels. She bought her ticket last.",
		"pieces": ["Step off","Ticket","Whistle","Wheels"],
		"order": "0321",
		"reveal": "A hundred trains pass without a sound. Three silhouettes hold the doorway while an old woman reaches for her childhood coat.",
		"end": "She recognised the button I sewed on. She said I'd grow into a fine conductor. Imagine waiting sixty years to say that.",
		"landmark": "Distortion Spire",
	},
	"zekyushiram": {
		"title": "Leave a Light",
		"npc": "Nana Nellie",
		"home": "cycad_spire",
		"site": "frosthearth",
		"ask": "The walking lantern led me out of the snow. The village put it behind glass to keep it safe. Now nobody comes home after dark.",
		"scene": "The vault keeps a fire and a storm on opposite sides of the ice. Free the light without cracking its wick.",
		"hint": "Vent the vault. Thaw the latch. Charge the wick. Only then lift the glass.",
		"pieces": ["Glass","Latch","Vent","Wick"],
		"order": "2130",
		"reveal": "An immense shadow unfolds. Its breath is warm on one cheek, cold on the other. The lantern is its smallest tooth.",
		"end": "I took down the glass. We leave a space between every two houses now. Something very big walks through town at night.",
		"landmark": "Glacial Vault",
	},
}


static func town(id: String) -> String:
	return str(OverworldManager.get_map_node(id).get("display_name", id.capitalize()))


static func definition(id: String) -> Dictionary:
	var t: Dictionary = TRAILS[id]
	var boss: String = TriCoreRegistry.TEN_TRIPLE_BOSS_SPECS[id].boss_name
	return {
		"quest_id": "guardian_" + id, "title": t.title, "category": "SIDE_MISSION",
		"summary": t.ask, "target_count": 4, "reward_label": "Tri-Core training",
		"objectives": [
			"Meet %s in %s." % [t.npc, town(t.home)],
			"Open Guardian trails in %s. Investigate %s." % [town(t.site), t.landmark],
			"Face %s from Guardian trails in %s." % [boss, town(t.site)],
			"Report to %s in %s through Guardian trails." % [t.npc, town(t.home)],
		],
	}


static func stage(id: String) -> int:
	if GameState.completed_quests.has("guardian_" + id):
		return 4
	return int(GameState.active_quests.get("guardian_" + id, {}).get("stage", 0))


static func location(id: String, step: int) -> String:
	var t: Dictionary = TRAILS[id]
	return t.site if step in [1, 2] else t.home


static func advance(id: String, next: int) -> void:
	QuestManager.set_quest_progress("guardian_" + id, next, next, false)


static func accept(id: String, origin: String) -> bool:
	if stage(id) != 0 or location(id, 0) != origin:
		return false
	advance(id, 1)
	GameState.set_flag(GameState.TRACKED_QUEST, "guardian_" + id, false)
	return true


static func solve(id: String, origin: String, answer: String) -> bool:
	if stage(id) != 1 or location(id, 1) != origin or answer != TRAILS[id].order:
		return false
	# A clear from an older save counts once the investigation is done.
	advance(id, 3 if GameState.is_triple_fusion_unlocked(id) else 2)
	return true


static func finish(id: String, origin: String) -> bool:
	if stage(id) != 3 or origin != location(id, 3) or not GameState.is_triple_fusion_unlocked(id):
		return false
	if not QuestManager.complete_quest("guardian_" + id, false).get("ok", false):
		return false
	if GameState.get_flag(GameState.TRACKED_QUEST, "") == "guardian_" + id:
		GameState.set_flag(GameState.TRACKED_QUEST, "", false)
	GameState.award_tricore_stabilizer_shard("guardian_" + id, false)
	GameState.try_complete_tricore_protocol(false)
	GameState.party_changed.emit()
	return true


static func context(id: String, origin: String) -> Dictionary:
	if stage(id) != 2 or origin != location(id, 2) or GameState.get_cleared_trials_count() < 8:
		return {}
	var ctx := TrophyPlaqueModal.build_museum_rematch_context(id)
	ctx.erase("return_scene")
	ctx.erase("is_museum_rematch")
	ctx.zone_id = origin
	ctx["guardian_trail"] = id
	# Use the field at the expedition site, even after fast travel.
	ctx.erase("arena_theme")
	ctx.erase("lighting_preset")
	ctx["habitat_id"] = GameState.current_habitat_id
	ctx.field_effect_id = {
		"fossil_tricore_sovereign": "basalt_stadium", "tri_epoch_sovereign": "grassy_arena",
		"zapmolcuno": "glitch_lab", "enraicune": "burning_field",
		"regiregi": "amber_cavern", "mewlebichi": "grassy_arena",
		"mewdeosect": "glitch_lab", "kyodonquaza": "volcanic_caldera",
		"paldiatina": "amber_cavern", "zekyushiram": "glacial_springs",
	}[id]
	ctx["uncatchable"] = true
	ctx["enemy_creature"] = ctx.encounter
	return ctx
