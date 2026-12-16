extends Node3D
class_name BW2VisualEnhancer
## Spawns authentic Nintendo DS Pokemon Black 2 & White 2 pixel-art buildings,
## glowing streetlamps, white Unova route fences, classic ground Item Balls,
## and all 26 NPCs using the real Amber Epoch character sprites in 3D space.

const BUILDINGS_DIR := "res://assets/buildings/"
const CHARS_DIR := "res://assets/characters/main_characters/overworld/"
const WORLD_DATA := "res://data/world_npcs_and_quests.json"

const NPC_SPRITE_FILE := {
	"tala": "nurse_joy_down.png",
	"prof_von_valencius": "professor_down.png",
	"mom_clara": "wren_down.png",
	"kid_leo": "tobi_down.png",
	"trader_pippa": "aurora_down.png",
	"rival_kael": "rowan_down.png",
	"scout_milo": "ezra_down.png",
	"lass_ivy": "marla_down.png",
	"hiker_brent": "bram_down.png",
	"sage_orin": "hale_down.png",
	"rancher_bess": "mika_down.png",
	"girl_mira": "lys_down.png",
	"ranger_cora": "odessa_down.png",
	"grunt_bridge": "talon_grunt_down.png",
	"magmaron": "flint_down.png",
	"gym_guide_clyde": "rook_down.png",
	"nurse_caldera": "nurse_joy_down.png",
	"engineer_nina": "juno_down.png",
	"dr_soren_reviver": "professor_down.png",
	"master_kuro": "hale_down.png",
	"vesper": "vesper_down.png",
	"merchant_tomas": "bram_down.png",
	"climber_tark": "flint_down.png",
	"grunt_steppe": "talon_grunt_down.png",
	"fisher_brine": "rook_down.png",
	"swimmer_kaia": "odessa_down.png"
}

@export var zone_filter: String = "" # Empty = spawn all zones

var _item_nodes: Array[Sprite3D] = []
var _time: float = 0.0

func _ready() -> void:
	_spawn_hero_buildings()
	_spawn_streetlamps_and_fences()
	_spawn_npcs_and_ground_items()

func _process(delta: float) -> void:
	_time += delta
	for i in range(_item_nodes.size()):
		var n := _item_nodes[i]
		if is_instance_valid(n):
			n.position.y = 0.32 + sin(_time * 4.0 + float(i)) * 0.06

func _make_billboard(tex_path: String, world_pos: Vector3, pixel_size: float = 0.015) -> Sprite3D:
	var sp := Sprite3D.new()
	if ResourceLoader.exists(tex_path):
		sp.texture = load(tex_path)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.pixel_size = pixel_size
	sp.centered = true
	sp.position = world_pos
	add_child(sp)
	return sp

func _spawn_hero_buildings() -> void:
	var placements := [
		["bw2_pokecenter.png",  Vector3(14.8, 1.9, 28.8), 0.011],
		["bw2_paleo_lab.png",   Vector3(5.4,  1.8, 35.6), 0.010],
		["bw2_town_house.png",  Vector3(9.6,  1.7, 39.0), 0.011],
		["bw2_caldera_gym.png", Vector3(33.6, 2.3, 27.2), 0.012],
		["bw2_pokecenter.png",  Vector3(43.2, 2.0, 27.0), 0.011],
	]
	for p in placements:
		_make_billboard(BUILDINGS_DIR + p[0], p[1], p[2])

func _spawn_streetlamps_and_fences() -> void:
	var lamp_positions := [
		Vector3(9.4, 1.1, 33.8), Vector3(12.6, 1.1, 33.8),
		Vector3(20.5, 1.1, 30.8), Vector3(24.0, 1.1, 30.8),
		Vector3(36.8, 1.1, 30.8), Vector3(40.2, 1.1, 30.8)
	]
	for pos in lamp_positions:
		var lamp := _make_billboard(BUILDINGS_DIR + "bw2_streetlamp.png", pos, 0.008)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.85, 0.52)
		light.light_energy = 1.35
		light.omni_range = 4.2
		light.position = Vector3(0.0, 0.85, 0.0)
		lamp.add_child(light)

	for fx in [11.2, 12.6, 14.0, 35.0, 36.4, 37.8]:
		var fz := 36.2 if fx < 20.0 else 33.4
		_make_billboard(BUILDINGS_DIR + "bw2_fence.png", Vector3(fx, 0.55, fz), 0.0065)

func _spawn_npcs_and_ground_items() -> void:
	if not FileAccess.file_exists(WORLD_DATA):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(WORLD_DATA))
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	for npc in parsed.get("npcs", []):
		if zone_filter != "" and npc.get("zone", "") != zone_filter:
			continue
		var fname: String = NPC_SPRITE_FILE.get(npc.get("id", ""), "professor_down.png")
		var pos := Vector3(float(npc.get("x", 10.0)), 0.68, float(npc.get("z", 34.0)))
		var sp := _make_billboard(CHARS_DIR + fname, pos, 0.017)
		sp.name = "NPC_" + str(npc.get("id", "resident"))

	for item in parsed.get("ground_items", []):
		if zone_filter != "" and item.get("zone", "") != zone_filter:
			continue
		if bool(item.get("hidden", false)):
			continue
		var pos := Vector3(float(item.get("x", 0.0)), 0.32, float(item.get("z", 0.0)))
		var ball := _make_billboard(BUILDINGS_DIR + "bw2_itemball.png", pos, 0.0045)
		ball.name = "ItemBall_" + str(item.get("id", "item"))
		_item_nodes.append(ball)
