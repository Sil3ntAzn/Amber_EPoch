extends RefCounted

# Optional exhibition matches at Mover stops. A loss keeps the same opponent.
const QUEST := "side_mover_cup"
const OPENINGS := [
	"Trilobug, shake the flour off first. I want to see where you land!",
	"Microrapt, downwind this time. I'm still sneezing.",
	"First batch is in the kiln. We've got six breaths.",
	"One bell to board. Two to battle. Hear that second one?",
	"Watch the wake. The channel's deeper than it looks.",
	"I brought a spare lamp. We might be here a while.",
	"I made this jam tomorrow. Try a spoonful after we battle.",
	"Keep an eye on my satchel. That last letter has to make it.",
	"Same boots, same Velorix. Let's see how far we've come.",
]
const STAGES := [
	["ochrebasin", "Miller Bea", 10, ["trilobug"], "My millstone's a fossil. Some nights it grinds flour with the water off. Try a move that matches your type.", "See those tracks in the flour? My Trilobug works nights. Meet Otis in Fernhollow."],
	["fernhollow", "Keeper Otis", 17, ["microrapt","velorix"], "Bea sent flour. The wind stole it. My birds look like powdered buns. Keep a fresh partner in reserve.", "Velorix sneezed out a loaf! Take my recipe to June in Kilnwick."],
	["ashcradle", "Kiln Hand June", 24, ["tricerock","pyrodon"], "I bake by counting Pyrodon's breaths. Four for a roll. Six for a brick. Watch who attacks first.", "I used to rush everything. Now the bread rises. Find Pip in Bogstilt."],
	["bogstilt", "Conductor Pip", 31, ["ottebble","sapshell","tidalyx"], "My mother's ferry ran on fog. Nobody believes me. Try switching into a resisted hit.", "If you hear a bell, ask me at the Mover stop. Nell in Nautilus knows the channel."],
	["tideglass_cove", "Diver Nell", 39, ["nautilore","pteravolt","thalassor"], "Pip's mum ferried ghosts. The fare was one good memory. My water team keeps a surprise for Grass types.", "Your memory? Keep it. That battle paid for two. Find Nellie in Whitecap Village."],
	["frosthearth", "Nana Nellie", 47, ["cryodon","gildodon","ashenmaw","cycadwing"], "When I was lost, a flame walked me home. Now I leave one for the next kid. Pack an answer to Ice.", "I can see your light from here. Basil's apprentice waits atop Cycadia."],
	["cycad_spire", "Jam Maker Kit", 55, ["verdalo","nectaraptor","sapshell","pteravolt"], "My orchard grows backwards. Tomorrow you asked for a rematch. Use a pivot move to switch safely.", "I saved a jar for Patty in Pteros Peak. Best before yesterday."],
	["drakeperch", "Sky Courier Patty", 63, ["archaoplume","voltraptor","ankylosteel","spinosurge","cryodon"], "Every letter in this bag says the same thing. Come home safe. Can your team cover every weakness?", "One letter left. Toby's at Camp Cretacea. He kept your first battle slip."],
	["rimwatch_camp", "Scout Toby", 71, ["velorix","tricerock","monsoodon","amberglow","cryodon","pyroraptor"], "My Velorix and I walked every mile from Route 1. Same scuffed boots. Six partners now. Ready?", "I was shaking on Route 1. Today I remembered to look up. Everyone we met came to watch."],
]


static func stage() -> int:
	for i in STAGES.size():
		if not GameState.is_trainer_defeated("mover_cup_%d" % i):
			return i
	return STAGES.size()


static func brief() -> String:
	var i := stage()
	if i == STAGES.size():
		return "Toby • Bea made us a trophy out of bread. We shared it with the whole carriage."
	var s: Array = STAGES[i]
	var town := str(OverworldManager.get_map_node(str(s[0])).get("display_name", str(s[0]).capitalize()))
	return "%s • Lv.%d in %s. Open the Cup there to battle." % [s[1], s[2], town] + (" Bring %d emblems." % i if i > 1 else " Bring one emblem." if i == 1 else "")


static func context(town: String) -> Dictionary:
	var i := stage()
	if i >= STAGES.size() or STAGES[i][0] != town or i > GameState.get_cleared_trials_count():
		return {}
	var s: Array = STAGES[i]
	var team: Array[Dictionary] = []
	for j in s[3].size():
		var level: int = int(s[2]) - mini(3, int(s[3].size()) - j - 1)
		var mon := GameState.create_creature(s[3][j], level)
		team.append(mon)
	var arch := CharacterArchetypeRegistry.resolve_archetype_id(str(s[1]), "", str(s[1]))
	return {
		"trainer_archetype": arch, "archetype_id": arch,
		"trainer_battle_sprite": CharacterArchetypeRegistry.get_battle_sprite_path(arch),
		"weather": GameState.current_overworld_weather,
		"mode": "trainer", "trainer_id": "mover_cup_%d" % i,
		"trainer_name": s[1], "party_roster": team, "opening_line": OPENINGS[i],
		"in_battle_defeat_line": ["The flour's gone everywhere!", "That's the last of my dough.", "Six breaths. I made another brick.", "All passengers safe?", "One for the logbook.", "Leave your lamp lit.", "I knew you'd win next Wednesday.", "Special delivery!", "Velorix, we made it."][i], "post_battle_lines": [s[5]],
		"prize_money": int(s[2]) * 45, "habitat_id": GameState.current_habitat_id,
	}


static func sync_progress() -> void:
	if QuestManager.is_quest_completed(QUEST):
		return
	var i := stage()
	if i == STAGES.size():
		QuestManager.complete_quest(QUEST, true)
	else:
		QuestManager.set_quest_progress(QUEST, i, i, false)
