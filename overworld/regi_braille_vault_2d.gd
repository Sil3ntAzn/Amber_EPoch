class_name RegiBrailleVault2D
extends StaticBody2D

## Authentic Pokemon-Style Overworld Ancient Braille Monolith Vault & Sealed Chamber Stele
## (res://overworld/regi_braille_vault_2d.gd).
##
## Places all 12 Elemental Regi Titans directly inside walkable 3D HD-2D Kindle Isles zones
## behind carved Ancient Braille Ruin Doors with varied classic Pokemon Regi rituals:
##   - Lead-element trials (Crown Tundra / Hoenn style)
##   - Last-in-party anchor trials (Hoenn Sealed Chamber Relicanth homage)
##   - Stand-still-in-silence trials (Hoenn Island Cave 4s stillness homage)
##   - Held-relic / Fused-bond trials (Crown Tundra Everstone / Amber Epoch homage)
##   - Master Key: Leading with Regigigas or carrying 3+ Regis always resonates!
##
## Includes a pixel-crisp Carved-Stone Grade-1 Braille Tablet modal (zero missing Unicode font
## glyphs!), live 3D HD-2D sliding-stone-door unsealing animation with subterranean rumble &
## Regi cry, World Map discovery syncing, and seamless entry/return to CanonLegendaryDomain.tscn.

signal vault_discovered(species_id: String)
signal vault_unsealed(species_id: String)
signal vault_entered(species_id: String)

@export_enum("regi_vault", "sealed_chamber_stele") var vault_kind: String = "regi_vault"
@export var regi_species_id: String = "regipyre"
@export var exit_tile_offset: Vector2 = Vector2(0.0, 26.0)
@export var perform_scene_change: bool = true

# Standard Grade-1 Braille 6-dot bitmasks (bits 0..5 -> left col top..bot: 0,1,2; right col top..bot: 3,4,5)
const BRAILLE_ALPHA: Dictionary = {
	"A": 1, "B": 3, "C": 9, "D": 25, "E": 17, "F": 11, "G": 27, "H": 19, "I": 10, "J": 26,
	"K": 5, "L": 7, "M": 13, "N": 29, "O": 21, "P": 15, "Q": 31, "R": 23, "S": 14, "T": 30,
	"U": 37, "V": 39, "W": 58, "X": 45, "Y": 61, "Z": 53,
	" ": 0, "-": 36, ".": 50,
}

const CLASSIC_REGI_IDS: PackedStringArray = [
	"regirock", "regice", "registeel", "regigigas", "regieleki", "regidrago",
]

const ELEMENTAL_REGI_ORDER: PackedStringArray = [
	"regipyre", "regitide", "regiflora", "regibrawl", "regivenom", "regiterra",
	"regigale", "regipsyche", "regichitin", "regiwraith", "regiumbra", "regifae",
]

const VAULT_CONFIGS: Dictionary = {
	"regipyre": {
		"title": "CINDER VAULT",
		"zone_label": "Ashcradle",
		"required_type": "Fire",
		"puzzle_kind": "lead_type",
		"braille_phrase": "FIRST FLAME",
		"riddle": "FIRST IN THY LINE, BRING THE LIVING FLAME.\nONLY EMBER-BLOOD WAKES THE CINDER VAULT.",
		"stele_clue": "Carved into Ashcradle's southwestern volcanic cliff corner sleeps a lava-veined cave...",
		"accent": Color("#FF5A24"),
		"secondary": Color("#FFD24C"),
		"stone_tint": Color("#382A2A"),
		"visor_dots": [[0, 1], [1, 0], [1, 1], [1, 2], [2, 0], [2, 2], [3, 1]],
	},
	"regitide": {
		"title": "SUNKEN SANCTUM",
		"zone_label": "Tideglass Cove",
		"required_type": "Water",
		"puzzle_kind": "wait_still",
		"braille_phrase": "WAIT IN TIDE",
		"riddle": "STOP AND WAIT BEFORE THESE CARVED DOORS.\nLET FOUR HEARTBEATS OF SILENT TIDE PASS WITHOUT A STEP.",
		"stele_clue": "Tucked into Tideglass Cove's western coastal cliffside waits a sea-carved cave...",
		"accent": Color("#1EB8FF"),
		"secondary": Color("#86F8FF"),
		"stone_tint": Color("#283948"),
		"visor_dots": [[0, 0], [0, 2], [1, 1], [2, 0], [2, 1], [2, 2], [3, 1]],
	},
	"regiflora": {
		"title": "OVERGROWN CRYPT",
		"zone_label": "Fernhollow",
		"required_type": "Grass",
		"puzzle_kind": "lead_type",
		"braille_phrase": "FIRST LEAF",
		"riddle": "FIRST IN THY LINE, WALK WITH THE PRIMEVAL LEAF.\nTHE ANCIENT ROOTS WILL PART FOR VERDANT KIN.",
		"stele_clue": "Along Fernhollow's northern moss cliff wall, ivy conceals a hidden cave mouth...",
		"accent": Color("#38D66C"),
		"secondary": Color("#C8FF84"),
		"stone_tint": Color("#2E3E30"),
		"visor_dots": [[0, 1], [1, 0], [1, 2], [2, 0], [2, 1], [2, 2], [3, 1]],
	},
	"regibrawl": {
		"title": "COLOSSEUM CRYPT",
		"zone_label": "Rimwatch Camp",
		"required_type": "Fighting",
		"puzzle_kind": "lead_held_item",
		"braille_phrase": "FIST RELIC",
		"riddle": "FIRST IN THY LINE: ONE OF MARTIAL SPIRIT,\nOR A SEASONED CHAMPION BEARING A HELD RELIC.",
		"stele_clue": "Carved into Rimwatch Camp's eastern crater cliff wall stands an ironstone cave...",
		"accent": Color("#E84E38"),
		"secondary": Color("#FFB662"),
		"stone_tint": Color("#46322C"),
		"visor_dots": [[0, 0], [0, 1], [0, 2], [1, 1], [2, 1], [3, 0], [3, 2]],
	},
	"regivenom": {
		"title": "VENOM CATACOMB",
		"zone_label": "Bogstilt",
		"required_type": "Poison",
		"puzzle_kind": "last_type",
		"braille_phrase": "LAST VENOM",
		"riddle": "PLACE THE SERPENT OF VENOM LAST IN THY LINE.\nAT THE TAIL OF THY MARCH, THE CRUCIBLE SEAL UNLOCKS.",
		"stele_clue": "Against Bogstilt's far-eastern cypress bayou cliff hides a vine-draped swamp cavern...",
		"accent": Color("#B64CE8"),
		"secondary": Color("#64FF8C"),
		"stone_tint": Color("#33283E"),
		"visor_dots": [[0, 0], [0, 2], [1, 1], [2, 1], [2, 2], [3, 0], [3, 2]],
	},
	"regiterra": {
		"title": "SANDSTONE VAULT",
		"zone_label": "Ochre Basin",
		"required_type": "Ground",
		"puzzle_kind": "lead_type",
		"braille_phrase": "FIRST EARTH",
		"riddle": "FIRST IN THY LINE, STAND WITH ONE BORN OF LIVING EARTH.\nTHE TECTONIC SLABS ANSWER ONLY THE SOIL.",
		"stele_clue": "Carved into Ochre Basin's southwestern canyon cliff wall waits a sandstone cave...",
		"accent": Color("#DF9844"),
		"secondary": Color("#FFE088"),
		"stone_tint": Color("#4D3B2A"),
		"visor_dots": [[0, 2], [1, 1], [1, 2], [2, 0], [2, 1], [2, 2], [3, 2]],
	},
	"regigale": {
		"title": "SKYWARD CAIRN",
		"zone_label": "Storm Crest Highlands",
		"required_type": "Flying",
		"puzzle_kind": "lead_type",
		"braille_phrase": "FIRST GALE",
		"riddle": "FIRST IN THY LINE, BRING ONE WHO RIDES THE HIGH GALE.\nLET WINGS STRIKE THE WIND-CARVED MARBLE.",
		"stele_clue": "In Storm Crest Highlands' northwestern mountain corner lies a storm-slate cave...",
		"accent": Color("#68D8FF"),
		"secondary": Color("#FFFFFF"),
		"stone_tint": Color("#444D5A"),
		"visor_dots": [[0, 0], [1, 1], [1, 2], [2, 0], [2, 1], [3, 0], [3, 2]],
	},
	"regipsyche": {
		"title": "ASTROLABE TOMB",
		"zone_label": "Geyserwind Hall",
		"required_type": "Psychic",
		"puzzle_kind": "twin_or_fused",
		"braille_phrase": "MIND OR FUSE",
		"riddle": "FIRST IN THY LINE, PRESENT A MIND OF THE STARS —\nOR TWO SOULS SPLICED INTO A SINGLE FUSED FORM.",
		"stele_clue": "In Geyserwind Hall's northeastern summit cliff corner gleams a crystal astrolabe cave...",
		"accent": Color("#EC64D8"),
		"secondary": Color("#A0E8FF"),
		"stone_tint": Color("#3A304A"),
		"visor_dots": [[0, 1], [1, 0], [1, 2], [2, 1], [3, 0], [3, 1], [3, 2]],
	},
	"regichitin": {
		"title": "HIVE AMBER TOMB",
		"zone_label": "Cycad Spire",
		"required_type": "Bug",
		"puzzle_kind": "last_type",
		"braille_phrase": "LAST AMBER",
		"riddle": "PLACE ONE OF CARAPACE AND HIVE LAST IN THY LINE.\nTHE FOSSIL AMBER HUMS FOR THE TAIL GUARDIAN.",
		"stele_clue": "Hidden along Cycad Spire's northern jungle cliff wall sleeps an amber-sealed cave...",
		"accent": Color("#A8D82C"),
		"secondary": Color("#FFE658"),
		"stone_tint": Color("#3A3D28"),
		"visor_dots": [[0, 0], [0, 2], [1, 0], [1, 1], [2, 1], [2, 2], [3, 1]],
	},
	"regiwraith": {
		"title": "HALLOWED SEPULCHER",
		"zone_label": "Caldera Flats",
		"required_type": "Ghost",
		"puzzle_kind": "wait_still",
		"braille_phrase": "STILL TOMB",
		"riddle": "STAND STILL BEFORE THIS SEPULCHER FOR FOUR SILENT SECONDS,\nOR LEAD WITH A SPIRIT BEYOND THE VEIL.",
		"stele_clue": "Carved into Caldera Flats' northern volcanic ash cliff flickers a pale lantern cave...",
		"accent": Color("#56E8FF"),
		"secondary": Color("#B894FF"),
		"stone_tint": Color("#262836"),
		"visor_dots": [[0, 1], [1, 0], [1, 1], [2, 0], [2, 2], [3, 1], [3, 2]],
	},
	"regiumbra": {
		"title": "UMBRAL VAULT",
		"zone_label": "Drakeperch",
		"required_type": "Dark",
		"puzzle_kind": "held_relic_or_dark",
		"braille_phrase": "SHADOW FIRST",
		"riddle": "FIRST IN THY LINE, BRING ONE OF ECLIPSE AND SHADOW.\nONLY DARKNESS PARTS THE OBSIDIAN VEIL.",
		"stele_clue": "Carved into Drakeperch's northern citadel cliff wall looms an eclipse-lit cavern...",
		"accent": Color("#C83868"),
		"secondary": Color("#FFD088"),
		"stone_tint": Color("#221E2A"),
		"visor_dots": [[0, 0], [0, 1], [1, 2], [2, 0], [2, 2], [3, 0], [3, 1]],
	},
	"regifae": {
		"title": "STARLIGHT RELIQUARY",
		"zone_label": "Route 1 Clearing",
		"required_type": "Fairy",
		"puzzle_kind": "lead_type",
		"braille_phrase": "STARLIGHT",
		"riddle": "FIRST IN THY LINE, BRING ONE OF STARLIGHT AND CHARM.\nTHE QUARTZ CHIMES OPEN ONLY TO FAIRY GRACE.",
		"stele_clue": "Tucked into Route 1's quiet northeastern cliff corner waits a mossy rose-quartz cave...",
		"accent": Color("#FF86D4"),
		"secondary": Color("#FFF0AA"),
		"stone_tint": Color("#463848"),
		"visor_dots": [[0, 1], [1, 0], [1, 2], [2, 1], [2, 2], [3, 0], [3, 1]],
	},
}

var _anim_t: float = 0.0
var _busy: bool = false
var _active_player: OverworldPlayer = null
var _modal_layer: CanvasLayer = null

# Hoenn Island-Cave style "stand still in silence" live tracker
var _awaiting_stillness: bool = false
var _still_timer: float = 0.0
var _still_last_tick_sec: int = 0
var _still_last_player_pos: Vector2 = Vector2.ZERO

# Live 3D HD-2D visual links (populated by HD2DOverworldStage._build_3d_regi_braille_vault)
var _3d_root: Node3D = null
var _3d_seal_slab: Node3D = null
var _3d_open_portal: Node3D = null
var _3d_beacon_light: OmniLight3D = null
var _3d_door_animated_open: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	collision_layer = 4
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("regi_braille_vaults"):
		add_to_group("regi_braille_vaults")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(20.0, 14.0) if vault_kind == "sealed_chamber_stele" else Vector2(36.0, 22.0)
		col.shape = shp
		add_child(col)
	queue_redraw()


func _exit_tree() -> void:
	_close_modal_if_open()
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null


func get_config() -> Dictionary:
	var sid := regi_species_id.strip_edges().to_lower()
	if VAULT_CONFIGS.has(sid):
		return VAULT_CONFIGS[sid] as Dictionary
	return VAULT_CONFIGS["regipyre"] as Dictionary


func get_vault_title() -> String:
	if vault_kind == "sealed_chamber_stele":
		return "ANCIENT BRAILLE STELE"
	return str(get_config().get("title", "ANCIENT BRAILLE VAULT"))


func get_accent_color() -> Color:
	if vault_kind == "sealed_chamber_stele":
		return Color("#5EE6FF")
	return get_config().get("accent", Color("#FFBE3B")) as Color


func get_secondary_color() -> Color:
	if vault_kind == "sealed_chamber_stele":
		return Color("#FFD868")
	return get_config().get("secondary", Color("#FFF0B8")) as Color


func get_stone_tint() -> Color:
	if vault_kind == "sealed_chamber_stele":
		return Color("#363A44")
	return get_config().get("stone_tint", Color("#34323C")) as Color


func get_visor_dots() -> Array:
	if vault_kind == "sealed_chamber_stele":
		return [[0, 1], [1, 0], [1, 1], [1, 2], [2, 1], [3, 0], [3, 2]]
	return get_config().get("visor_dots", [[0, 1], [1, 0], [1, 1], [1, 2], [2, 1], [3, 1], [2, 0]]) as Array


func is_caught() -> bool:
	if vault_kind != "regi_vault" or GameState == null:
		return false
	return GameState.is_species_caught(regi_species_id.strip_edges().to_lower())


func is_unsealed() -> bool:
	if vault_kind != "regi_vault" or GameState == null:
		return false
	if is_caught():
		return true
	var sid := regi_species_id.strip_edges().to_lower()
	return bool(GameState.get_flag("regi_vault_unsealed_%s" % sid, false))


func link_3d_visuals(root_3d: Node3D, seal_slab: Node3D, open_portal: Node3D, beacon_light: OmniLight3D) -> void:
	_3d_root = root_3d
	_3d_seal_slab = seal_slab
	_3d_open_portal = open_portal
	_3d_beacon_light = beacon_light
	_3d_door_animated_open = is_unsealed()
	_sync_3d_state_immediate()


func _sync_3d_state_immediate() -> void:
	if vault_kind != "regi_vault":
		return
	var opened := is_unsealed()
	var caught := is_caught()
	if is_instance_valid(_3d_seal_slab):
		_3d_seal_slab.visible = not opened
	if is_instance_valid(_3d_open_portal):
		_3d_open_portal.visible = opened
	if is_instance_valid(_3d_beacon_light):
		if caught:
			_3d_beacon_light.light_color = Color("#FFD868")
			_3d_beacon_light.light_energy = 0.95
		elif opened:
			_3d_beacon_light.light_color = get_accent_color()
			_3d_beacon_light.light_energy = 2.05
		else:
			_3d_beacon_light.light_color = get_accent_color().darkened(0.25)
			_3d_beacon_light.light_energy = 0.85


func get_interact_prompt() -> String:
	if vault_kind == "sealed_chamber_stele":
		return "READ ANCIENT BRAILLE STELE"
	if is_caught():
		return "INSPECT %s" % get_vault_title()
	if is_unsealed():
		return "ENTER %s" % get_vault_title()
	return "READ BRAILLE SEAL"


static func count_unsealed_elemental_regis() -> int:
	if GameState == null:
		return 0
	var c := 0
	for sid in ELEMENTAL_REGI_ORDER:
		if GameState.is_species_caught(sid) or bool(GameState.get_flag("regi_vault_unsealed_%s" % sid, false)):
			c += 1
	return c


static func count_caught_elemental_regis() -> int:
	if GameState == null:
		return 0
	var c := 0
	for sid in ELEMENTAL_REGI_ORDER:
		if GameState.is_species_caught(sid):
			c += 1
	return c


static func _get_mon_types_lower(mon: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw_t: Variant = mon.get("types", [])
	if raw_t is Array:
		for t in (raw_t as Array):
			var s := str(t).strip_edges().to_lower()
			if not s.is_empty() and not out.has(s):
				out.append(s)
	if out.is_empty() and GameState != null:
		var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
		if GameState.SPECIES_BASE_DATA.has(sp):
			var bd := GameState.SPECIES_BASE_DATA[sp] as Dictionary
			for t2 in (bd.get("types", []) as Array):
				var s2 := str(t2).strip_edges().to_lower()
				if not s2.is_empty() and not out.has(s2):
					out.append(s2)
	return out


static func _get_active_party_mons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if GameState == null:
		return out
	for raw_m in GameState.party:
		if raw_m is Dictionary:
			var md := raw_m as Dictionary
			if bool(md.get("is_egg", false)):
				continue
			if str(md.get("species_id", "")).strip_edges().is_empty():
				continue
			out.append(md)
	return out


static func _mon_display_name(mon: Dictionary) -> String:
	var nick := str(mon.get("nickname", "")).strip_edges()
	if not nick.is_empty():
		return nick
	var dn := str(mon.get("display_name", "")).strip_edges()
	if not dn.is_empty():
		return dn
	return str(mon.get("species_id", "Partner")).replace("_", " ").capitalize()


func evaluate_ritual() -> Dictionary:
	## Checks whether the player's current party satisfies this Braille Vault's ancient ritual.
	if vault_kind != "regi_vault":
		return { "ok": false, "reason": "not_a_vault" }
	var cfg := get_config()
	var req_type := str(cfg.get("required_type", "Fire")).strip_edges().to_lower()
	var puzzle := str(cfg.get("puzzle_kind", "lead_type")).strip_edges().to_lower()
	var mons := _get_active_party_mons()
	if mons.is_empty():
		return { "ok": false, "reason": "no_party", "puzzle_kind": puzzle }

	# Master Regi Resonance: Regigigas at lead OR 3+ Regis anywhere in party unlocks EVERY Titan Vault!
	var lead := mons[0]
	var lead_sp := str(lead.get("species_id", "")).strip_edges().to_lower()
	if lead_sp == "regigigas":
		return {
			"ok": true,
			"mode": "regigigas_king",
			"flavor": "The seven Braille seals tremble before REGIGIGAS, the Colossal King who sculpted them!",
		}
	var regi_count := 0
	for m in mons:
		var sp := str(m.get("species_id", "")).strip_edges().to_lower()
		if CLASSIC_REGI_IDS.has(sp) or ELEMENTAL_REGI_ORDER.has(sp):
			regi_count += 1
	if regi_count >= 3:
		return {
			"ok": true,
			"mode": "regi_choir",
			"flavor": "Your trio of Ancient Titans hums in harmonic Braille resonance! The monolith recognizes its kin!",
		}

	var lead_types := _get_mon_types_lower(lead)
	var tail := mons[mons.size() - 1]
	var tail_types := _get_mon_types_lower(tail)
	var lead_item := str(lead.get("held_item", "")).strip_edges()
	var lead_lvl := int(lead.get("level", 1))
	var lead_fused := bool(lead.get("is_fused", false)) or bool(lead.get("is_triple_fused", false))

	match puzzle:
		"lead_type":
			if lead_types.has(req_type):
				return {
					"ok": true,
					"mode": "lead_type",
					"flavor": "%s steps forward at the head of your line — its %s resonance answers the carved dots!" % [_mon_display_name(lead), req_type.capitalize()],
				}
		"last_type":
			if tail_types.has(req_type):
				return {
					"ok": true,
					"mode": "last_type",
					"flavor": "%s answers from the tail of your line! The ancient Braille seal shudders and yields!" % _mon_display_name(tail),
				}
		"lead_held_item":
			if lead_types.has(req_type):
				return {
					"ok": true,
					"mode": "lead_type",
					"flavor": "%s's martial spirit echoes against the battered ironstone door!" % _mon_display_name(lead),
				}
			if not lead_item.is_empty() and lead_lvl >= 40:
				return {
					"ok": true,
					"mode": "lead_relic",
					"flavor": "%s raises its %s before the Colosseum seal — the ancient stone salutes a true champion!" % [_mon_display_name(lead), lead_item.replace("_", " ").capitalize()],
				}
		"twin_or_fused":
			if lead_types.has(req_type):
				return {
					"ok": true,
					"mode": "lead_type",
					"flavor": "%s's psychic pulse aligns the spinning bronze astrolabe!" % _mon_display_name(lead),
				}
			if lead_fused:
				return {
					"ok": true,
					"mode": "fused_bond",
					"flavor": "The spliced harmony of %s resonates with the Astrolabe Tomb's twin rings!" % _mon_display_name(lead),
				}
		"held_relic_or_dark":
			if lead_types.has(req_type):
				return {
					"ok": true,
					"mode": "lead_type",
					"flavor": "%s casts a long eclipse shadow across the obsidian vault door!" % _mon_display_name(lead),
				}
			if tail_types.has(req_type) and not str(tail.get("held_item", "")).strip_edges().is_empty():
				return {
					"ok": true,
					"mode": "tail_dark_relic",
					"flavor": "%s's shadowed relic breaks the Umbral Vault's seal!" % _mon_display_name(tail),
				}
		"wait_still":
			# Stand-still puzzle unlocks live in _process(); Ghost/Water lead ALSO shortens or unlocks cleanly on interact!
			if regi_species_id == "regiwraith" and lead_types.has("ghost"):
				return {
					"ok": true,
					"mode": "lead_type",
					"flavor": "%s drifts toward the pale lantern runes — the Hallowed Sepulcher welcomes one beyond the veil!" % _mon_display_name(lead),
				}
			return { "ok": false, "reason": "await_stillness", "puzzle_kind": "wait_still" }

	return { "ok": false, "reason": "condition_not_met", "puzzle_kind": puzzle }


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()
	if vault_kind != "regi_vault" or not _awaiting_stillness or _busy or is_unsealed():
		return
	if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
		return
	var p := _find_zone_player()
	if not is_instance_valid(p):
		return
	var dist := p.global_position.distance_to(global_position)
	if dist > 62.0:
		_still_timer = 0.0
		_still_last_tick_sec = 0
		_still_last_player_pos = p.global_position
		return
	var moved := p.global_position.distance_to(_still_last_player_pos)
	_still_last_player_pos = p.global_position
	if moved > 0.65:
		_still_timer = 0.0
		_still_last_tick_sec = 0
		return
	var needed := 4.0
	var mons := _get_active_party_mons()
	var req_type := str(get_config().get("required_type", "water")).strip_edges().to_lower()
	if not mons.is_empty() and _get_mon_types_lower(mons[0]).has(req_type):
		needed = 2.5
	_still_timer += delta
	var cur_sec := int(floor(_still_timer))
	if cur_sec > _still_last_tick_sec and cur_sec < int(ceil(needed)):
		_still_last_tick_sec = cur_sec
		if AudioManager != null:
			AudioManager.play_sfx("ui_cursor", 0.02, -6.0)
		if is_instance_valid(_3d_beacon_light):
			var tw := create_tween()
			tw.tween_property(_3d_beacon_light, "light_energy", 2.4, 0.14)
			tw.tween_property(_3d_beacon_light, "light_energy", 0.95, 0.26)
	if _still_timer >= needed:
		_awaiting_stillness = false
		_still_timer = 0.0
		_trigger_live_stillness_unseal(p)


func _find_zone_player() -> OverworldPlayer:
	var par := get_parent()
	if par != null:
		var p := par.get_node_or_null("OverworldPlayer") as OverworldPlayer
		if is_instance_valid(p):
			return p
	if is_inside_tree() and get_tree() != null:
		for n in get_tree().get_nodes_in_group("player"):
			if n is OverworldPlayer:
				return n as OverworldPlayer
	return null


func _trigger_live_stillness_unseal(player: OverworldPlayer) -> void:
	if _busy or is_unsealed():
		return
	_busy = true
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	var flavor := "The silence answered your patience! Four quiet heartbeats split the ancient seal right before you!"
	await _execute_unseal_sequence(flavor)
	_show_braille_tablet_modal(
		get_vault_title(),
		"SEAL BROKEN · CHAMBER OPEN",
		str(get_config().get("braille_phrase", "OPEN")),
		"%s\n\nThe stone door of %s now stands open. Step inside?" % [flavor, get_vault_title()],
		"ENTER CHAMBER",
		"STEP BACK",
		func() -> void: _enter_regi_chamber(),
		func() -> void: _release_player()
	)


func interact(player: OverworldPlayer = null) -> Dictionary:
	if _busy:
		return { "ok": false, "reason": "busy" }
	_busy = true
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	if vault_kind == "sealed_chamber_stele":
		return _interact_sealed_chamber_stele()

	var sid := regi_species_id.strip_edges().to_lower()
	if GameState != null:
		GameState.set_flag("map_discovered_canon_%s" % sid, true, false)
	vault_discovered.emit(sid)

	var cfg := get_config()
	var title := get_vault_title()
	var phrase := str(cfg.get("braille_phrase", "SEALED"))
	var riddle := str(cfg.get("riddle", "BRING THE CHOSEN PARTNER."))

	# Case 1: Already caught — serene commemorative inscription with optional revisit
	if is_caught():
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
		_show_braille_tablet_modal(
			title,
			"ANCIENT TITAN AWAKENED",
			phrase,
			"The carved Braille chamber lies serene and quiet.\nIts Ancient Titan now journeys beside you.\n\nRevisit %s?" % title,
			"REVISIT",
			"LEAVE",
			func() -> void: _enter_regi_chamber(),
			func() -> void: _release_player()
		)
		return { "ok": true, "state": "caught", "species_id": sid }

	# Case 2: Already unsealed — prompt to step right into the Braille Chamber!
	if is_unsealed():
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		_show_braille_tablet_modal(
			title,
			"SEAL PARTED · OPEN CHAMBER",
			phrase,
			"The ancient Braille door stands wide open.\nA resonant pulse echoes from deep within %s.\n\nStep inside the chamber?" % title,
			"ENTER CHAMBER",
			"STEP BACK",
			func() -> void: _enter_regi_chamber(),
			func() -> void: _release_player()
		)
		return { "ok": true, "state": "unsealed", "species_id": sid }

	# Case 3: Sealed — evaluate the player's party against this vault's Braille ritual!
	var check := evaluate_ritual()
	if bool(check.get("ok", false)):
		var flavor := str(check.get("flavor", "The ancient Braille dots flare bright!"))
		if DisplayServer.get_name().to_lower() == "headless":
			await _execute_unseal_sequence(flavor)
			_release_player()
			return { "ok": true, "state": "unsealed_now", "species_id": sid, "mode": str(check.get("mode", "")) }
		_show_braille_tablet_modal(
			title,
			"BRAILLE SEAL RESONATING!",
			phrase,
			"%s\n\n%s" % [riddle, flavor],
			"UNSEAL DOOR",
			"STEP BACK",
			func() -> void: _on_confirm_unseal(flavor),
			func() -> void: _release_player()
		)
		return { "ok": true, "state": "ready_to_unseal", "species_id": sid, "mode": str(check.get("mode", "")) }

	# Still sealed — show authentic Braille inscription + clue; arm stillness tracker for wait_still vaults!
	if AudioManager != null:
		AudioManager.play_sfx("sfx_relic_pedestal", 0.03, -4.0)
	var extra_note := ""
	if str(cfg.get("puzzle_kind", "")) == "wait_still":
		_awaiting_stillness = true
		_still_timer = 0.0
		_still_last_tick_sec = 0
		if is_instance_valid(_active_player):
			_still_last_player_pos = _active_player.global_position
		extra_note = "\n\n(Close this tablet and stand completely still right here...)"
	else:
		extra_note = "\n\n(The stone remains sealed. Rearrange your party and return.)"

	if DisplayServer.get_name().to_lower() == "headless":
		_release_player()
		return { "ok": true, "state": "sealed", "species_id": sid, "reason": str(check.get("reason", "condition_not_met")) }

	_show_braille_tablet_modal(
		title,
		"SEALED ANCIENT BRAILLE DOOR",
		phrase,
		riddle + extra_note,
		"",
		"CLOSE",
		Callable(),
		func() -> void: _release_player()
	)
	return { "ok": true, "state": "sealed", "species_id": sid, "reason": str(check.get("reason", "condition_not_met")) }


func _interact_sealed_chamber_stele() -> Dictionary:
	if GameState != null:
		GameState.set_flag("regi_sealed_chamber_read", true, false)
	var opened_n := count_unsealed_elemental_regis()
	var caught_n := count_caught_elemental_regis()
	var clues := PackedStringArray()
	for sid in ELEMENTAL_REGI_ORDER:
		if GameState != null and GameState.is_species_caught(sid):
			continue
		var c := VAULT_CONFIGS[sid] as Dictionary
		var marker := "[OPEN] " if (GameState != null and bool(GameState.get_flag("regi_vault_unsealed_%s" % sid, false))) else "• "
		clues.append(marker + str(c.get("stele_clue", "")))
		if clues.size() >= 3:
			break
	var body := ""
	if caught_n >= ELEMENTAL_REGI_ORDER.size():
		body = "ALL TWELVE ELEMENTAL SEALS HAVE ANSWERED YOUR CALL.\nThe Colossal King's ancient craftsmanship across the Kindle Isles is complete!"
	else:
		body = "TWELVE ANCIENT BRAILLE VAULTS SLEEP ACROSS THE KINDLE ISLES.\nUnsealed: %d / 12  ·  Awakened: %d / 12\n\nWhispers from remaining sealed stones:\n%s" % [
			opened_n, caught_n, "\n".join(clues),
		]
	if AudioManager != null:
		AudioManager.play_sfx("sfx_relic_pedestal", 0.02, -3.0)
	if DisplayServer.get_name().to_lower() == "headless":
		_release_player()
		return { "ok": true, "kind": "sealed_chamber_stele", "unsealed": opened_n, "caught": caught_n }
	_show_braille_tablet_modal(
		"SEALED CHAMBER STELE",
		"ANCIENT BRAILLE CHRONICLE · %d / 12" % caught_n,
		"TWELVE SEALS",
		body,
		"",
		"CLOSE",
		Callable(),
		func() -> void: _release_player()
	)
	return { "ok": true, "kind": "sealed_chamber_stele", "unsealed": opened_n, "caught": caught_n }


func _on_confirm_unseal(flavor: String) -> void:
	await _execute_unseal_sequence(flavor)
	_show_braille_tablet_modal(
		get_vault_title(),
		"SEAL PARTED · CHAMBER OPEN",
		str(get_config().get("braille_phrase", "OPEN")),
		"A distant rumbling shakes the earth! The heavy stone door of %s slides open!\n\nStep inside the ancient chamber now?" % get_vault_title(),
		"ENTER CHAMBER",
		"STEP BACK",
		func() -> void: _enter_regi_chamber(),
		func() -> void: _release_player()
	)


func _execute_unseal_sequence(flavor: String) -> void:
	var sid := regi_species_id.strip_edges().to_lower()
	if GameState != null:
		GameState.set_flag("regi_vault_unsealed_%s" % sid, true, false)
		GameState.set_flag("map_discovered_canon_%s" % sid, true, false)
	vault_unsealed.emit(sid)

	if AudioManager != null:
		AudioManager.play_sfx("sfx_wall_collapse", 0.02, -1.5)
		AudioManager.play_sfx("sfx_shrine_awaken", 0.01, -0.5)
		if AudioManager.has_method("play_cry"):
			AudioManager.call("play_cry", sid)

	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast("Somewhere nearby, a Braille door opened!", get_vault_title(), get_accent_color(), 3.2)

	# Animate the 3D HD-2D stone slab sliding down into the earth live!
	if not _3d_door_animated_open:
		_3d_door_animated_open = true
		if is_instance_valid(_3d_open_portal):
			_3d_open_portal.visible = true
		if is_instance_valid(_3d_beacon_light):
			_3d_beacon_light.light_color = get_accent_color()
			var ltw := create_tween()
			ltw.tween_property(_3d_beacon_light, "light_energy", 3.2, 0.30)
			ltw.tween_property(_3d_beacon_light, "light_energy", 2.05, 0.60)
		if is_instance_valid(_3d_seal_slab):
			var stw := create_tween()
			stw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			var base_x := _3d_seal_slab.position.x
			for step_i in range(6):
				var off_x := 0.06 if (step_i % 2 == 0) else -0.06
				stw.tween_property(_3d_seal_slab, "position:x", base_x + off_x, 0.05)
			stw.tween_property(_3d_seal_slab, "position:x", base_x, 0.04)
			stw.tween_property(_3d_seal_slab, "position:y", -1.45, 0.55)
			if DisplayServer.get_name().to_lower() != "headless":
				await stw.finished
			if is_instance_valid(_3d_seal_slab):
				_3d_seal_slab.visible = false
		elif DisplayServer.get_name().to_lower() != "headless" and is_inside_tree():
			await get_tree().create_timer(0.45).timeout
	queue_redraw()
	var _unused_f := flavor


func _enter_regi_chamber() -> void:
	var sid := regi_species_id.strip_edges().to_lower()
	var cur_scene_path := ""
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		cur_scene_path = get_tree().current_scene.scene_file_path
	if AudioManager != null:
		AudioManager.play_sfx("door_slide", 0.02, -1.0)
	vault_entered.emit(sid)
	if perform_scene_change and GameState != null:
		await GameState.enter_canon_legendary_domain(sid, cur_scene_path, global_position + exit_tile_offset, Vector2.DOWN, true)
	_release_player()


func _release_player() -> void:
	_close_modal_if_open()
	_busy = false
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null


func _close_modal_if_open() -> void:
	if is_instance_valid(_modal_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_modal_layer)
		_modal_layer.queue_free()
		_modal_layer = null


func _show_braille_tablet_modal(
	title_txt: String,
	subtitle_txt: String,
	braille_phrase: String,
	body_txt: String,
	accept_lbl: String,
	close_lbl: String,
	on_accept: Callable,
	on_close: Callable
) -> void:
	_close_modal_if_open()
	var layer := CanvasLayer.new()
	layer.name = "RegiBrailleTabletModal"
	layer.layer = 90
	add_child(layer)
	_modal_layer = layer
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(layer)

	var accent := get_accent_color()
	var sec := get_secondary_color()
	var visor := get_visor_dots()
	var fnt := MesozoicUIStyle.get_pixel_font()

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(root)

	# Subtle stone vignette backdrop
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.07, 0.42)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var outer := PanelContainer.new()
	outer.custom_minimum_size = Vector2(316.0, 146.0)
	outer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outer.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	center.add_child(outer)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	outer.add_child(vb)

	# Header bar with Title + Status
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var t_lbl := Label.new()
	t_lbl.text = title_txt.to_upper()
	t_lbl.add_theme_font_override("font", fnt)
	t_lbl.add_theme_font_size_override("font_size", 7)
	t_lbl.add_theme_color_override("font_color", sec)
	hdr.add_child(t_lbl)

	var spc := Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(spc)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle_txt.to_upper()
	sub_lbl.add_theme_font_override("font", fnt)
	sub_lbl.add_theme_font_size_override("font_size", 5)
	sub_lbl.add_theme_color_override("font_color", accent.lightened(0.28))
	hdr.add_child(sub_lbl)

	# Authentic Hoenn Carved-Stone Raised-Dot Braille Tablet Graphic!
	var stone_rect := TextureRect.new()
	stone_rect.texture = build_braille_tablet_texture(braille_phrase, visor, accent, sec, get_stone_tint(), is_unsealed())
	stone_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stone_rect.custom_minimum_size = Vector2(290.0, 38.0)
	stone_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vb.add_child(stone_rect)

	# Decoded Ancient Cipher Translation
	var body_lbl := Label.new()
	body_lbl.text = body_txt
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.custom_minimum_size = Vector2(290.0, 34.0)
	body_lbl.add_theme_font_override("font", fnt)
	body_lbl.add_theme_font_size_override("font_size", 6)
	body_lbl.add_theme_color_override("font_color", Color("#F5EFE4"))
	body_lbl.add_theme_constant_override("line_spacing", 2)
	vb.add_child(body_lbl)

	# Action buttons row
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	var hint_lbl := Label.new()
	hint_lbl.text = "[E / ENTER] Confirm  ·  [ESC] Close"
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.add_theme_font_override("font", fnt)
	hint_lbl.add_theme_font_size_override("font_size", 5)
	hint_lbl.add_theme_color_override("font_color", Color("#A8B8C8"))
	btn_row.add_child(hint_lbl)

	var accept_btn: Button = null
	if not accept_lbl.is_empty():
		accept_btn = Button.new()
		accept_btn.name = "BrailleAcceptBtn"
		accept_btn.text = accept_lbl
		accept_btn.custom_minimum_size = Vector2(84.0, 16.0)
		accept_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		accept_btn.add_theme_font_override("font", fnt)
		accept_btn.add_theme_font_size_override("font_size", 6)
		accept_btn.add_theme_color_override("font_color", Color("#FFF6DA"))
		accept_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
		accept_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		accept_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
		btn_row.add_child(accept_btn)

	var close_btn := Button.new()
	close_btn.name = "BrailleCloseBtn"
	close_btn.text = close_lbl if not close_lbl.is_empty() else "CLOSE"
	close_btn.custom_minimum_size = Vector2(68.0, 16.0)
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	close_btn.add_theme_font_override("font", fnt)
	close_btn.add_theme_font_size_override("font_size", 6)
	close_btn.add_theme_color_override("font_color", Color("#E6DCC6"))
	close_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 2.0, 6.0, 2.0))
	close_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 6.0, 2.0, 6.0, 2.0))
	close_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 6.0, 2.0, 6.0, 2.0))
	btn_row.add_child(close_btn)

	var opened_ms := Time.get_ticks_msec()
	var fired := [false]

	var do_accept := func() -> void:
		if fired[0]:
			return
		fired[0] = true
		_close_modal_if_open()
		if on_accept.is_valid():
			on_accept.call()

	var do_close := func() -> void:
		if fired[0]:
			return
		fired[0] = true
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -4.0)
		_close_modal_if_open()
		if on_close.is_valid():
			on_close.call()

	if accept_btn != null:
		accept_btn.pressed.connect(do_accept)
		accept_btn.call_deferred("grab_focus")
	else:
		close_btn.call_deferred("grab_focus")
	close_btn.pressed.connect(do_close)

	# Lightweight input listener attached to the modal so [E]/[Enter]/[Esc]/Controller work seamlessly
	var listener := _BrailleModalInputTrap.new()
	listener.opened_msec = opened_ms
	listener.accept_btn = accept_btn
	listener.close_btn = close_btn
	listener.on_accept_cb = do_accept
	listener.on_close_cb = do_close
	layer.add_child(listener)


class _BrailleModalInputTrap extends Node:
	var opened_msec: int = 0
	var accept_btn: Button = null
	var close_btn: Button = null
	var on_accept_cb: Callable = Callable()
	var on_close_cb: Callable = Callable()

	func _input(event: InputEvent) -> void:
		if Time.get_ticks_msec() - opened_msec < 160:
			return
		if event is InputEventKey:
			var k := event as InputEventKey
			if not k.pressed or k.echo:
				return
			if k.keycode in [KEY_ESCAPE, KEY_X, KEY_BACKSPACE]:
				get_viewport().set_input_as_handled()
				if on_close_cb.is_valid():
					on_close_cb.call()
			elif k.keycode in [KEY_LEFT, KEY_A] and is_instance_valid(accept_btn):
				get_viewport().set_input_as_handled()
				accept_btn.grab_focus()
			elif k.keycode in [KEY_RIGHT, KEY_D] and is_instance_valid(close_btn):
				get_viewport().set_input_as_handled()
				close_btn.grab_focus()
			elif k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				get_viewport().set_input_as_handled()
				if is_instance_valid(accept_btn) and (accept_btn.has_focus() or not is_instance_valid(close_btn) or not close_btn.has_focus()):
					if on_accept_cb.is_valid():
						on_accept_cb.call()
				elif on_close_cb.is_valid():
					on_close_cb.call()
		elif event is InputEventJoypadButton:
			var jb := event as InputEventJoypadButton
			if not jb.pressed:
				return
			if jb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				if on_close_cb.is_valid():
					on_close_cb.call()
			elif jb.button_index == JOY_BUTTON_DPAD_LEFT and is_instance_valid(accept_btn):
				get_viewport().set_input_as_handled()
				accept_btn.grab_focus()
			elif jb.button_index == JOY_BUTTON_DPAD_RIGHT and is_instance_valid(close_btn):
				get_viewport().set_input_as_handled()
				close_btn.grab_focus()
			elif jb.button_index == JOY_BUTTON_A:
				get_viewport().set_input_as_handled()
				if is_instance_valid(accept_btn) and (accept_btn.has_focus() or not is_instance_valid(close_btn) or not close_btn.has_focus()):
					if on_accept_cb.is_valid():
						on_accept_cb.call()
				elif on_close_cb.is_valid():
					on_close_cb.call()


static func build_braille_tablet_texture(
	phrase: String,
	visor_dots: Array,
	accent: Color,
	sec: Color,
	stone_tint: Color,
	is_open_state: bool
) -> ImageTexture:
	## Renders a crisp 290x38 pixel-art Hoenn Carved-Stone Braille Tablet showing:
	##   - Left & Right flanking 7-dot elemental Titan Braille visor crests
	##   - Center engraved stone field with real Grade-1 raised 2x3 Braille dot cells!
	const W := 290
	const H := 38
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var stone_bg := stone_tint.darkened(0.24)
	var stone_hi := stone_tint.lightened(0.18)
	var stone_lo := stone_tint.darkened(0.55)
	var ink := Color("#121018")
	var dot_lit := sec if is_open_state else accent.lightened(0.32)
	var dot_dim := stone_tint.darkened(0.36)

	for y in range(H):
		for x in range(W):
			if x == 0 or x == W - 1 or y == 0 or y == H - 1:
				img.set_pixel(x, y, ink)
			elif x == 1 or y == 1:
				img.set_pixel(x, y, stone_hi)
			elif x == W - 2 or y == H - 2:
				img.set_pixel(x, y, stone_lo)
			else:
				var noise := ((x * 19 + y * 37) ^ (x * 7)) % 17
				var col := stone_bg
				if noise == 0:
					col = stone_hi.darkened(0.10)
				elif noise == 1:
					col = stone_lo.lightened(0.10)
				img.set_pixel(x, y, col)

	# Carved inner recessed border line
	for x in range(4, W - 4):
		img.set_pixel(x, 4, stone_lo)
		img.set_pixel(x, H - 5, stone_hi)
	for y in range(4, H - 4):
		img.set_pixel(4, y, stone_lo)
		img.set_pixel(W - 5, y, stone_hi)

	# Helper to stamp a crisp 3x3 beveled raised stone Braille dot
	var stamp_dot := func(cx: int, cy: int, lit: bool, bright_col: Color) -> void:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var px := cx + dx
				var py := cy + dy
				if px <= 2 or px >= W - 3 or py <= 2 or py >= H - 3:
					continue
				if abs(dx) == 1 and abs(dy) == 1:
					continue
				if lit:
					if dx == 0 and dy == 0:
						img.set_pixel(px, py, Color("#FFFDF4") if is_open_state else bright_col.lightened(0.35))
					elif dy < 0 or dx < 0:
						img.set_pixel(px, py, bright_col)
					else:
						img.set_pixel(px, py, accent.darkened(0.28))
				else:
					img.set_pixel(px, py, dot_dim if (dx == 0 and dy == 0) else stone_lo)

	# Flanking 7-dot Titan Braille Crests (Left at x=12..34, Right at x=W-34..W-12)
	for side_x in [14, W - 32]:
		for d_entry in visor_dots:
			if d_entry is Array and (d_entry as Array).size() >= 2:
				var gx := int((d_entry as Array)[0])
				var gy := int((d_entry as Array)[1])
				stamp_dot.call(side_x + gx * 5, 11 + gy * 7, true, dot_lit)

	# Center real Grade-1 Braille phrase rendered in authentic 2x3 raised-dot cells!
	var up := phrase.strip_edges().to_upper()
	var char_step := 13
	var total_w := maxi(1, up.length()) * char_step - 4
	var start_x := int((W - total_w) / 2)
	for i in range(up.length()):
		var ch := up.substr(i, 1)
		var mask := int(BRAILLE_ALPHA.get(ch, 0))
		var bx := start_x + i * char_step
		for row in range(3):
			for col_i in range(2):
				var bit_idx := row + col_i * 3
				var is_on := (mask & (1 << bit_idx)) != 0
				if ch != " ":
					stamp_dot.call(bx + col_i * 5, 11 + row * 7, is_on, dot_lit)

	return ImageTexture.create_from_image(img)


static func build_lintel_visor_texture(visor_dots: Array, accent: Color, sec: Color, _stone_tint: Color, opened: bool, caught: bool) -> ImageTexture:
	## Transparent carved-in-stone 48x20 Braille visor inlay (zero pasted-on gray box!).
	## Renders subtle dark chiseled dot sockets + glowing elemental Braille dots directly on the biome rock.
	const W := 48
	const H := 20
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var chisel := Color(0.06, 0.05, 0.08, 0.72)
	var glow := Color("#FFE074") if caught else (sec if opened else accent)
	# Subtle weathered chiseled horizontal hairline border framing the 7-dot glyph
	for x in range(10, W - 10):
		if ((x * 13) % 7) != 0:
			img.set_pixel(x, 2, Color(0.06, 0.05, 0.08, 0.42))
			img.set_pixel(x, H - 3, Color(0.06, 0.05, 0.08, 0.42))
	# Center 7-dot Braille crest carved directly into stone
	for d_entry in visor_dots:
		if d_entry is Array and (d_entry as Array).size() >= 2:
			var gx := int((d_entry as Array)[0])
			var gy := int((d_entry as Array)[1])
			var cx := 15 + gx * 6
			var cy := 5 + gy * 5
			# Dark chiseled socket rim
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var px := cx + dx
					var py := cy + dy
					if px <= 0 or px >= W - 1 or py <= 0 or py >= H - 1:
						continue
					var manh := absi(dx) + absi(dy)
					if manh == 2:
						img.set_pixel(px, py, chisel)
					elif manh == 1:
						img.set_pixel(px, py, glow)
					elif manh == 0:
						img.set_pixel(px, py, Color("#FFFDF4") if opened else glow.lightened(0.32))
	return ImageTexture.create_from_image(img)


static func build_door_seal_texture(accent: Color, sec: Color, _stone_tint: Color) -> ImageTexture:
	## Transparent carved-in-stone 48x24 Braille rune door engraving (blends straight into biome masonry!).
	const W := 48
	const H := 24
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var chisel := Color(0.05, 0.04, 0.07, 0.72)
	var dim_socket := Color(0.05, 0.04, 0.07, 0.46)
	var lit := accent.lightened(0.18)
	var core := sec.lightened(0.22)
	# Weathered recessed hairline frame etched into the stone slab
	for x in range(3, W - 3):
		if ((x * 11) % 9) != 0:
			img.set_pixel(x, 2, Color(0.05, 0.04, 0.07, 0.45))
			img.set_pixel(x, H - 3, Color(0.05, 0.04, 0.07, 0.45))
	# Stamp 4 carved ancient 2x3 Braille rune columns directly on the rock face!
	var masks := [27, 19, 30, 29]
	for idx in range(4):
		var bx := 6 + idx * 10
		var m := int(masks[idx])
		for r in range(3):
			for c in range(2):
				var on := (m & (1 << (r + c * 3))) != 0
				var cx := bx + c * 4
				var cy := 6 + r * 6
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var px := cx + dx
						var py := cy + dy
						if px < 1 or px >= W - 1 or py < 1 or py >= H - 1:
							continue
						var manh := absi(dx) + absi(dy)
						if on:
							if manh == 0:
								img.set_pixel(px, py, core)
							elif manh == 1:
								img.set_pixel(px, py, lit)
							else:
								img.set_pixel(px, py, chisel)
						elif manh == 0:
							img.set_pixel(px, py, dim_socket)
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	# Clean 2D fallback silhouette (hidden automatically when HD2DOverworldStage is mounted)
	var opened := is_unsealed()
	var caught := is_caught()
	var accent := get_accent_color()
	var sec := get_secondary_color()
	var stone := get_stone_tint()
	var pulse := 0.55 + 0.45 * sin(_anim_t * 3.2)
	if vault_kind == "sealed_chamber_stele":
		draw_rect(Rect2(-9.0, -24.0, 18.0, 28.0), stone, true)
		draw_rect(Rect2(-9.0, -24.0, 18.0, 28.0), Color("#14121C"), false, 1.0)
		for row in range(3):
			draw_circle(Vector2(-3.0, -18.0 + float(row) * 5.0), 1.5, Color(sec.r, sec.g, sec.b, 0.7 + 0.25 * pulse))
			draw_circle(Vector2(3.0, -18.0 + float(row) * 5.0), 1.5, Color(accent.r, accent.g, accent.b, 0.7 + 0.25 * pulse))
		return
	draw_rect(Rect2(-19.0, -32.0, 38.0, 38.0), stone, true)
	draw_rect(Rect2(-19.0, -32.0, 38.0, 38.0), Color("#14121C"), false, 1.5)
	var door_col := Color(accent.r, accent.g, accent.b, 0.35 + 0.25 * pulse) if opened else stone.darkened(0.32)
	draw_rect(Rect2(-10.0, -18.0, 20.0, 24.0), door_col, true)
	draw_rect(Rect2(-10.0, -18.0, 20.0, 24.0), Color("#FFD868") if caught else accent, false, 1.0)
