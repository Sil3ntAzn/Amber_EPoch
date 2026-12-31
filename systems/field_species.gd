extends RefCounted

# Additional residents of the actual grass patches. The same tables supply
# the Paleodex and the field rolls, including the non-fused island residents.
const AREAS := {
	"cycad_trail": {
		"location": "Cycad Trail",
		"species": [
			"azurill", "bonsly", "budew", "buneary", "burmy", "cherubi", "chespin", "chikorita", "chingling",
			"cleffa", "combee", "elekid", "happiny", "hoppip", "igglybuff", "krabby", "ledyba", "magikarp",
			"marill", "mimejr", "munchlax", "nidoranfe", "nidoranma", "nincada", "pichu", "poliwag", "skitty",
			"snubbull", "squirtle", "stufful", "sunkern", "surskit", "turtwig", "tyrogue", "wooper", "wynaut",
		],
	},
	"basalt_caldera": {
		"location": "Caldera Flats",
		"species": [
			"aron", "cacnea", "castform_sunny", "chimchar", "combusken", "cyndaquil", "dunsparce", "fennekin",
			"fletchinder", "gligar", "magby", "monferno", "phanpy", "quilava", "scraggy", "slakoth", "torchic",
			"trubbish",
		],
	},
	"canopy_basin": {
		"location": "Canopy Basin",
		"species": [
			"ambipom", "ariados", "azumarill", "barboach", "bayleef", "beautifly", "bellossom", "breloom",
			"cascoon", "castform_rainy", "corphish", "croconaw", "duosion", "flaaffy", "fomantis", "froakie",
			"frogadier", "furret", "girafarig", "goldeen", "grotle", "grovyle", "grumpig", "gulpin", "illumise",
			"jumpluff", "kirlia", "lickilicky", "lombre", "luxio", "marshtomp", "masquerain", "mudkip", "natu",
			"ninjask", "noctowl", "nuzleaf", "poliwhirl", "psyduck", "quagsire", "quilladin", "shedinja",
			"silcoon", "skiploom", "slowpoke", "spinda", "spoink", "stantler", "swalot", "totodile", "vigoroth",
			"volbeat", "whirlipede", "yanmega", "zorua",
		],
	},
	"stormcrest_highlands": {
		"location": "Stormcrest Highlands",
		"species": [
			"aegislash", "ampharos", "carbink", "castform", "castformsnowy", "chimecho", "doublade",
			"electivire", "electrike", "ferrothorn", "galvantula", "gliscor", "honedge", "klang", "klink",
			"klinklang", "lairon", "loudred", "luxray", "magnezone", "manectric", "metang", "minun", "murkrow",
			"plusle", "probopass", "skarmory", "steelix", "stunfisk", "swellow", "talonflame", "voltorb",
		],
	},
	"drakeperch_summit": {
		"location": "Drakeperch Summit",
		"species": [
			"aggron", "arcanine", "armaldo", "bastiodon", "bewear", "blaziken", "crobat", "donphan", "gallade",
			"garchomp", "hawlucha", "haxorus", "hitmontop", "honchkrow", "hydreigon", "infernape", "kommoo",
			"krookodile", "lycanroc_d", "lycanroc_n", "minior_c", "minior_m", "pupitar", "rampardos",
			"rhyperior", "salamence", "togekiss", "ursaring", "xatu",
		],
	},
	"splice_port": {
		"location": "Splice Port",
		"species": [
			"blastoise", "blissey", "electrode", "ferroseed", "garbodor", "granbull", "klefki", "magnemite",
			"magneton", "mawile", "mrmime", "porygon2", "porygonz", "smeargle", "snorlax", "wartortle",
			"wimpod", "wingull",
		],
	},
	"prism_shoreline": {
		"location": "Coral Atoll",
		"species": [
			"bruxish", "clamperl", "corsola", "dhelmise", "gorebyss", "kingdra", "luvdisc", "mantine",
			"mantyke", "mareanie", "milotic", "octillery", "palossand", "pelipper", "pyukumuku", "qwilfish",
			"sandygast", "seadra", "shellder", "staryu", "tentacool", "toxapex", "wailmer",
		],
	},
	"glacier_vault": {
		"location": "Abyssal Trench",
		"species": [
			"carvanha", "chinchou", "empoleon", "feebas", "feraligatr", "golisopod", "gyarados", "horsea",
			"huntail", "lanturn", "piplup", "prinplup", "relicanth", "remoraid", "seel", "sharpedo", "slowking",
			"smoochum", "wailord",
		],
	},
	"umbra_crypt": {
		"location": "Conduit Spire",
		"species": [
			"banette", "chandelure", "cofagrigus", "dusknoir", "golett", "golurk", "gourgeist", "lampent",
			"mightyena", "pawniard", "pumpkaboo", "reuniclus", "shuppet", "solosis", "spiritomb", "trevenant",
			"unown", "wobbuffet", "yamask",
		],
	},
	"helix_atoll": {
		"location": "Verdant Hollow",
		"species": [
			"chesnaught", "exeggutor", "forretress", "leafeon", "ledian", "linoone", "lopunny", "ludicolo",
			"lurantis", "meganium", "miltank", "oricorio_1", "oricorio_2", "oricorio_3", "oricorio_4",
			"politoed", "roserade", "sceptile", "scolipede", "shiftry", "slaking", "slurpuff", "sudowoodo",
			"sunflora", "swirlix", "sylveon", "tangrowth", "torterra", "whimsicott",
		],
	},
	"caldera_arch": {
		"location": "Basalt Isles",
		"species": [
			"braixen", "cacturne", "charizard", "delphox", "magmortar", "scrafty", "typhlosion",
		],
	},
	"apex_distortion_spire": {
		"location": "Fusion Apex Sanctum",
		"species": [
			"goodra", "greninja", "metagross", "swampert",
		],
	},
}

static func location(species_id: String) -> String:
	for area in AREAS.values():
		if species_id in area.species:
			return area.location
	return ""


static func residents(zone: String) -> Array:
	# The physical route has its own level band but shares the caldera's residents.
	var area := "basalt_caldera" if zone == "caldera_flats" else zone
	return AREAS[area].species if AREAS.has(area) else []
