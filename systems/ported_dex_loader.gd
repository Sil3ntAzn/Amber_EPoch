class_name PortedDexLoader
extends RefCounted

## Data-driven Ported Pokémon & Infinite Fusion 2 Sprite Pipeline (res://systems/ported_dex_loader.gd).
## Streams ported species metadata from res://assets/ported_dex/species_db.json and loads
## unfused base sprites (<dex_id>.png / <species_id>.png) and custom Infinite Fusion sprites
## (<head_id>.<body_id>.png) strictly on-demand via a bounded LRU Texture Cache (max 128).
## Zero boot-time texture preloading; preserves Texture2D pixel crispness (TEXTURE_FILTER_NEAREST).

const PORTED_ROOT: String = "res://assets/ported_dex/"
const DEFAULT_SPECIES_DB_PATH: String = "res://assets/ported_dex/species_db.json"
const DEFAULT_FUSION_MANIFEST_PATH: String = "res://assets/ported_dex/fusion_manifest.json"
const DEFAULT_BASE_SPRITES_DIR: String = "res://assets/ported_dex/sprites/base/"
const DEFAULT_FUSION_SPRITES_DIR: String = "res://assets/ported_dex/sprites/fusions/"
const DEFAULT_TRIPLE_SPRITES_DIR: String = "res://assets/ported_dex/sprites/triples/"
const DEFAULT_MAX_CACHED_TEXTURES: int = 128

static var max_cached_textures: int = DEFAULT_MAX_CACHED_TEXTURES
static var base_sprites_dir: String = DEFAULT_BASE_SPRITES_DIR
static var fusion_sprites_dir: String = DEFAULT_FUSION_SPRITES_DIR
static var triple_sprites_dir: String = DEFAULT_TRIPLE_SPRITES_DIR
static var fusion_manifest_path: String = DEFAULT_FUSION_MANIFEST_PATH
static var sidecar_root_override: String = ""
static var sidecar_pak_override: String = ""

const SPRITE_PAK_MAGIC: String = "AESPK001"
const SPRITE_PAK_HEADER_BYTES: int = 16
const SPRITE_PAK_PATH_BYTES: int = 36
const SPRITE_PAK_RECORD_BYTES: int = 48

static var _sidecar_checked: bool = false
static var _resolved_sidecar_sprites_root: String = ""
static var _pak_checked: bool = false
static var _pak_path: String = ""
static var _pak_file: FileAccess = null
static var _pak_entry_count: int = 0
static var _pak_index_bytes: PackedByteArray = PackedByteArray()
static var _is_loaded: bool = false
static var _manifest_loaded: bool = false
static var _species_by_id: Dictionary = {}      # species_id -> normalized species dict
static var _species_by_dex_id: Dictionary = {}  # int dex_id -> species_id
static var _fusion_manifest: Dictionary = {}    # "<head>.<body>" -> { "badass": [...], "reference": [...], "alts": [...] }
static var _triple_manifest: Dictionary = {}    # "<id1>.<id2>.<id3>" -> { "primary": [...], "alts": [...], "species": [...] }
static var _triple_sorted_index: Dictionary = {} # sorted sig (slug or dex) -> canonical triple key
static var _manifest_artists: Dictionary = {}   # texture_path -> artist credit string
static var _lru_cache: Dictionary = {}          # cache_key -> Texture2D
static var _lru_order: Array[String] = []       # oldest at index 0, MRU at back
static var _cache_hits: int = 0
static var _cache_misses: int = 0
static var _cache_evictions: int = 0


static func set_max_cached_textures(limit: int) -> void:
	max_cached_textures = maxi(1, limit)
	_enforce_lru_limit()


static func clear_cache() -> void:
	_lru_cache.clear()
	_lru_order.clear()
	_cache_hits = 0
	_cache_misses = 0
	_cache_evictions = 0


static func reset_loader() -> void:
	_is_loaded = false
	_manifest_loaded = false
	_sidecar_checked = false
	_resolved_sidecar_sprites_root = ""
	sidecar_root_override = ""
	sidecar_pak_override = ""
	_close_pak()
	_species_by_id.clear()
	_species_by_dex_id.clear()
	_fusion_manifest.clear()
	_triple_manifest.clear()
	_triple_sorted_index.clear()
	_manifest_artists.clear()
	base_sprites_dir = DEFAULT_BASE_SPRITES_DIR
	fusion_sprites_dir = DEFAULT_FUSION_SPRITES_DIR
	triple_sprites_dir = DEFAULT_TRIPLE_SPRITES_DIR
	fusion_manifest_path = DEFAULT_FUSION_MANIFEST_PATH
	clear_cache()


static func set_sidecar_root_override(dir_path: String) -> void:
	sidecar_root_override = dir_path.strip_edges()
	_sidecar_checked = false
	_resolved_sidecar_sprites_root = ""


static func set_sidecar_pak_override(pak_path: String) -> void:
	sidecar_pak_override = pak_path.strip_edges()
	_close_pak()


static func _close_pak() -> void:
	if _pak_file != null:
		_pak_file.close()
		_pak_file = null
	_pak_checked = false
	_pak_path = ""
	_pak_entry_count = 0
	_pak_index_bytes = PackedByteArray()


static func _ensure_pak_loaded() -> bool:
	if _pak_checked:
		return _pak_file != null and _pak_entry_count > 0
	_pak_checked = true
	_pak_path = ""
	_pak_entry_count = 0
	_pak_index_bytes = PackedByteArray()

	var candidates: Array[String] = []
	if not sidecar_pak_override.is_empty():
		candidates.append(sidecar_pak_override)
	else:
		var exe_dir := OS.get_executable_path().get_base_dir()
		if not exe_dir.is_empty():
			candidates.append(exe_dir.path_join("ported_dex_sprites.pak"))
			candidates.append(exe_dir.path_join("ported_dex/ported_dex_sprites.pak"))
			candidates.append(exe_dir.path_join("assets/ported_dex/ported_dex_sprites.pak"))

	var chosen := ""
	for cand in candidates:
		if not cand.is_empty() and FileAccess.file_exists(cand):
			chosen = cand
			break
	if chosen.is_empty():
		return false

	var f := FileAccess.open(chosen, FileAccess.READ)
	if f == null:
		return false
	if f.get_length() < SPRITE_PAK_HEADER_BYTES:
		f.close()
		return false
	var magic := f.get_buffer(8).get_string_from_ascii()
	if magic != SPRITE_PAK_MAGIC:
		f.close()
		return false
	var count := int(f.get_32())
	var path_bytes := int(f.get_32())
	if count <= 0 or path_bytes != SPRITE_PAK_PATH_BYTES:
		f.close()
		return false
	var idx_len := count * SPRITE_PAK_RECORD_BYTES
	if f.get_length() < SPRITE_PAK_HEADER_BYTES + idx_len:
		f.close()
		return false
	var idx_buf := f.get_buffer(idx_len)
	if idx_buf.size() != idx_len:
		f.close()
		return false

	_pak_file = f
	_pak_path = chosen
	_pak_entry_count = count
	_pak_index_bytes = idx_buf
	return true


static func _pak_read_path_at(index: int) -> String:
	var base_off := index * SPRITE_PAK_RECORD_BYTES
	var end_off := base_off
	var limit := base_off + SPRITE_PAK_PATH_BYTES
	while end_off < limit and _pak_index_bytes[end_off] != 0:
		end_off += 1
	if end_off == base_off:
		return ""
	return _pak_index_bytes.slice(base_off, end_off).get_string_from_ascii()


static func _pak_find_entry(rel_sub: String) -> PackedInt64Array:
	if not _ensure_pak_loaded():
		return PackedInt64Array()
	var key := rel_sub.strip_edges().replace("\\", "/").to_lower()
	if key.is_empty() or key.length() > SPRITE_PAK_PATH_BYTES:
		return PackedInt64Array()
	var lo := 0
	var hi := _pak_entry_count - 1
	while lo <= hi:
		var mid := (lo + hi) >> 1
		var mid_key := _pak_read_path_at(mid)
		if mid_key == key:
			var rec_off := mid * SPRITE_PAK_RECORD_BYTES
			var data_offset := _pak_index_bytes.decode_u64(rec_off + SPRITE_PAK_PATH_BYTES)
			var data_len := _pak_index_bytes.decode_u32(rec_off + SPRITE_PAK_PATH_BYTES + 8)
			return PackedInt64Array([data_offset, data_len])
		elif mid_key < key:
			lo = mid + 1
		else:
			hi = mid - 1
	return PackedInt64Array()


static func _pak_has_path(path: String) -> bool:
	var rel_sub := _extract_sprites_rel_subpath(path)
	if rel_sub.is_empty():
		return false
	return not _pak_find_entry(rel_sub).is_empty()


static func _pak_read_bytes(path: String) -> PackedByteArray:
	var rel_sub := _extract_sprites_rel_subpath(path)
	if rel_sub.is_empty():
		return PackedByteArray()
	var meta := _pak_find_entry(rel_sub)
	if meta.size() < 2 or _pak_file == null:
		return PackedByteArray()
	var data_offset: int = meta[0]
	var data_len: int = meta[1]
	if data_len <= 0:
		return PackedByteArray()
	_pak_file.seek(data_offset)
	return _pak_file.get_buffer(data_len)


static func _pak_list_prefix(prefix_rel: String) -> Array[String]:
	var results: Array[String] = []
	if not _ensure_pak_loaded():
		return results
	var pref := prefix_rel.strip_edges().replace("\\", "/").to_lower()
	if pref.is_empty():
		return results
	# Binary search lower bound for prefix
	var lo := 0
	var hi := _pak_entry_count
	while lo < hi:
		var mid := (lo + hi) >> 1
		if _pak_read_path_at(mid) < pref:
			lo = mid + 1
		else:
			hi = mid
	var idx := lo
	while idx < _pak_entry_count:
		var k := _pak_read_path_at(idx)
		if not k.begins_with(pref):
			break
		results.append(k)
		idx += 1
	return results


static func get_pak_entry_count() -> int:
	return _pak_entry_count if _ensure_pak_loaded() else 0


static func _normalize_dir_trailing(path: String) -> String:
	var clean := path.strip_edges().replace("\\", "/")
	if clean.is_empty():
		return ""
	return clean if clean.ends_with("/") else clean + "/"


static func get_sidecar_sprites_root() -> String:
	if not sidecar_root_override.is_empty():
		var ov := _normalize_dir_trailing(sidecar_root_override)
		if DirAccess.dir_exists_absolute(ov):
			return ov
	if _sidecar_checked:
		return _resolved_sidecar_sprites_root
	_sidecar_checked = true
	_resolved_sidecar_sprites_root = ""

	var exe_dir := OS.get_executable_path().get_base_dir()
	if not exe_dir.is_empty():
		var candidates: Array[String] = [
			exe_dir.path_join("ported_dex/sprites"),
			exe_dir.path_join("assets/ported_dex/sprites"),
		]
		for cand in candidates:
			if DirAccess.dir_exists_absolute(cand):
				_resolved_sidecar_sprites_root = _normalize_dir_trailing(cand)
				break
	return _resolved_sidecar_sprites_root


static func is_using_sidecar_sprites() -> bool:
	return (not get_sidecar_sprites_root().is_empty()) or _ensure_pak_loaded()


static func _extract_sprites_rel_subpath(path: String) -> String:
	var clean := path.strip_edges().replace("\\", "/")
	var markers: Array[String] = [
		"res://assets/ported_dex/sprites/",
		"assets/ported_dex/sprites/",
		"ported_dex/sprites/",
	]
	for marker in markers:
		if clean.begins_with(marker):
			return clean.trim_prefix(marker)
	return ""


static func resolve_external_sprite_path(path: String) -> String:
	var clean := path.strip_edges().replace("\\", "/")
	if clean.is_empty():
		return ""

	# 1. Check standalone sidecar sprites directory next to AmberEpoch.exe first
	var rel_sub := _extract_sprites_rel_subpath(clean)
	if not rel_sub.is_empty():
		var sidecar_root := get_sidecar_sprites_root()
		if not sidecar_root.is_empty():
			var sidecar_abs := sidecar_root.path_join(rel_sub)
			if FileAccess.file_exists(sidecar_abs):
				return sidecar_abs

	# 2. Direct filesystem / editor res:// or user:// fallback
	if clean.begins_with("res://") or clean.begins_with("user://"):
		var globalized := ProjectSettings.globalize_path(clean)
		if not globalized.is_empty() and FileAccess.file_exists(globalized):
			return globalized
		if FileAccess.file_exists(clean):
			return clean
		return ""

	if FileAccess.file_exists(clean):
		return clean
	return ""


static func resolve_external_dir_path(dir_path: String) -> String:
	var clean := _normalize_dir_trailing(dir_path)
	if clean.is_empty():
		return ""

	var rel_sub := _extract_sprites_rel_subpath(clean)
	if not rel_sub.is_empty():
		var sidecar_root := get_sidecar_sprites_root()
		if not sidecar_root.is_empty():
			var sidecar_dir := sidecar_root.path_join(rel_sub)
			if DirAccess.dir_exists_absolute(sidecar_dir):
				return _normalize_dir_trailing(sidecar_dir)

	if clean.begins_with("res://") or clean.begins_with("user://"):
		var globalized := ProjectSettings.globalize_path(clean)
		if DirAccess.dir_exists_absolute(globalized):
			return _normalize_dir_trailing(globalized)
		return clean
	return clean


static func load_fusion_manifest(json_path: String = "") -> int:
	var target_path := json_path if not json_path.strip_edges().is_empty() else fusion_manifest_path
	_fusion_manifest.clear()
	_triple_manifest.clear()
	_triple_sorted_index.clear()
	_manifest_artists.clear()
	_manifest_loaded = true
	if not FileAccess.file_exists(target_path):
		return 0

	var raw_text: String = FileAccess.get_file_as_string(target_path)
	if raw_text.strip_edges().is_empty():
		return 0

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return 0

	var root_dict := parsed as Dictionary
	var pairs_dict: Dictionary = root_dict.get("pairs", root_dict) as Dictionary if root_dict.get("pairs") is Dictionary else root_dict
	var loaded_pairs: int = 0
	for raw_key in pairs_dict.keys():
		var pair_key := str(raw_key).strip_edges().to_lower()
		if pair_key in ["schema_version", "generated_by", "summary", "sprite_size", "triple_fusions"]:
			continue
		var entry_val: Variant = pairs_dict[raw_key]
		if not (entry_val is Dictionary):
			continue
		var ed := entry_val as Dictionary
		var default_artist := str(ed.get("artist", "")).strip_edges()
		var credits_map: Dictionary = ed.get("credits", {}) as Dictionary if ed.get("credits") is Dictionary else {}

		var badass_list := _parse_manifest_slot(ed.get("badass", []), default_artist, credits_map)
		var ref_list := _parse_manifest_slot(ed.get("reference", []), default_artist, credits_map)
		var alts_list := _parse_manifest_slot(ed.get("alts", []), default_artist, credits_map)

		if not badass_list.is_empty() or not ref_list.is_empty() or not alts_list.is_empty():
			_fusion_manifest[pair_key] = {
				"badass": badass_list,
				"reference": ref_list,
				"alts": alts_list,
			}
			loaded_pairs += 1

	var triples_raw: Variant = root_dict.get("triple_fusions", {})
	if triples_raw is Dictionary:
		for raw_tk in (triples_raw as Dictionary).keys():
			var t_key := str(raw_tk).strip_edges().to_lower()
			var t_val: Variant = (triples_raw as Dictionary)[raw_tk]
			if not (t_val is Dictionary):
				continue
			var td := t_val as Dictionary
			var default_artist := str(td.get("artist", "")).strip_edges()
			var credits_map: Dictionary = td.get("credits", {}) as Dictionary if td.get("credits") is Dictionary else {}
			var primary_list := _parse_manifest_slot(td.get("primary", td.get("badass", [])), default_artist, credits_map)
			var alts_list := _parse_manifest_slot(td.get("alts", []), default_artist, credits_map)
			if primary_list.is_empty() and alts_list.is_empty():
				continue
			var sp_arr: Array[String] = []
			var raw_sp: Variant = td.get("species", [])
			if raw_sp is Array:
				for rs in (raw_sp as Array):
					var s := str(rs).strip_edges().to_lower()
					if not s.is_empty():
						sp_arr.append(s)
			_triple_manifest[t_key] = {
				"primary": primary_list,
				"alts": alts_list,
				"species": sp_arr,
			}
			var key_parts := t_key.split(".")
			if key_parts.size() == 3:
				var p_arr: Array[String] = [key_parts[0], key_parts[1], key_parts[2]]
				p_arr.sort()
				_triple_sorted_index["|".join(PackedStringArray(p_arr))] = t_key
			if sp_arr.size() == 3:
				var s_arr: Array[String] = sp_arr.duplicate()
				s_arr.sort()
				_triple_sorted_index["|".join(PackedStringArray(s_arr))] = t_key
	return loaded_pairs


static func _parse_manifest_slot(raw_arr: Variant, default_artist: String, credits_map: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not (raw_arr is Array):
		return out
	for item in (raw_arr as Array):
		var path_s := ""
		var artist_s := default_artist
		if item is Dictionary:
			var d := item as Dictionary
			path_s = str(d.get("path", d.get("texture_path", ""))).strip_edges()
			var item_artist := str(d.get("artist", d.get("credit", ""))).strip_edges()
			if not item_artist.is_empty():
				artist_s = item_artist
		else:
			path_s = str(item).strip_edges()
		if path_s.is_empty():
			continue
		if credits_map.has(path_s):
			var mapped_artist := str(credits_map[path_s]).strip_edges()
			if not mapped_artist.is_empty():
				artist_s = mapped_artist
		if not artist_s.is_empty():
			_manifest_artists[path_s] = artist_s
		if not out.has(path_s):
			out.append(path_s)
	return out


static func get_manifest_sprite_artist(texture_path: String) -> String:
	ensure_manifest_loaded()
	return str(_manifest_artists.get(texture_path.strip_edges(), ""))


static func ensure_manifest_loaded() -> void:
	if not _manifest_loaded:
		load_fusion_manifest(fusion_manifest_path)


static func get_manifest_pair_count() -> int:
	ensure_manifest_loaded()
	return _fusion_manifest.size()


static func get_manifest_triple_count() -> int:
	ensure_manifest_loaded()
	return _triple_manifest.size()


static func get_manifest_triple_variants(species_refs: Array) -> Dictionary:
	ensure_loaded()
	ensure_manifest_loaded()
	if species_refs.size() != 3:
		return { "primary": [], "alts": [] }

	var slugs: Array[String] = []
	var dex_strs: Array[String] = []
	for raw_ref in species_refs:
		var sl := _normalize_species_slug(raw_ref)
		if not sl.is_empty():
			slugs.append(sl)
		var did := get_dex_id_for_species(raw_ref)
		if did > 0:
			dex_strs.append(str(did))

	var matched_keys: PackedStringArray = PackedStringArray()
	if dex_strs.size() == 3:
		var exact_dex := ".".join(PackedStringArray(dex_strs))
		if _triple_manifest.has(exact_dex):
			matched_keys.append(exact_dex)
		var sorted_dex: Array[String] = dex_strs.duplicate()
		sorted_dex.sort()
		var sig_d := "|".join(PackedStringArray(sorted_dex))
		if _triple_sorted_index.has(sig_d):
			var mk := str(_triple_sorted_index[sig_d])
			if not matched_keys.has(mk):
				matched_keys.append(mk)

	if slugs.size() == 3:
		var exact_slug := ".".join(PackedStringArray(slugs))
		if _triple_manifest.has(exact_slug) and not matched_keys.has(exact_slug):
			matched_keys.append(exact_slug)
		var sorted_slugs: Array[String] = slugs.duplicate()
		sorted_slugs.sort()
		var sig_s := "|".join(PackedStringArray(sorted_slugs))
		if _triple_sorted_index.has(sig_s):
			var mk2 := str(_triple_sorted_index[sig_s])
			if not matched_keys.has(mk2):
				matched_keys.append(mk2)

	var pri_out: Array[String] = []
	var alt_out: Array[String] = []
	for k in matched_keys:
		if not _triple_manifest.has(k):
			continue
		var entry: Dictionary = _triple_manifest[k] as Dictionary
		for p in (entry.get("primary", []) as Array):
			var ps := str(p)
			if not pri_out.has(ps):
				pri_out.append(ps)
		for p in (entry.get("alts", []) as Array):
			var ps := str(p)
			if not alt_out.has(ps) and not pri_out.has(ps):
				alt_out.append(ps)

	# Direct disk convention fallback if manifest hasn't indexed a newly dropped triple PNG
	if pri_out.is_empty():
		var stems: PackedStringArray = PackedStringArray()
		if dex_strs.size() == 3:
			stems.append(".".join(PackedStringArray(dex_strs)))
		if slugs.size() == 3:
			stems.append(".".join(PackedStringArray(slugs)))
		for stem in stems:
			var cand := "%s%s.png" % [triple_sprites_dir, stem]
			if _path_exists_on_disk(cand) and not pri_out.has(cand):
				pri_out.append(cand)

	return {
		"primary": pri_out,
		"alts": alt_out,
	}


static func resolve_triple_sprite_paths(species_refs: Array) -> Array[String]:
	var entry := get_manifest_triple_variants(species_refs)
	var out: Array[String] = []
	for raw_p in (entry.get("primary", []) as Array):
		var p := str(raw_p).strip_edges()
		if not p.is_empty() and _path_exists_on_disk(p) and not out.has(p):
			out.append(p)
	for raw_a in (entry.get("alts", []) as Array):
		var p := str(raw_a).strip_edges()
		if not p.is_empty() and _path_exists_on_disk(p) and not out.has(p):
			out.append(p)
	return out


static func resolve_triple_sprite_path(species_refs: Array, variant_index: int = 0) -> String:
	var paths := resolve_triple_sprite_paths(species_refs)
	if paths.is_empty():
		return ""
	return paths[clampi(variant_index, 0, paths.size() - 1)]


static func get_manifest_variants(head_ref: Variant, body_ref: Variant) -> Dictionary:
	ensure_loaded()
	ensure_manifest_loaded()
	var h_slug := _normalize_species_slug(head_ref)
	var b_slug := _normalize_species_slug(body_ref)
	var h_dex := get_dex_id_for_species(head_ref)
	var b_dex := get_dex_id_for_species(body_ref)

	var keys: PackedStringArray = PackedStringArray()
	if not h_slug.is_empty() and not b_slug.is_empty():
		keys.append("%s.%s" % [h_slug, b_slug])
	if h_dex > 0 and b_dex > 0:
		keys.append("%d.%d" % [h_dex, b_dex])
	if not h_slug.is_empty() and b_dex > 0:
		keys.append("%s.%d" % [h_slug, b_dex])
	if h_dex > 0 and not b_slug.is_empty():
		keys.append("%d.%s" % [h_dex, b_slug])

	var badass_out: Array[String] = []
	var ref_out: Array[String] = []
	var alts_out: Array[String] = []
	for k in keys:
		if not _fusion_manifest.has(k):
			continue
		var entry: Dictionary = _fusion_manifest[k] as Dictionary
		for p in (entry.get("badass", []) as Array):
			var ps := str(p)
			if not badass_out.has(ps):
				badass_out.append(ps)
		for p in (entry.get("reference", []) as Array):
			var ps := str(p)
			if not ref_out.has(ps):
				ref_out.append(ps)
		for p in (entry.get("alts", []) as Array):
			var ps := str(p)
			if not alts_out.has(ps):
				alts_out.append(ps)

	return {
		"badass": badass_out,
		"reference": ref_out,
		"alts": alts_out,
	}


static func resolve_unfused_alt_sprites(species_ref: Variant) -> Array[Dictionary]:
	ensure_loaded()
	var slug := _normalize_species_slug(species_ref)
	var dex_id := get_dex_id_for_species(species_ref)
	var out: Array[Dictionary] = []
	var prefixes: PackedStringArray = PackedStringArray()
	if not slug.is_empty():
		prefixes.append(slug + "_")
	if dex_id > 0:
		prefixes.append("%d_" % dex_id)
	if prefixes.is_empty():
		return out

	var abs_dir := resolve_external_dir_path(base_sprites_dir)
	var dir := DirAccess.open(abs_dir)
	var matched_files: Array[String] = []
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir() and fname.to_lower().ends_with(".png"):
				var lower_f := fname.to_lower()
				for pref in prefixes:
					if lower_f.begins_with(pref):
						matched_files.append(fname)
						break
			fname = dir.get_next()
		dir.list_dir_end()
	if _ensure_pak_loaded():
		for pref in prefixes:
			for pak_rel in _pak_list_prefix("base/" + pref):
				var pak_fn := pak_rel.get_file()
				if pak_fn.to_lower().ends_with(".png") and not matched_files.has(pak_fn):
					matched_files.append(pak_fn)
	if matched_files.is_empty():
		return out
	matched_files.sort()

	var seen_keys: Dictionary = {}
	for i in range(matched_files.size()):
		var fn := matched_files[i]
		var stem := fn.get_basename().to_lower()
		var suffix := stem
		for pref in prefixes:
			if stem.begins_with(pref):
				suffix = stem.trim_prefix(pref)
				break
		var key := "alt:%s" % suffix
		if seen_keys.has(key):
			continue
		seen_keys[key] = true
		var full_path := base_sprites_dir + fn
		out.append({
			"key": key,
			"label": "ALT #%d (%s)" % [i + 1, suffix.replace("_", " ").to_upper()],
			"category": "ALT",
			"texture_path": full_path,
			"artist": get_manifest_sprite_artist(full_path),
		})
	return out


const SPECIES_ALIAS_CANONICAL_MAP: Dictionary = {
	"galarian_articuno": "articuno_galar",
	"galarian_zapdos": "zapdos_galar",
	"galarian_moltres": "moltres_galar",
	"meloetta_a": "meloetta",
	"u_necrozma": "necrozma_ultra",
	"apex_shadow_ho_oh": "shadow_ho_oh",
}

static func _normalize_species_slug(species_ref: Variant) -> String:
	var raw := str(species_ref).strip_edges().to_lower()
	if raw.is_valid_int():
		var mapped := get_species_id_for_dex(int(raw))
		if not mapped.is_empty():
			raw = mapped
	if SPECIES_ALIAS_CANONICAL_MAP.has(raw):
		return str(SPECIES_ALIAS_CANONICAL_MAP[raw])
	return raw


static func get_lru_stats() -> Dictionary:
	return {
		"size": _lru_cache.size(),
		"max_size": max_cached_textures,
		"hits": _cache_hits,
		"misses": _cache_misses,
		"evictions": _cache_evictions,
		"keys": _lru_order.duplicate(),
	}


static func load_species_db(json_path: String = DEFAULT_SPECIES_DB_PATH, merge_into_game_state: bool = true) -> int:
	var loaded_count: int = 0
	if not FileAccess.file_exists(json_path):
		_is_loaded = true
		return 0

	var raw_text: String = FileAccess.get_file_as_string(json_path)
	if raw_text.strip_edges().is_empty():
		_is_loaded = true
		return 0

	var parsed: Variant = JSON.parse_string(raw_text)
	var raw_list: Array = []
	if parsed is Array:
		raw_list = parsed as Array
	elif parsed is Dictionary:
		var d := parsed as Dictionary
		if d.has("species") and d["species"] is Array:
			raw_list = d["species"] as Array
		else:
			for k in d.keys():
				if d[k] is Dictionary:
					var copy := (d[k] as Dictionary).duplicate(true)
					if not copy.has("species_id"):
						copy["species_id"] = str(k)
					raw_list.append(copy)

	for item in raw_list:
		if not (item is Dictionary):
			continue
		var norm := _normalize_species_entry(item as Dictionary)
		if norm.is_empty():
			continue
		var sp_id: String = str(norm["species_id"])
		if SPECIES_ALIAS_CANONICAL_MAP.has(sp_id):
			sp_id = str(SPECIES_ALIAS_CANONICAL_MAP[sp_id])
			norm["species_id"] = sp_id
		if sp_id == "necrozma_ultra" or sp_id == "meloetta_p":
			# Alternate/battle-only form handled by LegendaryFormManager; avoid duplicate base species entry
			continue
		var dex_id: int = int(norm["dex_id"])
		_species_by_id[sp_id] = norm
		if dex_id > 0 and not _species_by_dex_id.has(dex_id):
			_species_by_dex_id[dex_id] = sp_id
		loaded_count += 1

	# Merge any newly synced official species from res://data/imported_official_species.json
	# without overriding species already defined in ported_dex/species_db.json.
	const IMPORTED_OFFICIAL_PATH := "res://data/imported_official_species.json"
	if FileAccess.file_exists(IMPORTED_OFFICIAL_PATH):
		var imp_raw := FileAccess.get_file_as_string(IMPORTED_OFFICIAL_PATH)
		if not imp_raw.strip_edges().is_empty():
			var imp_parsed: Variant = JSON.parse_string(imp_raw)
			var imp_map: Dictionary = {}
			if imp_parsed is Dictionary:
				var imp_d := imp_parsed as Dictionary
				if imp_d.get("species") is Dictionary:
					imp_map = imp_d["species"] as Dictionary
				else:
					imp_map = imp_d
			for imp_k in imp_map.keys():
				var imp_v: Variant = imp_map[imp_k]
				if not (imp_v is Dictionary):
					continue
				var imp_copy := (imp_v as Dictionary).duplicate(true)
				if not imp_copy.has("species_id"):
					imp_copy["species_id"] = str(imp_k)
				var norm_imp := _normalize_species_entry(imp_copy)
				if norm_imp.is_empty():
					continue
				var sp_id_imp: String = str(norm_imp["species_id"])
				if _species_by_id.has(sp_id_imp):
					# The regional learnset wins. Carry over missing measurements from the import.
					for metric in ["height_dm", "weight_hg"]:
						if int(_species_by_id[sp_id_imp].get(metric, 0)) <= 0:
							_species_by_id[sp_id_imp][metric] = int(norm_imp[metric])
					continue
				# Sanitize raw PokeAPI moves & abilities against active MoveDatabase / AbilityManager
				# so BootValidator stays at 0 errors across all imported official species.
				var clean_ls: Array[Dictionary] = []
				for ls_e in (norm_imp.get("learnset", []) as Array):
					if ls_e is Dictionary:
						var mid_c := str((ls_e as Dictionary).get("move_id", "")).strip_edges().to_lower()
						if not mid_c.is_empty() and MoveDatabase.get_move(mid_c) != null:
							clean_ls.append(ls_e as Dictionary)
				if clean_ls.is_empty():
					clean_ls.append({ "level": 1, "move_id": "tackle" })
				norm_imp["learnset"] = clean_ls
				var clean_abs: Array[String] = []
				for raw_ab in (norm_imp.get("abilities", []) as Array):
					var ab_c := str(raw_ab).strip_edges().to_lower()
					if not ab_c.is_empty() and not AbilityManager.get_ability_data(ab_c).is_empty():
						clean_abs.append(ab_c)
				norm_imp["abilities"] = clean_abs
				var ha_c := str(norm_imp.get("hidden_ability", "")).strip_edges().to_lower()
				if not ha_c.is_empty() and AbilityManager.get_ability_data(ha_c).is_empty():
					norm_imp["hidden_ability"] = ""
				_species_by_id[sp_id_imp] = norm_imp
				var dex_imp: int = int(norm_imp["dex_id"])
				if dex_imp > 0 and not _species_by_dex_id.has(dex_imp):
					_species_by_dex_id[dex_imp] = sp_id_imp
				loaded_count += 1

	_is_loaded = true
	var gs := _get_game_state()
	if merge_into_game_state and gs != null and gs.has_method("merge_ported_species_registry"):
		gs.call("merge_ported_species_registry", _species_by_id)
	return loaded_count


static func _get_game_state() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameState")
	return null


static func ensure_loaded() -> void:
	if not _is_loaded:
		load_species_db(DEFAULT_SPECIES_DB_PATH, true)
	if not _manifest_loaded:
		load_fusion_manifest(fusion_manifest_path)


static func get_ported_species(species_id: String) -> Dictionary:
	ensure_loaded()
	var key := species_id.strip_edges().to_lower()
	if _species_by_id.has(key):
		return (_species_by_id[key] as Dictionary).duplicate(true)
	return {}


static func get_all_ported_species() -> Dictionary:
	ensure_loaded()
	return _species_by_id.duplicate(true)


static func get_dex_id_for_species(species_id: Variant) -> int:
	ensure_loaded()
	if species_id is int:
		return int(species_id)
	var key := str(species_id).strip_edges().to_lower()
	if key.is_valid_int():
		return int(key)
	if _species_by_id.has(key):
		return int((_species_by_id[key] as Dictionary).get("dex_id", 0))
	const DEX_FORM_SUFFIXES: PackedStringArray = [
		"_normal", "_attack", "_defense", "_speed",
		"_incarnate", "_therian", "_ordinary", "_resolute",
		"_single_strike", "_rapid_strike", "_50", "_complete",
		"_aria", "_pirouette", "_sky", "_land", "_unbound",
		"_ice", "_shadow", "_origin", "_crowned",
		"_dawn_wings", "_dusk_mane", "_ultra",
		"_fan", "_frost", "_heat", "_mow", "_wash",
		"_mega_x", "_mega_y", "_mega", "_primal",
		"_galar", "_black", "_white",
	]
	for sfx in DEX_FORM_SUFFIXES:
		if key.ends_with(sfx) and key.length() > sfx.length():
			var base_k := key.substr(0, key.length() - sfx.length())
			if _species_by_id.has(base_k):
				return int((_species_by_id[base_k] as Dictionary).get("dex_id", 0))
	return 0


static func get_species_id_for_dex(dex_id: int) -> String:
	ensure_loaded()
	if _species_by_dex_id.has(dex_id):
		return str(_species_by_dex_id[dex_id])
	return ""


static func resolve_fusion_variant_paths(
	head_ref: Variant,
	body_ref: Variant,
	variant: String = "badass"
) -> Array[String]:
	ensure_loaded()
	ensure_manifest_loaded()
	var clean_var := variant.strip_edges().to_lower()
	if clean_var != "reference":
		clean_var = "badass"

	# 1. O(1) Manifest lookup first (zero filesystem scan when manifest lists the pair)
	var manifest_entry := get_manifest_variants(head_ref, body_ref)
	var manifest_paths: Array = manifest_entry.get(clean_var, []) as Array
	var out: Array[String] = []
	for raw_p in manifest_paths:
		var p := str(raw_p).strip_edges()
		if not p.is_empty() and _path_exists_on_disk(p) and not out.has(p):
			out.append(p)
	if not out.is_empty():
		return out

	# 2. Direct filename convention lookup (handles freshly dropped PNGs before re-running manifest CLI)
	var h_slug := _normalize_species_slug(head_ref)
	var b_slug := _normalize_species_slug(body_ref)
	var h_dex := get_dex_id_for_species(head_ref)
	var b_dex := get_dex_id_for_species(body_ref)

	var stems: PackedStringArray = PackedStringArray()
	if not h_slug.is_empty() and not b_slug.is_empty():
		stems.append("%s.%s" % [h_slug, b_slug])
	if h_dex > 0 and b_dex > 0:
		var dex_stem := "%d.%d" % [h_dex, b_dex]
		if not stems.has(dex_stem):
			stems.append(dex_stem)

	var suffixes: PackedStringArray = PackedStringArray(["_ref", "_ref2", "_ref3", "_ref4"]) if clean_var == "reference" else PackedStringArray(["_badass", "", "_badass2", "_badass3"])
	for stem in stems:
		for suf in suffixes:
			var candidate := "%s%s%s.png" % [fusion_sprites_dir, stem, suf]
			if _path_exists_on_disk(candidate) and not out.has(candidate):
				out.append(candidate)

	if clean_var == "badass" and h_dex > 0 and b_dex > 0:
		for local_cand in [
			"res://assets/sprites/fusions/%d.%d.png" % [h_dex, b_dex],
			"res://assets/sprites/fusions/%d/%d.%d.png" % [h_dex, h_dex, b_dex],
			"res://assets/if2_sprites/CustomBattlers/%d.%d.png" % [h_dex, b_dex],
		]:
			if _path_exists_on_disk(local_cand) and not out.has(local_cand):
				out.append(local_cand)

	return out


static func resolve_fusion_sprite_path(
	head_ref: Variant,
	body_ref: Variant,
	alt_suffix: String = "",
	variant: String = "badass",
	variant_index: int = 0
) -> String:
	ensure_loaded()
	ensure_manifest_loaded()
	var h_slug := _normalize_species_slug(head_ref)
	var b_slug := _normalize_species_slug(body_ref)
	var h_dex := get_dex_id_for_species(head_ref)
	var b_dex := get_dex_id_for_species(body_ref)

	if not alt_suffix.is_empty():
		var alt_candidates: PackedStringArray = PackedStringArray()
		if h_dex > 0 and b_dex > 0:
			alt_candidates.append("%s%d.%d%s.png" % [fusion_sprites_dir, h_dex, b_dex, alt_suffix])
		if not h_slug.is_empty() and not b_slug.is_empty():
			alt_candidates.append("%s%s.%s%s.png" % [fusion_sprites_dir, h_slug, b_slug, alt_suffix])
		for path in alt_candidates:
			if _path_exists_on_disk(path):
				return path

	var paths := resolve_fusion_variant_paths(head_ref, body_ref, variant)
	if not paths.is_empty():
		return paths[clampi(variant_index, 0, paths.size() - 1)]
	return ""


static func resolve_base_sprite_path(species_ref: Variant) -> String:
	ensure_loaded()
	var slug := str(species_ref).strip_edges().to_lower()
	var dex_id := get_dex_id_for_species(species_ref)

	var candidates: PackedStringArray = PackedStringArray()
	if not slug.is_empty():
		candidates.append("res://assets/sprites/cutouts/%s.png" % slug)
		candidates.append("res://assets/sprites/battlers/%s.png" % slug)
	if dex_id > 0:
		candidates.append("%s%d.png" % [base_sprites_dir, dex_id])
	if not slug.is_empty():
		candidates.append("%s%s.png" % [base_sprites_dir, slug])
		candidates.append("res://assets/sprites/%s.png" % slug)

	for path in candidates:
		if _path_exists_on_disk(path):
			return path
	return ""


static func get_base_sprite(species_ref: Variant) -> Texture2D:
	var path := resolve_base_sprite_path(species_ref)
	if path.is_empty():
		return null
	return get_texture_cached(path)


static func resolve_back_sprite_info(species_ref: Variant, is_shiny: bool = false, form_id: String = "") -> Dictionary:
	## Resolves a crisp Gen-5 back sprite for Official Pokémon (normal, shiny, Mega, Primal,
	## Ultra Necrozma, Deoxys & Legend forms inside ported_dex_sprites.pak or loose back/ dir)
	## and Amber Epoch Original creatures (res://assets/sprites/battlers/back/[shiny/]<id>.png).
	## Returns { "path": String, "is_dedicated_shiny": bool } or {} if none exists (e.g. 242k Fusions).
	ensure_loaded()
	var slug := _normalize_species_slug(species_ref)
	var clean_form := form_id.strip_edges().to_lower()
	var dex_id := get_dex_id_for_species(species_ref)
	if dex_id <= 0 and not clean_form.is_empty():
		dex_id = get_dex_id_for_species(clean_form)

	var keys: Array[String] = []
	if not clean_form.is_empty():
		keys.append(clean_form)
		if clean_form.length() > 21:
			keys.append(clean_form.substr(0, 21))
	if not slug.is_empty() and not keys.has(slug):
		keys.append(slug)
		if slug.length() > 21:
			keys.append(slug.substr(0, 21))
	if dex_id > 0:
		var ds := str(dex_id)
		if not keys.has(ds):
			keys.append(ds)

	if is_shiny:
		for k in keys:
			for sh_cand in [
				"res://assets/sprites/battlers/back/shiny/%s.png" % k,
				"res://assets/ported_dex/sprites/back_shiny/%s.png" % k,
			]:
				if _path_exists_on_disk(sh_cand):
					return { "path": sh_cand, "is_dedicated_shiny": true }

	for k in keys:
		for n_cand in [
			"res://assets/sprites/battlers/back/%s.png" % k,
			"res://assets/ported_dex/sprites/back/%s.png" % k,
		]:
			if _path_exists_on_disk(n_cand):
				return { "path": n_cand, "is_dedicated_shiny": false }
	return {}


static func get_back_sprite_info(species_ref: Variant, is_shiny: bool = false, form_id: String = "") -> Dictionary:
	var info := resolve_back_sprite_info(species_ref, is_shiny, form_id)
	if info.is_empty():
		return {}
	var tex := get_texture_cached(str(info["path"]))
	if tex == null:
		return {}
	info["texture"] = tex
	return info


static func get_fusion_sprite(head_ref: Variant, body_ref: Variant, alt_suffix: String = "") -> Texture2D:
	var path := resolve_fusion_sprite_path(head_ref, body_ref, alt_suffix)
	if path.is_empty():
		return null
	return get_texture_cached(path)


static func get_texture_cached(path: String) -> Texture2D:
	var clean_path := path.strip_edges()
	if clean_path.is_empty():
		return null

	if _lru_cache.has(clean_path):
		_cache_hits += 1
		_touch_lru(clean_path)
		return _lru_cache[clean_path] as Texture2D

	_cache_misses += 1
	var tex := _load_texture_from_path(clean_path)
	if tex == null:
		return null

	_put_lru(clean_path, tex)
	return tex


static func _touch_lru(key: String) -> void:
	var idx := _lru_order.find(key)
	if idx >= 0:
		_lru_order.remove_at(idx)
	_lru_order.append(key)


static func _put_lru(key: String, tex: Texture2D) -> void:
	_lru_cache[key] = tex
	_touch_lru(key)
	_enforce_lru_limit()


static func _enforce_lru_limit() -> void:
	while _lru_cache.size() > max_cached_textures and not _lru_order.is_empty():
		var oldest_key: String = _lru_order.pop_front()
		if _lru_cache.has(oldest_key):
			_lru_cache.erase(oldest_key)
			_cache_evictions += 1


static func _path_exists_on_disk(path: String) -> bool:
	if ResourceLoader.exists(path):
		return true
	if not resolve_external_sprite_path(path).is_empty():
		return true
	if _pak_has_path(path):
		return true
	if FileAccess.file_exists(path):
		return true
	return false


static func _load_texture_from_path(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D

	var external_path := resolve_external_sprite_path(path)
	if not external_path.is_empty() and not external_path.begins_with("res://") and not external_path.begins_with("user://"):
		var img: Image = Image.load_from_file(external_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)

	var pak_bytes := _pak_read_bytes(path)
	if not pak_bytes.is_empty():
		var pak_img := Image.new()
		if pak_img.load_png_from_buffer(pak_bytes) == OK and not pak_img.is_empty():
			return ImageTexture.create_from_image(pak_img)

	var fallback_res := external_path if not external_path.is_empty() else path
	if FileAccess.file_exists(fallback_res):
		var raw_bytes := FileAccess.get_file_as_bytes(fallback_res)
		if not raw_bytes.is_empty():
			var buf_img := Image.new()
			if buf_img.load_png_from_buffer(raw_bytes) == OK and not buf_img.is_empty():
				return ImageTexture.create_from_image(buf_img)
	return null


# Notes for species imported without a regional journal entry.
const FIELD_NOTES := {
	"heatran": "The survey crew at Stark Mountain found a trail of cooling footprints on the ceiling. Heatran had walked right over their heads.",
	"eternatus": "Before the storm, every meter in the plant turned backward. Basil found the same pulse carved into the walls of the Bone Cathedral.",
	"accelgor": "Mist keeps its skin from drying out. On foggy mornings the ferry crew can only spot the wake it leaves in the reeds.",
	"bouffalant": "Its thick coat cushions a charge. Herders hang old bells on the fence so they hear the herd coming over the rise.",
	"druddigon": "It warms its wings on a sunlit ledge before slipping into the mine. Miners leave the best ledge clear.",
	"escavalier": "Look for two parallel furrows in the mud. It lowers both lances when it races along the riverbank.",
	"floatzel": "It inflates the collar around its shoulders to ferry tired swimmers back to shore. Pip keeps a dry towel for it.",
	"foongus": "Its cap fools even seasoned collectors. A real Pokeball never scoots a few inches away when you reach for it.",
	"hippopotas": "It buries itself in warm sand, leaving only its eyes above the surface. Surveyors count the blinking pebbles.",
	"kricketot": "At dusk it taps its antennae together. Children in Fernhollow learn to play the rhythm on two spoons.",
	"mothim": "It follows the scent of honey for miles. Jam Maker Kit puts a saucer outside before opening the kitchen windows.",
	"mr_mime": "Rain reveals the edges of its invisible walls. On dry days the bicycle couriers rely on chalk marks.",
	"nidoran_f": "She clips a neat circle of grass around her nest. The short blades give her a clear view of approaching feet.",
	"nidoran_m": "One ear follows the rustle of grass while the other tracks its partner. Both snap forward before it charges.",
	"rotom_fan": "The workshop fan learned to whistle the ferry tune after a Rotom moved in. It still misses the last note.",
	"rotom_frost": "It took over a lab freezer and sorted every fossil by temperature. The lunch boxes are still frozen shut.",
	"rotom_heat": "Its oven door rattles when it gets excited. The bakery now asks it to warm the pans before the dough goes in.",
	"rotom_mow": "The keeper came back to find a perfect spiral cut into the lawn. It matched the ammonite on his cap.",
	"rotom_wash": "It mimics the churning tide in a washing machine. The spin cycle gets faster when the moon is full.",
	"vanilluxe": "When both heads agree on a direction, a sudden squall follows. Whitecap skiers watch for the moment they turn together."
}


static func _field_note(id: String, raw: Dictionary) -> String:
	var existing := str(raw.get("blurb", "")).strip_edges()
	if not existing.is_empty():
		return existing
	if FIELD_NOTES.has(id):
		return FIELD_NOTES[id]
	var habitat := CanonDomainAssembler.get_blueprint(id)
	var note := str(habitat.get("cry_text", "")).strip_edges()
	var first := note.get_slice(" ", 0)
	if first.ends_with("!") or first.ends_with("..."):
		note = note.substr(first.length()).strip_edges()
	return note.trim_suffix("!") + "." if note.ends_with("!") else note


static func _normalize_species_entry(raw: Dictionary) -> Dictionary:
	var sp_id := str(raw.get("species_id", raw.get("id", ""))).strip_edges().to_lower()
	if sp_id.is_empty():
		return {}

	var dex_id: int = int(raw.get("dex_id", raw.get("dex_no", 0)))
	var disp_name := str(raw.get("display_name", raw.get("name", sp_id.capitalize()))).strip_edges()
	var types_arr: Array[String] = []
	var raw_types: Variant = raw.get("types", ["Normal"])
	if raw_types is Array:
		for t in (raw_types as Array):
			var ts := str(t).strip_edges()
			if not ts.is_empty():
				types_arr.append(ts)
	if types_arr.is_empty():
		types_arr.append("Normal")

	var raw_stats: Dictionary = raw.get("base_stats", {}) as Dictionary
	var clean_stats: Dictionary = {
		"hp":     maxi(1, int(raw_stats.get("hp", 70))),
		"atk":    maxi(1, int(raw_stats.get("atk", 70))),
		"def":    maxi(1, int(raw_stats.get("def", 70))),
		"sp_atk": maxi(1, int(raw_stats.get("sp_atk", raw_stats.get("spa", 70)))),
		"sp_def": maxi(1, int(raw_stats.get("sp_def", raw_stats.get("spd_def", 70)))),
		"spd":    maxi(1, int(raw_stats.get("spd", raw_stats.get("spe", 70)))),
	}

	var abilities_arr: Array[String] = []
	var raw_abs: Variant = raw.get("abilities", [])
	if raw_abs is Array:
		for ab in (raw_abs as Array):
			var ab_s := str(ab).strip_edges().to_lower()
			if not ab_s.is_empty():
				abilities_arr.append(ab_s)

	var clean_learnset: Array[Dictionary] = []
	var raw_ls: Variant = raw.get("learnset", [])
	if raw_ls is Array:
		for entry in (raw_ls as Array):
			if entry is Dictionary:
				var ed := entry as Dictionary
				var mid := str(ed.get("move_id", "")).strip_edges().to_lower()
				if not mid.is_empty():
					clean_learnset.append({
						"level": maxi(1, int(ed.get("level", 1))),
						"move_id": mid,
					})
	if clean_learnset.is_empty() and raw.get("moves") is Array:
		var m_lv := 1
		for raw_m in (raw["moves"] as Array):
			var mid_s := ""
			var lv_i := m_lv
			if raw_m is Dictionary:
				mid_s = str((raw_m as Dictionary).get("move_id", (raw_m as Dictionary).get("move", ""))).strip_edges().to_lower()
				lv_i = maxi(1, int((raw_m as Dictionary).get("level", m_lv)))
			else:
				mid_s = str(raw_m).strip_edges().to_lower()
			if not mid_s.is_empty():
				clean_learnset.append({
					"level": lv_i,
					"move_id": mid_s,
				})
				m_lv += 4
	if clean_learnset.is_empty():
		clean_learnset.append({ "level": 1, "move_id": "tackle" })

	var clean_egg: Array[String] = []
	var raw_egg: Variant = raw.get("egg_moves", [])
	if raw_egg is Array:
		for em in (raw_egg as Array):
			var em_s := str(em).strip_edges().to_lower()
			if not em_s.is_empty():
				clean_egg.append(em_s)

	var out_entry: Dictionary = {
		"dex_id": dex_id,
		"species_id": sp_id,
		"display_name": disp_name,
		"types": types_arr,
		"base_stats": clean_stats,
		"abilities": abilities_arr,
		"hidden_ability": str(raw.get("hidden_ability", "")).strip_edges().to_lower(),
		"learnset": clean_learnset,
		"egg_moves": clean_egg,
		"era_tag": str(raw.get("era_tag", "Post-Game")),
		"is_legendary": bool(raw.get("is_legendary", false)),
		"is_mythical": bool(raw.get("is_mythical", false)),
		"blurb": _field_note(sp_id, raw),
		"height_dm": int(raw.get("height_dm", 0)),
		"weight_hg": int(raw.get("weight_hg", 0)),
	}
	if raw.get("evolution") is Dictionary and not (raw["evolution"] as Dictionary).is_empty():
		var ev: Dictionary = raw["evolution"] as Dictionary
		var into_sp := str(ev.get("into", "")).strip_edges().to_lower()
		if not into_sp.is_empty():
			out_entry["evolution"] = {
				"level": maxi(1, int(ev.get("level", 16))),
				"into": into_sp,
				"display_name": str(ev.get("display_name", into_sp.capitalize())),
			}
	return out_entry
