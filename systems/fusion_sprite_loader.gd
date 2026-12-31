class_name FusionSpriteLoader
extends RefCounted

## Unified Pokémon Infinite Fusion HD-2D Sprite Loader (res://systems/fusion_sprite_loader.gd).
## Supports Infinite Fusion's <head_dex_id>.<body_dex_id>.png naming convention (flat & indexed),
## seamlessly bridges res://assets/sprites/fusions/ with PortedDexLoader's 244k sidecar/editor
## sprite store, normalizes external sprites to zero-halo 96x96 bottom-center grounded HD-2D
## textures on-demand inside a bounded LRU cache, and falls back gracefully to base head/body
## sprites whenever a custom fusion isn't cached yet.

const FUSIONS_CACHE_DIR: String = "res://assets/sprites/fusions/"
const TARGET_SIZE: int = 96
const FOOT_BASELINE_Y: int = 92
const ALPHA_CUTOFF_U8: int = 180
const MAX_NORMALIZED_CACHE: int = 128

static var _norm_lru_cache: Dictionary = {} # key -> Texture2D
static var _norm_lru_order: Array[String] = []
static var _last_source_path: String = ""


static func clear_cache() -> void:
	_norm_lru_cache.clear()
	_norm_lru_order.clear()
	_last_source_path = ""


static func get_last_source_path() -> String:
	return _last_source_path


static func resolve_dex_id(species_ref: Variant) -> int:
	if species_ref is int:
		return maxi(0, int(species_ref))
	var s := str(species_ref).strip_edges().to_lower()
	if s.is_empty():
		return 0
	if s.is_valid_int():
		return maxi(0, int(s))
	var ported_dex := PortedDexLoader.get_dex_id_for_species(s)
	if ported_dex > 0:
		return ported_dex
	# Check GameState.SPECIES_BASE_DATA for any explicit national_dex_id field
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var gs: Node = (ml as SceneTree).root.get_node_or_null("GameState")
		if gs != null and gs.has_method("get_species_data"):
			var sdata: Variant = gs.call("get_species_data", s)
			if sdata is Dictionary:
				var ndex := int((sdata as Dictionary).get("national_dex_id", (sdata as Dictionary).get("dex_id", 0)))
				if ndex > 0:
					return ndex
	return 0


static func resolve_local_cache_path(head_ref: Variant, body_ref: Variant) -> String:
	var h_dex := resolve_dex_id(head_ref)
	var b_dex := resolve_dex_id(body_ref)
	if h_dex <= 0 or b_dex <= 0:
		return ""
	var candidates: PackedStringArray = PackedStringArray([
		"%s%d.%d.png" % [FUSIONS_CACHE_DIR, h_dex, b_dex],
		"%s%d/%d.%d.png" % [FUSIONS_CACHE_DIR, h_dex, h_dex, b_dex],
		"%sindexed/%d/%d.%d.png" % [FUSIONS_CACHE_DIR, h_dex, h_dex, b_dex],
	])
	for cand in candidates:
		if ResourceLoader.exists(cand) or FileAccess.file_exists(cand):
			return cand
	return ""


static func resolve_fusion_path(
	head_ref: Variant,
	body_ref: Variant,
	variant: String = "badass",
	variant_index: int = 0
) -> String:
	# 1. Pre-normalized HD-2D fusion cache in res://assets/sprites/fusions/<head>.<body>.png
	if variant_index == 0 and variant.strip_edges().to_lower() != "reference":
		var local_p := resolve_local_cache_path(head_ref, body_ref)
		if not local_p.is_empty():
			return local_p

	# 2. Full 244k Infinite Fusion store / sidecar via PortedDexLoader
	var ported_p := PortedDexLoader.resolve_fusion_sprite_path(head_ref, body_ref, "", variant, variant_index)
	if not ported_p.is_empty():
		return ported_p

	# 3. Fallback check on local cache even if reference/alt index was requested
	return resolve_local_cache_path(head_ref, body_ref)


static func load_fusion_sprite(
	head_ref: Variant,
	body_ref: Variant,
	variant: String = "badass",
	variant_index: int = 0,
	allow_base_fallback: bool = true
) -> Texture2D:
	if FusionSpriteBuilder.is_jurassic_pair(head_ref, body_ref):
		_last_source_path = ""
		return FusionSpriteBuilder.build_procedural_composite_texture(str(head_ref), str(body_ref), false, variant)
	var path := resolve_fusion_path(head_ref, body_ref, variant, variant_index)
	if not path.is_empty():
		_last_source_path = path
		return _load_normalized_cached(path)

	_last_source_path = ""
	if not allow_base_fallback:
		return null

	# Graceful fallback to base head sprite -> base body sprite (never returns null crash)
	var head_tex := PortedDexLoader.get_base_sprite(head_ref)
	if head_tex != null:
		return _normalize_texture_if_needed("fallback_head:" + str(head_ref), head_tex)
	var body_tex := PortedDexLoader.get_base_sprite(body_ref)
	if body_tex != null:
		return _normalize_texture_if_needed("fallback_body:" + str(body_ref), body_tex)
	return null


static func apply_to_sprite3d(
	sprite: Sprite3D,
	head_ref: Variant,
	body_ref: Variant,
	variant: String = "badass",
	variant_index: int = 0
) -> bool:
	if not is_instance_valid(sprite):
		return false
	var tex := load_fusion_sprite(head_ref, body_ref, variant, variant_index, true)
	if tex == null:
		return false
	sprite.texture = tex
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.alpha_scissor_threshold = 0.50
	sprite.shaded = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return true


static func _load_normalized_cached(path: String) -> Texture2D:
	var key := path.strip_edges()
	if _norm_lru_cache.has(key):
		_touch_lru(key)
		return _norm_lru_cache[key] as Texture2D

	var raw_tex: Texture2D = null
	if ResourceLoader.exists(key):
		raw_tex = ResourceLoader.load(key) as Texture2D
	if raw_tex == null:
		raw_tex = PortedDexLoader.get_texture_cached(key)
	if raw_tex == null:
		return null

	# Sprites already imported into res://assets/sprites/fusions/ are pre-normalized at build time
	if key.begins_with(FUSIONS_CACHE_DIR):
		_put_lru(key, raw_tex)
		return raw_tex

	return _normalize_texture_if_needed(key, raw_tex)


static func _normalize_texture_if_needed(cache_key: String, raw_tex: Texture2D) -> Texture2D:
	if _norm_lru_cache.has(cache_key):
		_touch_lru(cache_key)
		return _norm_lru_cache[cache_key] as Texture2D
	var src_img: Image = raw_tex.get_image()
	if src_img == null or src_img.is_empty():
		return raw_tex
	var norm_img := normalize_fusion_image(src_img)
	var out_tex: Texture2D = ImageTexture.create_from_image(norm_img)
	_put_lru(cache_key, out_tex)
	return out_tex


static func normalize_fusion_image(src_img: Image) -> Image:
	## Zero-halo alpha cleanup (alpha < 180 -> 0, >= 180 -> 255), NEAREST 288->96 downscale,
	## and exact bottom-center foot grounding at y = 92 on a crisp 96x96 RGBA8 canvas.
	var work: Image = src_img.duplicate() as Image
	if work.is_compressed():
		work.decompress()
	if work.get_format() != Image.FORMAT_RGBA8:
		work.convert(Image.FORMAT_RGBA8)

	var w: int = work.get_width()
	var h: int = work.get_height()
	if (w == 288 and h == 288) or (w == 192 and h == 192):
		work.resize(TARGET_SIZE, TARGET_SIZE, Image.INTERPOLATE_NEAREST)
		w = TARGET_SIZE
		h = TARGET_SIZE
	elif w > TARGET_SIZE or h > TARGET_SIZE:
		var sc: float = minf(float(TARGET_SIZE) / float(w), float(TARGET_SIZE) / float(h))
		work.resize(maxi(1, int(round(float(w) * sc))), maxi(1, int(round(float(h) * sc))), Image.INTERPOLATE_NEAREST)
		w = work.get_width()
		h = work.get_height()

	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	var had_halo: bool = false

	for y in range(h):
		for x in range(w):
			var col: Color = work.get_pixel(x, y)
			var a8: int = col.a8
			if a8 < ALPHA_CUTOFF_U8:
				if a8 > 0:
					had_halo = true
					work.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				if a8 < 255:
					had_halo = true
					col.a = 1.0
					work.set_pixel(x, y, col)
				if x < min_x:
					min_x = x
				if x > max_x:
					max_x = x
				if y < min_y:
					min_y = y
				if y > max_y:
					max_y = y

	if max_x < min_x or max_y < min_y:
		return Image.create(TARGET_SIZE, TARGET_SIZE, false, Image.FORMAT_RGBA8)

	var cw: int = max_x - min_x + 1
	var ch: int = max_y - min_y + 1
	# Fast path if already 96x96, zero halo, centered, and feet at baseline 90..94
	if w == TARGET_SIZE and h == TARGET_SIZE and not had_halo and max_y >= 90 and max_y <= 94 and absi(((min_x + max_x) / 2) - 48) <= 3:
		return work

	var cropped: Image = work.get_region(Rect2i(min_x, min_y, cw, ch))
	if cw > 90 or ch > 88:
		var csc: float = minf(90.0 / float(cw), 88.0 / float(ch))
		cw = maxi(1, int(round(float(cw) * csc)))
		ch = maxi(1, int(round(float(ch) * csc)))
		cropped.resize(cw, ch, Image.INTERPOLATE_NEAREST)

	var out: Image = Image.create(TARGET_SIZE, TARGET_SIZE, false, Image.FORMAT_RGBA8)
	var dst_x: int = (TARGET_SIZE - cw) / 2
	var dst_y: int = clampi(FOOT_BASELINE_Y - ch + 1, 2, TARGET_SIZE - ch)
	out.blit_rect(cropped, Rect2i(0, 0, cw, ch), Vector2i(dst_x, dst_y))
	return out


static func _touch_lru(key: String) -> void:
	var idx := _norm_lru_order.find(key)
	if idx >= 0:
		_norm_lru_order.remove_at(idx)
	_norm_lru_order.append(key)


static func _put_lru(key: String, tex: Texture2D) -> void:
	_norm_lru_cache[key] = tex
	_touch_lru(key)
	while _norm_lru_cache.size() > MAX_NORMALIZED_CACHE and not _norm_lru_order.is_empty():
		var oldest: String = _norm_lru_order.pop_front()
		_norm_lru_cache.erase(oldest)
