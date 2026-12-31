extends Node

## Amber Epoch — Complete 32-Gag Easter-Egg & Systemic Reactive Encounter Manager
## (res://autoload/GagEncounterManager.gd).
## Loads res://data/overworld_gags.json (32 canonical gag_id entries), persists one-time
## and tracked flags in GameState.gag_flags, renders carved-basalt & aged-bronze
## TEXTURE_FILTER_NEAREST modals/props, uses official ₽ Pokédollars, and drives:
##   - 8 World & NPC Staples: tech_is_incredible, ginkgo_words_echoed, lucky_vending_machine,
##     comfy_sandals_rookie, clueless_nesting_caretaker, cursed_fusion_fan_club,
##     time_lost_hiker, mirror_match_doppelganger
##   - 4 Systemic Player-Reactive Gags: soft_reset_deja_vu, overleveled_flex,
##     nickname_easter_egg, idle_partner_antics

signal gag_triggered(gag_id: String, details: Dictionary)
signal vending_purchase_completed(drink_id: String, got_bonus: bool, price: int)
signal indoor_item_blocked(item_id: String, message: String)
signal mirror_match_requested(battle_context: Dictionary)
signal nickname_reaction_shown(nickname: String, reaction_text: String)

const GAGS_DATA_PATH: String = "res://data/overworld_gags.json"
const TYPES_DATA_PATH: String = "res://data/types.json"
const VENDING_UI_SCENE_PATH: String = "res://ui/VendingMachineUI.tscn"
const VENDING_UI_SCRIPT: Script = preload("res://ui/vending_machine_ui.gd")

const BLOCKED_INDOOR_ITEMS: Array = [
	"bicycle",
	"paleo_bike",
	"old_paleo_rod",
	"good_paleo_rod",
	"super_paleo_rod",
	"fishing_rod",
	"bone_flute",
]

const CONTRASTING_TYPE_PAIRS: Array[Array] = [
	["fire", "water"],
	["fire", "ice"],
	["fire", "grass"],
	["rock", "bug"],
	["rock", "ice"],
	["grass", "ice"],
	["grass", "bug"],
	["dragon", "ice"],
	["ground", "ice"],
	["electric", "ground"],
	["ghost", "normal"],
	["psychic", "dark"],
]

var _gags_by_id: Dictionary = {}
var _gags_order: Array[String] = []
var _type_chart: Dictionary = {}
var _loaded: bool = false
var _rng := RandomNumberGenerator.new()

var _active_dialogue_layer: CanvasLayer = null
var _active_dialogue_player: OverworldPlayer = null
var _active_dialogue_lines: PackedStringArray = PackedStringArray()
var _active_dialogue_idx: int = 0
var _active_dialogue_body: Label = null
var _active_dialogue_done_cb: Callable = Callable()
var _active_dialogue_lockout: float = 0.0

var _active_vending_layer: CanvasLayer = null
var _active_vending_player: OverworldPlayer = null
var _active_echo_layer: CanvasLayer = null
var _active_echo_tween: Tween = null
var _active_nickname_layer: CanvasLayer = null
var _active_nickname_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	ensure_loaded()


func _exit_tree() -> void:
	close_active_overlays()


func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_gags_by_id.clear()
	_gags_order.clear()
	if FileAccess.file_exists(GAGS_DATA_PATH):
		var raw := FileAccess.get_file_as_string(GAGS_DATA_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			var arr: Variant = (parsed as Dictionary).get("gags", [])
			if arr is Array:
				for item in (arr as Array):
					if item is Dictionary:
						var gd: Dictionary = (item as Dictionary).duplicate(true)
						var gid := str(gd.get("gag_id", "")).strip_edges().to_lower()
						if not gid.is_empty() and not _gags_by_id.has(gid):
							_gags_by_id[gid] = gd
							_gags_order.append(gid)
	if FileAccess.file_exists(TYPES_DATA_PATH):
		var tp: Variant = JSON.parse_string(FileAccess.get_file_as_string(TYPES_DATA_PATH))
		if tp is Dictionary:
			_type_chart = ((tp as Dictionary).get("chart", {}) as Dictionary).duplicate(true)


func get_gag_count() -> int:
	ensure_loaded()
	return _gags_order.size()


func get_all_gag_ids() -> Array[String]:
	ensure_loaded()
	return _gags_order.duplicate()


func get_all_gags() -> Array[Dictionary]:
	ensure_loaded()
	var out: Array[Dictionary] = []
	for gid in _gags_order:
		out.append((_gags_by_id[gid] as Dictionary).duplicate(true))
	return out


func get_gag(gag_id: String) -> Dictionary:
	ensure_loaded()
	var key := gag_id.strip_edges().to_lower()
	if _gags_by_id.has(key):
		return (_gags_by_id[key] as Dictionary).duplicate(true)
	return {}


func has_gag(gag_id: String) -> bool:
	ensure_loaded()
	return _gags_by_id.has(gag_id.strip_edges().to_lower())


func is_gag_flagged(gag_id: String) -> bool:
	if GameState == null:
		return false
	return GameState.has_gag_flag(gag_id)


func mark_gag_flagged(gag_id: String, value: Variant = true, save_now: bool = false) -> void:
	var key := gag_id.strip_edges().to_lower()
	if GameState != null:
		GameState.set_gag_flag(key, value, save_now)
	gag_triggered.emit(key, { "value": value })


func close_active_overlays() -> void:
	if is_instance_valid(_active_dialogue_layer):
		MesozoicUIStyle.unregister_active_dialogue(_active_dialogue_layer)
		_active_dialogue_layer.queue_free()
	_active_dialogue_layer = null
	if is_instance_valid(_active_dialogue_player):
		_active_dialogue_player.set_movement_locked(false)
	_active_dialogue_player = null
	_active_dialogue_done_cb = Callable()

	if is_instance_valid(_active_vending_layer):
		_active_vending_layer.queue_free()
	_active_vending_layer = null
	if is_instance_valid(_active_vending_player):
		_active_vending_player.set_movement_locked(false)
	_active_vending_player = null

	if is_instance_valid(_active_echo_tween):
		_active_echo_tween.kill()
	_active_echo_tween = null
	if is_instance_valid(_active_echo_layer):
		_active_echo_layer.queue_free()
	_active_echo_layer = null

	if is_instance_valid(_active_nickname_tween):
		_active_nickname_tween.kill()
	_active_nickname_tween = null
	if is_instance_valid(_active_nickname_layer):
		_active_nickname_layer.queue_free()
	_active_nickname_layer = null


func _process(delta: float) -> void:
	if _active_dialogue_lockout > 0.0:
		_active_dialogue_lockout = maxf(0.0, _active_dialogue_lockout - delta)


func _input(event: InputEvent) -> void:
	if is_instance_valid(_active_dialogue_layer):
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			return
		if _active_dialogue_lockout > 0.0:
			return
		var advance := (
			event.is_action_pressed("ui_accept")
			or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
			or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z])
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
		)
		if advance:
			get_viewport().set_input_as_handled()
			_advance_gag_dialogue()
			return
	if is_instance_valid(_active_vending_layer):
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			close_vending_machine()
			return


# ==============================================================================
# 1. GLOBAL INDOOR ITEM GUARD (`ginkgo_words_echoed`)
# ==============================================================================

func get_indoor_guard_message() -> String:
	var g := get_gag("ginkgo_words_echoed")
	var lines: Variant = g.get("dialogue_lines", [])
	if lines is Array and not (lines as Array).is_empty():
		return str((lines as Array)[0])
	return "Prof. von Valencius's words echoed... There's a time and place for everything, but not inside here!"


func is_item_blocked_indoors(item_id: String) -> bool:
	var clean := item_id.strip_edges().to_lower()
	return BLOCKED_INDOOR_ITEMS.has(clean)


func check_indoor_item_guard(item_id: String, player_node: OverworldPlayer = null, show_box: bool = true, indoors_override: int = -1) -> Dictionary:
	var clean := item_id.strip_edges().to_lower()
	if not is_item_blocked_indoors(clean):
		return { "blocked": false, "item_id": clean, "message": "" }

	var p := player_node
	if p == null and is_inside_tree() and get_tree() != null:
		var raw_p := get_tree().get_first_node_in_group("player")
		if raw_p is OverworldPlayer:
			p = raw_p as OverworldPlayer

	var indoors := false
	if indoors_override >= 0:
		indoors = (indoors_override == 1)
	elif is_instance_valid(p):
		indoors = p.is_in_indoor_scene()
	elif is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		var cs := get_tree().current_scene
		indoors = (cs is BuildingInterior or cs.is_in_group("building_interiors"))

	if not indoors:
		return { "blocked": false, "item_id": clean, "message": "" }

	var msg := get_indoor_guard_message()
	mark_gag_flagged("ginkgo_words_echoed", true, false)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
	if show_box:
		show_ginkgo_echo_box(msg)
	indoor_item_blocked.emit(clean, msg)
	return { "blocked": true, "item_id": clean, "message": msg }


func show_ginkgo_echo_box(message: String = "", duration_sec: float = 3.2) -> CanvasLayer:
	var msg := message if not message.is_empty() else get_indoor_guard_message()
	if is_instance_valid(_active_echo_tween):
		_active_echo_tween.kill()
	if is_instance_valid(_active_echo_layer):
		_active_echo_layer.queue_free()

	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	var cl := CanvasLayer.new()
	cl.name = "GinkgoEchoGuardBox"
	cl.layer = 96
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)
	_active_echo_layer = cl

	var panel := PanelContainer.new()
	panel.name = "GinkgoEchoPanel"
	panel.position = Vector2(12.0, 174.0)
	panel.size = Vector2(360.0, 56.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
	cl.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 7)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait("prof_valencia")
	if p_tex != null:
		var pf := PanelContainer.new()
		pf.custom_minimum_size = Vector2(40.0, 40.0)
		pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pf.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(2, 2, Color("#8C6239")))
		hbox.add_child(pf)
		var pr := TextureRect.new()
		pr.texture = p_tex
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pf.add_child(pr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hbox.add_child(vb)

	var spk := Label.new()
	spk.text = "PROF. VON VALENCIUS"
	spk.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	spk.add_theme_font_size_override("font_size", 8)
	spk.add_theme_color_override("font_color", Color("#F4A236"))
	vb.add_child(spk)

	var body := Label.new()
	body.name = "GinkgoEchoLabel"
	body.text = msg
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	body.add_theme_font_size_override("font_size", 6)
	body.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(body)

	var close_echo := func() -> void:
		if is_instance_valid(cl):
			cl.queue_free()
		if _active_echo_layer == cl:
			_active_echo_layer = null
	var tw := cl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_echo_tween = tw
	tw.tween_interval(maxf(0.8, duration_sec))
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(close_echo)
	HD2DDialogueBox.attach_dismiss_on_confirm(cl, tw, close_echo)
	return cl


# ==============================================================================
# 2. LUCKY VENDING MACHINE (`lucky_vending_machine`)
# ==============================================================================

func get_vending_drinks() -> Array[Dictionary]:
	var g := get_gag("lucky_vending_machine")
	var meta: Dictionary = g.get("meta", {}) as Dictionary
	var raw: Variant = meta.get("drinks", [])
	var out: Array[Dictionary] = []
	if raw is Array:
		for d in (raw as Array):
			if d is Dictionary:
				out.append((d as Dictionary).duplicate(true))
	if out.is_empty():
		out = [
			{ "id": "fresh_water", "name": "Fresh Water", "price": 200, "heal": 50 },
			{ "id": "soda_pop", "name": "Volcanic Soda Pop", "price": 300, "heal": 60 },
			{ "id": "amber_lemonade", "name": "Cycad Lemonade", "price": 350, "heal": 80 },
		]
	return out


func purchase_vending_drink(drink_id: String, force_bonus_roll: int = -1) -> Dictionary:
	## force_bonus_roll: -1 = normal 10% roll, 0 = force normal, 1 = force lucky bonus 2nd drink!
	var clean := drink_id.strip_edges().to_lower()
	var drinks := get_vending_drinks()
	var chosen: Dictionary = {}
	for d in drinks:
		if str(d.get("id", "")).to_lower() == clean:
			chosen = d
			break
	if chosen.is_empty():
		return { "ok": false, "reason": "unknown_drink" }
	var price := int(chosen.get("price", 200))
	var d_name := str(chosen.get("name", "Fresh Water"))
	if GameState == null or GameState.wallet < price:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
		return { "ok": false, "reason": "insufficient_funds", "price": price, "message": "Not enough Pokédollars! Need %s." % GameState.format_pokedollars(price) }

	GameState.spend_currency(price, false)
	var bonus_chance := float(((get_gag("lucky_vending_machine").get("meta", {}) as Dictionary).get("bonus_chance", 0.10)))
	var got_bonus := false
	if force_bonus_roll == 1:
		got_bonus = true
	elif force_bonus_roll == 0:
		got_bonus = false
	else:
		got_bonus = (_rng.randf() < bonus_chance)

	var qty := 2 if got_bonus else 1
	GameState.bag[clean] = int(GameState.bag.get(clean, 0)) + qty
	mark_gag_flagged("lucky_vending_machine", true, false)

	if AudioManager != null:
		if got_bonus:
			AudioManager.play_sfx("shiny_chime", 0.02, -1.0)
		else:
			AudioManager.play_sfx("item_pickup", 0.02, -2.0)

	var msg := (
		"CLANG! ♪ Lucky rattle! Dispensed %s + 1 FREE BONUS %s!" % [d_name, d_name]
		if got_bonus
		else "Clunk! Dispensed 1x %s (%s). Stored in Bag -> Meds." % [d_name, GameState.format_pokedollars(price)]
	)
	vending_purchase_completed.emit(clean, got_bonus, price)
	var out := {
		"ok": true,
		"drink_id": clean,
		"drink_name": d_name,
		"price": price,
		"qty": qty,
		"got_bonus": got_bonus,
		"message": msg,
	}
	_sync_active_vending_ui(out)
	return out


func _sync_active_vending_ui(res: Dictionary) -> void:
	if not is_instance_valid(_active_vending_layer):
		return
	if _active_vending_layer.has_method("apply_dispense_result"):
		_active_vending_layer.call("apply_dispense_result", res)
		return
	var wallet_lbl := _active_vending_layer.find_child("VendingWalletLabel", true, false) as Label
	if wallet_lbl != null and GameState != null:
		wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	var status_lbl := _active_vending_layer.find_child("VendingStatusLabel", true, false) as Label
	if status_lbl != null:
		status_lbl.text = str(res.get("message", ""))
		if bool(res.get("got_bonus", false)):
			status_lbl.add_theme_color_override("font_color", Color("#5CE187"))
		elif bool(res.get("ok", false)):
			status_lbl.add_theme_color_override("font_color", Color("#FFE082"))
		else:
			status_lbl.add_theme_color_override("font_color", Color("#F07474"))


func open_lucky_vending_machine(player_node: OverworldPlayer = null, location_label: String = "Port Nautilus") -> CanvasLayer:
	close_vending_machine()
	_active_vending_player = player_node
	if is_instance_valid(_active_vending_player):
		_active_vending_player.set_movement_locked(true)

	var vm: CanvasLayer = null
	if ResourceLoader.exists(VENDING_UI_SCENE_PATH):
		var ps := ResourceLoader.load(VENDING_UI_SCENE_PATH) as PackedScene
		if ps != null:
			vm = ps.instantiate() as CanvasLayer
	if vm == null:
		vm = VENDING_UI_SCRIPT.new() as CanvasLayer
	vm.call(
		"configure",
		location_label,
		get_vending_drinks(),
		func(did: String) -> Dictionary: return purchase_vending_drink(did, -1),
		Callable(self, "close_vending_machine")
	)
	add_child(vm)
	_active_vending_layer = vm
	return vm


func close_vending_machine() -> void:
	if is_instance_valid(_active_vending_layer):
		_active_vending_layer.queue_free()
	_active_vending_layer = null
	if is_instance_valid(_active_vending_player):
		_active_vending_player.set_movement_locked(false)
	_active_vending_player = null


# ==============================================================================
# 3. CURSED FUSION FAN CLUB (`cursed_fusion_fan_club`)
# ==============================================================================

func _compute_max_weakness_mult(types_arr: Array) -> Dictionary:
	ensure_loaded()
	var best_mult := 1.0
	var best_atk := ""
	var norm_def: Array[String] = []
	for t in types_arr:
		var s := str(t).strip_edges().capitalize()
		if not s.is_empty() and not norm_def.has(s):
			norm_def.append(s)
	if norm_def.is_empty():
		return { "mult": 1.0, "type": "" }
	for atk_t in _type_chart.keys():
		var row: Dictionary = _type_chart[atk_t] as Dictionary
		var m := 1.0
		for dt in norm_def:
			m *= float(row.get(dt, 1.0))
		if m > best_mult:
			best_mult = m
			best_atk = str(atk_t)
	return { "mult": best_mult, "type": best_atk }


func inspect_party_for_cursed_fusion(party_list: Array = []) -> Dictionary:
	var src: Array = party_list if not party_list.is_empty() else (GameState.party if GameState != null else [])
	for mon_raw in src:
		if not (mon_raw is Dictionary):
			continue
		var mon: Dictionary = mon_raw as Dictionary
		if bool(mon.get("is_egg", false)):
			continue
		var is_fused := bool(mon.get("is_fused", false)) or bool(mon.get("is_triple_fused", false)) or not str(mon.get("head_species_id", "")).is_empty()
		if not is_fused:
			continue
		var types_raw: Variant = mon.get("types", [])
		var types_arr: Array = types_raw if types_raw is Array else []
		var disp := str(mon.get("nickname", mon.get("display_name", str(mon.get("species_id", "Fusion")).capitalize())))
		# Check 1: True 4x elemental weakness
		var wk := _compute_max_weakness_mult(types_arr)
		if float(wk["mult"]) >= 3.9:
			return {
				"matched": true,
				"creature_name": disp,
				"reason": "4x %s weakness" % str(wk["type"]),
				"creature": mon,
			}
		# Check 2: Contrasting elemental pairs (e.g. Fire/Water, Fire/Ice, Grass/Fire)
		var lower_types: Array[String] = []
		for t in types_arr:
			lower_types.append(str(t).strip_edges().to_lower())
		for pair in CONTRASTING_TYPE_PAIRS:
			if lower_types.has(str(pair[0])) and lower_types.has(str(pair[1])):
				return {
					"matched": true,
					"creature_name": disp,
					"reason": "%s/%s elemental paradox" % [str(pair[0]).capitalize(), str(pair[1]).capitalize()],
					"creature": mon,
				}
		# Check 3: Wild tier mismatch (e.g., starter/bug/small species fused with Apex/Dragon/Triple)
		var head_id := str(mon.get("head_species_id", "")).to_lower()
		var body_id := str(mon.get("body_species_id", "")).to_lower()
		var is_triple := bool(mon.get("is_triple_fused", false))
		if is_triple or (head_id != body_id and (head_id in ["trilobug", "microrapt", "kindlony", "finnyx", "cycylo"] or body_id in ["trilobug", "microrapt"])):
			return {
				"matched": true,
				"creature_name": disp,
				"reason": "gloriously mismatched genome splice",
				"creature": mon,
			}
	return { "matched": false, "creature_name": "", "reason": "" }


func interact_cursed_fusion_fan_club(player_node: OverworldPlayer = null) -> Dictionary:
	var already := is_gag_flagged("cursed_fusion_fan_club")
	if already:
		var lines := PackedStringArray([
			"The Cursed Fusion Fan Club still frames a sketch of your legendary splice on our wall!",
			"Keep pushing the limits of paleogenetics—the weirder the weakness chart, the better!"
		])
		show_gag_dialogue("CLUB PRESIDENT ORLO", lines, "splicer_geek", player_node)
		return { "rewarded": false, "already_claimed": true }

	var check := inspect_party_for_cursed_fusion()
	if bool(check.get("matched", false)):
		mark_gag_flagged("cursed_fusion_fan_club", true, false)
		if GameState != null:
			GameState.bag["primal_fang"] = int(GameState.bag.get("primal_fang", 0)) + 1
			GameState.bag["dna_splicer"] = int(GameState.bag.get("dna_splicer", 0)) + 1
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		var cname := str(check.get("creature_name", "your fusion"))
		var reason := str(check.get("reason", "mismatched fusion"))
		var lines := PackedStringArray([
			"BY THE AMBER CORE!! Look at that gloriously unhinged DNA splice—%s!" % cname,
			"A genuine %s?! It brings tears to my goggles! Take this Primal Fang Relic & DNA Splicer!" % reason,
			"Received 1x Primal Fang (Paleo-Relic) and 1x DNA Splicer!"
		])
		show_gag_dialogue("CLUB PRESIDENT ORLO", lines, "splicer_geek", player_node)
		return { "rewarded": true, "already_claimed": false, "creature_name": cname, "reason": reason }

	var ask_lines := PackedStringArray([
		"Welcome to the Cursed Fusion Fan Club! We celebrate the most chaotic, lopsided fusions in the Kindle Isles!",
		"Bring a fused partner with a 4x elemental weakness or clashing elements in your active party, and I'll reward you with a rare Paleo-Relic & DNA Splicer!"
	])
	show_gag_dialogue("CLUB PRESIDENT ORLO", ask_lines, "splicer_geek", player_node)
	return { "rewarded": false, "already_claimed": false }


# ==============================================================================
# 4. TIME-LOST HIKER (`time_lost_hiker`)
# ==============================================================================

func interact_time_lost_hiker(player_node: OverworldPlayer = null) -> Dictionary:
	var already := is_gag_flagged("time_lost_hiker")
	if not already:
		mark_gag_flagged("time_lost_hiker", true, false)
		if GameState != null:
			GameState.bag["escape_rope"] = int(GameState.bag.get("escape_rope", 0)) + 1
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		var lines := PackedStringArray([
			"Whoa there, youngster! I took one wrong turn inside Mt. Moon—or was it Victory Road?—and suddenly the lizards are forty feet tall!",
			"Here, take my spare Escape Rope before you get turned around too, and watch out for Zubats in these caves!",
			"Received 1x Escape Rope! (Placed in Bag -> Meds/Field Supplies.)"
		])
		show_gag_dialogue("HIKER BRAMBLE", lines, "ruin_maniac", player_node)
		return { "gifted": true, "item_id": "escape_rope" }

	var repeat_lines := PackedStringArray([
		"Still haven't found Cerulean City... Wait, did that boulder just roar at me? Watch out for Zubats!"
	])
	show_gag_dialogue("HIKER BRAMBLE", repeat_lines, "ruin_maniac", player_node)
	return { "gifted": false, "item_id": "" }


# ==============================================================================
# 5. SILENT MIRROR-MATCH DOPPELGANGER (`mirror_match_doppelganger`)
# ==============================================================================

func build_mirror_match_party(source_party: Array = []) -> Array[Dictionary]:
	var src: Array = source_party if not source_party.is_empty() else (GameState.party if GameState != null else [])
	var clones: Array[Dictionary] = []
	for raw_mon in src:
		if not (raw_mon is Dictionary):
			continue
		var m: Dictionary = (raw_mon as Dictionary).duplicate(true)
		if bool(m.get("is_egg", false)):
			continue
		var m_hp := maxi(1, int(m.get("max_hp", 40)))
		m["hp"] = m_hp
		m["status"] = ""
		m["is_mirror_clone"] = true
		clones.append(m)
	if clones.is_empty() and GameState != null:
		var fallback := GameState.create_creature("kindlony", 50)
		clones.append(fallback)
	return clones


func build_mirror_match_context(source_party: Array = []) -> Dictionary:
	var roster := build_mirror_match_party(source_party)
	var avg_lv := 50
	if not roster.is_empty():
		var tot := 0
		for r in roster:
			tot += int(r.get("level", 50))
		avg_lv = maxi(5, int(tot / roster.size()))
	return {
		"mode": "trainer",
		"trainer_id": "gag_mirror_match_doppelganger",
		"trainer_name": "SILENT DOPPELGANGER",
		"trainer_class": "MIRROR ECHO",
		"party_roster": roster,
		"is_mirror_match": true,
		"is_boss_battle": true,
		"arena_theme": "ruins",
		"habitat_id": "obsidian_peak",
		"prize_money": maxi(2400, avg_lv * 80),
		"battle_bgm": "battle_champion",
		"pre_battle_line": "...",
		"post_battle_win_line": "... ...!",
	}


func interact_mirror_match_doppelganger(player_node: OverworldPlayer = null, launch_scene: bool = true) -> Dictionary:
	mark_gag_flagged("mirror_match_doppelganger", true, false)
	var ctx := build_mirror_match_context()
	var lines := PackedStringArray([
		"...",
		"(The silent figure mirrors your exact stance—and reaches for the exact same Pokeballs on its belt!)"
	])
	var on_done := func() -> void:
		mirror_match_requested.emit(ctx)
		if launch_scene and GameState != null and is_inside_tree():
			GameState.launch_battle(ctx, player_node, "res://scenes/arena_battle.tscn")
	show_gag_dialogue("???", lines, "player_male", player_node, on_done)
	return ctx


# ==============================================================================
# 6. SYSTEMIC: SOFT-RESET DÉJÀ VU (`soft_reset_deja_vu`)
# ==============================================================================

func record_load_near_static_encounter(encounter_id: String, distance_tiles: float, is_unresolved: bool, zone_id: String = "") -> int:
	var eid := encounter_id.strip_edges().to_lower()
	if GameState == null or eid.is_empty():
		return 0
	if not is_unresolved or distance_tiles > 3.0:
		if str(GameState.soft_reset_meta.get("encounter_id", "")).to_lower() == eid:
			clear_soft_reset_counter(eid)
		return 0

	var prev_id := str(GameState.soft_reset_meta.get("encounter_id", "")).to_lower()
	var prev_cnt := int(GameState.soft_reset_meta.get("reload_count", 0))
	var new_cnt := (prev_cnt + 1) if prev_id == eid else 1
	GameState.soft_reset_meta = {
		"encounter_id": eid,
		"reload_count": new_cnt,
		"zone_id": zone_id.strip_edges().to_lower(),
	}
	if new_cnt >= 3:
		mark_gag_flagged("soft_reset_deja_vu", new_cnt, false)
	return new_cnt


func is_soft_reset_deja_vu_active(encounter_id: String = "") -> bool:
	if GameState == null:
		return false
	var cnt := int(GameState.soft_reset_meta.get("reload_count", 0))
	if cnt < 3:
		return false
	if encounter_id.is_empty():
		return true
	return str(GameState.soft_reset_meta.get("encounter_id", "")).to_lower() == encounter_id.strip_edges().to_lower()


func get_soft_reset_deja_vu_line(encounter_id: String, fallback_line: String) -> String:
	if is_soft_reset_deja_vu_active(encounter_id):
		var g := get_gag("soft_reset_deja_vu")
		var lines: Variant = g.get("dialogue_lines", [])
		if lines is Array and not (lines as Array).is_empty():
			return str((lines as Array)[0])
		return "Whoa... serious déjà vu. Haven't you stood right there already?"
	return fallback_line


func clear_soft_reset_counter(encounter_id: String = "") -> void:
	if GameState == null:
		return
	if encounter_id.is_empty() or str(GameState.soft_reset_meta.get("encounter_id", "")).to_lower() == encounter_id.strip_edges().to_lower():
		GameState.soft_reset_meta.clear()


func on_zone_changed_reset_deja_vu(new_zone_id: String) -> void:
	if GameState == null or GameState.soft_reset_meta.is_empty():
		return
	var tracked_zone := str(GameState.soft_reset_meta.get("zone_id", "")).to_lower()
	if not tracked_zone.is_empty() and tracked_zone != new_zone_id.strip_edges().to_lower():
		GameState.soft_reset_meta.clear()


# ==============================================================================
# 7. SYSTEMIC: OVERLEVELED FLEX (`overleveled_flex`)
# ==============================================================================

func check_trial_1_overleveled_flex(trial_id: String, party_list: Array = []) -> Dictionary:
	var tid := trial_id.strip_edges().to_lower()
	if not (tid in ["trial_01_taro", "fernhollow_trial", "ochrebasin_trial"]):
		return { "triggered": false, "max_level": 0, "lines": PackedStringArray() }
	if is_gag_flagged("overleveled_flex"):
		return { "triggered": false, "max_level": 0, "lines": PackedStringArray() }

	var src: Array = party_list if not party_list.is_empty() else (GameState.party if GameState != null else [])
	var max_lv := 0
	for m_raw in src:
		if m_raw is Dictionary and not bool((m_raw as Dictionary).get("is_egg", false)):
			max_lv = maxi(max_lv, int((m_raw as Dictionary).get("level", 1)))
	if max_lv < 25:
		return { "triggered": false, "max_level": max_lv, "lines": PackedStringArray() }

	mark_gag_flagged("overleveled_flex", true, false)
	var lines := PackedStringArray([
		"Whoa—hold everything! Is that a Lv.%d powerhouse in your squad?!" % max_lv,
		"Did you clear out the entire Triassic Basin before coming here?!"
	])
	return { "triggered": true, "max_level": max_lv, "lines": lines }


# ==============================================================================
# 8. SYSTEMIC: NICKNAME EASTER EGG (`nickname_easter_egg`)
# ==============================================================================

func get_nickname_easter_egg_reaction(nickname_text: String) -> String:
	var key := nickname_text.strip_edges().to_lower()
	if key.is_empty():
		return ""
	var g := get_gag("nickname_easter_egg")
	var meta: Dictionary = g.get("meta", {}) as Dictionary
	var reactions: Dictionary = meta.get("reactions", {}) as Dictionary
	if reactions.has(key):
		return str(reactions[key])
	return ""


func trigger_nickname_easter_egg(nickname_text: String, show_banner: bool = true) -> String:
	var reaction := get_nickname_easter_egg_reaction(nickname_text)
	if reaction.is_empty():
		return ""
	mark_gag_flagged("nickname_easter_egg", nickname_text.strip_edges(), false)
	if AudioManager != null:
		AudioManager.play_sfx("shiny_chime", 0.03, -4.0)
	if show_banner:
		show_ginkgo_nickname_reaction_banner(reaction)
	nickname_reaction_shown.emit(nickname_text.strip_edges(), reaction)
	return reaction


func show_ginkgo_nickname_reaction_banner(reaction_text: String, duration_sec: float = 3.2) -> CanvasLayer:
	if is_instance_valid(_active_nickname_tween):
		_active_nickname_tween.kill()
	if is_instance_valid(_active_nickname_layer):
		_active_nickname_layer.queue_free()

	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	var cl := CanvasLayer.new()
	cl.name = "GinkgoNicknameReactionLayer"
	cl.layer = 98
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)
	_active_nickname_layer = cl

	var panel := PanelContainer.new()
	panel.name = "GinkgoNicknameReactionPanel"
	panel.position = Vector2(18.0, 12.0)
	panel.size = Vector2(348.0, 48.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 5, true))
	cl.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait("prof_valencia")
	if p_tex != null:
		var pf := PanelContainer.new()
		pf.custom_minimum_size = Vector2(34.0, 34.0)
		pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pf.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(2, 2, Color("#8C6239")))
		hbox.add_child(pf)
		var pr := TextureRect.new()
		pr.texture = p_tex
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pf.add_child(pr)

	var lbl := Label.new()
	lbl.name = "GinkgoNicknameLabel"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = reaction_text
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color("#FFE8B0"))
	hbox.add_child(lbl)

	var close_nick := func() -> void:
		if is_instance_valid(cl):
			cl.queue_free()
		if _active_nickname_layer == cl:
			_active_nickname_layer = null
	var tw := cl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_nickname_tween = tw
	tw.tween_interval(maxf(0.8, duration_sec))
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(close_nick)
	HD2DDialogueBox.attach_dismiss_on_confirm(cl, tw, close_nick)
	return cl


func show_npc_reaction_banner(speaker: String, message: String, portrait_id: String = "scientist", duration_sec: float = 4.2) -> CanvasLayer:
	## Non-blocking carved-basalt reaction banner (used by Trial #1 overleveled_flex so movement & QA never lock).
	if is_instance_valid(_active_nickname_tween):
		_active_nickname_tween.kill()
	if is_instance_valid(_active_nickname_layer):
		_active_nickname_layer.queue_free()

	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	var cl := CanvasLayer.new()
	cl.name = "GagNPCReactionBannerLayer"
	cl.layer = 96
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)
	_active_nickname_layer = cl

	var panel := PanelContainer.new()
	panel.name = "GagNPCReactionBannerPanel"
	panel.position = Vector2(16.0, 168.0)
	panel.size = Vector2(352.0, 46.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 5, true))
	cl.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait(portrait_id) if not portrait_id.is_empty() else null
	if p_tex != null:
		var pf := PanelContainer.new()
		pf.custom_minimum_size = Vector2(36.0, 36.0)
		pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pf.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(2, 2, Color("#8C6239")))
		hbox.add_child(pf)
		var pr := TextureRect.new()
		pr.texture = p_tex
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pf.add_child(pr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hbox.add_child(vb)

	var spk := Label.new()
	spk.text = speaker.to_upper()
	spk.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	spk.add_theme_font_size_override("font_size", 6)
	spk.add_theme_color_override("font_color", Color("#F4A236"))
	vb.add_child(spk)

	var lbl := Label.new()
	lbl.name = "GagNPCReactionLabel"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = message
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color("#F6EFE2"))
	vb.add_child(lbl)

	var close_react := func() -> void:
		if is_instance_valid(cl):
			cl.queue_free()
		if _active_nickname_layer == cl:
			_active_nickname_layer = null
	var tw := cl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_nickname_tween = tw
	tw.tween_interval(maxf(1.0, duration_sec))
	tw.tween_property(panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(close_react)
	HD2DDialogueBox.attach_dismiss_on_confirm(cl, tw, close_react)
	return cl


# ==============================================================================
# 9. SYSTEMIC: IDLE PARTNER ANTICS (`idle_partner_antics`)
# ==============================================================================

func pick_idle_partner_antic() -> Dictionary:
	var g := get_gag("idle_partner_antics")
	var meta: Dictionary = g.get("meta", {}) as Dictionary
	var antics: Variant = meta.get("antics", [])
	var pool: Array[Dictionary] = []
	if antics is Array:
		for a in (antics as Array):
			if a is Dictionary:
				pool.append((a as Dictionary).duplicate(true))
	if pool.is_empty():
		pool = [
			{ "id": "sit", "emote": "zZ" },
			{ "id": "bounce", "emote": "♪" },
			{ "id": "yawn", "emote": "zZ" },
			{ "id": "scratch", "emote": "♪" },
		]
	var chosen: Dictionary = pool[_rng.randi_range(0, pool.size() - 1)]
	mark_gag_flagged("idle_partner_antics", str(chosen.get("id", "sit")), false)
	return chosen


func roll_idle_antic_delay() -> float:
	var g := get_gag("idle_partner_antics")
	var meta: Dictionary = g.get("meta", {}) as Dictionary
	var lo := float(meta.get("idle_min_sec", 20.0))
	var hi := float(meta.get("idle_max_sec", 30.0))
	return _rng.randf_range(lo, maxf(lo, hi))


# ==============================================================================
# 10. SHARED CARVED-BASALT GAG DIALOGUE BOX
# ==============================================================================

func show_gag_dialogue(speaker: String, lines: PackedStringArray, portrait_id: String = "", player_node: OverworldPlayer = null, on_finished: Callable = Callable()) -> CanvasLayer:
	if lines.is_empty():
		if on_finished.is_valid():
			on_finished.call()
		return null
	if is_instance_valid(_active_dialogue_layer):
		MesozoicUIStyle.unregister_active_dialogue(_active_dialogue_layer)
		_active_dialogue_layer.queue_free()
		_active_dialogue_layer = null

	_active_dialogue_player = player_node
	if is_instance_valid(_active_dialogue_player):
		_active_dialogue_player.set_movement_locked(true)
	_active_dialogue_lines = lines
	_active_dialogue_idx = 0
	_active_dialogue_done_cb = on_finished
	_active_dialogue_lockout = 0.12

	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	var cl := CanvasLayer.new()
	cl.name = "GagDialogueLayer"
	cl.layer = 92
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(cl)
	_active_dialogue_layer = cl
	MesozoicUIStyle.register_active_dialogue(cl)

	var panel := PanelContainer.new()
	panel.name = "GagDialoguePanel"
	panel.position = Vector2(10.0, 164.0)
	panel.size = Vector2(364.0, 66.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 10.0, 8.0)
	cl.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait(portrait_id) if not portrait_id.is_empty() else null
	if p_tex != null:
		var pf := PanelContainer.new()
		pf.custom_minimum_size = Vector2(46.0, 46.0)
		pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		MesozoicUIStyle.apply_carved_basalt_portrait_frame(pf, 3.0)
		hbox.add_child(pf)
		var pr := TextureRect.new()
		pr.texture = p_tex
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pf.add_child(pr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	hbox.add_child(vb)

	var spk := Label.new()
	spk.text = speaker
	spk.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	spk.add_theme_font_size_override("font_size", 8)
	spk.add_theme_color_override("font_color", Color("#F4A236"))
	vb.add_child(spk)

	_active_dialogue_body = Label.new()
	_active_dialogue_body.text = lines[0]
	_active_dialogue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_active_dialogue_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_active_dialogue_body.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	_active_dialogue_body.add_theme_font_size_override("font_size", 6)
	_active_dialogue_body.add_theme_color_override("font_color", Color("#F5EFE6"))
	vb.add_child(_active_dialogue_body)

	MesozoicUIStyle.attach_pulsing_continue_caret(panel, MesozoicUIStyle.get_pixel_font(), "[E]", 6, 4.0, 2.0)
	if AudioManager != null:
		AudioManager.play_sfx("dialogue_blip", 0.04, -5.0)
	return cl


func dismiss_npc_reaction_banner() -> void:
	if is_instance_valid(_active_nickname_tween):
		_active_nickname_tween.kill()
	_active_nickname_tween = null
	if is_instance_valid(_active_nickname_layer):
		_active_nickname_layer.queue_free()
	_active_nickname_layer = null


func dismiss_active_dialogue(run_callback: bool = false) -> void:
	var cb := _active_dialogue_done_cb
	_active_dialogue_done_cb = Callable()
	if is_instance_valid(_active_dialogue_layer):
		MesozoicUIStyle.unregister_active_dialogue(_active_dialogue_layer)
		_active_dialogue_layer.queue_free()
	_active_dialogue_layer = null
	if is_instance_valid(_active_echo_layer):
		_active_echo_layer.queue_free()
	_active_echo_layer = null
	if is_instance_valid(_active_dialogue_player):
		_active_dialogue_player.set_movement_locked(false)
	_active_dialogue_player = null
	if run_callback and cb.is_valid():
		cb.call()


func _advance_gag_dialogue() -> void:
	_active_dialogue_idx += 1
	if _active_dialogue_idx < _active_dialogue_lines.size() and is_instance_valid(_active_dialogue_body):
		_active_dialogue_body.text = _active_dialogue_lines[_active_dialogue_idx]
		_active_dialogue_lockout = 0.08
		if AudioManager != null:
			AudioManager.play_sfx("dialogue_blip", 0.04, -5.0)
		return
	var cb := _active_dialogue_done_cb
	_active_dialogue_done_cb = Callable()
	if is_instance_valid(_active_dialogue_layer):
		MesozoicUIStyle.unregister_active_dialogue(_active_dialogue_layer)
		_active_dialogue_layer.queue_free()
	_active_dialogue_layer = null
	if is_instance_valid(_active_dialogue_player):
		_active_dialogue_player.set_movement_locked(false)
	_active_dialogue_player = null
	if cb.is_valid():
		cb.call()


# ==============================================================================
# 11. OVERWORLD ZONE & INTERIOR GAG SPAWNER (ALL 8 WORLD/NPC STAPLES)
# ==============================================================================

func spawn_zone_gags(zone: OverworldZone2D) -> void:
	if zone == null or not is_instance_valid(zone.ysort_entities):
		return
	if zone.has_meta("_gags_populated"):
		return
	zone.set_meta("_gags_populated", true)
	ensure_loaded()
	var zid := zone.zone_id.strip_edges().to_lower()
	on_zone_changed_reset_deja_vu(zid)

	match zid:
		"basalt_haven":
			# tech_is_incredible: Leave the front steps of Professor von Valencius's lab open.
			_spawn_gag_npc(zone.ysort_entities, "GagNPC_TechIsIncredible", "tech_is_incredible",
				"RESEARCHER KIP", "paleo_tech_guy", Vector2(438.0, 254.0))
		"route_1":
			# comfy_sandals_rookie: Rookie Toby on Route 1
			_spawn_gag_npc(zone.ysort_entities, "GagNPC_ComfySandalsRookie", "comfy_sandals_rookie",
				"ROOKIE TOBY", "field_scout", Vector2(296.0, 224.0))
		"tideglass_cove":
			# lucky_vending_machine: Clunky coastal vending machine
			_spawn_vending_machine_prop(zone.ysort_entities, "GagProp_LuckyVendingTideglass",
				Vector2(348.0, 268.0), "Port Nautilus")
		"geyserwind_hall":
			# lucky_vending_machine beside East Summit Healing Shrine + post-game doppelganger overlook
			_spawn_vending_machine_prop(zone.ysort_entities, "GagProp_LuckyVendingWorldhearth",
				Vector2(596.0, 342.0), "The Caldera")
			if GameState != null and (GameState.is_prime_sovereign or bool(GameState.get_flag("champion_cleared", false))):
				_spawn_gag_npc(zone.ysort_entities, "GagNPC_MirrorDoppelganger", "mirror_match_doppelganger",
					"???", "player_male", Vector2(456.0, 186.0))
		"rimwatch_camp":
			# cursed_fusion_fan_club outside Camp Cretacea pavilion (also inside Rimwatch Interior!)
			_spawn_gag_npc(zone.ysort_entities, "GagNPC_CursedFusionClub", "cursed_fusion_fan_club",
				"CLUB PRESIDENT ORLO", "splicer_geek", Vector2(254.0, 232.0))
		"stormcrest_highlands", "storm_glass_lattice", "drakeperch_summit":
			# time_lost_hiker in Cretaceous Highlands
			_spawn_gag_npc(zone.ysort_entities, "GagNPC_TimeLostHiker", "time_lost_hiker",
				"HIKER BRAMBLE", "ruin_maniac", Vector2(312.0, 212.0))
		"fusion_apex_sanctum", "apex_distortion_spire":
			# mirror_match_doppelganger in Post-Game Misty Ruin
			_spawn_gag_npc(zone.ysort_entities, "GagNPC_MirrorDoppelganger", "mirror_match_doppelganger",
				"???", "player_male", Vector2(280.0, 200.0))


func spawn_interior_gags(interior: BuildingInterior) -> void:
	if interior == null or not is_instance_valid(interior.entities_layer):
		return
	if interior.has_meta("_interior_gags_populated"):
		return
	interior.set_meta("_interior_gags_populated", true)
	ensure_loaded()

	var preset := interior.interior_preset.strip_edges().to_lower()
	var sc_path := str(interior.scene_file_path).to_lower()
	# Camp Cretacea Interior / Workshop -> Cursed Fusion Fan Club collector!
	if preset == "residence_workshop" and interior._resolve_active_building_id() == "tideglass_paleo_fan_club":
		_spawn_gag_npc(interior.entities_layer, "GagNPC_CursedFusionClubInterior", "cursed_fusion_fan_club",
			"CLUB PRESIDENT ORLO", "splicer_geek", Vector2(-33, -3))
	# Post-Game Misty Ruin / Sanctuary Distortion Spire / Apex Observatory -> Silent Mirror-Match Doppelganger
	if sc_path.contains("sanctuary_distortion_spire") or sc_path.contains("apex_observatory"):
		_spawn_gag_npc(interior.entities_layer, "GagNPC_MirrorDoppelganger", "mirror_match_doppelganger",
			"???", "player_male", Vector2(24,-30) if sc_path.contains("sanctuary_distortion_spire") else Vector2(68,14))


func _spawn_gag_npc(parent: Node2D, node_name: String, gag_id: String, speaker: String, role: String, pos: Vector2) -> Node2D:
	if parent.get_node_or_null(node_name) != null:
		return parent.get_node_or_null(node_name) as Node2D
	var npc := _GagNPCInteractable.new()
	npc.name = node_name
	npc.gag_id = gag_id
	npc.speaker_name = speaker
	npc.sprite_role = role
	npc.set_meta("character_role",role)
	npc.position = pos
	parent.add_child(npc)
	return npc


func _spawn_vending_machine_prop(parent: Node2D, node_name: String, pos: Vector2, loc_label: String) -> Node2D:
	if parent.get_node_or_null(node_name) != null:
		return parent.get_node_or_null(node_name) as Node2D
	var vm := _LuckyVendingMachineProp.new()
	vm.name = node_name
	vm.location_label = loc_label
	vm.position = pos
	parent.add_child(vm)
	return vm


# ==============================================================================
# 12. INTERACTIVE PIXEL-ART GAG ENTITIES (TEXTURE_FILTER_NEAREST)
# ==============================================================================

class _GagNPCInteractable extends StaticBody2D:
	var gag_id: String = ""
	var speaker_name: String = ""
	var sprite_role: String = "paleo_tech_guy"
	var _sprite: BW2CharacterSprite = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		collision_layer = 4
		collision_mask = 0
		add_to_group("interactables")
		add_to_group("gag_npcs")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		col.shape = sh
		add_child(col)

		_sprite = BW2CharacterSprite.new()
		_sprite.name = "GagSprite"
		_sprite.target_height_px = 26.0
		add_child(_sprite)
		var eff_role := sprite_role
		if gag_id == "mirror_match_doppelganger":
			eff_role = OverworldPlayer.resolve_active_player_role(false)
			modulate = Color(0.76, 0.80, 0.94, 0.92) # Subtle eerie misty-ruin mirror tint
		_sprite.set_character_role(eff_role)
		_sprite.set_facing_dir(Vector2.DOWN)

	func get_interact_prompt() -> String:
		if gag_id == "mirror_match_doppelganger":
			return "CONFRONT ???"
		return "TALK TO %s" % speaker_name

	func interact(player_node: OverworldPlayer = null) -> void:
		if is_instance_valid(_sprite) and is_instance_valid(player_node):
			var d := (player_node.global_position - global_position).normalized()
			if d.length_squared() > 0.01:
				_sprite.set_facing_dir(d)
		match gag_id:
			"cursed_fusion_fan_club":
				GagEncounterManager.interact_cursed_fusion_fan_club(player_node)
			"time_lost_hiker":
				GagEncounterManager.interact_time_lost_hiker(player_node)
			"mirror_match_doppelganger":
				GagEncounterManager.interact_mirror_match_doppelganger(player_node, true)
			_:
				var gd := GagEncounterManager.get_gag(gag_id)
				var raw_lines: Variant = gd.get("dialogue_lines", ["..."])
				var lines := PackedStringArray()
				if raw_lines is Array:
					for l in (raw_lines as Array):
						lines.append(str(l))
				GagEncounterManager.mark_gag_flagged(gag_id, true, false)
				GagEncounterManager.show_gag_dialogue(
					str(gd.get("speaker", speaker_name)),
					lines,
					str(gd.get("portrait_id", sprite_role)),
					player_node
				)


class _LuckyVendingMachineProp extends StaticBody2D:
	var location_label: String = "Port Nautilus"
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		collision_layer = 2
		collision_mask = 0
		add_to_group("interactables")
		add_to_group("gag_props")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(20.0, 14.0)
		col.shape = sh
		add_child(col)

	func get_interact_prompt() -> String:
		return "USE VENDING MACHINE"

	func interact(player_node: OverworldPlayer = null) -> void:
		GagEncounterManager.open_lucky_vending_machine(player_node, location_label)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		# Crisp pixel-art bronze-and-crimson prehistoric island vending machine
		# Ground contact shadow
		draw_rect(Rect2(-11.0, 3.0, 22.0, 6.0), Color(0.03, 0.04, 0.06, 0.45))
		# Main basalt/crimson cabinet body
		draw_rect(Rect2(-10.0, -24.0, 20.0, 28.0), Color("#261A1A"))
		draw_rect(Rect2(-9.0, -23.0, 18.0, 26.0), Color("#8E2C28"))
		draw_rect(Rect2(-10.0, -24.0, 20.0, 28.0), Color("#8C6239"), false, 1.0)
		# Top illuminated amber marquee sign
		draw_rect(Rect2(-8.0, -22.0, 16.0, 4.0), Color("#F4A236"))
		# Display window with 3 chilled soda cans (Water cyan, Soda crimson, Lemonade gold)
		draw_rect(Rect2(-8.0, -16.0, 11.0, 11.0), Color("#141922"))
		draw_rect(Rect2(-8.0, -16.0, 11.0, 11.0), Color("#8C6239"), false, 1.0)
		draw_rect(Rect2(-7.0, -14.0, 2.5, 4.0), Color("#46C8F4"))
		draw_rect(Rect2(-3.5, -14.0, 2.5, 4.0), Color("#F0544F"))
		draw_rect(Rect2(0.0, -14.0, 2.5, 4.0), Color("#FFD24D"))
		# Glowing coin slot / button panel on right
		var blink := Color("#76F0A4") if sin(_t * 4.0) > 0.0 else Color("#F4A236")
		draw_rect(Rect2(4.5, -15.0, 3.5, 9.0), Color("#1A1B20"))
		draw_rect(Rect2(5.5, -13.5, 1.5, 1.5), blink)
		draw_rect(Rect2(5.5, -10.5, 1.5, 1.5), Color("#F4A236"))
		# Lower bronze dispense chute
		draw_rect(Rect2(-7.0, -3.0, 14.0, 5.0), Color("#101116"))
		draw_rect(Rect2(-7.0, -3.0, 14.0, 5.0), Color("#C89B4B"), false, 1.0)
