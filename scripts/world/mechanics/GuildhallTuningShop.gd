class_name GuildhallTuningShop
extends Node

## Sparkcrag Guildhall Competitive Tuning & Trade-Evolution Shop
## (res://scripts/world/mechanics/GuildhallTuningShop.gd).
## Supports:
##  - Linking Cord (all 11 Trade Evolutions + Paleodex catch registration + stat recalculation)
##  - Nature Mints (Adamant, Modest, Jolly, Timid + live stat recalculation)
##  - Ability Patch (unlocks & equips Hidden Ability)
##  - Bottle Cap (Hyper Trains all 6 IVs to 31 + live stat recalculation)

const TRADE_EVOLUTIONS: Dictionary = {
	"haunter": "gengar",
	"kadabra": "alakazam",
	"machoke": "machamp",
	"graveler": "golem",
	"scyther": "scizor",
	"onix": "steelix",
	"electabuzz": "electivire",
	"magmar": "magmortar",
	"porygon2": "porygon_z",
	"rhydon": "rhyperior",
	"dusclops": "dusknoir"
}

const SHOP_CATALOG: Dictionary = {
	"linking_cord":  { "name": "Linking Cord",  "cost": 1500, "currency": "gold", "desc": "Triggers trade evolutions." },
	"adamant_mint":  { "name": "Adamant Mint",  "cost": 25,   "currency": "bp",   "nature": "adamant", "desc": "+Atk / -SpA nature." },
	"modest_mint":   { "name": "Modest Mint",   "cost": 25,   "currency": "bp",   "nature": "modest",  "desc": "+SpA / -Atk nature." },
	"jolly_mint":    { "name": "Jolly Mint",    "cost": 25,   "currency": "bp",   "nature": "jolly",   "desc": "+Spe / -SpA nature." },
	"timid_mint":    { "name": "Timid Mint",    "cost": 25,   "currency": "bp",   "nature": "timid",   "desc": "+Spe / -Atk nature." },
	"ability_patch": { "name": "Ability Patch", "cost": 50,   "currency": "bp",   "desc": "Unlocks Hidden Ability." },
	"bottle_cap":    { "name": "Bottle Cap",    "cost": 30,   "currency": "bp",   "desc": "Hyper Trains all IVs to 31." }
}


static func can_afford(item_id: String) -> bool:
	if GameState == null or not SHOP_CATALOG.has(item_id):
		return false
	var entry: Dictionary = SHOP_CATALOG[item_id]
	var cost: int = int(entry.get("cost", 0))
	var curr: String = str(entry.get("currency", "gold"))
	if curr == "bp":
		return GameState.battle_points >= cost
	return GameState.currency >= cost


static func purchase_and_apply(item_id: String, party_idx: int) -> bool:
	if GameState == null or not SHOP_CATALOG.has(item_id):
		return false
	if not can_afford(item_id):
		var entry: Dictionary = SHOP_CATALOG[item_id]
		var unit := "BP" if str(entry.get("currency", "gold")) == "bp" else "₽"
		_toast("Not enough %s (%d %s required)." % [unit, int(entry.get("cost", 0)), unit])
		return false

	# Apply first so we never charge currency if the item has no effect on this creature
	if not apply_item_to_party_member(item_id, party_idx):
		return false

	var entry: Dictionary = SHOP_CATALOG[item_id]
	var cost: int = int(entry.get("cost", 0))
	if str(entry.get("currency", "gold")) == "bp":
		GameState.spend_battle_points(cost, false)
	else:
		GameState.currency = maxi(0, GameState.currency - cost)
	return true


static func apply_item_to_party_member(item_id: String, party_idx: int) -> bool:
	if GameState == null or not ("party" in GameState) or party_idx < 0 or party_idx >= GameState.party.size():
		return false

	var mon: Dictionary = GameState.party[party_idx]
	var species_id: String = str(mon.get("species_id", "")).strip_edges().to_lower()

	match item_id:
		"linking_cord":
			if not TRADE_EVOLUTIONS.has(species_id):
				_toast("Linking Cord has no effect on %s." % species_id.capitalize())
				return false
			var evolved_id: String = str(TRADE_EVOLUTIONS[species_id])
			mon["species_id"] = evolved_id
			if not bool(mon.get("is_nicknamed", false)):
				mon["display_name"] = evolved_id.replace("_", " ").capitalize()
			if GameState.has_method("get_species_data"):
				var evo_meta: Variant = GameState.get_species_data(evolved_id)
				if evo_meta is Dictionary and not (evo_meta as Dictionary).is_empty():
					var em := evo_meta as Dictionary
					if em.get("base_stats") is Dictionary and not (em["base_stats"] as Dictionary).is_empty():
						mon["base_stats"] = (em["base_stats"] as Dictionary).duplicate(true)
					if em.get("types") is Array and not (em["types"] as Array).is_empty():
						mon["types"] = (em["types"] as Array).duplicate()
			_recalc_and_emit(party_idx, mon)
			if GameState.has_method("mark_species_caught"):
				GameState.mark_species_caught(evolved_id, bool(mon.get("is_shiny", false)), false)
			elif "paleodex_caught" in GameState:
				var pc: Variant = GameState.get("paleodex_caught")
				if pc is Array and not (evolved_id in (pc as Array)):
					(pc as Array).append(evolved_id)
				elif pc is Dictionary:
					(pc as Dictionary)[evolved_id] = true
			if AudioManager != null:
				AudioManager.play_jingle("evolution_complete")
			_toast("%s evolved into %s!" % [species_id.capitalize(), evolved_id.replace("_", " ").capitalize()])
			return true

		"ability_patch":
			if bool(mon.get("hidden_ability", false)) or bool(mon.get("has_hidden_ability", false)):
				_toast("Already has its Hidden Ability.")
				return false
			mon["hidden_ability"] = true
			mon["has_hidden_ability"] = true
			mon["hidden_ability_unlocked"] = true
			if GameState.has_method("get_species_hidden_ability"):
				var ha_id := str(GameState.get_species_hidden_ability(species_id)).strip_edges()
				if not ha_id.is_empty():
					mon["ability"] = ha_id
			_recalc_and_emit(party_idx, mon)
			if AudioManager != null:
				AudioManager.play_sfx("stat_up")
			_toast("%s unlocked its Hidden Ability!" % species_id.capitalize())
			return true

		"bottle_cap":
			var cur_ivs: Dictionary = mon.get("ivs", {}) as Dictionary
			var all_maxed: bool = bool(mon.get("hyper_trained", false))
			if not all_maxed and not cur_ivs.is_empty():
				all_maxed = true
				for sk in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
					if int(cur_ivs.get(sk, 0)) < 31:
						all_maxed = false
						break
			if all_maxed:
				_toast("%s is already Hyper Trained / 6x31 IVs!" % species_id.capitalize())
				return false
			mon["ivs"] = {
				"hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31,
				"attack": 31, "defense": 31, "special-attack": 31, "special-defense": 31, "speed": 31,
			}
			mon["hyper_trained"] = true
			_recalc_and_emit(party_idx, mon)
			if AudioManager != null:
				AudioManager.play_sfx("stat_up")
			_toast("%s was Hyper Trained to max IVs!" % species_id.capitalize())
			return true

		_:
			if SHOP_CATALOG.has(item_id) and (SHOP_CATALOG[item_id] as Dictionary).has("nature"):
				var new_nature: String = str((SHOP_CATALOG[item_id] as Dictionary)["nature"]).strip_edges().to_lower()
				var cur_eff_nature: String = str(mon.get("nature_stat_override", mon.get("nature", ""))).strip_edges().to_lower()
				if cur_eff_nature == new_nature:
					_toast("%s already has %s stat growth!" % [species_id.capitalize(), new_nature.capitalize()])
					return false
				mon["nature"] = new_nature
				mon["nature_stat_override"] = new_nature
				_recalc_and_emit(party_idx, mon)
				if AudioManager != null:
					AudioManager.play_sfx("stat_up")
				_toast("%s's stat growth shifted to %s!" % [species_id.capitalize(), new_nature.capitalize()])
				return true

	return false


static func _recalc_and_emit(party_idx: int, mon: Dictionary) -> void:
	if GameState == null:
		return
	if GameState.has_method("_recalculate_member_stats"):
		var old_max: int = maxi(1, int(mon.get("max_hp", 1)))
		var old_hp: int = int(mon.get("hp", old_max))
		GameState.call("_recalculate_member_stats", mon)
		mon["hp"] = clampi(old_hp, 0, maxi(1, int(mon.get("max_hp", old_max))))
	GameState.party[party_idx] = mon
	if GameState.has_signal("party_changed"):
		GameState.party_changed.emit()


static func _toast(msg: String) -> void:
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast(msg)
