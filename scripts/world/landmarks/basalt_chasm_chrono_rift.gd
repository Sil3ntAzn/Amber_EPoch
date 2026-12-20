class_name BasaltChasmChronoRift
extends Node2D

## Operation Synapse — Act III & IV 3-Chamber Post-Game Dungeon:
## Basalt Chasm Chrono-Rift (res://scenes/landmarks/BasaltChasmChronoRift.tscn).
##   - Gated by Key Item: Synapse Dampener (synthesized after registering >= 10 Swarm bio-forms)
##   - Chamber 1: Synapse Spire Alpha (Exocrine Lv.72, Haruspex Lv.74 + roaming Tyrant Guard)
##   - Chamber 2: Synapse Spire Beta (Maleceptor Lv.76, Psychophage Lv.77 + roaming Tervigon)
##   - Chamber 3: Synapse Spire Gamma (Toxicrene Lv.80 + roaming Tervigon / Tyrant Guard)
##   - Rift Heart: Climax Boss #093 Swarmlord (Lv. 85) -> stabilizes Rift & unlocks 5 Mythic Rift Echoes

signal rift_ready
signal entrance_blocked_no_dampener
signal spire_severed(spire_id: String, severed_count: int)
signal swarmlord_encounter_triggered(payload: Dictionary)

const EXIT_SCENE_PATH: String = "res://scenes/overworld/basalt_haven.tscn"
const EXIT_SPAWN_ID: String = "FromPlayerHouse"

const SPIRE_SPECS: Array[Dictionary] = [
	{
		"spire_id": "synapse_spire_alpha",
		"label": "SYNAPSE SPIRE ALPHA",
		"pos": Vector2(104, 152),
		"guardian_species": "exocrine",
		"guardian_level": 72,
		"secondary_species": "haruspex",
		"secondary_level": 74,
	},
	{
		"spire_id": "synapse_spire_beta",
		"label": "SYNAPSE SPIRE BETA",
		"pos": Vector2(192, 134),
		"guardian_species": "maleceptor",
		"guardian_level": 76,
		"secondary_species": "psychophage",
		"secondary_level": 77,
	},
	{
		"spire_id": "synapse_spire_gamma",
		"label": "SYNAPSE SPIRE GAMMA",
		"pos": Vector2(280, 152),
		"guardian_species": "toxicrene",
		"guardian_level": 80,
		"secondary_species": "tervigon",
		"secondary_level": 78,
	},
]

const ROAMING_POOL: Array[Dictionary] = [
	{ "species_id": "tervigon", "level": 75 },
	{ "species_id": "toxicrene", "level": 79 },
	{ "species_id": "tyrant_guard", "level": 74 },
	{ "species_id": "exocrine", "level": 76 },
	{ "species_id": "haruspex", "level": 75 },
	{ "species_id": "maleceptor", "level": 78 },
	{ "species_id": "psychophage", "level": 77 },
]

var player: OverworldPlayer = null
var ysort_entities: Node2D = null
var dialogue_box: HD2DDialogueBox = null
var swarmlord_node: Node2D = null
var _spire_nodes: Dictionary = {}
var _rift_heart_barrier: StaticBody2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("overworld_zones"):
		add_to_group("overworld_zones")
	_build_rift_visuals()
	_build_chambers_and_entities()
	_setup_player_and_camera()
	_setup_hud()
	_refresh_spire_and_boss_states()
	if GameState != null:
		GameState.current_habitat_id = "obsidian_badlands"
	if AudioManager != null:
		AudioManager.enter_scenario("CHRONO_RIFT", AudioManager.DEFAULT_BGM_FADE_SEC, true)
	rift_ready.emit()


func try_enter_inner_chambers() -> bool:
	## Enforces the Synapse Dampener key-item gate cleanly.
	if OperationSynapseManager.can_enter_chrono_rift():
		return true
	entrance_blocked_no_dampener.emit()
	_show_rift_dialogue("PSYCHIC STATIC BARRIER", PackedStringArray([
		"A crushing alien telepathic wave repels your steps! The Shadow in the Amber is far too dense without protection.",
		"Register at least 10 Swarm bio-forms in your Paleodex and visit Prof. Von Valencius in Basalt Haven to synthesize the SYNAPSE DAMPENER.",
	]))
	return false


func interact_spire(spire_id: String) -> Dictionary:
	if not try_enter_inner_chambers():
		return { "ok": false, "reason": "missing_synapse_dampener" }
	var clean := spire_id.strip_edges().to_lower()
	var spec := _find_spire_spec(clean)
	if spec.is_empty():
		return { "ok": false, "reason": "unknown_spire" }
	var res := OperationSynapseManager.sever_synapse_spire(clean)
	OperationSynapseManager.grant_rift_encounter_drops("heavy_crusher")
	_refresh_spire_and_boss_states()
	spire_severed.emit(clean, int(res.get("severed_count", 0)))
	var msg := "%s shattered! Guardian %s (Lv.%d) & %s (Lv.%d) routed! (%d/3 Synapse Spires severed)" % [
		str(spec["label"]),
		str(spec["guardian_species"]).capitalize(), int(spec["guardian_level"]),
		str(spec["secondary_species"]).capitalize(), int(spec["secondary_level"]),
		int(res.get("severed_count", 0)),
	]
	if bool(res.get("rift_heart_unlocked", false)):
		msg += " The seal to the RIFT HEART has collapsed—#093 SWARMLORD awaits!"
	_show_rift_dialogue("CHRONO-RIFT SPIRE", PackedStringArray([msg]))
	return res


func trigger_swarmlord_boss() -> Dictionary:
	if not OperationSynapseManager.is_rift_heart_unlocked():
		_show_rift_dialogue("RIFT HEART SEALED", PackedStringArray([
			"The crystalline Rift Heart remains locked behind active Hive nodes. Sever all 3 Synapse Spires first (%d/3 severed)." % OperationSynapseManager.get_severed_spires().size(),
		]))
		return { "ok": false, "reason": "spires_remaining" }
	var payload := OperationSynapseManager.build_boss_encounter_payload("swarmlord", 85, 2, "rift_heart_swarmlord")
	swarmlord_encounter_triggered.emit(payload)
	return { "ok": true, "payload": payload }


func roll_roaming_crusher_encounter() -> Dictionary:
	var pick: Dictionary = ROAMING_POOL[randi() % ROAMING_POOL.size()]
	return OperationSynapseManager.build_boss_encounter_payload(str(pick["species_id"]), int(pick["level"]), 1)


func _find_spire_spec(spire_id: String) -> Dictionary:
	for s in SPIRE_SPECS:
		if str(s["spire_id"]) == spire_id:
			return s
	return {}


func _build_rift_visuals() -> void:
	var bg := ColorRect.new()
	bg.name = "RiftVoidBackdrop"
	bg.position = Vector2(-32, -32)
	bg.size = Vector2(448, 304)
	bg.color = Color("#120A1E")
	bg.z_index = -20
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Stepped obsidian-basalt dungeon floor with glowing violet synaptic veins
	var floor_slab := Polygon2D.new()
	floor_slab.name = "RiftFloorSlab"
	floor_slab.z_index = -10
	floor_slab.color = Color("#1F1530")
	floor_slab.polygon = PackedVector2Array([
		Vector2(32, 40), Vector2(352, 40), Vector2(352, 212), Vector2(32, 212),
	])
	add_child(floor_slab)

	var heart_dais := Polygon2D.new()
	heart_dais.name = "RiftHeartDais"
	heart_dais.z_index = -8
	heart_dais.color = Color("#341B54")
	heart_dais.polygon = PackedVector2Array([
		Vector2(146, 52), Vector2(238, 52), Vector2(238, 102), Vector2(146, 102),
	])
	add_child(heart_dais)

	var mod := CanvasModulate.new()
	mod.name = "RiftAmbientTint"
	mod.color = Color("#EADCF8")
	add_child(mod)


func _build_chambers_and_entities() -> void:
	ysort_entities = Node2D.new()
	ysort_entities.name = "YSortEntities"
	ysort_entities.y_sort_enabled = true
	ysort_entities.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ysort_entities)

	# 3 Synapse Spires + Heavy Monster guardian sprites
	for spec in SPIRE_SPECS:
		var sid := str(spec["spire_id"])
		var sp_node := _RiftInteractable.new()
		sp_node.name = sid
		sp_node.position = (spec["pos"] as Vector2).round()
		sp_node.on_interact_cb = func() -> void: interact_spire(sid)

		var crystal := Polygon2D.new()
		crystal.name = "SpireCrystal"
		crystal.color = Color("#B858FF")
		crystal.polygon = PackedVector2Array([
			Vector2(0, -22), Vector2(8, -6), Vector2(6, 4), Vector2(-6, 4), Vector2(-8, -6),
		])
		sp_node.add_child(crystal)

		var guard_sp := Sprite2D.new()
		guard_sp.name = "GuardianSprite"
		guard_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		guard_sp.texture = BW2SpriteAtlas.get_species_texture(str(spec["guardian_species"]))
		guard_sp.scale = Vector2(0.30, 0.30)
		guard_sp.position = Vector2(18, -8)
		sp_node.add_child(guard_sp)

		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(20, 14)
		col.shape = sh
		sp_node.add_child(col)
		ysort_entities.add_child(sp_node)
		_spire_nodes[sid] = sp_node

	# Rift Heart Climax Boss: #093 Swarmlord (Lv. 85)
	var boss := _RiftInteractable.new()
	boss.name = "SwarmlordRiftBoss"
	boss.position = Vector2(192, 78)
	boss.on_interact_cb = func() -> void: trigger_swarmlord_boss()

	var boss_shadow := Polygon2D.new()
	boss_shadow.name = "BossContactShadow"
	boss_shadow.z_index = -1
	boss_shadow.position = Vector2(0, 6)
	boss_shadow.color = Color(0.04, 0.02, 0.08, 0.48)
	boss_shadow.polygon = PackedVector2Array([
		Vector2(-14, 0), Vector2(-9, -4), Vector2(0, -5), Vector2(9, -4),
		Vector2(14, 0), Vector2(9, 4), Vector2(0, 5), Vector2(-9, 4),
	])
	boss.add_child(boss_shadow)

	var boss_sp := Sprite2D.new()
	boss_sp.name = "SwarmlordSprite"
	boss_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	boss_sp.texture = BW2SpriteAtlas.get_species_texture("swarmlord")
	boss_sp.scale = Vector2(0.36, 0.36)
	boss_sp.position = Vector2(0, -14)
	boss.add_child(boss_sp)

	var bcol := CollisionShape2D.new()
	var bsh := RectangleShape2D.new()
	bsh.size = Vector2(24, 16)
	bcol.shape = bsh
	boss.add_child(bcol)
	ysort_entities.add_child(boss)
	swarmlord_node = boss

	# Exit portal back to Basalt Haven
	var exit_warp := OverworldWarp.new()
	exit_warp.name = "RiftExitToBasaltHaven"
	exit_warp.position = Vector2(192, 204)
	exit_warp.target_scene_path = EXIT_SCENE_PATH
	exit_warp.target_spawn_id = EXIT_SPAWN_ID
	exit_warp.target_habitat_id = "basalt_haven"
	var ecol := CollisionShape2D.new()
	var esh := RectangleShape2D.new()
	esh.size = Vector2(44, 18)
	ecol.shape = esh
	exit_warp.add_child(ecol)
	add_child(exit_warp)


func _setup_player_and_camera() -> void:
	var spawns := Node2D.new()
	spawns.name = "SpawnMarkers"
	add_child(spawns)
	var entry := Marker2D.new()
	entry.name = "EntrySpawn"
	entry.position = Vector2(192, 184)
	spawns.add_child(entry)

	player = OverworldPlayer.new()
	player.name = "OverworldPlayer"
	player.position = entry.position
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(12, 10)
	col.shape = sh
	player.add_child(col)
	ysort_entities.add_child(player)

	var cam := Camera2D.new()
	cam.name = "RiftCamera"
	cam.position = Vector2(192, 120)
	cam.enabled = true
	add_child(cam)
	cam.make_current()


func _setup_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "ChronoRiftHUD"
	hud.layer = 40
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	ribbon.setup_banner("BASALT CHASM", "CHRONO-RIFT · SYNAPSE HEART", Color("#B858FF"), true)


func _refresh_spire_and_boss_states() -> void:
	var severed := OperationSynapseManager.get_severed_spires()
	for sid in _spire_nodes.keys():
		var nd := _spire_nodes[sid] as Node2D
		if is_instance_valid(nd):
			var is_done := severed.has(sid)
			nd.modulate = Color(0.45, 0.42, 0.55, 0.45) if is_done else Color.WHITE
	if is_instance_valid(swarmlord_node):
		swarmlord_node.visible = not OperationSynapseManager.is_swarmlord_resolved()


func _show_rift_dialogue(speaker: String, lines: PackedStringArray) -> void:
	if not is_instance_valid(dialogue_box):
		dialogue_box = HD2DDialogueBox.instantiate_in(self)
	dialogue_box.open_dialogue(speaker, lines, Callable(), null, "", player, null)


class _RiftInteractable extends StaticBody2D:
	var on_interact_cb: Callable = Callable()

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")

	func interact(_player: OverworldPlayer = null) -> void:
		if on_interact_cb.is_valid():
			on_interact_cb.call()
