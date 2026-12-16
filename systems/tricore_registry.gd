class_name TriCoreRegistry
extends RefCounted

## Valid Triple Fusion ("Tri-Core Splicing") Registry (res://systems/tricore_registry.gd).
## Defines all classic Infinite Fusion trios (Kanto/Johto/Hoenn/Sinnoh/Kalos starter trios,
## Legendary Birds/Beasts/Weather/Creation/Tao/Titans/Mythical trios, etc.) PLUS our 2 original
## Mesozoic trios (Kindlony+Finnyx+Cycylo & Ignition+Conduit+Extinction), and also dynamically
## recognizes any 3-species combo present under fusion_manifest.json's "triple_fusions" map.

const TRICORE_STAT_BONUS_MULT: float = 1.10 # +10% Tri-Core Apex Bonus over 3-parent average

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
		"species": ["articuno", "zapdos", "moltres"],
		"display_name": "Zapmolcuno",
		"subtitle": "Kanto Legendary Bird Trio",
		"types": ["Ice", "Electric", "Fire", "Flying"],
		"accent_color": Color(1.0, 0.86, 0.26),
		"secondary_color": Color(0.36, 0.92, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "legendary_beasts",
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
		"species": ["kyogre", "groudon", "rayquaza"],
		"display_name": "Kyoudon-Quaza",
		"subtitle": "Hoenn Weather Trio",
		"types": ["Water", "Ground", "Dragon", "Flying"],
		"accent_color": Color(0.26, 0.96, 0.54),
		"secondary_color": Color(1.0, 0.42, 0.26),
		"is_mesozoic": false,
	},
	{
		"trio_id": "creation_trio",
		"species": ["dialga", "palkia", "giratina"],
		"display_name": "Dialpalkatina",
		"subtitle": "Sinnoh Creation Trio",
		"types": ["Steel", "Water", "Ghost", "Dragon"],
		"accent_color": Color(0.76, 0.48, 1.0),
		"secondary_color": Color(0.28, 0.92, 1.0),
		"is_mesozoic": false,
	},
	{
		"trio_id": "tao_trio",
		"species": ["reshiram", "zekrom", "kyurem"],
		"display_name": "Kyureshikrom",
		"subtitle": "Unova Tao Trio",
		"types": ["Fire", "Electric", "Ice", "Dragon"],
		"accent_color": Color(0.46, 0.94, 1.0),
		"secondary_color": Color(1.0, 0.82, 0.34),
		"is_mesozoic": false,
	},
	{
		"trio_id": "mythical_trio",
		"species": ["mew", "celebi", "jirachi"],
		"display_name": "Mewlebachi",
		"subtitle": "Astral Mythical Trio",
		"types": ["Psychic", "Grass", "Steel"],
		"accent_color": Color(0.96, 0.62, 0.98),
		"secondary_color": Color(1.0, 0.88, 0.36),
		"is_mesozoic": false,
	},
	{
		"trio_id": "legendary_titans",
		"species": ["regirock", "regice", "registeel"],
		"display_name": "Regitrio",
		"subtitle": "Hoenn Legendary Titan Trio",
		"types": ["Rock", "Ice", "Steel"],
		"accent_color": Color(0.66, 0.84, 0.98),
		"secondary_color": Color(0.92, 0.72, 0.38),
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
		if mon is Dictionary and not bool((mon as Dictionary).get("is_fused", false)) and not bool((mon as Dictionary).get("is_triple_fused", false)):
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
