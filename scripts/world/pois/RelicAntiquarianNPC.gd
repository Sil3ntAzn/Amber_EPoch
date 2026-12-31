class_name RelicAntiquarianNPC
extends Node3D

## Kindle Museum East Wing — Archivist Basil & Glowing Amber Display Case
## (res://scripts/world/pois/RelicAntiquarianNPC.gd)
##
## Features:
##  - Places Archivist Basil next to a carved bronze-and-basalt glowing amber display case
##    housing a floating nearest-neighbor artifact orb + warm amber OmniLight3D.
##  - Interaction (`ui_accept`) locks overworld movement, plays Basil's first-visit or
##    returning greeting in carved-bronze dialogue, opens RelicAntiquarianUI.tscn, and
##    restores player movement cleanly when closed.

signal greeting_shown(is_first_visit: bool)
signal shop_opened(ui: RelicAntiquarianUI)
signal shop_closed
signal echoes_accord_dispatched(result: Dictionary)
signal shiny_charm_awarded_by_orin

const ANTIQUARIAN_UI_SCENE_PATH: String = "res://ui/RelicAntiquarianUI.tscn"
const ORIN_PORTRAIT_PATH: String = "res://assets/characters/bw2/portraits/archetypes/campfire_lorekeeper_neutral.png"
const FIRST_VISIT_FLAG: String = "orin_antiquarian_met"
const SHINY_CHARM_CEREMONY_LINES: Array[Dictionary] = [
	{
		"speaker": "ARCHIVIST BASIL",
		"text": "Your record across the Kindle Isles is extraordinary. The Museum Council authorized one final relic for you.",
	},
	{
		"speaker": "ARCHIVIST BASIL",
		"text": "Take this Shiny Charm—its amber prism draws out the rarest colorations across every era.",
	},
]

var orin_sprite: Sprite3D = null
var display_orb_mesh: Node3D = null
var display_light: OmniLight3D = null
var active_ui: RelicAntiquarianUI = null

var _waiting_greeting_confirm: bool = false
var _waiting_shiny_charm_ceremony: bool = false
var _is_updating_dialogue: bool = false
var _shiny_charm_line_idx: int = 0
var last_shiny_charm_lines: Array[Dictionary] = []
var _greeting_owner: LandmarkStageBase = null
var _hover_t: float = 0.0
var _orb_base_y: float = 1.12


func setup_in_east_wing(museum: LandmarkStageBase, base_pos: Vector3 = Vector3(3.15, 0.0, 2.35)) -> void:
	position = base_pos
	name = "RelicAntiquarianNPC"
	_greeting_owner = museum
	_build_display_case_and_orin(museum)


func _build_display_case_and_orin(museum: LandmarkStageBase) -> void:
	var wall_mat := museum.make_px_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color("#3C3633"), Vector3(2.0, 2.0, 1.0), 0.84)
	var bronze_mat := museum.make_px_mat("", Color("#A47844"), Vector3.ONE, 0.36, Color(0, 0, 0, 0), 0.0, 0.60)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(1.0, 0.84, 0.44, 0.24)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color("#F4A236")
	glass_mat.emission_energy_multiplier = 0.65
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = Color("#FFE278")
	orb_mat.emission_enabled = true
	orb_mat.emission = Color("#F4A236")
	orb_mat.emission_energy_multiplier = 2.4
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Carved-Basalt & Aged-Bronze Amber Display Case Pedestal
	museum.add_box(self, Vector3(1.22, 0.72, 0.96), Vector3(0.0, 0.36, 0.0), wall_mat)
	museum.add_box(self, Vector3(1.30, 0.10, 1.04), Vector3(0.0, 0.76, 0.0), bronze_mat)
	# Amber Glass Showcase Cube + Corner Bronze Struts
	museum.add_box(self, Vector3(0.92, 0.72, 0.74), Vector3(0.0, 1.16, 0.0), glass_mat, Vector3.ZERO, false)
	for sx: float in [-0.46, 0.46]:
		for sz: float in [-0.37, 0.37]:
			museum.add_box(self, Vector3(0.06, 0.76, 0.06), Vector3(sx, 1.16, sz), bronze_mat)
	museum.add_box(self, Vector3(1.02, 0.08, 0.84), Vector3(0.0, 1.56, 0.0), bronze_mat)

	# Hovering HD-2D Astrolabe Glowing Amber Reliquary Sprite3D inside the Display Case (ZERO SphereMesh!)
	var relic_sp := Sprite3D.new()
	relic_sp.name = "GlowingAmberRelicCore"
	relic_sp.set_meta("no_contact_shadow", true)
	var r_tex := HD2DEnvironment.load_pixel_tex("res://assets/sprites/items/overworld_hd2d/item_key_reliquary.png")
	if r_tex != null:
		relic_sp.texture = r_tex
	relic_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	relic_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	relic_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	relic_sp.shaded = false
	relic_sp.pixel_size = 0.0175
	relic_sp.position = Vector3(0.0, _orb_base_y, 0.0)
	relic_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(relic_sp)
	display_orb_mesh = relic_sp

	display_light = museum.add_omni(self, Vector3(0.0, 1.45, 0.35), Color("#F4A236"), 1.85, 5.5)

	# Archivist Basil Sprite3D (strict TEXTURE_FILTER_NEAREST) standing beside the glowing case!
	orin_sprite = museum.spawn_character_3d("lorekeeper", position + Vector3(-1.05, 0.0, 0.22), 0, 1.50)
	if is_instance_valid(orin_sprite):
		orin_sprite.name = "ArchivistOrinSprite"


func _process(delta: float) -> void:
	_hover_t += delta
	if is_instance_valid(display_orb_mesh):
		display_orb_mesh.position.y = _orb_base_y + sin(_hover_t * 2.8) * 0.055
	if is_instance_valid(display_light):
		display_light.light_energy = 1.65 + sin(_hover_t * 3.2) * 0.28


func get_greeting_text(is_first_visit: bool) -> String:
	if GameState != null and GameState.get_cleared_triple_boss_count() >= 10:
		if not bool(GameState.get_flag("orin_grand_accord_congrats_seen", false)):
			return "By the Primal Flame! All ten Accord Seals burn in unison, and the Grand Accord Pedestal is alight! Wear the Grand Accord Crown with pride, Champion — the Kindle Museum's Trophy Wing will sing of your squad for ages!"
		return "Hail, Bearer of the Grand Accord Crown! All ten Triple Fusion plaques gleam across our Trophy Wing. Which ancient artifact shall we unseal with your Relic Shards today?"
	if is_first_visit:
		return "Ah, a field scout! I am Archivist Basil, keeper of the East Wing Vault. Bring me Relic Shards and registered Paleodex records, and I shall unseal Legendary Orbs, Arceus Plates, and Apex Relics for your journey."
	return "Welcome back to the East Wing Vault, scout! Which ancient artifact shall we unseal with your Relic Shards today?"


func show_grand_accord_congratulations(museum: LandmarkStageBase = null) -> String:
	if museum != null:
		_greeting_owner = museum
	var msg := "By the Primal Flame! All ten Accord Seals burn in unison, and the Grand Accord Pedestal blazes anew! Take the Grand Accord Crown and +50 Relic Shards — you have conquered every Triple Fusion Sovereign of the Kindle Isles!"
	if GameState != null:
		GameState.set_flag("orin_grand_accord_congrats_seen", true, false)
	var portrait_tex: Texture2D = null
	if ResourceLoader.exists(ORIN_PORTRAIT_PATH):
		portrait_tex = ResourceLoader.load(ORIN_PORTRAIT_PATH) as Texture2D
	if is_instance_valid(_greeting_owner):
		_greeting_owner.show_bronze_dialogue(
			"ARCHIVIST BASIL",
			"GRAND ACCORD MASTER · 10 / 10 SEALS",
			msg,
			portrait_tex,
			true
		)
	if AudioManager != null:
		AudioManager.play_jingle("badge_get")
	return msg


func _set_overworld_movement_locked(locked: bool) -> void:
	if is_instance_valid(_greeting_owner):
		_greeting_owner.set_input_locked(locked)
	if get_tree() != null:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p):
				if p.has_method("set_input_locked"):
					p.call("set_input_locked", locked)
				elif p.has_method("set_movement_locked"):
					p.call("set_movement_locked", locked)


func try_award_shiny_charm(
	museum: LandmarkStageBase = null,
	line_hold_sec: float = 0.08,
	pin_banner: bool = false
) -> Dictionary:
	## Runs Archivist Basil's Museum Council Shiny Charm ceremony when Path A (Paleodex)
	## or Path B (10 Accord Seals + 2 Post-Game Side Arcs) is complete.
	if museum != null:
		_greeting_owner = museum
	if GameState != null and GameState.can_unlock_shiny_charm(PaleodexDB.get_total_species_count()):
		_set_overworld_movement_locked(true)
		last_shiny_charm_lines = SHINY_CHARM_CEREMONY_LINES.duplicate(true)
		await DialogueUI.play_lines(SHINY_CHARM_CEREMONY_LINES, line_hold_sec, false)
		GameState.grant_shiny_charm(true, null, pin_banner)
		if AudioManager != null:
			AudioManager.play_jingle("badge_get")
		shiny_charm_awarded_by_orin.emit()
		_set_overworld_movement_locked(false)
		return {
			"ok": true,
			"awarded": true,
			"lines": SHINY_CHARM_CEREMONY_LINES.duplicate(true),
		}
	return { "ok": false, "awarded": false }


func interact(museum: LandmarkStageBase = null, skip_greeting_wait: bool = false) -> RelicAntiquarianUI:
	if is_instance_valid(active_ui):
		return active_ui
	if museum != null:
		_greeting_owner = museum
	_set_overworld_movement_locked(true)

	var portrait_tex: Texture2D = null
	if ResourceLoader.exists(ORIN_PORTRAIT_PATH):
		portrait_tex = ResourceLoader.load(ORIN_PORTRAIT_PATH) as Texture2D

	# Museum Council Shiny Charm Award Ceremony (Path A: Paleodex OR Path B: Trophy Wing Mastery)
	if GameState != null and GameState.can_unlock_shiny_charm(PaleodexDB.get_total_species_count()):
		last_shiny_charm_lines = SHINY_CHARM_CEREMONY_LINES.duplicate(true)
		if is_instance_valid(_greeting_owner) and not skip_greeting_wait:
			_waiting_shiny_charm_ceremony = true
			_shiny_charm_line_idx = 0
			_waiting_greeting_confirm = true
			_is_updating_dialogue = true
			_greeting_owner.show_bronze_dialogue(
				"ARCHIVIST BASIL",
				"MUSEUM COUNCIL RELIC",
				str(SHINY_CHARM_CEREMONY_LINES[0]["text"]),
				portrait_tex,
				true
			)
			_is_updating_dialogue = false
			return null
		GameState.grant_shiny_charm(true)
		if AudioManager != null:
			AudioManager.play_jingle("badge_get")
		shiny_charm_awarded_by_orin.emit()
		return open_shop_ui()

	var is_first_visit := true
	if GameState != null:
		is_first_visit = not bool(GameState.get_flag(FIRST_VISIT_FLAG, false))
		GameState.set_flag(FIRST_VISIT_FLAG, true, false)

	var greeting := get_greeting_text(is_first_visit)
	var tag_lbl := "EAST WING ANTIQUARIAN" if is_first_visit else "RELIC VAULT KEEPER"
	if SideStoryManager != null and SideStoryManager.can_trigger_orin_museum_dispatch():
		var disp := SideStoryManager.trigger_orin_museum_dispatch(false, false)
		if bool(disp.get("ok", false)):
			var dlgs: Array = disp.get("dialogue", []) as Array
			if not dlgs.is_empty() and dlgs[dlgs.size() - 1] is Dictionary:
				var last_d: Dictionary = dlgs[dlgs.size() - 1] as Dictionary
				greeting = str(last_d.get("text", greeting))
				tag_lbl = str(last_d.get("title_tag", "CHRONO-RIFT ARCHWAY UNSEALED"))
			echoes_accord_dispatched.emit(disp)

	greeting_shown.emit(is_first_visit)

	if is_instance_valid(_greeting_owner) and not skip_greeting_wait:
		_is_updating_dialogue = true
		_greeting_owner.show_bronze_dialogue(
			"ARCHIVIST BASIL",
			tag_lbl,
			greeting,
			portrait_tex
		)
		_is_updating_dialogue = false
		_waiting_greeting_confirm = true
		return null

	return open_shop_ui()


func confirm_greeting_and_open_shop() -> RelicAntiquarianUI:
	if _waiting_shiny_charm_ceremony:
		_shiny_charm_line_idx += 1
		if _shiny_charm_line_idx < SHINY_CHARM_CEREMONY_LINES.size():
			var portrait_tex: Texture2D = null
			if ResourceLoader.exists(ORIN_PORTRAIT_PATH):
				portrait_tex = ResourceLoader.load(ORIN_PORTRAIT_PATH) as Texture2D
			if is_instance_valid(_greeting_owner):
				_is_updating_dialogue = true
				_greeting_owner.show_bronze_dialogue(
					"ARCHIVIST BASIL",
					"MUSEUM COUNCIL RELIC",
					str(SHINY_CHARM_CEREMONY_LINES[_shiny_charm_line_idx]["text"]),
					portrait_tex,
					true
				)
				_is_updating_dialogue = false
			return null
		_waiting_shiny_charm_ceremony = false
		_waiting_greeting_confirm = false
		_shiny_charm_line_idx = 0
		if is_instance_valid(_greeting_owner):
			_is_updating_dialogue = true
			_greeting_owner.close_dialogue()
			_is_updating_dialogue = false
		if GameState != null:
			GameState.grant_shiny_charm(true)
		if AudioManager != null:
			AudioManager.play_jingle("badge_get")
		shiny_charm_awarded_by_orin.emit()
		return open_shop_ui()
	if _waiting_greeting_confirm:
		_waiting_greeting_confirm = false
		if is_instance_valid(_greeting_owner):
			_is_updating_dialogue = true
			_greeting_owner.close_dialogue()
			_is_updating_dialogue = false
		return open_shop_ui()
	return active_ui


func is_updating_dialogue() -> bool:
	return _is_updating_dialogue


func is_waiting_greeting() -> bool:
	return _waiting_greeting_confirm or _waiting_shiny_charm_ceremony


func open_shop_ui() -> RelicAntiquarianUI:
	if is_instance_valid(active_ui):
		return active_ui
	_set_overworld_movement_locked(true)
	var ps := load(ANTIQUARIAN_UI_SCENE_PATH) as PackedScene
	active_ui = (ps.instantiate() as RelicAntiquarianUI) if ps != null else RelicAntiquarianUI.new()
	active_ui.closed.connect(_on_shop_closed)
	var host: Node = _greeting_owner if is_instance_valid(_greeting_owner) else self
	host.add_child(active_ui)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
	shop_opened.emit(active_ui)
	return active_ui


func _on_shop_closed() -> void:
	active_ui = null
	_waiting_greeting_confirm = false
	_waiting_shiny_charm_ceremony = false
	_shiny_charm_line_idx = 0
	_set_overworld_movement_locked(false)
	shop_closed.emit()
