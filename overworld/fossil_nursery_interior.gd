class_name FossilNurseryInterior
extends BuildingInterior

## Gen 5 Paleo-Tech Fossil Nursery & Egg Incubator Interior (res://overworld/fossil_nursery_interior.gd).
## Placed off Route 1 (inspired by BW2 Route 3 Day Care). Features:
##  - Interactable Nursery Caretaker Dr. Vera -> opens FossilNurseryPopup
##  - Two glowing Bio-Incubator Pods reacting live to GameState.nursery_parents & nursery_egg_ready
##  - On-site AmberBox PC Terminal for convenient parent & egg storage swaps

signal nursery_opened(popup: FossilNurseryPopup)
signal nursery_closed

var caretaker_npc: _NurseryCaretakerNPC = null
var assistant_npc: DynamicLoreNPC = null
var nursery_hatchlings: Array[Node] = []
var active_popup: CanvasLayer = null
var _pods_visual: _IncubatorPodsVisual = null
var _locked_player: OverworldPlayer = null


func _ready() -> void:
	interior_preset = "custom"
	hd2d_room_kind_override = "fossil_nursery"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(288.0, 196.0)
	if accent_color.a <= 0.01:
		accent_color = Color("#FFB020")
	if secondary_accent.a <= 0.01:
		secondary_accent = Color("#00E5FF")
	override_follower_policy = true
	allow_follower = true
	_title_text = "ROUTE 1 FOSSIL NURSERY"

	super._ready()


func _get_extra_diorama_refs() -> Dictionary:
	var npcs: Array[Node] = []
	if is_instance_valid(caretaker_npc):
		var v_anchor := Node2D.new()
		v_anchor.name = "NurseryCaretakerAnchor"
		v_anchor.position = caretaker_npc.position + Vector2(0.0, -14.0)
		v_anchor.set_meta("character_role", "nursery_caretaker")
		v_anchor.set_meta("base_facing", Vector2.DOWN)
		v_anchor.set_meta("hd2d_y_offset", 0.30)
		entities_layer.add_child(v_anchor)
		npcs.append(v_anchor)
	if is_instance_valid(assistant_npc):
		npcs.append(assistant_npc)
	return {
		"assistants": npcs,
		"ambient_creatures": nursery_hatchlings.duplicate(),
	}


func _exit_tree() -> void:
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
		_locked_player = null


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("NurseryProps") != null:
		return

	var props_root := Node2D.new()
	props_root.name = "NurseryProps"
	props_root.y_sort_enabled = true
	props_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props_root)

	# Glowing dual bio-incubator tanks along north wall
	_pods_visual = _IncubatorPodsVisual.new()
	_pods_visual.name = "BioIncubatorPods"
	_pods_visual.position = Vector2(0.0, -48.0)
	_pods_visual.z_index = -1
	props_root.add_child(_pods_visual)

	# Nursery Caretaker Dr. Vera behind central desk
	caretaker_npc = _NurseryCaretakerNPC.new()
	caretaker_npc.name = "NurseryCaretaker"
	caretaker_npc.position = Vector2(0.0, -14.0)
	caretaker_npc.interacted.connect(_on_caretaker_interacted)
	props_root.add_child(caretaker_npc)

	# Convenient AmberBox Storage Terminal on East wall
	var terminal := AmberBoxTerminal.new()
	terminal.name = "NurseryAmberBoxPC"
	terminal.terminal_name = "NURSERY AMBERBOX TERMINAL"
	terminal.pixel_font = pixel_font
	terminal.position = Vector2(96.0, -34.0)
	_attach_box_collider(terminal, Vector2(22.0, 20.0))
	_attach_terminal_visual(terminal, secondary_accent, accent_color, "BOX")
	props_root.add_child(terminal)

	# Nursery Breeder Assistant Nori tending the West Egg Basket!
	assistant_npc = DynamicLoreNPC.new()
	assistant_npc.name = "NurseryAssistantNori"
	assistant_npc.npc_id = "route1_nursery_assistant_nori"
	assistant_npc.dialogue_id = "route1_nursery_assistant_nori"
	assistant_npc.npc_name = "Breeder Aide Nori"
	assistant_npc.character_role_hint = "villager_botanist"
	assistant_npc.prop_style = "npc"
	assistant_npc.enable_ambient_bark = false
	assistant_npc.pixel_font = pixel_font
	assistant_npc.position = Vector2(-84.0, 12.0)
	assistant_npc.set_meta("character_role", "villager_botanist")
	assistant_npc.set_meta("base_facing", Vector2.RIGHT)
	assistant_npc.dialogue_by_act = {
		1: [
			"Welcome to Route 1 Fossil Nursery! Leave two compatible partners with Dr. Vera and keep exploring — eggs warm up right inside the bio-cradle!",
			"Eggs inherit strong IVs and signature moves from their parents, and walking with a warm-hearted party helps them hatch faster!",
		],
		2: [
			"Look at these hatchlings go! Swap parents straight from the east AmberBox PC anytime without even stepping outside!",
		],
		3: [
			"Word is you're raising a champion-caliber squad! Our bio-incubators are tuned for peak IV breeding whenever you want to hatch a Shiny!",
		],
	}
	props_root.add_child(assistant_npc)

	# Two Adorable Playful Hatchlings enjoying the woven nursery play rug!
	nursery_hatchlings.clear()
	var h1 := AmbientTownCreature.new()
	h1.name = "NurseryHatchlingKindlony"
	h1.species_id = "kindlony"
	h1.display_name = "Nursery Kindlony"
	h1.behavior = "nap"
	h1.sprite_height_m = 0.76
	h1.position = Vector2(-46.0, 34.0)
	h1.flavor_lines = PackedStringArray([
		"A tiny freshly hatched Kindlony curls up on the warm woven rug and sneezes a harmless golden spark!",
	])
	props_root.add_child(h1)
	nursery_hatchlings.append(h1)

	var h2 := AmbientTownCreature.new()
	h2.name = "NurseryHatchlingFinnyx"
	h2.species_id = "finnyx"
	h2.display_name = "Nursery Finnyx"
	h2.behavior = "sniff"
	h2.sprite_height_m = 0.76
	h2.facing_flip_h = true
	h2.position = Vector2(54.0, 26.0)
	h2.flavor_lines = PackedStringArray([
		"A cheerful baby Finnyx hops excitedly beside the Nursery feeding bowl, wagging its fin-tail!",
	])
	props_root.add_child(h2)
	nursery_hatchlings.append(h2)


func open_nursery_console(acting_player: OverworldPlayer = null) -> FossilNurseryPopup:
	if is_instance_valid(active_popup):
		return active_popup as FossilNurseryPopup
	_locked_player = acting_player
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(true)

	var popup := FossilNurseryPopup.new(pixel_font)
	active_popup = popup
	popup.closed.connect(func() -> void:
		active_popup = null
		if is_instance_valid(_locked_player):
			_locked_player.set_movement_locked(false)
			_locked_player = null
		nursery_closed.emit()
	)
	add_child(popup)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	nursery_opened.emit(popup)
	return popup


func play_clueless_caretaker_gag(acting_player: OverworldPlayer = null, then_open_console: bool = true) -> void:
	if GagEncounterManager == null:
		if then_open_console:
			open_nursery_console(acting_player)
		return
	var gd := GagEncounterManager.get_gag("clueless_nesting_caretaker")
	var raw_lines: Variant = gd.get("dialogue_lines", [
		"We have no idea how it got there! Your two giant carnivores were just staring at each other and—boom, an egg."
	])
	var lines := PackedStringArray()
	if raw_lines is Array:
		for l in (raw_lines as Array):
			lines.append(str(l))
	GagEncounterManager.mark_gag_flagged("clueless_nesting_caretaker", true, false)
	var cb := (func() -> void: open_nursery_console(acting_player)) if then_open_console else Callable()
	GagEncounterManager.show_gag_dialogue("CARETAKER VERA", lines, "nursery_caretaker", acting_player, cb)


func _on_caretaker_interacted(acting_player: OverworldPlayer) -> void:
	var has_egg := GameState != null and not GameState.nursery_egg_ready.is_empty()
	var first_time := GagEncounterManager != null and not GagEncounterManager.is_gag_flagged("clueless_nesting_caretaker")
	if has_egg or first_time:
		play_clueless_caretaker_gag(acting_player, true)
	else:
		open_nursery_console(acting_player)


class _NurseryCaretakerNPC extends StaticBody2D:
	signal interacted(player: OverworldPlayer)
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(44.0, 22.0)
		col.shape = rect
		add_child(col)

	func interact(player_node: OverworldPlayer = null) -> void:
		interacted.emit(player_node)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		# Obsidian-and-amber caretaker console desk
		draw_rect(Rect2(-24.0, -4.0, 48.0, 16.0), Color(0.11, 0.15, 0.22))
		draw_rect(Rect2(-24.0, -4.0, 48.0, 16.0), Color("#FFB020"), false, 1.5)
		draw_rect(Rect2(-18.0, -1.0, 36.0, 4.0), Color(0.0, 0.898, 1.0, 0.72))

		# Caretaker Dr. Vera sprite silhouette (coat + amber visor)
		var bob := sin(_t * 3.0) * 1.0
		draw_rect(Rect2(-5.0, -20.0 + bob, 10.0, 14.0), Color(0.90, 0.94, 0.98))
		draw_rect(Rect2(-4.0, -14.0 + bob, 8.0, 6.0), Color(0.16, 0.56, 0.44))
		draw_circle(Vector2(0.0, -23.0 + bob), 5.0, Color(0.94, 0.80, 0.68))
		draw_rect(Rect2(-4.0, -25.0 + bob, 8.0, 2.5), Color("#FFB020"))

		# Floating pulsing Egg alert icon if an Egg is ready to claim!
		if GameState != null and not GameState.nursery_egg_ready.is_empty():
			var alert_y := -36.0 + sin(_t * 7.0) * 2.5
			draw_circle(Vector2(0.0, alert_y), 6.0, Color("#FFB020"))
			draw_circle(Vector2(0.0, alert_y), 4.0, Color(0.06, 0.08, 0.14))
			draw_circle(Vector2(0.0, alert_y), 2.2, Color("#00E5FF"))


class _IncubatorPodsVisual extends Node2D:
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var p_count: int = GameState.nursery_parents.size() if GameState != null else 0
		var has_egg: bool = GameState != null and not GameState.nursery_egg_ready.is_empty()
		var pulse := 0.7 + 0.3 * sin(_t * 4.5)

		# Left & Right Parent Bio-Pods
		for idx in range(2):
			var px := -54.0 if idx == 0 else 54.0
			var active := idx < p_count
			var col := Color("#00E5FF") if active else Color(0.24, 0.32, 0.44)
			draw_rect(Rect2(px - 18.0, -18.0, 36.0, 34.0), Color(0.07, 0.11, 0.18, 0.94))
			draw_rect(Rect2(px - 18.0, -18.0, 36.0, 34.0), col, false, 1.5)
			if active:
				draw_circle(Vector2(px, -2.0), 8.0 + pulse * 1.5, Color(0.0, 0.898, 1.0, 0.28))
				draw_circle(Vector2(px, -2.0), 5.0, Color(0.32, 0.96, 0.72, 0.90))

		# Center Egg Incubator Cradle
		var egg_col := Color("#FFB020") if has_egg else Color(0.28, 0.36, 0.48)
		draw_rect(Rect2(-16.0, -16.0, 32.0, 28.0), Color(0.09, 0.11, 0.18, 0.95))
		draw_rect(Rect2(-16.0, -16.0, 32.0, 28.0), egg_col, false, 1.5)
		if has_egg:
			draw_circle(Vector2(0.0, -3.0), 7.5 + pulse * 2.0, Color(1.0, 0.69, 0.12, 0.32))
			draw_circle(Vector2(0.0, -2.0), 5.0, Color("#FFB020"))
			draw_circle(Vector2(0.0, -5.0), 3.5, Color("#FFB020"))
