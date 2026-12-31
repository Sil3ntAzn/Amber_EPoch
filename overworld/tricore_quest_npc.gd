class_name TriCoreQuestNPC
extends StaticBody2D

## Post-Game "The Tri-Core Protocol" Quest NPCs for Splice Port (res://overworld/tricore_quest_npc.gd).
## Supports two roles placed cleanly in fusion_splice_port.tscn:
##  1. "valencius_protocol" — Professor von Valencius outside Splice Port Fusion Lab:
##     Starts "The Tri-Core Protocol", tracks the 3 Tri-Core Stabilizer Shards (from any 3
##     LegendarySanctuaryShrine bosses or defeating Post-Game Rival Rory), and unlocks
##     StoryFlags.TRICORE_SPLICER_UNLOCKED (activating TRI-CORE MODE in FuseCruciblePopup).
##  2. "rival_vex_tricore" — Post-Game Rival Rory challenging the player with his stabilized
##     Kindlony + Finnyx + Cycylo Starter Trio Triple Fusion ("Tri-Epoch Sovereign"), awarding
##     a Tri-Core Stabilizer Shard on victory.

signal quest_started
signal protocol_unlocked
signal vex_battle_requested(battle_context: Dictionary)

@export_enum("valencius_protocol", "rival_vex_tricore") var npc_role: String = "valencius_protocol"
@export var npc_name: String = "Prof. von Valencius"
@export var accent_color: Color = Color(1.0, 0.78, 0.22)
@export var coat_color: Color = Color(0.92, 0.94, 0.98)
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var pixel_font: Font

var _dlg_layer: CanvasLayer = null
var _active_player: OverworldPlayer = null
var _t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("tricore_quest_npcs"):
		add_to_group("tricore_quest_npcs")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18.0, 14.0)
		col.shape = shape
		add_child(col)
	if GameState != null and GameState.has_signal("story_flag_changed") and not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.connect(_on_story_flag_changed)
	refresh_visibility()


func _on_story_flag_changed(_f: String = "", _v: Variant = null) -> void:
	refresh_visibility()


func is_npc_story_visible() -> bool:
	if npc_role != "rival_vex_tricore":
		return true
	if GameState == null:
		return false
	# Post-game Rival Rory only appears at Splice Port once the main story / Champion arc is cleared or Tri-Core quest started!
	return GameState.is_prime_sovereign \
		or bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false)) \
		or bool(GameState.get_flag(GameState.StoryFlags.TRICORE_QUEST_STARTED, false))


func refresh_visibility() -> bool:
	var show := is_npc_story_visible()
	visible = show
	collision_layer = 4 if show else 0
	return show


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _exit_tree() -> void:
	if GameState != null and GameState.has_signal("story_flag_changed") and GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.disconnect(_on_story_flag_changed)
	_close_dialogue()


func get_interact_prompt() -> String:
	if npc_role == "rival_vex_tricore":
		return "CHALLENGE RIVAL RORY (TRI-CORE)"
	return "PROF. VON VALENCIUS — TRI-CORE PROTOCOL"


func build_vex_battle_context() -> Dictionary:
	var lvl: int = maxi(72, GameState.get_current_level_cap())
	var m1 := GameState.create_creature("tyranitar", lvl - 2, "adamant")
	m1["moves"] = ["stealth_rock", "stone_edge", "crunch", "earthquake"]
	m1["held_item"] = "smooth_rock"
	var m2 := GameState.create_creature("dragonite", lvl, "jolly")
	m2["moves"] = ["dragon_dance", "extreme_speed", "dragon_claw", "roost"]
	m2["held_item"] = "leftovers"
	var ace := GameState.create_vex_starter_tricore(lvl + 2)
	return {
		"mode": "trainer",
		"trainer_id": "postgame_rival_vex_tricore",
		"trainer_name": "Rival Rory",
		"boss_id": "rival_vex_tricore",
		"ai_profile": "petra_haze_baton",
		"party_roster": [m1, m2, ace],
		"prize_money": 9500,
		"event_flag_to_set": GameState.StoryFlags.TRICORE_VEX_DEFEATED,
		"awards_tricore_shard": true,
		"tricore_shard_source": "rival_vex_tricore",
		"hazard_preset_id": "storm_conduits",
		"habitat_id": "splice_port",
		"weather": GameState.current_overworld_weather,
		"is_champion_battle": true,
	}


func interact(player_node: OverworldPlayer = null) -> Dictionary:
	if not refresh_visibility():
		return { "status": "hidden" }
	_active_player = player_node
	if npc_role == "rival_vex_tricore":
		return _interact_rival_vex()
	return _interact_valencius()


func _interact_valencius() -> Dictionary:
	var shards: int = GameState.get_tricore_shard_count()
	var req: int = GameState.TRICORE_SHARDS_REQUIRED

	if GameState.is_tricore_splicer_unlocked():
		var msg := "The Tri-Core Protocol is fully stabilized! Open any Fuse Crucible and press [E] for TRI-CORE MODE to unite Starter, Legendary, or Fossil Trios."
		HD2DDialogueBox.show_quick_dialogue(self, "PROF. VON VALENCIUS", msg, "valencius", _active_player)
		return { "status": "already_unlocked", "shards": shards, "required": req }

	if not bool(GameState.get_flag(GameState.StoryFlags.TRICORE_QUEST_STARTED, false)):
		GameState.set_flag(GameState.StoryFlags.TRICORE_QUEST_STARTED, true, false)
		quest_started.emit()

	if shards >= req:
		var res := GameState.try_complete_tricore_protocol(false)
		if bool(res.get("ok", false)):
			if AudioManager != null:
				AudioManager.play_jingle("evolution_complete")
			var msg := "Brilliant! All 3 Tri-Core Stabilizer Shards have harmonized March's confiscated schematics—TRI-CORE MODE is now unlocked inside the Fuse Crucible!"
			HD2DDialogueBox.show_quick_dialogue(self, "PROF. VON VALENCIUS", msg, "valencius", _active_player)
			protocol_unlocked.emit()
			return { "status": "unlocked", "shards": shards, "required": req }

	var prog_msg := "We confiscated March's Tri-Core schematics from Stormcrest, but they need 3 Stabilizer Shards to splice safely (%d/%d collected). Clear Legendary Sanctuaries or defeat Rival Rory here at Splice Port!" % [shards, req]
	HD2DDialogueBox.show_quick_dialogue(self, "PROF. VON VALENCIUS", prog_msg, "valencius", _active_player)
	return { "status": "in_progress", "shards": shards, "required": req }


func _interact_rival_vex() -> Dictionary:
	var defeated := bool(GameState.get_flag(GameState.StoryFlags.TRICORE_VEX_DEFEATED, false))
	var ctx := build_vex_battle_context()
	var intro := "Back for another shot at my Tri-Epoch Sovereign? Good—an apex champion never turns down a challenger!" if defeated else "Three eras spliced into one crown—and naturally, I mastered the Tri-Core Protocol before you even docked. Beat my Tri-Epoch Sovereign if you want this Stabilizer Shard!"
	_show_dialogue("RIVAL RORY", intro, Color(1.0, 0.56, 0.24))
	vex_battle_requested.emit(ctx)
	if auto_launch_battle and not battle_scene_path.is_empty() and is_inside_tree():
		GameState.launch_battle(ctx, _active_player, battle_scene_path)
	return { "status": "battle_launched", "already_defeated": defeated, "battle_context": ctx }


func _show_dialogue(speaker: String, body: String, border: Color) -> void:
	if not is_inside_tree():
		return
	_close_dialogue()
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "TriCoreQuestDialogue"
	_dlg_layer.layer = 72
	add_child(_dlg_layer)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.position = Vector2(12.0, 172.0)
	panel.size = Vector2(360.0, 58.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.97)
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_dlg_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	var s_lbl := Label.new()
	s_lbl.text = speaker
	if pixel_font != null:
		s_lbl.add_theme_font_override("font", pixel_font)
	s_lbl.add_theme_font_size_override("font_size", 8)
	s_lbl.add_theme_color_override("font_color", border)
	vbox.add_child(s_lbl)

	var b_lbl := Label.new()
	b_lbl.text = body
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if pixel_font != null:
		b_lbl.add_theme_font_override("font", pixel_font)
	b_lbl.add_theme_font_size_override("font_size", 7)
	b_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vbox.add_child(b_lbl)

	if is_instance_valid(_dlg_layer):
		var d_tw := _dlg_layer.create_tween()
		d_tw.tween_interval(3.2)
		d_tw.tween_callback(_close_dialogue)
		HD2DDialogueBox.attach_dismiss_on_confirm(_dlg_layer, d_tw, _close_dialogue)


func _close_dialogue() -> void:
	if is_instance_valid(_dlg_layer):
		_dlg_layer.queue_free()
	_dlg_layer = null


func _draw() -> void:
	var pulse := 0.55 + 0.45 * sin(_t * 4.0)
	draw_circle(Vector2(0.0, 5.0), 7.0, Color(0.0, 0.0, 0.0, 0.36))
	# Crisp Gen 5 researcher / rival sprite silhouette
	draw_rect(Rect2(-6.0, -9.0, 12.0, 13.0), coat_color)
	draw_rect(Rect2(-5.0, -3.0, 10.0, 2.5), accent_color)
	draw_rect(Rect2(-4.5, -16.0, 9.0, 7.5), Color(0.94, 0.78, 0.64))
	var hair_col := Color(0.76, 0.80, 0.86) if npc_role == "valencius_protocol" else Color(0.22, 0.14, 0.34)
	draw_rect(Rect2(-5.0, -18.5, 10.0, 3.5), hair_col)
	# Floating Tri-Core quest beacon when active/ready
	var show_beacon := (
		(npc_role == "valencius_protocol" and not GameState.is_tricore_splicer_unlocked())
		or (npc_role == "rival_vex_tricore" and not bool(GameState.get_flag(GameState.StoryFlags.TRICORE_VEX_DEFEATED, false)))
	)
	if show_beacon:
		var bob := -24.0 + sin(_t * 4.5) * 2.0
		draw_circle(Vector2(0.0, bob), 4.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.35 + 0.30 * pulse))
		draw_arc(Vector2(0.0, bob), 4.5, 0.0, TAU, 16, accent_color, 1.2)
