extends RefCounted
## Supplemental art is indexed by the source pack's species IDs. Never
## substitute national numbers (the two catalogs diverge after Johto).
const INDEX := "res://data/tribute_index.json"
const CHUNK := "res://assets/tributes/november_%d.bin"
static var catalog: Dictionary = {}
static var by_key := {}
static var files := {}
static var cache := {}

static func ensure_loaded() -> void:
	if not catalog.is_empty():
		return
	catalog = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	for group in catalog.options:
		for row in catalog.options[group]:
			by_key["pack:" + row[0]] = [group, row]

static func groups(ids: Array) -> Array[String]:
	ensure_loaded()
	var keys: Array[String] = [""]
	if ids.is_empty():
		return []
	for id in ids:
		var n := int(catalog.ids.get(id, 0))
		if n <= 0:
			return []
		var variants := [str(n)]
		if catalog.forms.has(str(n)):
			variants.append(str(int(catalog.forms[str(n)])))
		var next: Array[String] = []
		for prefix in keys:
			for s in variants:
				next.append(prefix + ("." if prefix else "") + s)
		keys = next
	if ids.size() == 3:
		var ordered := keys.duplicate()
		for key in ordered:
			var parts := str(key).split(".")
			for order in [[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]:
				var k := "%s.%s.%s" % [parts[order[0]], parts[order[1]], parts[order[2]]]
				if k not in keys:
					keys.append(k)
	return keys

static func add(options: Array[Dictionary], ids: Array) -> void:
	ensure_loaded()
	for opt in options:
		var path := str(opt.get("texture_path",""))
		if catalog.references.has(path):
			var ref: Array = catalog.references[path]
			opt.category = "REFERENCE"
			opt.label = ref[0]
			opt.artist = ref[1]
		elif catalog.credits.has(path):
			opt.artist = catalog.credits[path]
	for k in groups(ids):
		for row in catalog.options.get(k, []):
			var is_ref := not str(row[2]).is_empty()
			options.append({"key":"pack:" + row[0], "texture_path":"",
				"category":"REFERENCE" if is_ref else "ALT",
				"label":row[2] if is_ref else "Studio · " + row[0].get_slice("-",0),
				"artist":row[1]})

static func pose(id: String) -> Array:
	ensure_loaded()
	return catalog.portraits.get(id, [])

static func fetch(key: String, ids: Array) -> Texture2D:
	ensure_loaded()
	if not by_key.has(key) or by_key[key][0] not in groups(ids):
		return null # Ignore stale sprite choices after evolution or reversal.
	if cache.has(key):
		return cache[key]
	var item: Array = by_key[key][1]
	var block := int(item[3])
	if not files.has(block):
		files[block] = FileAccess.open(CHUNK % block, FileAccess.READ)
	var file: FileAccess = files[block]
	if not file:
		return null
	file.seek(int(item[4]))
	var img := Image.new()
	if img.load_png_from_buffer(file.get_buffer(int(item[5]))) != OK:
		return null
	if img.get_width() != 96:
		img.resize(96,96,Image.INTERPOLATE_NEAREST)
	if cache.size() >= 96:
		cache.erase(cache.keys().front())
	cache[key] = ImageTexture.create_from_image(img)
	return cache[key]
