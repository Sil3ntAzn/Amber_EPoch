class_name SunPlumeCovenantInteractable
extends StaticBody2D

## Dedicated Cycad Spire Overworld Actor for Quetzalquaza's Bespoke Amber Epoch Storyline:
##   THE SUN-PLUME COVENANT (100% separate from Rayquaza's Drakeperch Sky-Spine Pillar!)
##
## Supports two roles on Cycad Spire's sunlit northern terrace:
##   - "itzel":            Sun-Chronicler Itzel (unique BW2CharacterSprite + bespoke portrait)
##   - "sun_dial_obelisk": Carved Obsidian & Gold Cretaceous Sun-Dial Obelisk (attunes SUN-PLUME CREST)

signal covenant_interaction_completed(role_kind: String, result: Dictionary)

@export_enum("itzel", "sun_dial_obelisk") var role_kind: String = "itzel"
@export var display_name: String = "Sun-Chronicler Itzel"

var _char_sprite: BW2CharacterSprite = null
var _anim_t: float = 0.0
var _busy: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 4
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("sun_plume_covenant_actors"):
		add_to_group("sun_plume_covenant_actors")
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var sh := RectangleShape2D.new()
		sh.size = Vector2(20.0, 16.0) if role_kind == "itzel" else Vector2(26.0, 20.0)
		col.shape = sh
		add_child(col)
	if role_kind == "itzel":
		_mount_itzel_sprite()


func _mount_itzel_sprite() -> void:
	if is_instance_valid(_char_sprite):
		return
	_char_sprite = BW2CharacterSprite.new()
	_char_sprite.name = "ItzelBW2Sprite"
	_char_sprite.role_id = "sun_chronicler_itzel"
	_char_sprite.target_height_px = 30.0
	_char_sprite.draw_shadow = true
	add_child(_char_sprite)
	_char_sprite.set_character_role("sun_chronicler_itzel")
	_char_sprite.set_facing_dir(Vector2.DOWN)


func get_overworld_texture() -> Texture2D:
	var p := "res://assets/characters/bw2/sun_chronicler_itzel_walk.png"
	if not ResourceLoader.exists(p):
		return null
	var sheet := ResourceLoader.load(p) as Texture2D
	if sheet == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(0.0, 0.0, float(sheet.get_width()) * 0.25, float(sheet.get_height()) * 0.25)
	return at


func _process(delta: float) -> void:
	_anim_t += delta
	if role_kind == "sun_dial_obelisk":
		queue_redraw()


func get_interact_prompt() -> String:
	if role_kind == "sun_dial_obelisk":
		var has_crest := GameState != null and (int(GameState.bag.get("sun_plume_crest", 0)) > 0 or bool(GameState.get_flag("has_sun_plume_crest", false)))
		return "INSPECT SUN-DIAL OBELISK" if has_crest else "ATTUNE SUN-DIAL OBELISK"
	return "TALK TO SUN-CHRONICLER ITZEL"


func interact(player: Node = null, options: Dictionary = {}) -> Dictionary:
	if _busy:
		return { "ok": false, "reason": "busy" }
	_busy = true

	var fast := bool(options.get("fast_mode", false)) or DisplayServer.get_name().to_lower() == "headless"
	var hold_sec := float(options.get("line_hold_sec", 0.08))
	if role_kind == "itzel" and is_instance_valid(_char_sprite) and player is Node2D:
		var dir := ((player as Node2D).global_position - global_position)
		if dir.length() > 1.0:
			_char_sprite.set_facing_dir(dir.normalized())

	if is_instance_valid(player) and player.has_method("set_movement_locked"):
		player.call("set_movement_locked", true)
	elif is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", true)

	var res: Dictionary = {}
	if role_kind == "sun_dial_obelisk":
		res = await _interact_obelisk(fast, hold_sec)
	else:
		res = await _interact_itzel(fast, hold_sec)

	if is_instance_valid(player) and player.has_method("set_movement_locked"):
		player.call("set_movement_locked", false)
	elif is_instance_valid(player) and player.has_method("set_input_locked"):
		player.call("set_input_locked", false)

	_busy = false
	covenant_interaction_completed.emit(role_kind, res)
	return res


func _play_lines(lines: Array, fast: bool, hold_sec: float) -> void:
	if lines.is_empty():
		return
	if SyndicateStoryDirector != null and SyndicateStoryDirector.has_method("_play_dialogue_lines"):
		await SyndicateStoryDirector._play_dialogue_lines(lines, hold_sec, false, fast)


func _interact_itzel(fast: bool, hold_sec: float) -> Dictionary:
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var step := SideStoryManager.get_step(SideStoryManager.STORY_SUN_PLUME)
	var caught_q := GameState != null and (GameState.is_legendary_captured("shrine_quetzalquaza") or GameState.is_species_caught("quetzalquaza"))
	var resolved_q := caught_q or (GameState != null and bool(GameState.side_story_meta.get("sun_plume_quetzalquaza_resolved", false)))

	if step == 0 and not resolved_q:
		var started := SideStoryManager.start_sun_plume_covenant(true, false)
		await _play_lines(started.get("dialogue", []) as Array, fast, hold_sec)
		return started

	if step == 1 and not resolved_q:
		var lines := [
			{
				"speaker": "SUN-CHRONICLER ITZEL",
				"portrait": "sun_chronicler_itzel",
				"text": "Walk east across this terrace to the Ancient Sun-Dial Obelisk and press [E] to align its three solar rings. It will forge the SUN-PLUME CREST for you."
			},
			{
				"speaker": "SUN-CHRONICLER ITZEL",
				"portrait": "sun_chronicler_itzel",
				"text": "Once the Crest shines in your satchel, step through the Golden Sun-Plume Gate beside me to ascend to Quetzalquaza's Solar-Amber Ziggurat!"
			},
		]
		await _play_lines(lines, fast, hold_sec)
		return { "ok": true, "step": 1, "action": "reminder_obelisk" }

	if step == 2 and not resolved_q:
		var lines := [
			{
				"speaker": "SUN-CHRONICLER ITZEL",
				"portrait": "sun_chronicler_itzel",
				"text": "The SUN-PLUME CREST burns bright against your palm! Step through the Golden Sun-Plume Gate just west of me to enter the SOLAR-AMBER ZIGGURAT."
			},
			{
				"speaker": "SUN-CHRONICLER ITZEL",
				"portrait": "sun_chronicler_itzel",
				"text": "Quetzalquaza is no stray sky-dragon—it is the Cretaceous Sun-Sovereign who sheltered Cycad Spire through the great ash-fall. Stand proud before the Sun-Calendar Altar!"
			},
		]
		await _play_lines(lines, fast, hold_sec)
		return { "ok": true, "step": 2, "action": "reminder_ziggurat" }

	if step < 4 and resolved_q:
		var done := SideStoryManager.complete_sun_plume_covenant(true, false)
		await _play_lines(done.get("dialogue", []) as Array, fast, hold_sec)
		return done

	var shiny_seen := GameState != null and bool(GameState.side_story_meta.get("sun_plume_quetzalquaza_shiny", false))
	var epilogue_lines := [
		{
			"speaker": "SUN-CHRONICLER ITZEL",
			"portrait": "sun_chronicler_itzel",
			"text": "The golden sunset above Cycad Spire has never shone warmer since you fulfilled the Sun-Plume Covenant." if not shiny_seen else "An Obsidian-Gold Quetzalquaza answering your call! Our elders spoke of the Eclipse-Plume Sovereign only in whispered hymns!"
		},
		{
			"speaker": "SUN-CHRONICLER ITZEL",
			"portrait": "sun_chronicler_itzel",
			"text": "Your commemorative Sun-Plume Covenant plaque shines proudly in Kindle Museum's Trophy Wing. May warm updrafts always carry your squad!"
		},
	]
	await _play_lines(epilogue_lines, fast, hold_sec)
	return { "ok": true, "step": 4, "action": "epilogue_chat" }


func _interact_obelisk(fast: bool, hold_sec: float) -> Dictionary:
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var has_crest := GameState != null and (int(GameState.bag.get("sun_plume_crest", 0)) > 0 or bool(GameState.get_flag("has_sun_plume_crest", false)))
	if has_crest:
		var lines := [
			{
				"speaker": "ANCIENT SUN-DIAL OBELISK",
				"text": "The obsidian sun-rings hum in golden resonance with your SUN-PLUME CREST. The Golden Sun-Plume Gate to the west leads directly to Quetzalquaza's Solar-Amber Ziggurat!"
			}
		]
		await _play_lines(lines, fast, hold_sec)
		return { "ok": true, "already_attuned": true, "step": SideStoryManager.get_step(SideStoryManager.STORY_SUN_PLUME) }

	var step := SideStoryManager.get_step(SideStoryManager.STORY_SUN_PLUME)
	if step == 0:
		# Smoothly allow direct discovery OR guide them seamlessly by starting + attuning cleanly!
		var intro_lines := [
			{
				"speaker": "ANCIENT SUN-DIAL OBELISK",
				"text": "Carved Mesoamerican sun-rings gleam beneath Cretaceous gold light. Speak with Sun-Chronicler Itzel nearby—or touch the central amber dial to align the Sun-Plume!"
			}
		]
		await _play_lines(intro_lines, fast, hold_sec)
		SideStoryManager.start_sun_plume_covenant(false, false)

	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.02, -2.0)
	var attuned := SideStoryManager.attune_sun_dial_obelisk(true, false)
	await _play_lines(attuned.get("dialogue", []) as Array, fast, hold_sec)
	queue_redraw()
	return attuned


func _draw() -> void:
	if role_kind != "sun_dial_obelisk":
		return
	var has_crest := GameState != null and (int(GameState.bag.get("sun_plume_crest", 0)) > 0 or bool(GameState.get_flag("has_sun_plume_crest", false)))
	var pulse := 0.55 + 0.45 * sin(_anim_t * 3.6)

	# Grounded oval contact shadow
	draw_circle(Vector2(0.0, 7.0), 11.0, Color(0.04, 0.03, 0.05, 0.45))

	# Stepped Mesoamerican dark obsidian base plinth
	draw_rect(Rect2(-13.0, 0.0, 26.0, 8.0), Color("#261E2A"), true)
	draw_rect(Rect2(-13.0, 0.0, 26.0, 8.0), Color("#120C14"), false, 1.0)
	draw_line(Vector2(-12.0, 1.0), Vector2(12.0, 1.0), Color("#D89A34"), 1.0)

	# Carved obsidian obelisk shaft with hammered-gold edge trim
	draw_rect(Rect2(-8.0, -24.0, 16.0, 24.0), Color("#362C3C"), true)
	draw_rect(Rect2(-8.0, -24.0, 4.0, 24.0), Color("#504456"), true)
	draw_rect(Rect2(-8.0, -24.0, 16.0, 24.0), Color("#140E16"), false, 1.0)
	draw_line(Vector2(-7.0, -23.0), Vector2(-7.0, -1.0), Color("#EAB43C"), 1.0)
	draw_line(Vector2(7.0, -23.0), Vector2(7.0, -1.0), Color("#98601E"), 1.0)

	# Glowing turquoise-jade Mesoamerican step-glyphs along shaft
	var glyph_col := Color("#4CE8C4") if has_crest else Color(0.30, 0.90, 0.78, 0.55 + 0.40 * pulse)
	for gy: float in [-18.0, -11.0, -5.0]:
		draw_rect(Rect2(-3.0, gy, 6.0, 3.0), glyph_col, true)

	# Crown Golden Sun-Dial Medallion Disc at top of obelisk!
	var disc_c := Vector2(0.0, -27.0)
	var halo_a := 0.28 + 0.24 * pulse if not has_crest else 0.18
	draw_circle(disc_c, 10.5 + pulse * 1.5, Color(1.0, 0.80, 0.28, halo_a))
	draw_circle(disc_c, 7.5, Color("#140E16"))
	draw_circle(disc_c, 6.5, Color("#EAB43C"))
	draw_circle(disc_c, 3.8, Color("#FFF4B2") if not has_crest else Color("#52F0CA"))
