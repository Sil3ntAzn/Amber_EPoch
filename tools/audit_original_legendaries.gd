extends SceneTree

const ORIGINALS_JSON := "res://data/original_legendaries.json"
const VFX_REGISTRY_JSON := "res://data/signature_vfx_registry.json"
const EXPECTED_TOTAL := 16
static var VALID_SPRITE_SIZES: Array[Vector2i] = [Vector2i(96, 96), Vector2i(128, 128)]


# Headless CLI entry point
func _initialize() -> void:
	print("=== AMBER EPOCH: ORIGINAL LEGENDARIES AUDIT (13 ORIGINALS + 3 FOSSILS) ===")
	var report := run_audit()
	for w in report["warnings"]:
		print(w)
	for f in report["failures"]:
		printerr(f)
	print("----------------------------------------------------------------------")
	print("AUDIT COMPLETE — Failures: %d | Warnings: %d" % [report["failures"].size(), report["warnings"].size()])
	quit(1 if report["failures"].size() > 0 else 0)


# Shared static entry point for BootValidator.gd
static func run_audit() -> Dictionary:
	var failures: Array[String] = []
	var warnings: Array[String] = []

	var originals := _load_json_array(ORIGINALS_JSON)
	var vfx_registry := _load_json_dict(VFX_REGISTRY_JSON)

	if originals.is_empty():
		failures.append("[FAIL] GLOBAL | Missing or empty %s" % ORIGINALS_JSON)
		return { "failures": failures, "warnings": warnings }

	if originals.size() != EXPECTED_TOTAL:
		failures.append("[FAIL] GLOBAL | Expected %d entries, found %d" % [EXPECTED_TOTAL, originals.size()])

	var fossil_count := 0
	for entry in originals:
		if not (entry is Dictionary):
			failures.append("[FAIL] GLOBAL | Malformed non-Dictionary entry in %s" % ORIGINALS_JSON)
			continue
		if bool((entry as Dictionary).get("is_fossil_legendary", false)):
			fossil_count += 1
		_audit_species(entry as Dictionary, vfx_registry, failures, warnings)

	if fossil_count != 3:
		warnings.append("[WARN] GLOBAL | Expected 3 fossil legendaries, found %d" % fossil_count)

	return { "failures": failures, "warnings": warnings }


static func _audit_species(
	entry: Dictionary,
	vfx_registry: Dictionary,
	failures: Array[String],
	warnings: Array[String]
) -> void:
	var sid: String = str(entry.get("species_id", "")).strip_edges()
	if sid.is_empty():
		failures.append("[FAIL] UNKNOWN | Entry is missing species_id")
		return

	# 1. Battle Sprite & Menu Icon
	var sprite_path: String = str(entry.get("battle_sprite_path", entry.get("sprite_path", "res://assets/sprites/battlers/%s.png" % sid)))
	if not ResourceLoader.exists(sprite_path):
		failures.append("[FAIL] %s | Missing battle sprite: %s" % [sid, sprite_path])
	else:
		var tex := ResourceLoader.load(sprite_path) as Texture2D
		if tex == null:
			failures.append("[FAIL] %s | Failed to load Texture2D: %s" % [sid, sprite_path])
		else:
			var sz := Vector2i(int(tex.get_width()), int(tex.get_height()))
			if not VALID_SPRITE_SIZES.has(sz):
				warnings.append("[WARN] %s | Sprite size %s outside 96x96 / 128x128 grid" % [sid, str(sz)])

	var icon_path: String = str(entry.get("menu_icon_path", "res://assets/sprites/icons/%s.png" % sid))
	if not ResourceLoader.exists(icon_path):
		warnings.append("[WARN] %s | Missing menu icon: %s" % [sid, icon_path])

	# 2. Idle Mode (0–2)
	if not entry.has("idle_mode") or int(entry["idle_mode"]) < 0 or int(entry["idle_mode"]) > 2:
		failures.append("[FAIL] %s | Missing or invalid idle_mode (must be 0, 1, or 2)" % sid)

	# 3. Shiny Hue Shift
	if not entry.has("shiny_hue_shift") or float(entry["shiny_hue_shift"]) < 0.0 or float(entry["shiny_hue_shift"]) > 1.0:
		failures.append("[FAIL] %s | Missing or out-of-range shiny_hue_shift [0.0, 1.0]" % sid)

	# 4. Signature VFX Mapping
	var sig_move: String = str(entry.get("signature_move_id", "")).strip_edges()
	if sig_move.is_empty() or not vfx_registry.has(sig_move):
		failures.append("[FAIL] %s | Signature move '%s' missing from %s" % [sid, sig_move, VFX_REGISTRY_JSON])

	# 5. Audio Cry
	var cry_path: String = str(entry.get("cry_path", ""))
	if cry_path.is_empty():
		for ext in [".ogg", ".wav"]:
			var candidate := "res://assets/audio/cries/%s%s" % [sid, ext]
			if ResourceLoader.exists(candidate):
				cry_path = candidate
				break
	if cry_path.is_empty() or not ResourceLoader.exists(cry_path):
		failures.append("[FAIL] %s | Missing audio cry (.ogg or .wav)" % sid)

	# 6. Respawn Protection
	if not bool(entry.get("is_roamer", false)) and not bool(entry.get("respawn_on_ko", false)) and str(entry.get("respawn_flag", "")).strip_edges().is_empty():
		failures.append("[FAIL] %s | Static encounter missing respawn_on_ko or respawn_flag" % sid)


static func _load_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Array:
		return parsed as Array
	# Also support structured original_legendaries.json Dictionary (13 originals + 3 preserved fossil entries)
	if parsed is Dictionary:
		var root := parsed as Dictionary
		var out: Array = []
		var leg_dict: Variant = root.get("legendaries", {})
		if leg_dict is Dictionary:
			var order_raw: Variant = root.get("legendary_order", [])
			var seen: Dictionary = {}
			if order_raw is Array:
				for raw_id in (order_raw as Array):
					var k := str(raw_id)
					if (leg_dict as Dictionary).has(k):
						out.append((leg_dict as Dictionary)[k])
						seen[k] = true
			for k_any in (leg_dict as Dictionary).keys():
				var k := str(k_any)
				if not seen.has(k):
					out.append((leg_dict as Dictionary)[k_any])
		var fossils_block: Variant = root.get("preserved_story_fossil_legendaries", {})
		if fossils_block is Dictionary:
			var f_entries: Variant = (fossils_block as Dictionary).get("entries", [])
			if f_entries is Array:
				for fe in (f_entries as Array):
					out.append(fe)
		return out
	return []


static func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		var d := parsed as Dictionary
		if d.has("moves") and d["moves"] is Dictionary:
			return d["moves"] as Dictionary
		return d
	return {}
