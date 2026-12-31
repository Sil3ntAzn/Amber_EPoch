extends RefCounted

# Stable keys are shared by the historic Council saves and the chamber scenes.
# The venue, field rules and trainer's partners all follow the same seal.
const ROLES := {"kaelen":"flint", "lyra":"lys", "vance":"rowan", "petra":"odessa", "champion":"rival"}
const SEATS := {
	"kaelen": {
		"hall": "Kiln of Echoes", "venue": "caldera", "theme": "volcanic_cavern",
		"light": "AFTERNOON_GOLDEN", "field": "volcanic_caldera", "gem": Color("#FF7543"),
		"fusion": ["arcanine", "velorix"], "moves": ["extreme_speed", "crunch", "flame_charge", "flare_blitz"],
		"ace": ["pyroclastic_drift", "shadow_claw", "will_o_wisp", "shadow_sneak"],
		"line": "Ashenmaw still sleeps by the furnace. We closed the foundry twelve years ago.",
	},
	"lyra": {
		"hall": "Lantern Grove", "venue": "grove", "theme": "jurassic_canopy",
		"light": "CANOPY_DAPPLED", "field": "grassy_arena", "gem": Color("#66E7A3"),
		"fusion": ["florabreon", "cycadwing"], "moves": ["giga_drain", "hurricane", "tailwind", "leaf_blade"],
		"ace": ["amber_lantern", "bug_buzz", "sticky_web", "thunderbolt"],
		"line": "The oldest seed here slept in amber for a hundred million years. Amberglow woke it.",
	},
	"vance": {
		"hall": "Storm Harp", "venue": "substation", "theme": "storm_glass_deck",
		"light": "EVENING_STORM", "field": "glitch_lab", "gem": Color("#5ADCFB"),
		"fusion": ["pteravolt", "nautilore"], "moves": ["thunderbolt", "power_gem", "scald", "roost"],
		"ace": ["deluge_fang", "dragon_claw", "aqua_jet", "hydro_pump"],
		"line": "Monsoodon can hear a storm two islands away. That hum in the cables? He’s answering.",
	},
	"petra": {
		"hall": "Fault Vault", "venue": "quarry", "theme": "triassic_stadium",
		"light": "AFTERNOON_GOLDEN", "field": "basalt_stadium", "gem": Color("#FFC75B"),
		"fusion": ["flygon", "tricerock"], "moves": ["earthquake", "iron_head", "dragon_tail", "rock_slide"],
		"ace": ["earthquake", "stone_edge", "iron_defense", "body_slam"],
		"coverage": {"torterra": ["giga_drain", "wood_hammer", "earthquake", "crunch"]},
		"line": "Ankylith found a fault under the city. See that crooked wall? We built around it.",
	},
	"champion": {
		"hall": "Crown of Hours", "venue": "summit", "theme": "epoch_observatory",
		"light": "AFTERNOON_GOLDEN", "field": "amber_cavern", "gem": Color("#FFE8AA"),
		"fusion": ["spinosurge", "aggron"], "moves": ["hydro_pump", "rock_slide", "crunch", "iron_head"],
	},
}


static func opponent(key: String, sid: String, level: int, item: String, role: String) -> Dictionary:
	var seat: Dictionary = SEATS[key]
	var mon: Dictionary
	if role == "fusion":
		var pair: Array = seat.fusion
		var head := GameState.create_creature(pair[0], level)
		var body := GameState.create_creature(pair[1], level)
		mon = GameState.assemble_fusion(head, body)
		mon.moves = seat.moves.duplicate()
	else:
		mon = GameState.create_creature(sid, level)
		if role == "ace" and seat.has("ace"):
			mon.moves = seat.ace.duplicate()
		elif seat.get("coverage", {}).has(sid):
			mon.moves = seat.coverage[sid].duplicate()
		else:
			mon.moves = GameState.get_default_moves_for_level(sid, level)
	mon.held_item = item
	mon.league_role = role
	return mon


static func set_stage(ctx: Dictionary, key: String) -> void:
	var seat: Dictionary = SEATS[key]
	ctx.league_seat = key
	# The chamber's ai_profile governs flavor. The real-time engine uses
	# ai_tier for its decisions, and otherwise falls back to a wild opponent.
	ctx.ai_tier = "superboss_apex" if key == "champion" else "warden_tactical"
	ctx.opening_line = {
		"kaelen": "Feel the heat through your soles? Good. So can they.",
		"lyra": "Watch the grass. It always gives my first move away.",
		"vance": "Start counting when you see the flash.",
		"petra": "Go on. Find a crack in that armor.",
		"champion": "You know my starter. Let's see how well.",
	}[key]
	ctx.in_battle_defeat_line = {
		"kaelen": "Hear that rumble? Ashenmaw only purrs after a good fight.",
		"lyra": "I was watching the leaves. You saw what was moving under them.",
		"vance": "Two beats of silence. Even the storm stopped to listen.",
		"petra": "You spotted the fault before Ankylith did. I could use you on a survey.",
		"champion": "I had a speech ready. For the other outcome. You earned this.",
	}[key]
	ctx.field_effect_id = seat.field
	ctx.arena_environment_id = seat.theme
	ctx.lighting_preset = seat.light
	ctx.trainer_role = ROLES[key]
	ctx.weather = GameState.Weather.NONE
	ctx.overworld_weather = "clear"
	match key:
		"kaelen":
			ctx.weather = GameState.Weather.SUN
		"vance":
			ctx.weather = GameState.Weather.RAIN
