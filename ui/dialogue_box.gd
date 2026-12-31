class_name HD2DDialogueBox
extends CanvasLayer

## Unified Global HD-2D Bronze-and-Navy Dialogue Box & Portrait UI (res://ui/dialogue_box.tscn).
## Matches the ornate gold-and-bronze double-border + deep navy (#101828 / #162033) aesthetic
## of RestBedDialog and the 16-bit HD-2D Kindle Isles interiors:
##   - Deep navy semi-opaque main frame with double bronze/gold border & filigree corners
##   - Separate framed bronze-and-navy Speaker Nameplate anchored above top-left
##   - Left-side bottom-aligned HD-2D Portrait slot (auto-resolves "mom" -> wren.png, etc.)
##   - Crisp TEXTURE_FILTER_NEAREST body text + animated golden `▼ [ENTER / E / CLICK]` prompt
##   - Registers with MesozoicUIStyle.register_active_dialogue() so bottom exploration HUD bars
##     hide cleanly while dialogue is active and return automatically when dismissed.

signal dialogue_opened(speaker: String)
signal line_advanced(line_index: int, total_lines: int)
signal dialogue_finished

const SCENE_PATH: String = "res://ui/dialogue_box.tscn"
const MAIN_FRAME_TEX_PATH: String = "res://assets/ui/frames/dialogue_box_navy_bronze_9p.png"
const NAMEPLATE_TEX_PATH: String = "res://assets/ui/frames/dialogue_nameplate_9p.png"
const PORTRAIT_FRAME_TEX_PATH: String = "res://assets/ui/frames/dialogue_portrait_frame_9p.png"

const SPEAKER_PORTRAIT_ALIASES: Dictionary = {
	"mom": "res://assets/portraits/wren.png",
	"wren": "res://assets/portraits/wren.png",
	"mother": "res://assets/portraits/wren.png",
	"guardian": "res://assets/portraits/wren.png",
	"aurora": "res://assets/portraits/aurora.png",
	"vex": "res://assets/characters/bw2/portraits/vex_portrait.png",
	"rival vex": "res://assets/characters/bw2/portraits/vex_portrait.png",
	"champion vex": "res://assets/characters/bw2/portraits/vex_portrait.png",
	"valencius": "res://assets/characters/bw2/portraits/valencius_portrait.png",
	"professor": "res://assets/characters/bw2/portraits/valencius_portrait.png",
	"prof. von valencius": "res://assets/characters/bw2/portraits/valencius_portrait.png",
	"professor von valencius": "res://assets/characters/bw2/portraits/valencius_portrait.png",
	"sera": "res://assets/characters/bw2/portraits/sera_portrait.png",
	"admin sera": "res://assets/characters/bw2/portraits/sera_portrait.png",
	"taro": "res://assets/characters/bw2/portraits/taro_portrait.png",
	"warden taro": "res://assets/characters/bw2/portraits/taro_portrait.png",
	"warden_taro": "res://assets/characters/bw2/portraits/taro_portrait.png",
	"mirei": "res://assets/portraits/mika.png",
	"warden mirei": "res://assets/portraits/mika.png",
	"warden_mirei": "res://assets/portraits/mika.png",
	"garrick": "res://assets/portraits/bram.png",
	"warden garrick": "res://assets/portraits/bram.png",
	"warden_garrick": "res://assets/portraits/bram.png",
	"soren": "res://assets/portraits/ezra.png",
	"warden soren": "res://assets/portraits/ezra.png",
	"warden_soren": "res://assets/portraits/ezra.png",
	"yara": "res://assets/portraits/juno.png",
	"warden yara": "res://assets/portraits/juno.png",
	"warden_yara": "res://assets/portraits/juno.png",
	"cael": "res://assets/portraits/lys.png",
	"warden cael": "res://assets/portraits/lys.png",
	"warden_cael": "res://assets/portraits/lys.png",
	"orin": "res://assets/portraits/rowan.png",
	"warden orin": "res://assets/portraits/rowan.png",
	"warden_orin": "res://assets/portraits/rowan.png",
	"archivist orin": "res://assets/characters/bw2/portraits/archetypes/campfire_lorekeeper_neutral.png",
	"draka": "res://assets/portraits/odessa.png",
	"warden draka": "res://assets/portraits/odessa.png",
	"warden_draka": "res://assets/portraits/odessa.png",
	"aurelius": "res://assets/characters/bw2/portraits/aurelius_portrait.png",
	"grand warden aurelius": "res://assets/characters/bw2/portraits/aurelius_portrait.png",
	"vespera": "res://assets/characters/bw2/portraits/vespera_portrait.png",
	"director vespera": "res://assets/characters/bw2/portraits/vespera_portrait.png",
	"supreme director vespera": "res://assets/characters/bw2/portraits/vespera_portrait.png",
	"kael": "res://assets/portraits/hale.png",
	"director kael": "res://assets/portraits/hale.png",
	"regional director kael": "res://assets/portraits/hale.png",
	"korr": "res://assets/characters/bw2/portraits/korr_portrait.png",
	"admin korr": "res://assets/characters/bw2/portraits/korr_portrait.png",
	"petra": "res://assets/portraits/vesper.png",
	"admin petra": "res://assets/portraits/vesper.png",
	"voss": "res://assets/portraits/rook.png",
	"admin voss": "res://assets/portraits/rook.png",
	"itzel": "res://assets/characters/bw2/portraits/sun_chronicler_itzel_portrait.png",
	"sun-chronicler itzel": "res://assets/characters/bw2/portraits/sun_chronicler_itzel_portrait.png",
	"volo": "res://assets/characters/bw2/portraits/volo_portrait.png",
	"alder": "res://assets/characters/bw2/portraits/alder_portrait.png",
	"ginkgo": "res://assets/characters/bw2/portraits/relic_appraiser_portrait.png",
	"prof. ginkgo": "res://assets/characters/bw2/portraits/relic_appraiser_portrait.png",
	"mika": "res://assets/portraits/mika.png",
	"bram": "res://assets/portraits/bram.png",
}

const SPEAKER_ROLE_MAP: Dictionary = {
	"vex": { "role": "BASIN CHALLENGER", "col": Color("#FFB858"), "pitch": 1.05 },
	"rival": { "role": "BASIN CHALLENGER", "col": Color("#FFB858"), "pitch": 1.05 },
	"champion": { "role": "EPOCH CHAMPION", "col": Color("#FFE668"), "pitch": 1.02 },
	"valencius": { "role": "PALEO-RESEARCHER", "col": Color("#8CEEFF"), "pitch": 0.86 },
	"professor": { "role": "PALEO-RESEARCHER", "col": Color("#8CEEFF"), "pitch": 0.86 },
	"mom": { "role": "BASALT HAVEN", "col": Color("#FFC488"), "pitch": 1.10 },
	"wren": { "role": "BASALT HAVEN", "col": Color("#FFC488"), "pitch": 1.10 },
	"warden": { "role": "WARDEN", "col": Color("#FF9E58"), "pitch": 0.90 },
	"councilor": { "role": "EPOCH COUNCIL", "col": Color("#D8A6FF"), "pitch": 0.92 },
	"vespera": { "role": "SOCIETY SUPREME DIRECTOR", "col": Color("#E07CFF"), "pitch": 0.90 },
	"kael": { "role": "CHIEF ENGINEER", "col": Color("#E07CFF"), "pitch": 0.88 },
	"petra": { "role": "SOCIETY EXCAVATION", "col": Color("#F4A236"), "pitch": 0.96 },
	"voss": { "role": "SOCIETY STORM-GRID", "col": Color("#63E2FF"), "pitch": 0.90 },
	"korr": { "role": "SOCIETY STRIKE LEAD", "col": Color("#FF8852"), "pitch": 0.86 },
	"sera": { "role": "SOCIETY GENETICIST", "col": Color("#63E2FF"), "pitch": 1.02 },
	"syndicate": { "role": "PRESERVATION SOCIETY", "col": Color("#E07CFF"), "pitch": 0.94 },
	"tablet": { "role": "ANCIENT ACCORD LORE", "col": Color("#FFD274"), "pitch": 0.78 },
	"chronicle": { "role": "ANCIENT ACCORD LORE", "col": Color("#FFD274"), "pitch": 0.78 },
	"stele": { "role": "ANCIENT ACCORD LORE", "col": Color("#FFD274"), "pitch": 0.78 },
	"sign": { "role": "FIELD MARKER", "col": Color("#B8D4E8"), "pitch": 0.96 },
	"plaque": { "role": "FIELD PLAQUE", "col": Color("#B8D4E8"), "pitch": 0.96 },
}

@export var pixel_font: Font
@export var advance_prompt_text: String = "▼ [ENTER / E / CLICK]"

@onready var root_control: Control = get_node_or_null("Root") as Control
@onready var nameplate_panel: PanelContainer = get_node_or_null("Root/NameplatePanel") as PanelContainer
@onready var speaker_label: Label = get_node_or_null("Root/NameplatePanel/SpeakerLabel") as Label
var _header_hbox: HBoxContainer = null
var _subtitle_label: Label = null
var _shiny_tag_label: Label = null
@onready var dialogue_panel: PanelContainer = get_node_or_null("Root/DialoguePanel") as PanelContainer
@onready var content_hbox: HBoxContainer = get_node_or_null("Root/DialoguePanel/ContentHBox") as HBoxContainer
@onready var portrait_holder: Control = get_node_or_null("Root/DialoguePanel/ContentHBox/PortraitHolder") as Control
@onready var portrait_frame: PanelContainer = get_node_or_null("Root/DialoguePanel/ContentHBox/PortraitHolder/PortraitFrame") as PanelContainer
@onready var portrait_rect: TextureRect = get_node_or_null("Root/DialoguePanel/ContentHBox/PortraitHolder/PortraitFrame/PortraitRect") as TextureRect
@onready var text_vbox: VBoxContainer = get_node_or_null("Root/DialoguePanel/ContentHBox/TextVBox") as VBoxContainer
@onready var body_label: Label = get_node_or_null("Root/DialoguePanel/ContentHBox/TextVBox/BodyLabel") as Label
@onready var advance_label: Label = get_node_or_null("Root/DialoguePanel/ContentHBox/TextVBox/AdvanceLabel") as Label

const OPEN_DEBOUNCE_SEC: float = 0.14
const ADVANCE_DEBOUNCE_SEC: float = 0.12

var _is_open: bool = false
var _is_typing: bool = false
var _visible_chars: float = 0.0
var _last_blip_char: int = -1
var _open_lockout: float = 0.0
var _advance_debounce: float = 0.0
var _lines: PackedStringArray = PackedStringArray()
var _line_idx: int = 0
var _on_done: Callable = Callable()
var _locked_player: OverworldPlayer = null
var _hidden_hud_layers: Array[CanvasLayer] = []
var _anim_t: float = 0.0
var _registered_active: bool = false
var _voice_pitch: float = 1.0


func _ready() -> void:
	layer = 72
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_tree_and_styling()
	visible = false


func _exit_tree() -> void:
	if _is_open and is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
	_locked_player = null
	_is_open = false
	_unregister_active()
	_restore_hidden_hud_layers()


func is_dialogue_open() -> bool:
	return _is_open


func is_typing() -> bool:
	return _is_typing


func get_line_index() -> int:
	return _line_idx


func get_lockout_remaining() -> float:
	return maxf(_open_lockout, _advance_debounce)


func _resolve_active_player(explicit_player: OverworldPlayer) -> OverworldPlayer:
	if is_instance_valid(explicit_player):
		return explicit_player
	if is_inside_tree() and get_tree() != null:
		var raw_p := get_tree().get_first_node_in_group("player")
		if raw_p is OverworldPlayer:
			return raw_p as OverworldPlayer
	return null


func _release_stray_ui_focus() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()


func _begin_line_reveal(text_str: String) -> void:
	if not is_instance_valid(body_label):
		return
	body_label.text = text_str
	_last_blip_char = -1
	var instant: bool = (
		(TrainerSettings != null and TrainerSettings.is_instant_text_active())
		or text_str.is_empty()
	)
	var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant or cps <= 0.0 or cps >= 500.0:
		_visible_chars = float(text_str.length())
		body_label.visible_characters = -1
		_is_typing = false
		_advance_debounce = ADVANCE_DEBOUNCE_SEC
		if is_instance_valid(advance_label):
			advance_label.visible = true
			advance_label.modulate.a = 1.0
	else:
		_visible_chars = 0.0
		body_label.visible_characters = 0
		_is_typing = true
		_advance_debounce = 0.0
		if is_instance_valid(advance_label):
			advance_label.visible = true
			advance_label.modulate.a = 0.0


func _finish_current_line_instantly() -> void:
	_is_typing = false
	if is_instance_valid(body_label):
		body_label.visible_characters = -1
	_advance_debounce = ADVANCE_DEBOUNCE_SEC
	if AudioManager != null and AudioManager.has_method("stop_dialogue_bleeps"):
		AudioManager.stop_dialogue_bleeps()
	if is_instance_valid(advance_label):
		advance_label.visible = true
		advance_label.modulate.a = 1.0


func open_dialogue(
	speaker: String,
	lines: PackedStringArray,
	on_done: Callable = Callable(),
	portrait_override: Texture2D = null,
	portrait_id: String = "",
	lock_player: OverworldPlayer = null,
	hide_hud_layer: CanvasLayer = null
) -> void:
	if lines.is_empty():
		return
	_ensure_tree_and_styling()
	_release_stray_ui_focus()

	_lines = PackedStringArray()
	for ln in lines:
		_lines.append(GameState.format_story_text(str(ln)) if GameState != null else str(ln))
	_line_idx = 0
	_on_done = on_done
	_is_open = true
	_anim_t = 0.0
	_open_lockout = OPEN_DEBOUNCE_SEC
	_locked_player = _resolve_active_player(lock_player)

	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(true)

	_restore_hidden_hud_layers()
	if is_instance_valid(hide_hud_layer) and hide_hud_layer.visible:
		hide_hud_layer.visible = false
		_hidden_hud_layers.append(hide_hud_layer)

	_register_active()

	# Speaker Nameplate badge + Role Subtitle Pill + Voice Pitch tuning!
	var spk_raw := speaker.strip_edges()
	var spk_clean := GameState.format_story_text(spk_raw) if GameState != null else spk_raw
	var role_meta := _resolve_speaker_role_meta(spk_raw, portrait_id)
	_voice_pitch = float(role_meta.get("pitch", 1.0))
	_ensure_legendary_header_nodes()
	if is_instance_valid(_shiny_tag_label):
		_shiny_tag_label.visible = false
	if is_instance_valid(_subtitle_label):
		var role_txt := str(role_meta.get("role", "")).strip_edges()
		if not role_txt.is_empty():
			_subtitle_label.text = "· " + role_txt
			_subtitle_label.add_theme_color_override("font_color", role_meta.get("col", Color("#8CEEFF")) as Color)
			_subtitle_label.visible = true
		else:
			_subtitle_label.visible = false
	if is_instance_valid(nameplate_panel) and is_instance_valid(speaker_label):
		if spk_clean.is_empty():
			nameplate_panel.visible = false
		else:
			speaker_label.text = spk_clean.to_upper()
			nameplate_panel.visible = true
			nameplate_panel.reset_size()

	# Character Portrait slot (bottom-aligned inside left side of box)
	var resolved_tex := portrait_override if portrait_override != null else _resolve_portrait_texture(spk_raw, portrait_id)
	if is_instance_valid(portrait_holder) and is_instance_valid(portrait_rect):
		if resolved_tex != null:
			portrait_rect.texture = _frame_portrait(resolved_tex)
			portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			portrait_holder.visible = true
		else:
			portrait_rect.texture = null
			portrait_holder.visible = false

	_update_advance_prompt_label()
	_begin_line_reveal(_lines[0])

	visible = true
	BattleSFX.play_cue("select", self)
	dialogue_opened.emit(spk_clean)


func open_legendary_dialogue(
	speaker: String,
	biome_subtitle: String,
	line_text: String,
	subtitle_color: Color = Color("#8CEEFF"),
	is_shiny: bool = false,
	on_done: Callable = Callable(),
	play_select_sfx: bool = false
) -> void:
	## Unified Legendary Encounter Dialogue presentation using res://ui/dialogue_box.tscn:
	## Ornate bronze-and-navy filigree frame anchored cleanly at the bottom, displaying gold
	## Legendary name, pale cyan/accent biome subtitle, optional ✦ SHINY tag, and crisp encounter text.
	_ensure_tree_and_styling()
	_release_stray_ui_focus()
	_lines = PackedStringArray([line_text])
	_line_idx = 0
	_on_done = on_done
	_is_open = true
	_anim_t = 0.0
	_open_lockout = OPEN_DEBOUNCE_SEC
	_locked_player = _resolve_active_player(null)
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(true)
	_register_active()

	# Compact bottom anchoring so full Legendary sprite & altar dais never clip behind the box
	if is_instance_valid(dialogue_panel):
		dialogue_panel.position = Vector2(8.0, 184.0)
		dialogue_panel.size = Vector2(368.0, 48.0)
	if is_instance_valid(nameplate_panel):
		nameplate_panel.position = Vector2(16.0, 169.0)
	if is_instance_valid(portrait_holder):
		portrait_holder.visible = false

	_ensure_legendary_header_nodes()
	if is_instance_valid(speaker_label):
		speaker_label.text = speaker.strip_edges().to_upper()
	if is_instance_valid(_subtitle_label):
		var sub_clean := biome_subtitle.strip_edges().to_upper()
		_subtitle_label.text = "· " + sub_clean if not sub_clean.is_empty() else ""
		_subtitle_label.visible = not sub_clean.is_empty()
		_subtitle_label.add_theme_color_override("font_color", subtitle_color)
	if is_instance_valid(_shiny_tag_label):
		_shiny_tag_label.text = "· ✦ SHINY"
		_shiny_tag_label.visible = is_shiny
	if is_instance_valid(nameplate_panel):
		nameplate_panel.visible = true
		nameplate_panel.reset_size()

	if is_instance_valid(body_label):
		var fnt := pixel_font if pixel_font != null else (MesozoicUIStyle.get_pixel_font() if MesozoicUIStyle != null else null)
		_style_label(body_label, fnt, 7, Color("#FBF5E6"))
	if is_instance_valid(advance_label):
		advance_label.text = "▼"
	# Legendary single-line intro banners display immediately for screenshot framing, still debounced on Spacebar!
	if is_instance_valid(body_label):
		body_label.text = line_text
		body_label.visible_characters = -1
	_is_typing = false
	_advance_debounce = ADVANCE_DEBOUNCE_SEC
	if is_instance_valid(advance_label):
		advance_label.visible = true
		advance_label.modulate.a = 1.0

	visible = true
	if play_select_sfx:
		BattleSFX.play_cue("select", self)
	dialogue_opened.emit(speaker.strip_edges())


func _ensure_legendary_header_nodes() -> void:
	if not is_instance_valid(nameplate_panel) or not is_instance_valid(speaker_label):
		return
	if not is_instance_valid(_header_hbox):
		_header_hbox = HBoxContainer.new()
		_header_hbox.name = "HeaderHBox"
		_header_hbox.add_theme_constant_override("separation", 5)
		_header_hbox.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var old_parent := speaker_label.get_parent()
		if old_parent == nameplate_panel:
			nameplate_panel.remove_child(speaker_label)
			nameplate_panel.add_child(_header_hbox)
			_header_hbox.add_child(speaker_label)
		else:
			nameplate_panel.add_child(_header_hbox)

	var fnt := pixel_font if pixel_font != null else (MesozoicUIStyle.get_pixel_font() if MesozoicUIStyle != null else null)
	if not is_instance_valid(_subtitle_label):
		_subtitle_label = Label.new()
		_subtitle_label.name = "SubtitleLabel"
		_subtitle_label.visible = false
		_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_label(_subtitle_label, fnt, 6, Color("#8CEEFF"))
		_header_hbox.add_child(_subtitle_label)

	if not is_instance_valid(_shiny_tag_label):
		_shiny_tag_label = Label.new()
		_shiny_tag_label.name = "ShinyTagLabel"
		_shiny_tag_label.visible = false
		_shiny_tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_label(_shiny_tag_label, fnt, 6, Color("#FFE658"))
		_header_hbox.add_child(_shiny_tag_label)


func close_dialogue(invoke_callback: bool = true) -> void:
	if not _is_open:
		return
	_is_open = false
	_is_typing = false
	visible = false
	if AudioManager != null and AudioManager.has_method("stop_dialogue_bleeps"):
		AudioManager.stop_dialogue_bleeps()
	_unregister_active()
	_restore_hidden_hud_layers()
	if is_instance_valid(_locked_player):
		_locked_player.set_movement_locked(false)
	_locked_player = null
	dialogue_finished.emit()
	if invoke_callback and _on_done.is_valid():
		var cb := _on_done
		_on_done = Callable()
		cb.call()
	else:
		_on_done = Callable()


func handle_confirm_input() -> String:
	## Authentic Pokémon Spacebar / Enter / E / Click behavior:
	##  1) Ignores stray opening-frame press during brief open lockout.
	##  2) While typing: ONLY finishes revealing the current line + arms 0.12s debounce (NEVER skips!).
	##  3) Once complete & debounce elapsed: advances cleanly to next line (closes only after final line).
	if not _is_open:
		return "inactive"
	if _open_lockout > 0.0:
		return "ignored_open_lockout"
	if _is_typing:
		_finish_current_line_instantly()
		return "completed_line"
	if _advance_debounce > 0.0:
		return "ignored_debounce"
	advance_line()
	return "advanced" if _is_open else "closed"


func advance_line() -> void:
	if not _is_open:
		return
	if _is_typing:
		_finish_current_line_instantly()
		return
	_line_idx += 1
	if _line_idx >= _lines.size():
		close_dialogue(true)
	else:
		BattleSFX.play_cue("select", self)
		_update_advance_prompt_label()
		_begin_line_reveal(_lines[_line_idx])
		line_advanced.emit(_line_idx, _lines.size())


func _update_advance_prompt_label() -> void:
	if not is_instance_valid(advance_label):
		return
	if _lines.size() > 1:
		advance_label.text = "[%d/%d]  %s" % [_line_idx + 1, _lines.size(), advance_prompt_text]
	else:
		advance_label.text = advance_prompt_text


func _resolve_speaker_role_meta(speaker_raw: String, explicit_id: String) -> Dictionary:
	var probe := ("%s %s" % [CharacterArchetypeRegistry.cast_key(speaker_raw), explicit_id]).strip_edges().to_lower()
	if GameState != null:
		var rlow := GameState.get_rival_name().strip_edges().to_lower()
		if not rlow.is_empty() and (probe.contains(rlow) or probe.contains("vex")):
			if probe.contains("champion"):
				return { "role": "CHAMPION · RIVAL", "col": Color("#FFE668"), "pitch": 1.04 }
			if GameState.is_prime_sovereign:
				return { "role": "FORMER CHAMPION", "col": Color("#FFE668"), "pitch": 1.05 }
			return SPEAKER_ROLE_MAP["vex"]
	for kw in SPEAKER_ROLE_MAP.keys():
		if probe.contains(str(kw)):
			return SPEAKER_ROLE_MAP[kw] as Dictionary
	return {}


func _process(delta: float) -> void:
	if not _is_open:
		return
	_anim_t += delta
	if _open_lockout > 0.0:
		_open_lockout = maxf(0.0, _open_lockout - delta)
	if _advance_debounce > 0.0:
		_advance_debounce = maxf(0.0, _advance_debounce - delta)

	if _is_typing and is_instance_valid(body_label):
		var ff_mult: float = TrainerSettings.get_dialogue_fast_forward_mult() if TrainerSettings != null else 1.0
		var cps: float = (TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0) * ff_mult
		_visible_chars += cps * delta
		var total_len: int = body_label.text.length()
		var cur_i: int = int(_visible_chars)
		if cur_i >= total_len:
			_finish_current_line_instantly()
		else:
			body_label.visible_characters = cur_i
			if cur_i > _last_blip_char and (cur_i % 3 == 0) and AudioManager != null:
				_last_blip_char = cur_i
				var ch_s := body_label.text.substr(maxi(0, cur_i - 1), 1)
				if not ch_s.strip_edges().is_empty():
					AudioManager.play_dialogue_bleep(_voice_pitch, "dialogue_blip", -9.0)
	elif is_instance_valid(advance_label) and advance_label.visible:
		# Smooth alpha-only golden pulse (zero layout/line_spacing mutation so dialogue never jumps!)
		advance_label.modulate.a = 0.68 + 0.32 * (0.5 + 0.5 * sin(_anim_t * 6.8))


func _input(event: InputEvent) -> void:
	if not _is_open or not visible:
		return
	# Never allow Cancel/Esc to abort dialogue mid-way (holding Esc/Shift fast-forwards typing only!)
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var triggered := (
		event.is_action_pressed("ui_accept")
		or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	)
	if not triggered and event is InputEventKey:
		var k := event as InputEventKey
		triggered = k.pressed and not k.echo and (
			k.keycode == KEY_E
			or k.keycode == KEY_Z
			or k.keycode == KEY_SPACE
			or k.keycode == KEY_ENTER
			or k.keycode == KEY_KP_ENTER
		)
	if not triggered and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		triggered = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT

	if triggered:
		get_viewport().set_input_as_handled()
		handle_confirm_input()


func _register_active() -> void:
	if not _registered_active and MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(self)
		_registered_active = true


func _unregister_active() -> void:
	if _registered_active and MesozoicUIStyle != null:
		MesozoicUIStyle.unregister_active_dialogue(self)
		_registered_active = false


func _restore_hidden_hud_layers() -> void:
	for hl in _hidden_hud_layers:
		if is_instance_valid(hl):
			hl.visible = true
	_hidden_hud_layers.clear()


# Trim real transparent padding once per speaker. A face should fill the same
# bronze inset whether supplied as a padded sprite or a tightly framed bust.
var _portrait_cache := {}


func _frame_portrait(source: Texture2D) -> Texture2D:
	if source is AtlasTexture or not (source is CompressedTexture2D or source is ImageTexture):
		return source
	if _portrait_cache.has(source):
		return _portrait_cache[source]
	var img := source.get_image()
	if img == null or img.is_empty():
		return source
	if img.is_compressed() and img.decompress() != OK:
		return source
	var bounds := img.get_used_rect()
	if bounds.has_area() and bounds.size != img.get_size():
		var framed := AtlasTexture.new()
		framed.atlas = source
		framed.region = Rect2(bounds)
		framed.filter_clip = true
		_portrait_cache[source] = framed
	else:
		_portrait_cache[source] = source
	return _portrait_cache[source]


func _resolve_portrait_texture(speaker: String, explicit_id: String) -> Texture2D:
	var key := explicit_id.strip_edges().to_lower()
	if key == "portrait_rival_vex" and not speaker.to_lower().contains("twins"):
		key = "vex"
	if not key.is_empty():
		if SPEAKER_PORTRAIT_ALIASES.has(key):
			var alias_p := str(SPEAKER_PORTRAIT_ALIASES[key])
			if ResourceLoader.exists(alias_p):
				return load(alias_p) as Texture2D
		var direct_p := "res://assets/portraits/%s.png" % key
		if ResourceLoader.exists(direct_p):
			return load(direct_p) as Texture2D
	var spk_l := CharacterArchetypeRegistry.cast_key(speaker)
	if SPEAKER_PORTRAIT_ALIASES.has(spk_l):
		var spk_p := str(SPEAKER_PORTRAIT_ALIASES[spk_l])
		if ResourceLoader.exists(spk_p):
			return load(spk_p) as Texture2D
	if GameState != null:
		var rlow := GameState.get_rival_name().strip_edges().to_lower()
		if not rlow.is_empty() and (spk_l == rlow or spk_l == ("rival " + rlow) or spk_l == ("champion " + rlow) or spk_l.begins_with("rival ")):
			var vp_path := str(SPEAKER_PORTRAIT_ALIASES["vex"])
			if ResourceLoader.exists(vp_path):
				return load(vp_path) as Texture2D
	return null


func _ensure_tree_and_styling() -> void:
	if root_control == null:
		root_control = Control.new()
		root_control.name = "Root"
		root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
		root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root_control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(root_control)

	if dialogue_panel == null:
		dialogue_panel = PanelContainer.new()
		dialogue_panel.name = "DialoguePanel"
		dialogue_panel.position = Vector2(10.0, 170.0)
		dialogue_panel.size = Vector2(364.0, 64.0)
		dialogue_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root_control.add_child(dialogue_panel)

	if content_hbox == null:
		content_hbox = HBoxContainer.new()
		content_hbox.name = "ContentHBox"
		content_hbox.add_theme_constant_override("separation", 8)
		dialogue_panel.add_child(content_hbox)

	if portrait_holder == null:
		portrait_holder = VBoxContainer.new()
		portrait_holder.name = "PortraitHolder"
		portrait_holder.alignment = BoxContainer.ALIGNMENT_END
		portrait_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content_hbox.add_child(portrait_holder)

	if portrait_frame == null:
		portrait_frame = PanelContainer.new()
		portrait_frame.name = "PortraitFrame"
		portrait_frame.custom_minimum_size = Vector2(48.0, 48.0)
		portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_END
		portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait_holder.add_child(portrait_frame)

	if portrait_rect == null:
		portrait_rect = TextureRect.new()
		portrait_rect.name = "PortraitRect"
		portrait_rect.custom_minimum_size = Vector2(42.0, 42.0)
		portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait_frame.add_child(portrait_rect)

	if text_vbox == null:
		text_vbox = VBoxContainer.new()
		text_vbox.name = "TextVBox"
		text_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text_vbox.add_theme_constant_override("separation", 2)
		content_hbox.add_child(text_vbox)

	if body_label == null:
		body_label = Label.new()
		body_label.name = "BodyLabel"
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		text_vbox.add_child(body_label)

	if advance_label == null:
		advance_label = Label.new()
		advance_label.name = "AdvanceLabel"
		advance_label.text = advance_prompt_text
		advance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		advance_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		advance_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		text_vbox.add_child(advance_label)

	if nameplate_panel == null:
		nameplate_panel = PanelContainer.new()
		nameplate_panel.name = "NameplatePanel"
		nameplate_panel.position = Vector2(18.0, 154.0)
		nameplate_panel.z_index = 2
		nameplate_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root_control.add_child(nameplate_panel)

	if speaker_label == null:
		speaker_label = Label.new()
		speaker_label.name = "SpeakerLabel"
		speaker_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		nameplate_panel.add_child(speaker_label)

	_apply_hd2d_bronze_navy_styling()


func _apply_hd2d_bronze_navy_styling() -> void:
	var fnt := pixel_font if pixel_font != null else (MesozoicUIStyle.get_pixel_font() if MesozoicUIStyle != null else null)

	if is_instance_valid(dialogue_panel):
		dialogue_panel.custom_minimum_size = Vector2(364.0, 64.0)
		dialogue_panel.size = Vector2(364.0, 64.0)
		dialogue_panel.clip_contents = true
		dialogue_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dialogue_panel.add_theme_stylebox_override(
			"panel",
			_make_9patch(MAIN_FRAME_TEX_PATH, 12, 11, 11, 9, 7, Color("#101828"), Color("#D8A44A"))
		)

	if is_instance_valid(nameplate_panel):
		nameplate_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		nameplate_panel.add_theme_stylebox_override(
			"panel",
			_make_9patch(NAMEPLATE_TEX_PATH, 7, 10, 10, 4, 4, Color("#101828"), Color("#FFE282"))
		)

	if is_instance_valid(portrait_frame):
		portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait_frame.add_theme_stylebox_override(
			"panel",
			_make_9patch(PORTRAIT_FRAME_TEX_PATH, 5, 3, 3, 3, 2, Color("#0C1322"), Color("#D8A44A"))
		)

	if is_instance_valid(speaker_label):
		_style_label(speaker_label, fnt, 7, Color("#FFE58A"))

	if is_instance_valid(body_label):
		body_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		body_label.clip_text = true
		_style_label(body_label, fnt, 8, Color("#FBF5E6"))
		body_label.add_theme_constant_override("line_spacing", 3)

	if is_instance_valid(advance_label):
		_style_label(advance_label, fnt, 6, Color("#FFE282"))


func _style_label(lbl: Label, fnt: Font, sz: int, col: Color) -> void:
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if fnt != null:
		lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color("#070B14"))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


static func _make_9patch(
	tex_path: String,
	patch_margin: int,
	pad_l: int,
	pad_r: int,
	pad_t: int,
	pad_b: int,
	fallback_bg: Color,
	fallback_border: Color
) -> StyleBox:
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex != null:
			var sbt := StyleBoxTexture.new()
			sbt.texture = tex
			sbt.texture_margin_left = float(patch_margin)
			sbt.texture_margin_right = float(patch_margin)
			sbt.texture_margin_top = float(patch_margin)
			sbt.texture_margin_bottom = float(patch_margin)
			sbt.content_margin_left = float(pad_l)
			sbt.content_margin_right = float(pad_r)
			sbt.content_margin_top = float(pad_t)
			sbt.content_margin_bottom = float(pad_b)
			sbt.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			sbt.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			return sbt
	var sb := StyleBoxFlat.new()
	sb.bg_color = fallback_bg
	sb.border_color = fallback_border
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.content_margin_left = float(pad_l)
	sb.content_margin_right = float(pad_r)
	sb.content_margin_top = float(pad_t)
	sb.content_margin_bottom = float(pad_b)
	return sb


static func instantiate_in(host: Node, font_override: Font = null) -> HD2DDialogueBox:
	var inst: HD2DDialogueBox = null
	if ResourceLoader.exists(SCENE_PATH):
		var ps := load(SCENE_PATH) as PackedScene
		if ps != null:
			inst = ps.instantiate() as HD2DDialogueBox
	if inst == null:
		inst = HD2DDialogueBox.new()
	if font_override != null:
		inst.pixel_font = font_override
	if host != null:
		host.add_child(inst)
	return inst


static func show_quick_dialogue(
	host: Node,
	speaker: String,
	text: String,
	portrait_id: String = "",
	lock_player: OverworldPlayer = null,
	allow_in_headless: bool = false,
	on_done: Callable = Callable()
) -> HD2DDialogueBox:
	## Authentic Pokémon single-or-multi-line interactive dialogue box for props, signs, pets,
	## and townsfolk. Never gets stuck on an unskippable auto-fade timer — players advance/close
	## cleanly with [E / Space / Enter / Z / Click] and movement locks cleanly until dismissed.
	## Skips opening in headless automated test runs unless allow_in_headless == true so QA bots
	## inspecting props or signs are never stalled waiting for an interactive keypress.
	if host == null or not host.is_inside_tree():
		return null
	if DisplayServer.get_name() == "headless" and not allow_in_headless:
		if on_done.is_valid():
			on_done.call()
		return null
	var dlg := host.get_node_or_null("QuickHD2DDialogueBox") as HD2DDialogueBox
	if not is_instance_valid(dlg):
		dlg = instantiate_in(host)
		dlg.name = "QuickHD2DDialogueBox"
	var lines := PackedStringArray([text])
	dlg.open_dialogue(speaker, lines, on_done, null, portrait_id, lock_player)
	return dlg


static func attach_dismiss_on_confirm(
	layer: CanvasLayer,
	fade_tween: Tween = null,
	on_dismiss: Callable = Callable(),
	debounce_ms: int = 140
) -> Node:
	## Attaches an instant press-to-dismiss catcher to any short field/reaction banner CanvasLayer.
	## Pressing [E / Space / Enter / Z / Esc / Left-Click] after debounce_ms cancels the fade tween
	## and dismisses the banner immediately while consuming the input so [E] never re-triggers
	## interact() on the object behind it!
	if not is_instance_valid(layer):
		return null
	var existing := layer.get_node_or_null("_BannerDismissCatcher")
	if is_instance_valid(existing):
		existing.queue_free()
	var catcher := _BannerDismissCatcher.new()
	catcher.name = "_BannerDismissCatcher"
	catcher.setup(layer, fade_tween, on_dismiss, debounce_ms)
	layer.add_child(catcher)
	return catcher


class _BannerDismissCatcher extends Node:
	var _layer: CanvasLayer = null
	var _tween: Tween = null
	var _on_dismiss: Callable = Callable()
	var _opened_msec: int = 0
	var _debounce_ms: int = 140
	var _dismissed: bool = false

	func setup(layer: CanvasLayer, tw: Tween, on_dismiss: Callable, debounce_ms: int) -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_layer = layer
		_tween = tw
		_on_dismiss = on_dismiss
		_debounce_ms = maxi(0, debounce_ms)
		_opened_msec = Time.get_ticks_msec()

	func _input(event: InputEvent) -> void:
		if _dismissed or not is_instance_valid(_layer) or not _layer.visible:
			return
		if MesozoicUIStyle != null and (MesozoicUIStyle.is_any_dialogue_open() or MesozoicUIStyle.get_active_modal_count() > 0):
			return
		if GameState != null and GameState.is_pause_menu_open:
			return
		var triggered: bool = (
			event.is_action_pressed("ui_accept")
			or event.is_action_pressed("ui_cancel")
			or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
		)
		if not triggered and event is InputEventKey:
			var k := event as InputEventKey
			triggered = k.pressed and not k.echo and (
				k.keycode == KEY_E
				or k.keycode == KEY_SPACE
				or k.keycode == KEY_ENTER
				or k.keycode == KEY_KP_ENTER
				or k.keycode == KEY_Z
				or k.keycode == KEY_ESCAPE
			)
		if not triggered and event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			triggered = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		if not triggered and event is InputEventJoypadButton:
			var jb := event as InputEventJoypadButton
			triggered = jb.pressed and (jb.button_index == JOY_BUTTON_A or jb.button_index == JOY_BUTTON_B)
		if not triggered:
			return
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		if Time.get_ticks_msec() - _opened_msec < _debounce_ms:
			return
		dismiss_now()

	func dismiss_now() -> void:
		if _dismissed:
			return
		_dismissed = true
		if is_instance_valid(_tween):
			_tween.kill()
			_tween = null
		if MesozoicUIStyle != null:
			MesozoicUIStyle.mark_dialogue_just_closed()
		if AudioManager != null:
			AudioManager.play_ui_sfx("cursor", -4.0)
		if _on_dismiss.is_valid():
			var cb := _on_dismiss
			_on_dismiss = Callable()
			cb.call()
		elif is_instance_valid(_layer):
			_layer.queue_free()
