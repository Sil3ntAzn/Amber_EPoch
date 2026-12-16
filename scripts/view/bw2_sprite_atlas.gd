class_name BW2SpriteAtlas
extends RefCounted

## Shared pixel-art texture helper slicing transparent 64x64 BW2 sprites from
## res://assets/atlases/real_dinos_atlas.png and caching trainer/portrait/building textures.

const DINO_ATLAS_PATH := "res://assets/atlases/real_dinos_atlas.png"
const CELL_SIZE := 64

# Maps species_id -> 64x64 slot index inside real_dinos_atlas.png (512x64 = 8 slots)
# 0: Pyroraptor (Fire), 1: Spinosurge (Water), 2: Triceroot (Grass), 3: Voltraptor (Electric),
# 4: Nautilore (Water/Rock), 5: Ankylosteel/Calderex (Fire/Steel), 6: Aurevoir (Grass/Psychic), 7: Quetzalquaza (Dragon/Flying)
const SPECIES_ATLAS_SLOTS: Dictionary = {
	"kindlony": 0,
	"pyroraptor": 0,
	"finnyx": 1,
	"spinosurge": 1,
	"cycylo": 2,
	"triceroot": 2,
	"voltraptor": 3,
	"tidalyx": 4,
	"nautilore": 4,
	"ambershell": 4,
	"pyrodon": 5,
	"calderex": 5,
	"ankylosteel": 5,
	"verdalo": 6,
	"gondwaroot": 6,
	"aurevoir": 6,
	"quetzalquaza": 7,
}

static var _atlas_tex: Texture2D = null
static var _species_cache: Dictionary = {}


static func get_species_texture(species_id: String) -> Texture2D:
	var key := species_id.strip_edges().to_lower()
	# 1. Check on-demand LRU ported sprite first (never preloads all PNGs at boot)
	var ported_tex: Texture2D = PortedDexLoader.get_base_sprite(key)
	if ported_tex != null:
		return ported_tex

	if _species_cache.has(key):
		return _species_cache[key]

	if _atlas_tex == null and ResourceLoader.exists(DINO_ATLAS_PATH):
		_atlas_tex = load(DINO_ATLAS_PATH)

	if _atlas_tex != null:
		var slot: int = int(SPECIES_ATLAS_SLOTS.get(key, 0))
		var region := AtlasTexture.new()
		region.atlas = _atlas_tex
		region.region = Rect2(slot * CELL_SIZE, 0, CELL_SIZE, CELL_SIZE)
		_species_cache[key] = region
		return region

	return null


static func get_slot_texture(slot_index: int) -> Texture2D:
	var cache_key := "__slot_%d" % slot_index
	if _species_cache.has(cache_key):
		return _species_cache[cache_key]
	if _atlas_tex == null and ResourceLoader.exists(DINO_ATLAS_PATH):
		_atlas_tex = load(DINO_ATLAS_PATH)
	if _atlas_tex == null:
		return null
	var clamped := clampi(slot_index, 0, 7)
	var region := AtlasTexture.new()
	region.atlas = _atlas_tex
	region.region = Rect2(clamped * CELL_SIZE, 0, CELL_SIZE, CELL_SIZE)
	_species_cache[cache_key] = region
	return region


static func load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
