class_name Abilities
extends RefCounted

## Passive Ability Hook Registry for Pokemon: Amber Epoch (BattleSim core).
## Triggers on switch-in, attack damage calc, brace parry, and lethal hit survival.

static func on_switch_in(sim: BattleSim, unit: Dictionary) -> void:
	match str(unit.get("ability", "")):
		"Mesozoic Jetstream":
			sim.weather = "delta_stream"
			sim._emit({"e": "weather", "weather": "delta_stream", "unit": unit["id"]})
		"Permian Mantle":
			sim.weather = "desolate_land"
			sim._emit({"e": "weather", "weather": "desolate_land", "unit": unit["id"]})
		"Abyssal Trench":
			sim.weather = "primordial_sea"
			sim._emit({"e": "weather", "weather": "primordial_sea", "unit": unit["id"]})
		"Impact Winter":
			sim.weather = "snow"
			sim._emit({"e": "weather", "weather": "snow", "unit": unit["id"]})
		"Resin Foresight":
			# Widens Aurevoir's Timed Brace window from 0.50s to 0.85s
			unit["brace_bonus_window"] = 0.35

static func attack_multiplier(sim: BattleSim, src: Dictionary, mv: Dictionary) -> float:
	var mult := 1.0
	var abil := str(src.get("ability", ""))
	var mtype := str(mv.get("type", "Normal"))
	var low_hp := float(src["hp"]) <= float(src["max_hp"]) * 0.33

	if abil == "Volcanic Plume" and mtype == "Fire" and low_hp:
		mult *= 1.35
	elif abil == "Geyser Carapace" and mtype == "Water" and low_hp:
		mult *= 1.35
	elif abil == "Canopy Bloom" and mtype == "Grass" and low_hp:
		mult *= 1.35
	elif abil == "Monsoon Charge" and sim.weather == "rain" and mtype == "Electric":
		mult *= 1.25
	elif abil == "Spliced Instinct":
		mult *= 1.12
	return mult

static func defense_multiplier(_sim: BattleSim, tgt: Dictionary, mv: Dictionary) -> float:
	var abil := str(tgt.get("ability", ""))
	if abil == "Obsidian Hide" and str(mv.get("kind", "")) == "melee":
		return 0.82
	if abil == "Continental Drift":
		return 0.90
	return 1.0

static func on_brace_catch(sim: BattleSim, unit: Dictionary) -> void:
	if str(unit.get("ability", "")) == "Resin Foresight":
		var heal := maxi(1, int(float(unit["max_hp"]) * 0.08))
		unit["hp"] = mini(int(unit["max_hp"]), int(unit["hp"]) + heal)
		sim._emit({"e": "heal", "unit": unit["id"], "amount": heal, "source": "Resin Foresight"})

static func check_lethal_survive(sim: BattleSim, unit: Dictionary, incoming_dmg: int) -> int:
	if str(unit.get("ability", "")) == "Amber Stasis" and not unit.get("amber_stasis_used", false):
		if int(unit["hp"]) - incoming_dmg <= 0 and int(unit["hp"]) > 1:
			unit["amber_stasis_used"] = true
			sim._emit({"e": "ability", "unit": unit["id"], "ability": "Amber Stasis", "name": unit["name"]})
			return int(unit["hp"]) - 1
	return incoming_dmg
