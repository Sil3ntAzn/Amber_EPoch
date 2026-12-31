class_name WardenIntroDirector
extends CanvasLayer

## 8 Elemental Wardens Diagonal Slash-In Cut-In Director
## (res://scripts/battle/WardenIntroDirector.gd)
##
## Brings all 8 Warden Trial Wardens up to the Superboss cinematic presentation bar:
##  - Diagonal slash-in card ("WARDEN <NAME> // <ELEMENTAL TITLE>")
##  - Elemental pixel speedlines (TEXTURE_FILTER_NEAREST, zero blur)
##  - Crisp pixel Warden portrait in portrait_bezel_amber.png + unique pixel Apex Crest
##  - Signature intro chime before snapping seamlessly into BattleArena
##  - Authoritative per-Warden mid-battle Ace Toast lines & portrait registry

signal cutin_finished(trial_id: String)

const _CrestArt = preload("res://ui/trophy_crest_art.gd")

const WARDEN_PROFILES: Dictionary = {
	"trial_01_taro": {
		"trial_num": 1,
		"warden_name": "Warden Monty",
		"elemental_title": "BASALT FORGE WARDEN",
		"emblem_name": "Basalt Emblem",
		"location": "Ochre Town",
		"portrait_path": "res://assets/characters/bw2/portraits/taro_portrait.png",
		"accent_hex": "#F06A28",
		"ace_toast": "Good! Feel the bedrock answer your strike—Tectonic Brace, hold the line!",
		"outpost_unlock_note": "Basalt Crest mounted in Trophy Room & Excavated Fossil Mount unlocked!",
	},
	"trial_02_mirei": {
		"trial_num": 2,
		"warden_name": "Warden Winnie",
		"elemental_title": "VOLT CONDUIT WARDEN",
		"emblem_name": "Volt Emblem",
		"location": "Fernhollow",
		"portrait_path": "res://assets/portraits/mika.png",
		"accent_hex": "#F6DC38",
		"ace_toast": "Voltage maxed! Let's see your reflexes outrun a live Galvona arc!",
		"outpost_unlock_note": "Volt Crest mounted in Trophy Room & Apex Crest Wall Rack unlocked!",
	},
	"trial_03_garrick": {
		"trial_num": 3,
		"warden_name": "Warden Hector",
		"elemental_title": "CALDERA CRUCIBLE WARDEN",
		"emblem_name": "Caldera Emblem",
		"location": "Kilnwick",
		"portrait_path": "res://assets/portraits/bram.png",
		"accent_hex": "#E6782C",
		"ace_toast": "Stoke the caldera! My ace doesn't buckle—brace for the eruption!",
		"outpost_unlock_note": "Caldera Crest mounted in Trophy Room & Thermal Skimmer tech certified!",
	},
	"trial_04_soren": {
		"trial_num": 4,
		"warden_name": "Warden Agatha",
		"elemental_title": "MIRE SPORE WARDEN",
		"emblem_name": "Mire Emblem",
		"location": "Bogstilt",
		"portrait_path": "res://assets/portraits/ezra.png",
		"accent_hex": "#58D47C",
		"ace_toast": "Breathe deep—the bayou spores turn every misstep into my advantage!",
		"outpost_unlock_note": "Mire Crest mounted in Trophy Room & Golden Caldera Statue unlocked!",
	},
	"trial_05_yara": {
		"trial_num": 5,
		"warden_name": "Warden Marina",
		"elemental_title": "REEF NAUTILUS WARDEN",
		"emblem_name": "Reef Emblem",
		"location": "Port Nautilus",
		"portrait_path": "res://assets/portraits/juno.png",
		"accent_hex": "#3AD4F4",
		"ace_toast": "High tide is rising! Ride the current or get swept right off the reef!",
		"outpost_unlock_note": "Reef Crest mounted in Trophy Room & Conduit Grapple unlocked!",
	},
	"trial_06_cael": {
		"trial_num": 6,
		"warden_name": "Warden Ingrid",
		"elemental_title": "GLACIER WHITECAP VILLAGE WARDEN",
		"emblem_name": "Glacier Emblem",
		"location": "Whitecap Village",
		"portrait_path": "res://assets/portraits/lys.png",
		"accent_hex": "#8EE0FF",
		"ace_toast": "Absolute zero... Watch your footing as the permafrost locks you in!",
		"outpost_unlock_note": "Glacier Crest mounted in Trophy Room & Paleodex Frost Records updated!",
	},
	"trial_07_orin": {
		"trial_num": 7,
		"warden_name": "Warden Basil",
		"elemental_title": "CANOPY SPIRE WARDEN",
		"emblem_name": "Canopy Emblem",
		"location": "Cycadia",
		"portrait_path": "res://assets/portraits/rowan.png",
		"accent_hex": "#4EE268",
		"ace_toast": "Ancient roots never snap! Witness the living heart of Cycadia!",
		"outpost_unlock_note": "Canopy Crest mounted in Trophy Room & Paleodex Sanctuary records updated!",
	},
	"trial_08_draka": {
		"trial_num": 8,
		"warden_name": "Warden Ramona",
		"elemental_title": "APEX DRAGON WARDEN",
		"emblem_name": "Apex Emblem",
		"location": "Pteros Peak",
		"portrait_path": "res://assets/portraits/odessa.png",
		"accent_hex": "#FFD448",
		"ace_toast": "Eight trials brought you here—now face the sovereign roar of Pteros Peak!",
		"outpost_unlock_note": "Final Apex Crest mounted — Epoch Citadel Championship unlocked!",
	},
}

var _trial_id: String = "trial_01_taro"
var _slash_panel: Control = null
var _speedlines: _ElementalSpeedlineBackdrop = null
var _anim_tween: Tween = null


func _init() -> void:
	layer = 91
	process_mode = Node.PROCESS_MODE_ALWAYS


static func get_warden_profile(trial_id_or_name: String) -> Dictionary:
	var norm := trial_id_or_name.strip_edges().to_lower()
	if GameState != null and GameState.has_method("_resolve_canonical_trial_id"):
		var canon := str(GameState._resolve_canonical_trial_id(norm))
		if WARDEN_PROFILES.has(canon):
			return (WARDEN_PROFILES[canon] as Dictionary).duplicate(true)
	if WARDEN_PROFILES.has(norm):
		return (WARDEN_PROFILES[norm] as Dictionary).duplicate(true)
	for k in WARDEN_PROFILES.keys():
		var prof := WARDEN_PROFILES[k] as Dictionary
		var wname := str(prof.get("warden_name", "")).to_lower()
		if not norm.is_empty() and (wname.contains(norm) or norm.contains(wname.replace("warden ", ""))):
			return prof.duplicate(true)
	return (WARDEN_PROFILES["trial_01_taro"] as Dictionary).duplicate(true)


static func get_warden_portrait(trial_id_or_name: String) -> Texture2D:
	var prof := get_warden_profile(trial_id_or_name)
	var p_path := str(prof.get("portrait_path", "res://assets/portraits/flint.png"))
	if ResourceLoader.exists(p_path):
		var loaded := ResourceLoader.load(p_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	return null


static func enrich_trial_battle_context(battle_context: Dictionary) -> Dictionary:
	## Ensures any Warden Trial battle context carries Warden portrait & Ace Toast dialogue.
	var ctx := battle_context.duplicate(true)
	var tid := str(ctx.get("trial_id", ctx.get("trainer_name", "")))
	var prof := get_warden_profile(tid)
	if str(ctx.get("dialogue_ace_toast", "")).strip_edges().is_empty():
		ctx["dialogue_ace_toast"] = str(prof.get("ace_toast", ""))
	if str(ctx.get("trainer_portrait_path", "")).strip_edges().is_empty():
		ctx["trainer_portrait_path"] = str(prof.get("portrait_path", ""))
	if str(ctx.get("trainer_title", "")).strip_edges().is_empty():
		ctx["trainer_title"] = str(prof.get("elemental_title", "WARDEN"))
	ctx["is_apex_trial"] = true
	return ctx


func play_cutin(trial_id: String, instant_showcase: bool = false, hold_sec: float = 1.35) -> void:
	_trial_id = trial_id
	var prof := get_warden_profile(trial_id)
	var accent := Color(str(prof.get("accent_hex", "#F4A236")))
	var trial_num := int(prof.get("trial_num", 1))
	var w_name := str(prof.get("warden_name", "Warden Monty")).to_upper()
	var e_title := str(prof.get("elemental_title", "BASALT FORGE WARDEN")).to_upper()
	var loc := str(prof.get("location", "Ochre Town")).to_upper()
	var emb := str(prof.get("emblem_name", "Basalt Emblem")).to_upper()

	for ch in get_children():
		ch.queue_free()

	var root := Control.new()
	root.name = "WardenCutInRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	# Crisp diagonal elemental pixel speedlines across the middle band (zero blur)
	_speedlines = _ElementalSpeedlineBackdrop.new()
	_speedlines.name = "WardenElementalSpeedlines"
	_speedlines.accent_color = accent
	_speedlines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speedlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_speedlines)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var card := PanelContainer.new()
	card.name = "WardenSlashInCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.custom_minimum_size = Vector2(316.0, 62.0)
	card.size = Vector2(316.0, 62.0)
	card.position = Vector2(34.0, 14.0) if instant_showcase else Vector2(-330.0, 14.0)
	card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0)
	)
	root.add_child(card)
	_slash_panel = card

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	var p_bezel := PanelContainer.new()
	p_bezel.name = "WardenCutInPortraitBezel"
	p_bezel.custom_minimum_size = Vector2(44.0, 44.0)
	p_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 4.0, 4.0, 4.0, 4.0)
	)
	hb.add_child(p_bezel)

	var p_rect := TextureRect.new()
	p_rect.texture = get_warden_portrait(trial_id)
	p_rect.custom_minimum_size = Vector2(36.0, 36.0)
	p_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p_bezel.add_child(p_rect)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var kicker_row := HBoxContainer.new()
	kicker_row.add_theme_constant_override("separation", 4)
	vb.add_child(kicker_row)

	var crest_ico := TextureRect.new()
	crest_ico.texture = _CrestArt.get_crest_texture(trial_num, true)
	crest_ico.custom_minimum_size = Vector2(12.0, 12.0)
	crest_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	kicker_row.add_child(crest_ico)

	var kicker := Label.new()
	kicker.text = "WARDEN TRIAL %d · %s · %s" % [trial_num, loc, emb]
	kicker.add_theme_font_override("font", fnt)
	kicker.add_theme_font_size_override("font_size", 5)
	kicker.add_theme_color_override("font_color", accent.lightened(0.30))
	kicker_row.add_child(kicker)

	var headline := Label.new()
	headline.name = "WardenCutInHeadline"
	headline.text = "%s // %s" % [w_name, e_title]
	headline.add_theme_font_override("font", fnt)
	headline.add_theme_font_size_override("font_size", 7)
	headline.add_theme_color_override("font_color", Color("#FFF3D0"))
	headline.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	headline.add_theme_constant_override("shadow_offset_x", 1)
	headline.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(headline)

	var sub_pill := PanelContainer.new()
	sub_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sub_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0)
	)
	vb.add_child(sub_pill)

	var sub_lbl := Label.new()
	sub_lbl.text = "CHALLENGE INITIATED — PREPARE FOR REAL-TIME COMBAT!"
	sub_lbl.add_theme_font_override("font", fnt)
	sub_lbl.add_theme_font_size_override("font_size", 5)
	sub_lbl.add_theme_color_override("font_color", Color("#E8D6B4"))
	sub_pill.add_child(sub_lbl)

	if AudioManager != null:
		AudioManager.play_sfx("exclamation_alert", 0.0, -2.0, "SFX_UI")
		AudioManager.play_sfx("intensity_stinger", 0.0, -4.0, "SFX_BATTLE")

	if not instant_showcase and is_inside_tree():
		if is_instance_valid(_anim_tween):
			_anim_tween.kill()
		_anim_tween = create_tween()
		_anim_tween.tween_property(card, "position:x", 34.0, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_anim_tween.tween_interval(maxf(0.4, hold_sec))
		_anim_tween.tween_property(card, "position:x", 400.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_anim_tween.parallel().tween_property(_speedlines, "modulate:a", 0.0, 0.20)
		_anim_tween.tween_callback(func() -> void:
			cutin_finished.emit(_trial_id)
			queue_free()
		)


func get_slash_card() -> Control:
	return _slash_panel


class _ElementalSpeedlineBackdrop extends Control:
	var accent_color: Color = Color("#F4A236")
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var band_top := 8.0
		var band_h := 74.0
		# Diagonal slash-cut dark basalt speedline ribbon
		var poly := PackedVector2Array([
			Vector2(0.0, band_top + 6.0),
			Vector2(w, band_top),
			Vector2(w, band_top + band_h - 6.0),
			Vector2(0.0, band_top + band_h),
		])
		draw_colored_polygon(poly, Color(0.06, 0.06, 0.09, 0.86))
		# Top & bottom glowing elemental diagonal trim rails
		draw_line(poly[0], poly[1], accent_color, 2.0)
		draw_line(poly[3], poly[2], Color("#FFE28A"), 2.0)
		# Crisp horizontal pixel speedlines streaking across the ribbon
		for i in range(14):
			var y := band_top + 8.0 + float(i) * 4.5
			var speed := 140.0 + float((i * 37) % 90)
			var seg_w := 28.0 + float((i * 23) % 44)
			var x := fmod(_t * speed + float(i * 47), w + seg_w) - seg_w
			var col := accent_color if (i % 2 == 0) else Color("#FFE28A")
			col.a = 0.42 if (i % 3 == 0) else 0.24
			draw_rect(Rect2(Vector2(floor(x), floor(y)), Vector2(seg_w, 1.5)), col)
