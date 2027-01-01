extends RefCounted

## The journal is the single source of truth. Looking at a marker or resolving
## a portrait cannot move the story forward. Only a conversation can.
const JOB := "side_whistle"
const KIT := "whaleback_signal_keeper"
const STEPS := ["bellwick_joan", "bellwick_elsie", "bellwick_wes", "bellwick_pier", KIT]
const PAGES := [
	["Kit's recording? That's a steam whistle all right. Here, listen to the gap after it.",
	"The little one answers before the echo comes back. She thinks the train is her mother.",
	"The Grid has been testing the old signal every night. I've cut the feed. Take this cylinder across the north bridge to Elsie at the Whistle Works."],
	["That's my whistle. I made it from a cast of a hollow crest we dug out of these cliffs. Wanted the 8:17 to sound like home.",
	"I got that part right, didn't I?",
	"Take the reed. Wes at the Net Loft, south of here, knows where the mothers wait."],
	["We used to hang a tin cup on each net. You could hear the little fins brush past on their way to sea.",
	"Then the cups went quiet. Here. I threaded your reed through the last one.",
	"Cross east. Fit it to the listening post on Rib Pier, south of the Archive. The outgoing tide will do the rest."],
	["The cup slips over the hydrophone. The tide draws one long note through the reed.",
	"A short whistle answers from the bridge. Then another, much deeper, out beyond the ribs.",
	"Two wakes meet. For a moment there's only one. Take the recording back to Kit on Whaleback Viaduct."],
	["Two voices. I spent eleven summers counting shadows. I never thought I'd hear them together.",
	"Dad said the last train never got where it was going. Wait till I play him this.",
	"Kit stamps your ticket. BELLWICK TO SEA. One way. You received three Dive Balls and ₽1,200."],
]
const AFTER := [
	"I put the two voices on one cylinder. Elsie comes in most mornings to hear the bit where she answers.",
	"Got an order for a dozen silent kettles. Give me a week.",
	"Seventeen cups rang this morning. I keep a spare on the net for next spring.",
	"The reed hums low. Six pairs of fins make a clean turn towards the sea.",
	"Dad stood here till the sun went down. Made me play it seven times. Every time he bought a ticket.",
]


static func talk(id: String) -> PackedStringArray:
	if id == "bellwick_ledger":
		return PackedStringArray([
			"Mail for Steven goes to the Excavation Guildhouse in Ochre Town. N collects his at the high canopy in Cycadia.",
			"Blue wants a seat on the Colosseum terrace at Pteros Peak. Lance took the path higher up to the Pinnacle.",
			"Ash left a scorched envelope on the forge island in Kilnwick. Red sent a blank postcard from the colonnade at Steamworks.",
			"Joan keeps three calls on file. Manaphy and Phione at Seaside Hollow. Meloetta at the old stage. Check Bellwick’s trails in the Field Kit [H].",
		])
	var step := STEPS.find(id)
	if step < 0:
		return PackedStringArray()
	if QuestManager.is_quest_completed(JOB):
		return PackedStringArray([AFTER[step]])
	if not QuestManager.is_quest_active(JOB):
		if id != KIT:
			return PackedStringArray()
		QuestManager.start_quest(JOB, true)
		return PackedStringArray([
			"Dad built this bridge for the ore trains. First summer, every hatchling in the sound followed the whistles inland. We shut the line.",
			"Last night at 8:17 I heard it again. I counted twelve little shadows swimming the wrong way.",
			"Take my recording to Joan. Walk west towards Galvona, turn north to Bellwick and cross to the Sound Archive on the east bank.",
		])
	var state := QuestManager.get_quest_state(JOB)
	var stage := int(state.get("stage", 0))
	if stage != step:
		if step < stage or id == KIT or id == "bellwick_pier":
			return PackedStringArray([str(state.get("objective", ""))])
		return PackedStringArray()
	if id == KIT:
		QuestManager.complete_quest(JOB, true)
	else:
		QuestManager.set_quest_progress(JOB, stage + 1, stage + 1, true)
	return PackedStringArray(PAGES[step])
