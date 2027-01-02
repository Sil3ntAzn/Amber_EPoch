extends RefCounted

const Art := preload("res://systems/tribute_illustrator.gd")
const TRIOS := {
	"kindlony":["wave","ember","Fire on the water"],"pyrodon":["tree","tide","World bearer"],
	"ignition_fossil":["gear","ember","Doomsday clock"],
	"bulbasaur":["bloom","ember","First summer"],"ivysaur":["claw","moss","Thorn knight"],"venusaur":["sail","moss","Island back"],
	"chikorita":["root","tide","Water garden"],"bayleef":["mantle","moss","Autumn wind"],"meganium":["sun","bloom","Solstice"],
	"treecko":["wave","moss","River runner"],"grovyle":["blade","ember","Blade dance"],"sceptile":["storm","tide","Monsoon"],
	"turtwig":["stone","moss","Cairn"],"grotle":["ice","ember","Melting season"],"torterra":["tree","iron","Mountain grove"],
	"chespin":["moon","bloom","Crescent guard"],"quilladin":["gear","moss","Clockwork squire"],"chesnaught":["mantle","ghost","Paladin"],
	"articuno":["storm","ice","Polar thunder"],"raikou":["pack","bolt","Wild hunt"],
	"kyogre":["wyrm","ember","World serpent"],"dialga":["star","ice","Celestial orrery"],
	"reshiram":["ice","bolt","Absolute zero"],"mew":["bloom","ghost","Wish garden"],
	"regirock":["quake","ice","Colossus"],"mewtwo":["void","iron","Event horizon"],
	"vaporeon":["fox","bolt","Three wishes"],"omastar":["coil","bone","Ancient Kraken"],
	"dragonite":["blade","iron","Siege knight"],"lugia":["sun","ghost","Last sunrise"]
}
const CORE := {
	"kindlony":["bloom","tide","Lotus"],"pyrodon":["wyrm","ember","Leviathan"],
	"dragonite":["gear","iron","Automaton"],"lugia":["fire","brass","Phoenix"]
}
const TYPE := {
	"normal":["pack","bone","The wild hunt"],"grass":["tree","moss","World tree"],
	"fire":["fire","brass","Firebird"],"water":["wave","ice","Great wave"],
	"ice":["ice","tide","Winter court"],"ground":["quake","ember","Earth shaker"],
	"rock":["stone","bone","Mountain giant"],"electric":["storm","bolt","Thunder drum"],
	"ghost":["shade","ghost","Lantern bearer"],"dark":["fox","pitch","Night procession"],
	"poison":["coil","moss","Gorgon"],"bug":["swarm","shade","Hive mind"],
	"fairy":["bloom","bloom","May queen"],"steel":["gear","iron","Automaton"],
	"dragon":["wyrm","brass","Ouroboros"],"fighting":["claw","ember","Gauntlet"],
	"psychic":["star","shade","Orrery"],"flying":["mantle","ice","West wind"]
}
static var _cache := {}
static var recipes := {}

static func recipe(species: String, identity: String) -> Array:
	if recipes.is_empty():
		recipes = JSON.parse_string(FileAccess.get_file_as_string("res://data/tribute_recipes.json"))
	var first := identity.trim_prefix("core/").get_slice(".",0)
	if identity.begins_with("core/"):
		return CORE.get(first,TYPE.steel)
	if identity.count(".")==2:
		return TRIOS.get(first,TYPE.psychic)
	if recipes.has(species):
		return recipes[species]
	var types: Array=GameState.get_species_data(species).get("types",[])
	if types.is_empty():return TYPE.normal
	return TYPE.get(str(types[absi(identity.hash())%types.size()]).to_lower(),TYPE.normal)

static func theme(species: String, identity: String) -> String:
	return recipe(species,identity)[2]

static func info(head: String, body: String) -> Dictionary:
	var plan := recipe(head,head+"."+body)
	var paint := Art.colors(Art.MATERIAL[plan[0]])
	var ramp := []
	for i in range(1,5):
		ramp.append(paint[i].to_html(false))
	return {"theme_key":plan[0],"label":plan[2],"tag":plan[2],"ramp":ramp,"glow":paint[5].to_html(false)}

static func draw(texture: Texture2D, identity: String, _label: String, accents: Array = []) -> Texture2D:
	if not texture: return null
	var key := identity+str(accents)
	if not _cache.has(key):
		var head := identity.trim_prefix("core/").get_slice(".",0)
		var body := identity.get_slice(".",1) if identity.count(".")==1 else head
		var right := body in ["kindlony","cycylo","finnyx","gildodon","nectaraptor","ambree","ottebble","cindlet","glimray"]
		var art := Art.new().render(texture.get_image(),recipe(head,identity),identity,right,accents)
		if _cache.size()>=160: _cache.erase(_cache.keys().front())
		_cache[key] = ImageTexture.create_from_image(art)
	return _cache[key]

static func finish_local(texture: Texture2D, species: String) -> Texture2D:
	if not species.ends_with("breon") or not GameState.SPECIES_BASE_DATA.has(species) or species == "umbreon":
		return texture
	var key := "ink/" + species
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(Art.clean(texture.get_image(), true))
	return _cache[key]
