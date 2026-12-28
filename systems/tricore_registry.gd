class_name TriCoreRegistry
extends RefCounted

## Valid Triple Fusion ("Tri-Core Splicing") Registry (res://systems/tricore_registry.gd).
## Defines all classic Infinite Fusion trios (Kanto/Johto/Hoenn/Sinnoh/Kalos starter trios,
## Legendary Birds/Beasts/Weather/Creation/Tao/Titans/Mythical trios, etc.) PLUS our 2 original
## Mesozoic trios (Kindlony+Finnyx+Cycylo & Ignition+Conduit+Extinction), and also dynamically
## recognizes any 3-species combo present under fusion_manifest.json's "triple_fusions" map.

const TRICORE_STAT_BONUS_MULT: float = 1.10 # +10% Tri-Core Apex Bonus over 3-parent average
const TRIPLE_FUSIONS_JSON_PATH: String = "res://data/triple_fusions.json"

## Canonical 10 Triple Fusion Bosses (8 Official Infinite Fusion + 2 Original Mesozoic Trios).
## Every Triple Fusion recipe is strictly gated behind defeating its corresponding 3-Head Boss!
const TEN_TRIPLE_BOSS_SPECS: Dictionary = {
	"zekyushiram": {
		"fusion_id": "zekyushiram",
		"trio_id": "tao_trio",
		"boss_name": "Zekyushiram",
		"shrine_name": "Frosthearth Glacial Vault",
		"shrine_id": "shrine_frosthearth_kyurem",
		"trophy_plaque_id": "plaque_triple_zekyushiram",
		"parents": ["reshiram", "zekrom", "kyurem"],
		"aliases": ["kyurem_original", "kyuzekram", "kyureshikrom", "tao_trio"],
		"sprite_path": "res://assets/sprites/triple_fusions/zekyushiram.png",
		"level": 88,
	},
	"zapmolcuno": {
		"fusion_id": "zapmolcuno",
		"trio_id": "legendary_birds",
		"boss_name": "Zapmolcuno",
		"shrine_name": "Sparkcrag Sky Spire",
		"shrine_id": "shrine_sparkcrag_birds",
		"trophy_plaque_id": "plaque_triple_zapmolcuno",
		"parents": ["articuno", "zapdos", "moltres"],
		"aliases": ["thu_fi_zer", "legendary_birds"],
		"sprite_path": "res://assets/sprites/triple_fusions/zapmolcuno.png",
		"level": 76,
	},
	"paldiatina": {
		"fusion_id": "paldiatina",
		"trio_id": "creation_trio",
		"boss_name": "Paldiatina",
		"shrine_name": "Distortion Spire",
		"shrine_id": "sanctuary_distortion_spire",
		"trophy_plaque_id": "plaque_triple_paldiatina",
		"parents": ["dialga", "palkia", "giratina"],
		"aliases": ["dialpalkatina", "creation_trio"],
		"sprite_path": "res://assets/sprites/triple_fusions/paldiatina.png",
		"level": 86,
	},
	"kyodonquaza": {
		"fusion_id": "kyodonquaza",
		"trio_id": "weather_trio",
		"boss_name": "Kyodonquaza",
		"shrine_name": "Worldhearth Caldera Rim",
		"shrine_id": "shrine_worldhearth_groudon",
		"trophy_plaque_id": "plaque_triple_kyodonquaza",
		"parents": ["kyogre", "groudon", "rayquaza"],
		"aliases": ["kyoudon_quaza", "raykyodon", "weather_trio"],
		"sprite_path": "res://assets/sprites/triple_fusions/kyodonquaza.png",
		"level": 85,
	},
	"enraicune": {
		"fusion_id": "enraicune",
		"trio_id": "legendary_beasts",
		"boss_name": "Enraicune",
		"shrine_name": "Ashcradle Ember Ruins",
		"shrine_id": "shrine_ashcradle_beasts",
		"trophy_plaque_id": "plaque_triple_enraicune",
		"parents": ["raikou", "entei", "suicune"],
		"aliases": ["suiraitei", "legendary_beasts"],
		"sprite_path": "res://assets/sprites/triple_fusions/enraicune.png",
		"level": 78,
	},
	"regiregi": {
		"fusion_id": "regiregi",
		"trio_id": "legendary_titans",
		"boss_name": "Regiregi",
		"shrine_name": "Basalt Haven Sealed Vault",
		"shrine_id": "shrine_basalt_titans",
		"trophy_plaque_id": "plaque_triple_regiregi",
		"parents": ["regirock", "regice", "registeel"],
		"aliases": ["regitrio", "legendary_titans"],
		"sprite_path": "res://assets/sprites/triple_fusions/regiregi.png",
		"level": 80,
	},
	"mewdeosect": {
		"fusion_id": "mewdeosect",
		"trio_id": "bio_anomaly_trio",
		"boss_name": "Mewdeosect",
		"shrine_name": "Worldhearth Observatory",
		"shrine_id": "worldhearth_observatory",
		"trophy_plaque_id": "plaque_triple_mewdeosect",
		"parents": ["mewtwo", "genesect", "deoxys"],
		"aliases": ["deomewsect", "bio_anomaly_trio"],
		"sprite_path": "res://assets/sprites/triple_fusions/mewdeosect.png",
		"level": 84,
	},
	"mewlebichi": {
		"fusion_id": "mewlebichi",
		"trio_id": "mythical_trio",
		"boss_name": "Mewlebichi",
		"shrine_name": "Cycad Spire Sanctuary",
		"shrine_id": "shrine_cycad_mythicals",
		"trophy_plaque_id": "plaque_triple_mewlebichi",
		"parents": ["mew", "celebi", "jirachi"],
		"aliases": ["mewlebachi", "mythical_trio"],
		"sprite_path": "res://assets/sprites/triple_fusions/mewlebichi.png",
		"level": 82,
	},
	"fossil_tricore_sovereign": {
		"fusion_id": "fossil_tricore_sovereign",
		"trio_id": "legendary_fossils",
		"boss_name": "K-Pg Apex Sovereign",
		"shrine_name": "Epoch Citadel Crucible",
		"shrine_id": "epoch_citadel_hub",
		"trophy_plaque_id": "plaque_triple_fossil_tricore_sovereign",
		"parents": ["ignition_fossil", "conduit_fossil", "extinction_fossil"],
		"aliases": ["legendary_fossils", "kpg_apex_sovereign", "fossil_triple_apex", "primordial_extinction"],
		"sprite_path": "res://assets/sprites/fossil_tricore_sovereign.png",
		"level": 72,
	},
	"tri_epoch_sovereign": {
		"fusion_id": "tri_epoch_sovereign",
		"trio_id": "mesozoic_starters",
		"boss_name": "Tri-Epoch Sovereign",
		"shrine_name": "Fernhollow Accord Overlook",
		"shrine_id": "fernhollow_accord_overlook",
		"trophy_plaque_id": "plaque_triple_tri_epoch_sovereign",
		"parents": ["kindlony", "finnyx", "cycylo"],
		"aliases": ["mesozoic_starters", "mesozoic_starters_apex", "kindle_tri_starter", "epochal_tri_pulse"],
		"sprite_path": "res://assets/sprites/cutouts/pyrodon.png",
		"level": 74,
	},
}

static var _if_json_loaded: bool = false
static var _if_by_id: Dictionary = {}
static var _if_by_alias: Dictionary = {}
static var _if_by_parents_sig: Dictionary = {}

const REGISTERED_TRIOS: Array[Dictionary] = [
	# === ORIGINAL MESOZOIC TRIOS ===
	{
		"trio_id": "mesozoic_starters",
		"species": ["kindlony", "finnyx", "cycylo"],
		"display_name": "Tri-Epoch Sovereign",
		"subtitle": "Mesozoic Starter Trio",
		"types": ["Fire", "Water", "Grass"],
		"accent_color": Color(1.0, 0.78, 0.22),
		"secondary_color": Color(0.18, 0.94, 1.0),
		"is_mesozoic": true,
	},
	{
		"trio_id": "mesozoic_starters_apex",
		"species": ["pyrodon", "tidalyx", "verdalo"],
		"display_name": "Tri-Epoch Sovereign",
		"subtitle": "Apex Mesozoic Starter Trio",
		"types": ["Fire", "Water", "Grass"],
		"accent_color": Color(1.0, 0.72, 0.18),
		"secondary_color": Color(0.24, 0.96, 0.84),
		"is_mesozoic": true,
	},
	{
		"trio_id": "legendary_fossils",
		"species": ["ignition_fossil", "conduit_fossil", "extinction_fossil"],
		"display_name": "K-Pg Apex Sovereign",
		"subtitle": "Legendary Fossil Trio",
		"types": ["Fire", "Electric", "Dragon"],
		"accent_color": Color(1.0, 0.34, 0.22),
		"secondary_color": Color(1.0, 0.84, 0.24),
		"is_mesozoic": true,
	},

	# === CLASSIC INFINITE FUSION STARTER TRIOS ===
	{
		"trio_id": "kanto_starters_base",
		"species": ["bulbasaur", "charmander", "squirtle"],
		"display_name": "Bulcharmtle",
		"subtitle": "Kanto Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.36, 0.92, 0.48),
		"secondary_color": Color(1.0, 0.50, 0.22),
		"is_mesozoic": false,
	},
	{
		"trio_id": "kanto_starters_mid",
		"species": ["ivysaur", "charmeleon", "wartortle"],
		"display_name": "Ivymelortle",
		"subtitle": "Kanto Evolved Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.36, 0.92, 0.48),
		"secondary_color": Color(1.0, 0.50, 0.22),
		"is_mesozoic": false,
	},
	{
		"trio_id": "kanto_starters_final",
		"species": ["venusaur", "charizard", "blastoise"],
		"display_name": "Venuzardoise",
		"subtitle": "Kanto Apex Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(1.0, 0.62, 0.20),
		"secondary_color": Color(0.24, 0.88, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "johto_starters_base",
		"species": ["chikorita", "cyndaquil", "totodile"],
		"display_name": "Chikodaquil",
		"subtitle": "Johto Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.46, 0.94, 0.44),
		"secondary_color": Color(1.0, 0.56, 0.24),
		"is_mesozoic": false,
	},
	{
		"trio_id": "johto_starters_mid",
		"species": ["bayleef", "quilava", "croconaw"],
		"display_name": "Baylavonaw",
		"subtitle": "Johto Evolved Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.46, 0.94, 0.44),
		"secondary_color": Color(1.0, 0.56, 0.24),
		"is_mesozoic": false,
	},
	{
		"trio_id": "johto_starters_final",
		"species": ["meganium", "typhlosion", "feraligatr"],
		"display_name": "Megaphlogatr",
		"subtitle": "Johto Apex Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.96, 0.66, 0.24),
		"secondary_color": Color(0.28, 0.88, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "hoenn_starters_base",
		"species": ["treecko", "torchic", "mudkip"],
		"display_name": "Treerchik",
		"subtitle": "Hoenn Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.32, 0.92, 0.54),
		"secondary_color": Color(1.0, 0.54, 0.22),
		"is_mesozoic": false,
	},
	{
		"trio_id": "hoenn_starters_mid",
		"species": ["grovyle", "combusken", "marshtomp"],
		"display_name": "Grovusktomp",
		"subtitle": "Hoenn Evolved Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.32, 0.92, 0.54),
		"secondary_color": Color(1.0, 0.54, 0.22),
		"is_mesozoic": false,
	},
	{
		"trio_id": "hoenn_starters_final",
		"species": ["sceptile", "blaziken", "swampert"],
		"display_name": "Scepzikert",
		"subtitle": "Hoenn Apex Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(1.0, 0.56, 0.22),
		"secondary_color": Color(0.24, 0.84, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "sinnoh_starters_base",
		"species": ["turtwig", "chimchar", "piplup"],
		"display_name": "Turchimplup",
		"subtitle": "Sinnoh Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.42, 0.90, 0.42),
		"secondary_color": Color(0.32, 0.82, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "sinnoh_starters_mid",
		"species": ["grotle", "monferno", "prinplup"],
		"display_name": "Grotfernplup",
		"subtitle": "Sinnoh Evolved Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.42, 0.90, 0.42),
		"secondary_color": Color(0.32, 0.82, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "sinnoh_starters_final",
		"species": ["torterra", "infernape", "empoleon"],
		"display_name": "Torfernoleon",
		"subtitle": "Sinnoh Apex Starter Trio",
		"types": ["Grass", "Fire", "Water", "Steel"],
		"accent_color": Color(0.96, 0.64, 0.22),
		"secondary_color": Color(0.44, 0.88, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "kalos_starters_base",
		"species": ["chespin", "fennekin", "froakie"],
		"display_name": "Chesfenkie",
		"subtitle": "Kalos Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.38, 0.92, 0.54),
		"secondary_color": Color(0.34, 0.84, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "kalos_starters_mid",
		"species": ["quilladin", "braixen", "frogadier"],
		"display_name": "Quilbraidier",
		"subtitle": "Kalos Evolved Starter Trio",
		"types": ["Grass", "Fire", "Water"],
		"accent_color": Color(0.38, 0.92, 0.54),
		"secondary_color": Color(0.34, 0.84, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "kalos_starters_final",
		"species": ["chesnaught", "delphox", "greninja"],
		"display_name": "Chesdelninja",
		"subtitle": "Kalos Apex Starter Trio",
		"types": ["Grass", "Fire", "Water", "Dark"],
		"accent_color": Color(0.98, 0.56, 0.28),
		"secondary_color": Color(0.28, 0.86, 1.0),
		"is_mesozoic": false,
	},

	# === CLASSIC LEGENDARY & MYTHICAL TRIOS ===
	{
		"trio_id": "legendary_birds",
		"triple_species_id": "zapmolcuno",
		"species": ["articuno", "zapdos", "moltres"],
		"display_name": "Zapmolcuno",
		"subtitle": "Kanto Legendary Bird Trio",
		"types": ["Electric", "Fire", "Ice", "Flying"],
		"accent_color": Color(1.0, 0.86, 0.26),
		"secondary_color": Color(0.36, 0.92, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "legendary_beasts",
		"triple_species_id": "enraicune",
		"species": ["raikou", "entei", "suicune"],
		"display_name": "Enraicune",
		"subtitle": "Johto Legendary Beast Trio",
		"types": ["Electric", "Fire", "Water"],
		"accent_color": Color(1.0, 0.78, 0.24),
		"secondary_color": Color(0.28, 0.88, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "weather_trio",
		"triple_species_id": "kyodonquaza",
		"species": ["kyogre", "groudon", "rayquaza"],
		"display_name": "Kyodonquaza",
		"subtitle": "Hoenn Weather Trio",
		"types": ["Dragon", "Water", "Ground", "Flying"],
		"accent_color": Color(0.26, 0.96, 0.54),
		"secondary_color": Color(1.0, 0.42, 0.26),
		"is_mesozoic": false,
	},
	{
		"trio_id": "creation_trio",
		"triple_species_id": "paldiatina",
		"species": ["dialga", "palkia", "giratina"],
		"display_name": "Paldiatina",
		"subtitle": "Sinnoh Creation Trio",
		"types": ["Dragon", "Steel", "Water", "Ghost"],
		"accent_color": Color(0.76, 0.48, 1.0),
		"secondary_color": Color(0.28, 0.92, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "tao_trio",
		"triple_species_id": "zekyushiram",
		"species": ["reshiram", "zekrom", "kyurem"],
		"display_name": "Zekyushiram",
		"subtitle": "Unova Tao Trio · Original Dragon",
		"types": ["Dragon", "Ice", "Fire", "Electric"],
		"accent_color": Color(0.46, 0.94, 1.0),
		"secondary_color": Color(1.0, 0.82, 0.34),
		"is_mesozoic": false,
	},
	{
		"trio_id": "mythical_trio",
		"triple_species_id": "mewlebichi",
		"species": ["mew", "celebi", "jirachi"],
		"display_name": "Mewlebichi",
		"subtitle": "Astral Mythical Trio",
		"types": ["Psychic", "Grass", "Steel"],
		"accent_color": Color(0.96, 0.62, 0.98),
		"secondary_color": Color(1.0, 0.88, 0.36),
		"is_mesozoic": false,
	},
	{
		"trio_id": "legendary_titans",
		"triple_species_id": "regiregi",
		"species": ["regirock", "regice", "registeel"],
		"display_name": "Regiregi",
		"subtitle": "Hoenn Legendary Titan Trio",
		"types": ["Rock", "Ice", "Steel"],
		"accent_color": Color(0.66, 0.84, 0.98),
		"secondary_color": Color(0.92, 0.72, 0.38),
		"is_mesozoic": false,
	},
	{
		"trio_id": "bio_anomaly_trio",
		"triple_species_id": "mewdeosect",
		"species": ["mewtwo", "genesect", "deoxys"],
		"display_name": "Mewdeosect",
		"subtitle": "Apex Bio-Construct Trio",
		"types": ["Psychic", "Bug", "Steel"],
		"accent_color": Color(0.78, 0.46, 1.0),
		"secondary_color": Color(1.0, 0.46, 0.28),
		"is_mesozoic": false,
	},
	{
		"trio_id": "eeveelution_trio",
		"species": ["vaporeon", "jolteon", "flareon"],
		"display_name": "Vapojoltareon",
		"subtitle": "Elemental Eeveelution Trio",
		"types": ["Water", "Electric", "Fire"],
		"accent_color": Color(1.0, 0.82, 0.28),
		"secondary_color": Color(0.28, 0.90, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "kanto_fossils_trio",
		"species": ["omastar", "kabutops", "aerodactyl"],
		"display_name": "Omakabudactyl",
		"subtitle": "Ancient Kanto Fossil Trio",
		"types": ["Rock", "Water", "Flying"],
		"accent_color": Color(0.88, 0.70, 0.38),
		"secondary_color": Color(0.32, 0.86, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "pseudo_titan_trio",
		"species": ["dragonite", "tyranitar", "metagross"],
		"display_name": "Dragotyragross",
		"subtitle": "Apex Pseudo-Legendary Trio",
		"types": ["Dragon", "Rock", "Steel", "Psychic"],
		"accent_color": Color(1.0, 0.72, 0.24),
		"secondary_color": Color(0.36, 0.92, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "tower_guardian_trio",
		"species": ["lugia", "ho_oh", "celebi"],
		"display_name": "Lugohlebi",
		"subtitle": "Johto Tower Mythic Trio",
		"types": ["Psychic", "Fire", "Grass", "Flying"],
		"accent_color": Color(1.0, 0.78, 0.28),
		"secondary_color": Color(0.46, 0.94, 1.0),
		"is_mesozoic": false,
	},
]


static func _normalize_three_ids(species_ids: Array) -> Array[String]:
	var clean: Array[String] = []
	for raw in species_ids:
		var s := str(raw).strip_edges().to_lower()
		if s.is_valid_int():
			var mapped := PortedDexLoader.get_species_id_for_dex(int(s))
			if not mapped.is_empty():
				s = mapped
		if not s.is_empty():
			clean.append(s)
	return clean


static func _sorted_signature(ids: Array[String]) -> String:
	var copy: Array[String] = ids.duplicate()
	copy.sort()
	return "|".join(PackedStringArray(copy))


static func _has_three_distinct(ids: Array[String]) -> bool:
	if ids.size() != 3:
		return false
	return ids[0] != ids[1] and ids[0] != ids[2] and ids[1] != ids[2]


static func _ensure_if_json_loaded() -> void:
	if _if_json_loaded:
		return
	_if_json_loaded = true
	_if_by_id.clear()
	_if_by_alias.clear()
	_if_by_parents_sig.clear()
	if not FileAccess.file_exists(TRIPLE_FUSIONS_JSON_PATH):
		return
	var raw := FileAccess.get_file_as_string(TRIPLE_FUSIONS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var tf_map: Variant = (parsed as Dictionary).get("triple_fusions", {})
	if not (tf_map is Dictionary):
		return
	for raw_id in (tf_map as Dictionary).keys():
		var ev: Variant = (tf_map as Dictionary)[raw_id]
		if not (ev is Dictionary):
			continue
		var ed := (ev as Dictionary).duplicate(true)
		var sp_id := str(ed.get("species_id", raw_id)).strip_edges().to_lower()
		if sp_id.is_empty():
			continue
		ed["species_id"] = sp_id
		_if_by_id[sp_id] = ed
		_if_by_alias[sp_id] = sp_id
		var num_id := str(ed.get("if_numeric_id", "")).strip_edges().to_lower()
		if not num_id.is_empty():
			_if_by_alias[num_id] = sp_id
		for a_raw in (ed.get("aliases", []) as Array):
			var al := str(a_raw).strip_edges().to_lower()
			if not al.is_empty() and not _if_by_alias.has(al):
				_if_by_alias[al] = sp_id
		var parents_raw: Array[String] = []
		for p_raw in (ed.get("parents", []) as Array):
			var ps := str(p_raw).strip_edges().to_lower()
			if not ps.is_empty():
				parents_raw.append(ps)
		if parents_raw.size() == 3:
			_if_by_parents_sig[_sorted_signature(parents_raw)] = sp_id


static func reload_if_triple_registry() -> void:
	_if_json_loaded = false
	_ensure_if_json_loaded()


static func get_if_triple_registry() -> Dictionary:
	_ensure_if_json_loaded()
	return _if_by_id.duplicate(true)


static func get_if_triple_entry_by_id(species_id: String) -> Dictionary:
	_ensure_if_json_loaded()
	var key := species_id.strip_edges().to_lower()
	if key.is_empty():
		return {}
	if _if_by_id.has(key):
		return (_if_by_id[key] as Dictionary).duplicate(true)
	if _if_by_alias.has(key):
		var canon := str(_if_by_alias[key])
		if _if_by_id.has(canon):
			return (_if_by_id[canon] as Dictionary).duplicate(true)
	return {}


static func find_if_triple_entry_for_parents(species_ids: Array) -> Dictionary:
	_ensure_if_json_loaded()
	var clean := _normalize_three_ids(species_ids)
	if not _has_three_distinct(clean):
		return {}
	var sig := _sorted_signature(clean)
	if _if_by_parents_sig.has(sig):
		var sp_id := str(_if_by_parents_sig[sig])
		if _if_by_id.has(sp_id):
			return (_if_by_id[sp_id] as Dictionary).duplicate(true)
	return {}


static func get_if_triple_sprite_path(species_ids_or_id: Variant, is_shiny: bool = false) -> String:
	var entry: Dictionary = {}
	if species_ids_or_id is Array:
		entry = find_if_triple_entry_for_parents(species_ids_or_id as Array)
	else:
		entry = get_if_triple_entry_by_id(str(species_ids_or_id))
	if entry.is_empty():
		return ""
	if is_shiny:
		var sh_p := str(entry.get("shiny_sprite_path", "")).strip_edges()
		if not sh_p.is_empty() and (ResourceLoader.exists(sh_p) or FileAccess.file_exists(sh_p)):
			return sh_p
	var sp_p := str(entry.get("sprite_path", "")).strip_edges()
	if not sp_p.is_empty() and (ResourceLoader.exists(sp_p) or FileAccess.file_exists(sp_p)):
		return sp_p
	return ""


static func get_all_ten_triple_boss_ids() -> Array[String]:
	var out: Array[String] = []
	for k in TEN_TRIPLE_BOSS_SPECS.keys():
		out.append(str(k))
	return out


static func resolve_triple_fusion_id(fusion_or_parents: Variant) -> String:
	## Maps any Triple Fusion ID, alias (`kyurem_original`, `tao_trio`), or 3-parent species array
	## to its canonical gated boss ID among the 10 Triple Fusions (or "" if not one of the 10).
	if fusion_or_parents is Array:
		var clean := _normalize_three_ids(fusion_or_parents as Array)
		if clean.size() == 3:
			var sig := _sorted_signature(clean)
			for fid in TEN_TRIPLE_BOSS_SPECS.keys():
				var spec: Dictionary = TEN_TRIPLE_BOSS_SPECS[fid] as Dictionary
				var ps: Array[String] = []
				for raw_p in (spec.get("parents", []) as Array):
					ps.append(str(raw_p).strip_edges().to_lower())
				if _sorted_signature(ps) == sig:
					return str(fid)
			# Evolved Mesozoic starters also map cleanly to tri_epoch_sovereign
			if sig == _sorted_signature(["pyrodon", "tidalyx", "verdalo"]):
				return "tri_epoch_sovereign"
		return ""

	var key := str(fusion_or_parents).strip_edges().to_lower()
	if key.is_empty():
		return ""
	if TEN_TRIPLE_BOSS_SPECS.has(key):
		return key
	for fid in TEN_TRIPLE_BOSS_SPECS.keys():
		var spec: Dictionary = TEN_TRIPLE_BOSS_SPECS[fid] as Dictionary
		if str(spec.get("trio_id", "")).to_lower() == key:
			return str(fid)
		for al in (spec.get("aliases", []) as Array):
			if str(al).strip_edges().to_lower() == key:
				return str(fid)
	return ""


static func get_triple_boss_meta(fusion_or_parents: Variant) -> Dictionary:
	var cid := resolve_triple_fusion_id(fusion_or_parents)
	if cid.is_empty() or not TEN_TRIPLE_BOSS_SPECS.has(cid):
		return {}
	return (TEN_TRIPLE_BOSS_SPECS[cid] as Dictionary).duplicate(true)


static func get_if_triple_icon_path(species_ids_or_id: Variant) -> String:
	var entry: Dictionary = {}
	if species_ids_or_id is Array:
		entry = find_if_triple_entry_for_parents(species_ids_or_id as Array)
	else:
		entry = get_if_triple_entry_by_id(str(species_ids_or_id))
	if entry.is_empty():
		return ""
	var ic_p := str(entry.get("icon_path", "")).strip_edges()
	if not ic_p.is_empty() and (ResourceLoader.exists(ic_p) or FileAccess.file_exists(ic_p)):
		return ic_p
	return ""


static func _enrich_trio(entry: Dictionary) -> Dictionary:
	var out: Dictionary = entry.duplicate(true)
	var sp: Array[String] = []
	for raw in (out.get("species", []) as Array):
		sp.append(str(raw).strip_edges().to_lower())
	out["species"] = sp
	out["canonical_key"] = ".".join(PackedStringArray(sp))
	var dex_parts: PackedStringArray = PackedStringArray()
	var all_dex := true
	for s in sp:
		var did := PortedDexLoader.get_dex_id_for_species(s)
		if did <= 0:
			all_dex = false
			break
		dex_parts.append(str(did))
	out["dex_key"] = ".".join(dex_parts) if all_dex else ""
	var if_entry := find_if_triple_entry_for_parents(sp)
	if not if_entry.is_empty():
		out["triple_species_id"] = str(if_entry.get("species_id", ""))
		out["sprite_path"] = str(if_entry.get("sprite_path", ""))
		out["icon_path"] = str(if_entry.get("icon_path", ""))
		out["shiny_sprite_path"] = str(if_entry.get("shiny_sprite_path", ""))
		out["artist"] = str(if_entry.get("artist", ""))
	return out


static func get_all_trios() -> Array[Dictionary]:
	PortedDexLoader.ensure_loaded()
	var out: Array[Dictionary] = []
	for entry in REGISTERED_TRIOS:
		out.append(_enrich_trio(entry))
	return out


static func get_trio_by_id(trio_id: String) -> Dictionary:
	var needle := trio_id.strip_edges().to_lower()
	for entry in REGISTERED_TRIOS:
		if str(entry.get("trio_id", "")).to_lower() == needle:
			return _enrich_trio(entry)
	return {}


static func find_trio(species_ids: Array) -> Dictionary:
	PortedDexLoader.ensure_loaded()
	PortedDexLoader.ensure_manifest_loaded()
	var clean := _normalize_three_ids(species_ids)
	if not _has_three_distinct(clean):
		return {}

	var target_sig := _sorted_signature(clean)
	for entry in REGISTERED_TRIOS:
		var reg_sp: Array[String] = []
		for raw in (entry.get("species", []) as Array):
			reg_sp.append(str(raw).strip_edges().to_lower())
		if _sorted_signature(reg_sp) == target_sig:
			return _enrich_trio(entry)

	# Dynamic fallback: recognize any 3-species combination indexed in fusion_manifest.json's triple_fusions!
	var manifest_entry := PortedDexLoader.get_manifest_triple_variants(clean)
	if not (manifest_entry.get("primary", []) as Array).is_empty() or not (manifest_entry.get("alts", []) as Array).is_empty():
		var ordered := clean.duplicate()
		var disp := "%s-%s-%s" % [
			ordered[0].left(3).capitalize(),
			ordered[1].left(3).to_lower(),
			ordered[2].right(mini(4, ordered[2].length())).to_lower(),
		]
		var dynamic_entry := {
			"trio_id": "manifest_" + "_".join(PackedStringArray(ordered)),
			"species": ordered,
			"display_name": disp,
			"subtitle": "Tri-Core Archive Fusion",
			"types": [],
			"accent_color": Color(1.0, 0.78, 0.22),
			"secondary_color": Color(0.18, 0.94, 1.0),
			"is_mesozoic": false,
		}
		return _enrich_trio(dynamic_entry)

	return {}


static func is_valid_trio(species_ids: Array) -> bool:
	return not find_trio(species_ids).is_empty()


static func find_matching_trios_in_party(party: Array) -> Array[Dictionary]:
	var unfused_indices: Array[int] = []
	for i in range(party.size()):
		var mon: Variant = party[i]
		if mon is Dictionary and not bool((mon as Dictionary).get("is_egg", false)) and not bool((mon as Dictionary).get("is_fused", false)) and not bool((mon as Dictionary).get("is_triple_fused", false)):
			unfused_indices.append(i)

	var matches: Array[Dictionary] = []
	var seen_trio_ids: Dictionary = {}
	var n := unfused_indices.size()
	for a in range(n):
		for b in range(a + 1, n):
			for c in range(b + 1, n):
				var ia := unfused_indices[a]
				var ib := unfused_indices[b]
				var ic := unfused_indices[c]
				var s_a := str((party[ia] as Dictionary).get("species_id", "")).to_lower()
				var s_b := str((party[ib] as Dictionary).get("species_id", "")).to_lower()
				var s_c := str((party[ic] as Dictionary).get("species_id", "")).to_lower()
				var trio := find_trio([s_a, s_b, s_c])
				if not trio.is_empty():
					var tid := str(trio["trio_id"])
					if seen_trio_ids.has(tid):
						continue
					seen_trio_ids[tid] = true
					matches.append({
						"trio": trio,
						"party_indices": [ia, ib, ic],
					})
	return matches
