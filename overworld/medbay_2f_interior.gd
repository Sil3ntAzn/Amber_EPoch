class_name MedBay2FInterior
extends BuildingInterior

## 2F Amber-Core Med-Bay Lounge (res://overworld/medbay_2f_interior.gd).
## Warm wood-and-sandstone HD-2D upper lounge linked via 1F's back-left amber-glass lift:
##  1. Back-Left Amber-Glass Lift back down to 1F Med-Bay
##  2. Center-North Holographic PB Ranked Sparring Ring (no-stakes 1v1/2v2) + 2 Rotating Daily Challengers
##  3. North-West Kindle Guild Desk (GuildClerkNPC) & live Scout & Raid Board
##  4. East Wing Relic Appraiser Desk (Primal vs. Tech synergy appraisal + Sap/Shard relic trades)
##  5. South-West Cozy Amber-Tea Counter (sittable bar stools + Tea Master buffs)
##  6. North-East Remote Arena Terminal (Battle Dojo & Battle Tower remote launcher)

const MEDBAY_1F_SCENE_PATH: String = "res://overworld/interiors/med_bay_interior.tscn"
const BATTLE_SCENE_PATH: String = "res://scenes/arena_battle.tscn"

const DAILY_CHALLENGER_POOL: Array[Dictionary] = [
	{
		"id": "challenger_kiera_2v2",
		"name": "ACE DUO KIERA & BRAM",
		"role": "ace_trainer",
		"is_doubles": true,
		"reward_credits": 1450,
		"reward_berry": "amber_sitrus_berry",
		"roster": [
			{ "species_id": "ashenmaw", "level": 18, "held_item": "charred_relic" },
			{ "species_id": "ottebble", "level": 18, "held_item": "damp_amber_shard" },
		],
		"blurb": "Want a fast 2v2 Doubles exhibition in the Sparring Ring? Winners take ₽1,450 and an Amber-Sitrus Berry!",
	},
	{
		"id": "challenger_doran_1v1",
		"name": "SCOUT DORAN",
		"role": "youngster",
		"is_doubles": false,
		"reward_credits": 950,
		"reward_berry": "lum_amber_berry",
		"roster": [
			{ "species_id": "velorix",  "level": 16, "held_item": "oran_sap_berry" },
			{ "species_id": "sapshell", "level": 17, "held_item": "swift_salac_berry" },
		],
		"blurb": "Testing a crisp 1v1 Singles build! Beat my squad for ₽950 and a Lum-Amber Berry.",
	},
	{
		"id": "challenger_selene_2v2",
		"name": "WEATHER DUO SELENE & ROY",
		"role": "marla",
		"is_doubles": true,
		"reward_credits": 1600,
		"reward_berry": "swift_salac_berry",
		"roster": [
			{ "species_id": "monsoodon", "level": 22, "held_item": "damp_amber_shard" },
			{ "species_id": "fulgurops", "level": 22, "held_item": "conductive_core" },
		],
		"blurb": "Rain & Lightning synergy! Take on our 2v2 Exhibition team for ₽1,600 and a Swift-Salac Berry.",
	},
	{
		"id": "challenger_tomas_1v1",
		"name": "BOTANIST TOMAS",
		"role": "scout_male",
		"is_doubles": false,
		"reward_credits": 1100,
		"reward_berry": "amber_sitrus_berry",
		"roster": [
			{ "species_id": "amberglow", "level": 19, "held_item": "amber_sitrus_berry" },
			{ "species_id": "resinmaw",  "level": 20, "held_item": "primal_fang" },
		],
		"blurb": "Fresh off the Honey-Tree trails! Care for a friendly 1v1 exhibition for ₽1,100?",
	},
]

const APPRAISER_TRADE_CATALOG: Array[Dictionary] = [
	{ "item_id": "charred_relic",    "cost_item": "fossilized_sap_chunk", "cost_qty": 2, "label": "Charred Relic (+15% Fire)" },
	{ "item_id": "damp_amber_shard", "cost_item": "fossilized_sap_chunk", "cost_qty": 2, "label": "Damp Amber Shard (Extends Rain)" },
	{ "item_id": "conductive_core",  "cost_item": "fossilized_sap_chunk", "cost_qty": 2, "label": "Conductive Core (+15% Elec/Steel)" },
	{ "item_id": "primal_fang",      "cost_item": "fossilized_sap_chunk", "cost_qty": 2, "label": "Primal Fang (+15% Burst / +20% Primal)" },
	{ "item_id": "chrono_capacitor", "cost_item": "fossilized_sap_chunk", "cost_qty": 2, "label": "Chrono Capacitor (-12% Move CD)" },
	{ "item_id": "leftovers",        "cost_item": "fossilized_sap_chunk", "cost_qty": 2, "label": "Leftovers (4% HP / 4s)" },
]

var guild_clerk: GuildClerkNPC = null
var scout_board: Node2D = null
var sparring_attendant: Node2D = null
var relic_appraiser: Node2D = null
var tea_master: Node2D = null
var arena_terminal: Node2D = null
var lift_down_node: Node2D = null
var challenger_nodes: Array[Node2D] = []
var tea_stools: Array[BenchInteractable] = []
var lounge_npc_refs: Array[Node] = []


func _ready() -> void:
	interior_preset = "med_bay_2f"
	room_size = Vector2(336.0, 216.0)
	allow_follower = true
	super._ready()
	# Disable the default south exterior exit mat — 2F exits cleanly back to 1F via the back-left amber-glass lift!
	if is_instance_valid(_exit_pad_visual):
		_exit_pad_visual.visible = false
	if is_instance_valid(exit_pad):
		exit_pad.monitoring = false
		exit_pad.monitorable = false
	if is_instance_valid(player):
		player.global_position = Vector2(-124.0, -34.0)
		player.set_facing(Vector2.DOWN)
		if is_instance_valid(follower):
			follower.global_position = Vector2(-124.0, -52.0)
	GameState.pending_warp_spawn_id = ""


func _populate_preset_contents() -> void:
	var props_root := Node2D.new()
	props_root.name = "PresetProps"
	entities_layer.add_child(props_root)
	lounge_npc_refs.clear()
	challenger_nodes.clear()
	tea_stools.clear()

	# 1. Back-Left Amber-Glass Lift Down to 1F Med-Bay
	var lift_node := _MedBayLiftInteractable.new()
	lift_node.name = "MedBay1FReturnLift"
	lift_node.position = Vector2(-132.0, -72.0)
	lift_node.target_scene_path = MEDBAY_1F_SCENE_PATH
	lift_node.target_spawn_id = "MedBay1FLiftReturn"
	lift_node.prompt_text = "Take Lift to 1F Med-Bay"
	props_root.add_child(lift_node)
	lift_down_node = lift_node

	# 2. North-West Kindle Guild Desk (GuildClerkNPC) & Warm-Lit Scout & Raid Board
	guild_clerk = GuildClerkNPC.new()
	guild_clerk.name = "KindleGuildClerk"
	guild_clerk.clerk_name = "GUILD CLERK JEAN"
	guild_clerk.pixel_font = pixel_font
	guild_clerk.position = Vector2(-82.0, -54.0)
	guild_clerk.set_meta("character_role", "guild_clerk")
	guild_clerk.set_meta("base_facing", Vector2.DOWN)
	props_root.add_child(guild_clerk)
	lounge_npc_refs.append(guild_clerk)

	var board := _ScoutRaidBoardInteractable.new()
	board.name = "ScoutRaidBoard"
	board.pixel_font = pixel_font
	board.position = Vector2(-42.0, -82.0)
	props_root.add_child(board)
	scout_board = board

	# 3. Center-North Holographic PB Ranked Sparring Ring & Ring Attendant
	var att := _SparringRingAttendantNPC.new()
	att.name = "SparringRingAttendant"
	att.pixel_font = pixel_font
	att.position = Vector2(10.0, -74.0)
	att.set_meta("character_role", "flint")
	att.set_meta("base_facing", Vector2.DOWN)
	props_root.add_child(att)
	sparring_attendant = att
	lounge_npc_refs.append(att)

	# 3b. 2 Rotating Daily Challengers (1 Doubles 2v2 + 1 Singles 1v1, refreshing every 5 battles or sleeping in bed!)
	var active_challengers := ensure_daily_challengers(false)
	var booths := ServicePlan.tables(_resolve_active_building_id())
	var table_positions := [booths[0]+Vector2(19,-21),booths[1]+Vector2(-20,-21)]
	for i in range(mini(2, active_challengers.size())):
		var ch_cfg: Dictionary = active_challengers[i]
		var ch_npc := _DailyChallengerNPC.new()
		ch_npc.name = "DailyChallenger_%d" % i
		ch_npc.challenger_data = ch_cfg.duplicate(true)
		ch_npc.pixel_font = pixel_font
		ch_npc.position = table_positions[i]
		ch_npc.set_meta("character_role", str(ch_cfg.get("role", "ace_trainer")))
		ch_npc.set_meta("base_facing", Vector2.DOWN if i == 0 else Vector2.LEFT)
		props_root.add_child(ch_npc)
		challenger_nodes.append(ch_npc)
		lounge_npc_refs.append(ch_npc)

	# 4. North-East Remote Arena Terminal (Battle Dojo & Battle Tower)
	var term := _RemoteArenaTerminalInteractable.new()
	term.name = "RemoteArenaTerminal"
	term.pixel_font = pixel_font
	term.position = Vector2(118.0, -64.0)
	props_root.add_child(term)
	arena_terminal = term

	# 5. East Wing Relic Appraiser Desk & Enthusiastic Appraiser NPC
	var app := _RelicAppraiserNPC.new()
	app.name = "RelicAppraiserNPC"
	app.pixel_font = pixel_font
	app.position = Vector2(118.0, 12.0)
	app.set_meta("character_role", "relic_appraiser")
	app.set_meta("base_facing", Vector2.LEFT)
	props_root.add_child(app)
	relic_appraiser = app
	lounge_npc_refs.append(app)

	# 6. South-West Cozy Amber-Tea Counter (Tea Master NPC + 2 Sittable Bar Stools!)
	var tea := _TeaMasterNPC.new()
	tea.name = "TeaMasterNPC"
	tea.pixel_font = pixel_font
	tea.position = Vector2(-106.0, 42.0)
	tea.set_meta("character_role", "tea_master")
	tea.set_meta("base_facing", Vector2.DOWN)
	props_root.add_child(tea)
	tea_master = tea
	lounge_npc_refs.append(tea)

	var stool_positions: Array[Vector2] = [Vector2(-120.0, 68.0), Vector2(-92.0, 68.0)]
	for si in range(stool_positions.size()):
		var stool := BenchInteractable.new()
		stool.name = "TeaBarStool_%d" % si
		stool.bench_id = "medbay_2f_tea_stool_%d" % si
		stool.position = stool_positions[si]
		stool.bench_size = Vector2(14.0, 10.0)
		stool.seat_facing = Vector2.UP
		stool.stand_up_offset = Vector2(0.0, 16.0)
		stool.follower_seat_offset = Vector2(20.0, 6.0)
		stool.draw_2d_bench = true
		props_root.add_child(stool)
		tea_stools.append(stool)

	# 7. Solid 1:1 Decorative Furniture Colliders for Med-Bay 2F (Tables, Ring Pylons & Potted Ferns)
	var furn_body := StaticBody2D.new()
	furn_body.name = "MedBay2FFurnitureColliders"
	furn_body.collision_layer = 2
	furn_body.collision_mask = 0
	props_root.add_child(furn_body)
	for frect in [
		Rect2(booths[0]-Vector2(11,11),Vector2(22,22)),
		Rect2(booths[1]-Vector2(11,11),Vector2(22,22)),
		Rect2(-33.0, -66.0, 8.0, 8.0),    # Sparring Ring NW pylon
		Rect2(47.0, -66.0, 8.0, 8.0),     # Sparring Ring NE pylon
		Rect2(-33.0, 14.0, 8.0, 8.0),     # Sparring Ring SW pylon
		Rect2(47.0, 14.0, 8.0, 8.0),      # Sparring Ring SE pylon
		Rect2(-170.0, -3.0, 16.0, 16.0),  # West potted fern
		Rect2(150.0, -96.0, 16.0, 16.0),  # NE potted fern
		Rect2(150.0, 74.0, 16.0, 16.0),   # SE potted fern
	]:
		_add_wall_segment(furn_body, frect)


func _setup_hd2d_interior_diorama(_room_kind: String = "med_bay_2f") -> void:
	if is_instance_valid(_void_backdrop):
		_void_backdrop.visible = false
	if is_instance_valid(_room_visual):
		_room_visual.visible = false
	if is_instance_valid(_exit_pad_visual):
		_exit_pad_visual.visible = false
	if is_instance_valid(entities_layer):
		entities_layer.modulate.a = 0.0
	if is_instance_valid(active_camera):
		active_camera.enabled = false

	_trial_hd2d_stage = HD2DInteriorStage.new()
	_trial_hd2d_stage.name = "HD2DInteriorStage_med_bay_2f"
	add_child(_trial_hd2d_stage)
	_trial_hd2d_stage.setup_room("med_bay_2f", player, null, {
		"follower": follower,
		"assistants": lounge_npc_refs,
		"residence_id": _resolve_active_building_id(),
	})


static func ensure_daily_challengers(force_refresh: bool = false) -> Array[Dictionary]:
	## Keeps 2 Rotating Daily Challengers (always 1 Doubles 2v2 + 1 Singles 1v1),
	## refreshing automatically every 5 completed battles or after sleeping in bed!
	if GameState == null:
		return []
	var stale: bool = force_refresh or GameState.medbay_2f_challengers.is_empty() or (GameState.completed_battles_count - GameState.medbay_2f_challengers_refreshed_at >= 5) or GameState.medbay_2f_challengers_refreshed_at < 0
	if not stale:
		return GameState.medbay_2f_challengers

	var doubles_pool: Array[Dictionary] = []
	var singles_pool: Array[Dictionary] = []
	for entry in DAILY_CHALLENGER_POOL:
		if bool(entry.get("is_doubles", false)):
			doubles_pool.append(entry)
		else:
			singles_pool.append(entry)
	var pick_d: Dictionary = doubles_pool[randi() % doubles_pool.size()].duplicate(true)
	var pick_s: Dictionary = singles_pool[randi() % singles_pool.size()].duplicate(true)
	pick_d["defeated"] = false
	pick_s["defeated"] = false
	GameState.medbay_2f_challengers = [pick_d, pick_s]
	GameState.medbay_2f_challengers_refreshed_at = GameState.completed_battles_count
	return GameState.medbay_2f_challengers


# ==============================================================================
# Interactive Station Inner Classes (Strictly Typed, Self-Contained Modals)
# ==============================================================================

class _MedBayLiftInteractable extends StaticBody2D:
	var target_scene_path: String = MEDBAY_1F_SCENE_PATH
	var target_spawn_id: String = "MedBay1FLiftReturn"
	var prompt_text: String = "Take Lift to 1F Med-Bay"

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(26.0, 20.0)
		col.shape = rect
		add_child(col)

	func get_interact_prompt() -> String:
		return prompt_text

	func interact(_actor: Node = null, perform_scene_change: bool = true) -> Dictionary:
		if AudioManager != null:
			AudioManager.play_sfx("door_slide", 0.02, -3.0)
		if GameState != null:
			GameState.pending_warp_spawn_id = target_spawn_id
			if perform_scene_change:
				GameState.transition_to_scene(target_scene_path, target_spawn_id, 0.22)
		return { "ok": true, "target_scene": target_scene_path, "spawn_id": target_spawn_id }


class _ScoutRaidBoardInteractable extends StaticBody2D:
	var pixel_font: Font
	var _modal: CanvasLayer = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(26.0, 14.0)
		col.shape = rect
		add_child(col)

	func get_interact_prompt() -> String:
		return "Scout & Raid Board"

	func build_live_intel_report() -> Dictionary:
		var w_id: String = WeatherManager.current_weather if WeatherManager != null else "clear"
		var w_disp: String = WeatherManager.get_weather_display_name(w_id) if WeatherManager != null else "CLEAR"
		var w_excl := HabitatEncounterTables.get_weather_exclusive_spec(w_id)
		var w_hint := "Rare %s sightings reported!" % str(w_excl.get("species_id", "")).capitalize() if not w_excl.is_empty() else "Clear skies across Basalt Haven."

		var shaking_trees: Array[String] = []
		var slathered_trees: Array[String] = []
		if GameState != null:
			for raw_tid in GameState.honey_trees.keys():
				var st_d: Dictionary = GameState.honey_trees[raw_tid] as Dictionary
				var st_i: int = int(st_d.get("state", GameState.HoneyTreeState.DRY))
				if st_i == GameState.HoneyTreeState.ATTRACTED:
					shaking_trees.append(str(raw_tid).replace("_", " ").capitalize())
				elif st_i == GameState.HoneyTreeState.SLATHERED:
					slathered_trees.append(str(raw_tid).replace("_", " ").capitalize())

		var raid_alerts: Array[String] = []
		if GameState != null:
			for rk in GameState.active_rift_outbreaks.keys():
				raid_alerts.append("Rift Outbreak @ %s" % str(rk).replace("_", " ").capitalize())
		if raid_alerts.is_empty():
			raid_alerts.append("Deep-Core Solo Expeditions online — 3-mon rental squad ready!")

		return {
			"weather_id": w_id,
			"weather_name": w_disp,
			"weather_hint": w_hint,
			"shaking_honey_trees": shaking_trees,
			"slathered_honey_trees": slathered_trees,
			"raid_alerts": raid_alerts,
		}

	func interact(_actor: Node = null) -> Dictionary:
		var intel := build_live_intel_report()
		open_board_ui(intel)
		return { "ok": true, "intel": intel }

	func open_board_ui(intel: Dictionary) -> void:
		if is_instance_valid(_modal):
			return
		var cl := CanvasLayer.new()
		cl.layer = 82
		cl.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(cl)
		_modal = cl

		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
			root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
		cl.add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.03, 0.06, 0.74)
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(316.0, 152.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.09, 0.14, 0.98)
		sb.border_color = Color("#FFB020")
		sb.set_border_width_all(2)
		sb.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
		MesozoicUIStyle.push_modal_overlay(cl)
		center.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		panel.add_child(vb)

		var hdr := Label.new()
		hdr.text = "KINDLE ISLES — LIVE SCOUT & RAID BOARD"
		if pixel_font != null:
			hdr.add_theme_font_override("font", pixel_font)
		hdr.add_theme_font_size_override("font_size", 8)
		hdr.add_theme_color_override("font_color", Color("#FFD26A"))
		vb.add_child(hdr)

		var shake_arr: Array = intel["shaking_honey_trees"] as Array
		var slath_arr: Array = intel["slathered_honey_trees"] as Array
		var raid_arr: Array = intel["raid_alerts"] as Array
		var honey_line := ("SHAKING NOW: %s!" % ", ".join(shake_arr)) if not shake_arr.is_empty() else (("Slathered (attracting): %s" % ", ".join(slath_arr)) if not slath_arr.is_empty() else "No Amber-Honey Trees slathered yet.")

		var body := Label.new()
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.text = (
			"• LIVE WEATHER FORECAST: %s\n  %s\n\n"
			+ "• AMBER-HONEY TREE TRACKER:\n  %s\n\n"
			+ "• ACTIVE SOLO RAID ALERTS:\n  %s"
		) % [
			str(intel["weather_name"]), str(intel["weather_hint"]),
			honey_line,
			"\n  ".join(raid_arr),
		]
		if pixel_font != null:
			body.add_theme_font_override("font", pixel_font)
		body.add_theme_font_size_override("font_size", 6)
		body.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(body)

		var close_b := Button.new()
		close_b.text = "CLOSE [ESC]"
		close_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(close_b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, false, true)
		close_b.pressed.connect(close_board_ui)
		vb.add_child(close_b)
		close_b.call_deferred("grab_focus")

		if get_tree() != null:
			get_tree().paused = true

	func _exit_tree() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
			_modal = null
			if get_tree() != null:
				get_tree().paused = false

	func close_board_ui() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
		_modal = null
		if get_tree() != null:
			get_tree().paused = false

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_modal):
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			close_board_ui()


class _SparringRingAttendantNPC extends StaticBody2D:
	var pixel_font: Font
	var _modal: CanvasLayer = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(20.0, 16.0)
		col.shape = rect
		add_child(col)
		# Referee Podium directly in front of Attendant (solid + triggers [E] across podium!)
		var pcol := CollisionShape2D.new()
		var prect := RectangleShape2D.new()
		prect.size = Vector2(30.0, 14.0)
		pcol.shape = prect
		pcol.position = Vector2(0.0, 11.0)
		add_child(pcol)

	func get_interact_prompt() -> String:
		return "Sparring Ring (No-Stakes)"

	func build_sparring_battle_context(is_doubles: bool = false, archetype: String = "triassic") -> Dictionary:
		var lead_lv: int = 12
		if GameState != null:
			var spar_lead := GameState.get_first_non_egg_party_member(false)
			if not spar_lead.is_empty():
				lead_lv = clampi(int(spar_lead.get("level", 12)), 8, GameState.MAX_LEVEL)
		var roster: Array[Dictionary] = []
		match archetype:
			"monsoon":
				roster = [
					GameState.create_creature("monsoodon", lead_lv),
					GameState.create_creature("amberglow", lead_lv),
				]
			"storm":
				roster = [
					GameState.create_creature("fulgurops", lead_lv),
					GameState.create_creature("ashenmaw", lead_lv),
				]
			_:
				roster = [
					GameState.create_creature("kindlony", lead_lv),
					GameState.create_creature("cycylo", lead_lv),
				]
		return {
			"mode": "trainer",
			"trainer_id": "medbay_sparring_ring",
			"trainer_name": "HOLO-RING SIMULATOR",
			"is_sparring_bout": true,
			"is_simulated_bout": true,
			"is_doubles": is_doubles,
			"battle_format": "doubles_2v2" if is_doubles else "singles_1v1",
			"party_roster": roster,
			"habitat_id": "cycad_trail",
			"arena_theme": "storm_glass_deck",
			"lighting_preset": "DAYLIGHT_MORNING",
			"no_story_side_effects": true,
		}

	func launch_sparring_bout(is_doubles: bool = false, archetype: String = "triassic", perform_scene_change: bool = true) -> Dictionary:
		if GameState == null or GameState.party.is_empty():
			close_modal()
			return { "ok": false, "reason": "no_party" }
		var ctx := build_sparring_battle_context(is_doubles, archetype)
		close_modal()
		if GameState != null:
			GameState.pending_battle_context = ctx
			GameState.return_overworld_state = {
				"scene_path": "res://overworld/interiors/medbay_2f.tscn",
				"position": Vector2(10.0, -48.0),
				"facing_dir": Vector2.UP,
			}
			if perform_scene_change and get_tree() != null:
				get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
		return ctx

	func interact(_actor: Node = null) -> Dictionary:
		open_modal()
		return { "ok": true }

	func open_modal() -> void:
		if is_instance_valid(_modal):
			return
		var cl := CanvasLayer.new()
		cl.layer = 82
		cl.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(cl)
		_modal = cl

		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
			root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
		cl.add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.03, 0.06, 0.74)
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(290.0, 144.0)
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
		MesozoicUIStyle.push_modal_overlay(cl)
		center.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		panel.add_child(vb)

		var hdr := Label.new()
		hdr.text = "PB RANKED HOLOGRAPHIC SPARRING RING"
		if pixel_font != null:
			hdr.add_theme_font_override("font", pixel_font)
		hdr.add_theme_font_size_override("font_size", 8)
		hdr.add_theme_color_override("font_color", Color("#FFD26A"))
		vb.add_child(hdr)

		var has_party: bool = GameState != null and not GameState.party.is_empty()
		var info := Label.new()
		info.text = "No-stakes simulation: zero item loss, zero blackout penalty, and automatic full heal afterward!" if has_party else "Visit Prof. von Valencius's Lab to receive your first partner before stepping into the Sparring Ring!"
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if pixel_font != null:
			info.add_theme_font_override("font", pixel_font)
		info.add_theme_font_size_override("font_size", 6)
		info.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(info)

		for spec in [
			["SPAR 1v1 SINGLES (TRIASSIC SQUAD)", false, "triassic"],
			["SPAR 2v2 DOUBLES (MONSOON / HONEY DUO)", true, "monsoon"],
			["SPAR 2v2 DOUBLES (STORM / ASHFALL DUO)", true, "storm"],
		]:
			var btn := Button.new()
			btn.text = str(spec[0])
			btn.disabled = not has_party
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			MesozoicUIStyle.style_bronze_button(btn, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, true, false)
			var is_d := bool(spec[1])
			var arch := str(spec[2])
			btn.pressed.connect(func() -> void: launch_sparring_bout(is_d, arch, true))
			vb.add_child(btn)

		var close_b := Button.new()
		close_b.text = "CANCEL [ESC]"
		close_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(close_b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, false, true)
		close_b.pressed.connect(close_modal)
		vb.add_child(close_b)
		close_b.call_deferred("grab_focus")

		if get_tree() != null:
			get_tree().paused = true

	func _exit_tree() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
			_modal = null
			if get_tree() != null:
				get_tree().paused = false

	func close_modal() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
		_modal = null
		if get_tree() != null:
			get_tree().paused = false

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_modal):
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			close_modal()


class _DailyChallengerNPC extends StaticBody2D:
	var challenger_data: Dictionary = {}
	var pixel_font: Font
	var _modal: CanvasLayer = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(18.0, 14.0)
		col.shape = rect
		add_child(col)

	func get_interact_prompt() -> String:
		var fmt := "2v2" if bool(challenger_data.get("is_doubles", false)) else "1v1"
		return "%s (%s Exhibition)" % [str(challenger_data.get("name", "Challenger")), fmt]

	func build_exhibition_context() -> Dictionary:
		var is_d := bool(challenger_data.get("is_doubles", false))
		var roster: Array[Dictionary] = []
		for raw_m in (challenger_data.get("roster", []) as Array):
			var d := raw_m as Dictionary
			var mon := GameState.create_creature(str(d.get("species_id", "kindlony")), int(d.get("level", 16)))
			if not str(d.get("held_item", "")).is_empty():
				mon["held_item"] = str(d["held_item"])
			roster.append(mon)
		return {
			"mode": "trainer",
			"trainer_id": str(challenger_data.get("id", "lounge_challenger")),
			"trainer_name": str(challenger_data.get("name", "Lounge Challenger")),
			"is_lounge_challenger": true,
			"is_doubles": is_d,
			"battle_format": "doubles_2v2" if is_d else "singles_1v1",
			"party_roster": roster,
			"reward_currency": int(challenger_data.get("reward_credits", 1000)),
			"reward_berry": str(challenger_data.get("reward_berry", "amber_sitrus_berry")),
			"habitat_id": "cycad_trail",
			"arena_theme": "storm_glass_deck",
			"no_story_side_effects": true,
		}

	func interact(_actor: Node = null) -> Dictionary:
		open_modal()
		return { "ok": true, "challenger_id": str(challenger_data.get("id", "")) }

	func open_modal() -> void:
		if is_instance_valid(_modal):
			return
		var cl := CanvasLayer.new()
		cl.layer = 82
		cl.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(cl)
		_modal = cl

		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
			root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
		cl.add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.03, 0.06, 0.72)
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(280.0, 118.0)
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
		MesozoicUIStyle.push_modal_overlay(cl)
		center.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		panel.add_child(vb)

		var hdr := Label.new()
		hdr.text = "%s — DAILY CHALLENGER" % str(challenger_data.get("name", "CHALLENGER"))
		if pixel_font != null:
			hdr.add_theme_font_override("font", pixel_font)
		hdr.add_theme_font_size_override("font_size", 7)
		hdr.add_theme_color_override("font_color", Color("#FFD26A"))
		vb.add_child(hdr)

		var has_party: bool = GameState != null and not GameState.party.is_empty()
		var msg := Label.new()
		msg.text = str(challenger_data.get("blurb", "Care for an exhibition bout?")) if has_party else "Come back once you've received your first partner from Prof. von Valencius's Lab — then we'll have an exhibition match!"
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if pixel_font != null:
			msg.add_theme_font_override("font", pixel_font)
		msg.add_theme_font_size_override("font_size", 6)
		msg.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(msg)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		vb.add_child(row)

		var fight_b := Button.new()
		fight_b.text = "ACCEPT EXHIBITION!"
		fight_b.disabled = not has_party
		fight_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fight_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(fight_b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, true, false)
		fight_b.pressed.connect(func() -> void:
			if GameState == null or GameState.party.is_empty():
				close_modal()
				return
			var ctx := build_exhibition_context()
			close_modal()
			if GameState != null:
				GameState.pending_battle_context = ctx
				GameState.return_overworld_state = {
					"scene_path": "res://overworld/interiors/medbay_2f.tscn",
					"position": Vector2(10.0, 26.0),
					"facing_dir": Vector2.UP,
				}
				if get_tree() != null:
					get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
		)
		row.add_child(fight_b)

		var cancel_b := Button.new()
		cancel_b.text = "MAYBE LATER"
		cancel_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cancel_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(cancel_b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, false, true)
		cancel_b.pressed.connect(close_modal)
		row.add_child(cancel_b)
		if has_party:
			fight_b.call_deferred("grab_focus")
		else:
			cancel_b.call_deferred("grab_focus")

		if get_tree() != null:
			get_tree().paused = true

	func _exit_tree() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
			_modal = null
			if get_tree() != null:
				get_tree().paused = false

	func close_modal() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
		_modal = null
		if get_tree() != null:
			get_tree().paused = false

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_modal):
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			close_modal()


class _RelicAppraiserNPC extends StaticBody2D:
	var pixel_font: Font
	var _modal: CanvasLayer = null
	var _feedback_lbl: Label = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(22.0, 18.0)
		col.shape = rect
		add_child(col)
		# Scholar's Relic Appraiser Desk & Bookshelf right beside/behind NPC
		var dcol := CollisionShape2D.new()
		var drect := RectangleShape2D.new()
		drect.size = Vector2(44.0, 68.0)
		dcol.shape = drect
		dcol.position = Vector2(34.0, 1.0)
		add_child(dcol)

	func get_interact_prompt() -> String:
		return "Relic Appraiser Desk"

	func appraise_lead_creature() -> Dictionary:
		var lead: Dictionary = GameState.get_first_non_egg_party_member(false) if GameState != null else {}
		if lead.is_empty():
			return { "lead_name": "None", "held_item": "", "recommendation": "Bring a partner to appraise!" }
		var lname := str(lead.get("display_name", str(lead.get("species_id", "Partner")).capitalize()))
		var held := str(lead.get("held_item", "")).strip_edges().to_lower()
		var atk_v := int(lead.get("atk", 10))
		var spa_v := int(lead.get("sp_atk", 10))
		var spd_v := int(lead.get("spd", 10))
		var rec := ""
		if atk_v >= spa_v and atk_v >= 16:
			rec = "PRIMAL SYNERGY: %s favors heavy physical strikes — pair with Primal Fang or Choice Band!" % lname
		elif spd_v >= atk_v and spd_v >= spa_v:
			rec = "TECH SYNERGY: %s excels at rapid cooldown pressure — pair with Chrono Capacitor or Conductive Core!" % lname
		else:
			rec = "TECH SYNERGY: %s shines on special/tactical pressure — pair with Amber Heart, Damp Amber Shard, or Leftovers!" % lname
		return {
			"lead_name": lname,
			"held_item": held,
			"recommendation": rec,
		}

	func trade_for_relic(target_relic_id: String, auto_save: bool = false) -> Dictionary:
		var clean_id := target_relic_id.strip_edges().to_lower()
		for spec in APPRAISER_TRADE_CATALOG:
			if str(spec["item_id"]) == clean_id:
				var cost_k := str(spec["cost_item"])
				var cost_n := int(spec["cost_qty"])
				if GameState == null or int(GameState.bag.get(cost_k, 0)) < cost_n:
					return { "ok": false, "reason": "insufficient_sap" }
				GameState.bag[cost_k] = int(GameState.bag.get(cost_k, 0)) - cost_n
				if int(GameState.bag[cost_k]) <= 0:
					GameState.bag.erase(cost_k)
				GameState.bag[clean_id] = int(GameState.bag.get(clean_id, 0)) + 1
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
				if auto_save:
					GameState.save_game()
				return { "ok": true, "received_relic": clean_id }
		return { "ok": false, "reason": "unknown_relic" }

	func interact(_actor: Node = null) -> Dictionary:
		var rep := appraise_lead_creature()
		open_modal(rep)
		return { "ok": true, "appraisal": rep }

	func open_modal(rep: Dictionary) -> void:
		if is_instance_valid(_modal):
			return
		var cl := CanvasLayer.new()
		cl.layer = 82
		cl.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(cl)
		_modal = cl

		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
			root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
		cl.add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.03, 0.06, 0.76)
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(328.0, 178.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.09, 0.14, 0.98)
		sb.border_color = Color("#FFB020")
		sb.set_border_width_all(2)
		sb.set_content_margin_all(7)
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
		MesozoicUIStyle.push_modal_overlay(cl)
		center.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		panel.add_child(vb)

		var hdr := HBoxContainer.new()
		vb.add_child(hdr)
		var title := Label.new()
		title.text = "RELIC APPRAISER — PRIMAL & TECH SYNERGY"
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if pixel_font != null:
			title.add_theme_font_override("font", pixel_font)
		title.add_theme_font_size_override("font_size", 7)
		title.add_theme_color_override("font_color", Color("#FFD26A"))
		hdr.add_child(title)
		var close_b := Button.new()
		close_b.text = "CLOSE"
		close_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(close_b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, false, true)
		close_b.pressed.connect(close_modal)
		hdr.add_child(close_b)

		var held_s := "NONE" if str(rep["held_item"]).is_empty() else str(rep["held_item"]).replace("_", " ").to_upper()
		var tip := Label.new()
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.text = "LEAD: %s (Held: %s)\n%s" % [str(rep["lead_name"]).to_upper(), held_s, str(rep["recommendation"])]
		if pixel_font != null:
			tip.add_theme_font_override("font", pixel_font)
		tip.add_theme_font_size_override("font_size", 6)
		tip.add_theme_color_override("font_color", Color("#FFD278"))
		vb.add_child(tip)

		var sap_cnt: int = int(GameState.bag.get("fossilized_sap_chunk", 0)) if GameState != null else 0
		_feedback_lbl = Label.new()
		_feedback_lbl.text = "Trade 2x Fossilized Sap Chunks (Owned: %d) for specialized Held Relics:" % sap_cnt
		if pixel_font != null:
			_feedback_lbl.add_theme_font_override("font", pixel_font)
		_feedback_lbl.add_theme_font_size_override("font_size", 5)
		_feedback_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
		vb.add_child(_feedback_lbl)

		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		MesozoicUIStyle.style_scroll_container(scroll)
		vb.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 3)
		scroll.add_child(list)

		for spec in APPRAISER_TRADE_CATALOG:
			var rh := HBoxContainer.new()
			list.add_child(rh)
			var rl := Label.new()
			rl.text = "%s  (Cost: 2 Sap Chunks)" % str(spec["label"])
			rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if pixel_font != null:
				rl.add_theme_font_override("font", pixel_font)
			rl.add_theme_font_size_override("font_size", 5)
			rl.add_theme_color_override("font_color", Color("#F5EFE6"))
			rh.add_child(rl)

			var tb := Button.new()
			tb.text = "TRADE"
			tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			MesozoicUIStyle.style_bronze_button(tb, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 5, true, false)
			var rid := str(spec["item_id"])
			tb.pressed.connect(func() -> void:
				var tr := trade_for_relic(rid, false)
				var now_sap := int(GameState.bag.get("fossilized_sap_chunk", 0)) if GameState != null else 0
				_feedback_lbl.text = ("Received %s! (Sap Chunks left: %d)" % [rid.replace("_", " ").capitalize(), now_sap]) if bool(tr.get("ok", false)) else ("Need 2 Fossilized Sap Chunks (Owned: %d)." % now_sap)
			)
			rh.add_child(tb)

		close_b.call_deferred("grab_focus")
		if get_tree() != null:
			get_tree().paused = true

	func _exit_tree() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
			_modal = null
			if get_tree() != null:
				get_tree().paused = false

	func close_modal() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
		_modal = null
		if get_tree() != null:
			get_tree().paused = false

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_modal):
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			close_modal()


class _TeaMasterNPC extends StaticBody2D:
	var pixel_font: Font
	var _modal: CanvasLayer = null
	var _feedback_lbl: Label = null

	const TEA_MENU: Array[Dictionary] = [
		{ "id": "warm_amber_tea",   "name": "Warm Amber-Tea",    "price": 350, "desc": "+25 Lead Friendship + 10-min +15% Wild Held-Item buff!" },
		{ "id": "spiced_cycad_brew","name": "Spiced Cycad Brew", "price": 400, "desc": "+20 Lead Friendship + Berry Trees grow 1 battle faster next cycle!" },
		{ "id": "paleo_biscuit",    "name": "Paleo-Biscuit",     "price": 300, "desc": "+18 Friendship boost for your entire active party!" },
	]

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(72.0, 18.0)
		col.shape = rect
		col.position = Vector2(0.0, 11.0)
		add_child(col)
		var npc_col := CollisionShape2D.new()
		var npc_rect := RectangleShape2D.new()
		npc_rect.size = Vector2(20.0, 14.0)
		npc_col.shape = npc_rect
		add_child(npc_col)

	func get_interact_prompt() -> String:
		return "Amber-Tea Counter"

	func purchase_treat(treat_id: String, auto_save: bool = false) -> Dictionary:
		var tid := treat_id.strip_edges().to_lower()
		var item: Dictionary = {}
		for entry in TEA_MENU:
			if str(entry["id"]) == tid:
				item = entry
				break
		if item.is_empty() or GameState == null:
			return { "ok": false, "reason": "unknown_treat" }
		var cost: int = int(item["price"])
		var tea_lead_idx := GameState.get_first_non_egg_party_index(false) if GameState != null else -1
		if tea_lead_idx < 0:
			return { "ok": false, "reason": "no_party" }
		if not GameState.spend_currency(cost, false):
			return { "ok": false, "reason": "insufficient_funds" }

		match tid:
			"warm_amber_tea":
				GameState.add_creature_friendship(tea_lead_idx, 25, false)
				GameState.tea_held_item_buff_timer = GameState.TEA_HELD_ITEM_BUFF_DURATION_SEC
			"spiced_cycad_brew":
				GameState.add_creature_friendship(tea_lead_idx, 20, false)
				GameState.tea_berry_growth_charges += 1
			"paleo_biscuit":
				GameState.add_party_friendship(18, false)
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
			AudioManager.play_cheerful_cry(GameState.party[tea_lead_idx])
		if auto_save:
			GameState.save_game()
		return { "ok": true, "treat_id": tid, "name": str(item["name"]) }

	func interact(_actor: Node = null) -> Dictionary:
		open_modal()
		return { "ok": true }

	func open_modal() -> void:
		if is_instance_valid(_modal):
			return
		var cl := CanvasLayer.new()
		cl.layer = 82
		cl.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(cl)
		_modal = cl

		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
			root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
		cl.add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.03, 0.06, 0.74)
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(316.0, 148.0)
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
		MesozoicUIStyle.push_modal_overlay(cl)
		center.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		panel.add_child(vb)

		var hdr := HBoxContainer.new()
		vb.add_child(hdr)
		var title := Label.new()
		title.text = "COZY AMBER-TEA COUNTER  (%s)" % GameState.format_pokedollars(GameState.wallet if GameState != null else 0)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if pixel_font != null:
			title.add_theme_font_override("font", pixel_font)
		title.add_theme_font_size_override("font_size", 7)
		title.add_theme_color_override("font_color", Color("#FFD26A"))
		hdr.add_child(title)
		var close_b := Button.new()
		close_b.text = "CLOSE"
		close_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(close_b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, false, true)
		close_b.pressed.connect(close_modal)
		hdr.add_child(close_b)

		var has_party: bool = GameState != null and not GameState.party.is_empty()
		_feedback_lbl = Label.new()
		_feedback_lbl.text = "Grab a warm brew or biscuit! Pull up a bar stool with your partner." if has_party else "Visit Prof. von Valencius's Lab for your first partner, then stop by for a warm brew!"
		if pixel_font != null:
			_feedback_lbl.add_theme_font_override("font", pixel_font)
		_feedback_lbl.add_theme_font_size_override("font_size", 5)
		_feedback_lbl.add_theme_color_override("font_color", Color("#4AC8E8"))
		vb.add_child(_feedback_lbl)

		for entry in TEA_MENU:
			var rh := HBoxContainer.new()
			vb.add_child(rh)
			var info := Label.new()
			info.text = "%s (%s)\n%s" % [str(entry["name"]), GameState.format_pokedollars(int(entry["price"])), str(entry["desc"])]
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if pixel_font != null:
				info.add_theme_font_override("font", pixel_font)
			info.add_theme_font_size_override("font_size", 5)
			info.add_theme_color_override("font_color", Color("#F5EFE6"))
			rh.add_child(info)
			var b := Button.new()
			b.text = "ORDER"
			b.disabled = not has_party
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			MesozoicUIStyle.style_bronze_button(b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, true, false)
			var cid := str(entry["id"])
			b.pressed.connect(func() -> void:
				var res := purchase_treat(cid, false)
				if bool(res.get("ok", false)):
					_feedback_lbl.text = "Served %s! Your partner looks delighted!" % str(res.get("name", "Treat"))
				elif str(res.get("reason", "")) == "no_party":
					_feedback_lbl.text = "Come back once you have a partner to share tea with!"
				else:
					_feedback_lbl.text = "Not enough Pokédollars!"
				title.text = "COZY AMBER-TEA COUNTER  (%s)" % GameState.format_pokedollars(GameState.wallet if GameState != null else 0)
			)
			rh.add_child(b)

		close_b.call_deferred("grab_focus")
		if get_tree() != null:
			get_tree().paused = true

	func _exit_tree() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
			_modal = null
			if get_tree() != null:
				get_tree().paused = false

	func close_modal() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
		_modal = null
		if get_tree() != null:
			get_tree().paused = false

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_modal):
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			close_modal()


class _RemoteArenaTerminalInteractable extends StaticBody2D:
	var pixel_font: Font
	var _modal: CanvasLayer = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(24.0, 18.0)
		col.shape = rect
		add_child(col)

	func get_interact_prompt() -> String:
		return "Remote Arena Terminal"

	func is_dojo_unlocked() -> bool:
		return GameState != null and (GameState.cleared_apex_trials.size() >= 2 or GameState.is_prime_sovereign)

	func is_tower_unlocked() -> bool:
		return GameState != null and (GameState.cleared_apex_trials.size() >= 6 or GameState.is_prime_sovereign or bool(GameState.get_flag("citadel_cleared", false)))

	func launch_dojo_bout(perform_scene_change: bool = true) -> Dictionary:
		if not is_dojo_unlocked():
			return { "ok": false, "reason": "locked" }
		var dojo := BattleDojo.new()
		add_child(dojo)
		var ctx: Dictionary = dojo.build_rematch_context("dojo_trial_01_taro")
		dojo.queue_free()
		close_modal()
		if perform_scene_change and GameState != null and not ctx.is_empty():
			GameState.launch_battle(ctx, null, BATTLE_SCENE_PATH)
		return { "ok": true, "mode": "battle_dojo", "context": ctx }

	func launch_tower_bout(perform_scene_change: bool = true) -> Dictionary:
		if not is_tower_unlocked():
			return { "ok": false, "reason": "locked" }
		var btm := BattleTowerManager.new()
		add_child(btm)
		btm.start_tower_run([], false)
		var ctx: Dictionary = btm.prepare_next_round_context()
		if not perform_scene_change:
			btm.end_tower_run("qa_probe", false)
		btm.queue_free()
		close_modal()
		if perform_scene_change and GameState != null and not ctx.is_empty():
			GameState.launch_battle(ctx, null, BATTLE_SCENE_PATH)
		return { "ok": true, "mode": "battle_tower", "context": ctx }

	func interact(_actor: Node = null) -> Dictionary:
		open_modal()
		return { "ok": true, "dojo_unlocked": is_dojo_unlocked(), "tower_unlocked": is_tower_unlocked() }

	func open_modal() -> void:
		if is_instance_valid(_modal):
			return
		var cl := CanvasLayer.new()
		cl.layer = 82
		cl.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(cl)
		_modal = cl

		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		if ResourceLoader.exists("res://ui/amber_hd2d_theme.tres"):
			root.theme = ResourceLoader.load("res://ui/amber_hd2d_theme.tres") as Theme
		cl.add_child(root)

		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.color = Color(0.02, 0.03, 0.06, 0.74)
		root.add_child(dim)

		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(center)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(292.0, 134.0)
		panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, true))
		MesozoicUIStyle.push_modal_overlay(cl)
		center.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		panel.add_child(vb)

		var hdr := Label.new()
		hdr.text = "PALEO-TECH REMOTE ARENA TERMINAL"
		if pixel_font != null:
			hdr.add_theme_font_override("font", pixel_font)
		hdr.add_theme_font_size_override("font_size", 8)
		hdr.add_theme_color_override("font_color", Color("#4AC8E8"))
		vb.add_child(hdr)

		var has_party: bool = GameState != null and not GameState.party.is_empty()
		var dojo_ok := is_dojo_unlocked() and has_party
		var dojo_btn := Button.new()
		dojo_btn.text = "LAUNCH BATTLE DOJO REMATCHES" if dojo_ok else "🔒 BATTLE DOJO (Clear 2 Warden Trials)"
		dojo_btn.disabled = not dojo_ok
		dojo_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(dojo_btn, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, dojo_ok, false)
		dojo_btn.pressed.connect(func() -> void:
			launch_dojo_bout(true)
		)
		vb.add_child(dojo_btn)

		var tower_ok := is_tower_unlocked() and has_party
		var tower_btn := Button.new()
		tower_btn.text = "LAUNCH BATTLE TOWER RUN" if tower_ok else "🔒 BATTLE TOWER (Clear 6 Warden Trials)"
		tower_btn.disabled = not tower_ok
		tower_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(tower_btn, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, tower_ok, false)
		tower_btn.pressed.connect(func() -> void:
			launch_tower_bout(true)
		)
		vb.add_child(tower_btn)

		var close_b := Button.new()
		close_b.text = "CLOSE [ESC]"
		close_b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		MesozoicUIStyle.style_bronze_button(close_b, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 6, false, true)
		close_b.pressed.connect(close_modal)
		vb.add_child(close_b)
		close_b.call_deferred("grab_focus")

		if get_tree() != null:
			get_tree().paused = true

	func _exit_tree() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
			_modal = null
			if get_tree() != null:
				get_tree().paused = false

	func close_modal() -> void:
		if is_instance_valid(_modal):
			MesozoicUIStyle.pop_modal_overlay(_modal)
			_modal.queue_free()
		_modal = null
		if get_tree() != null:
			get_tree().paused = false

	func _unhandled_input(event: InputEvent) -> void:
		if not is_instance_valid(_modal):
			return
		var is_joy_b := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
		if event.is_action_pressed("ui_cancel") or is_joy_b:
			get_viewport().set_input_as_handled()
			close_modal()
