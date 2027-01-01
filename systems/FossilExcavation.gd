class_name FossilExcavation
extends CanvasLayer

## Modernized Pokemon DP/BDSP Underground Fossil Excavation Console
## (res://systems/FossilExcavation.gd)
##
## Features:
##  - 13x10 multi-strata excavation wall (Layers 0..4, with Layer 4 indestructible Obsidian/Iron Vein)
##  - 100 hidden wall durability visualized as a rugged carved-stone top-edge jagged fissure
##  - [1] Chisel (cost 2, center -2 / 4-orth -1) and [2] Sledge (cost 4, cross -2 / corners -1)
##  - 6 prehistoric loot items using 2D boolean shape masks with 0/90/180/270 deg rotations
##  - One-time Paleo-Sonar scanline ping flashing 2-3 buried tiles for 1.2s (zero permanent clutter)
##  - Layered pixel-art strata textures with height-based drop shadows & procedural fallbacks
##  - GPUParticles2D rock chips, obsidian sparks, ceiling dust (<25 durability), extraction pop,
##    hit-stop, golden flash shader sweep, ghost-icon soar to LOOT TRAY, and collapse haul summary.

signal dig_started(wall_id: String, hidden_count: int)
signal treasure_excavated(item_id: String, display_name: String)
signal dig_completed(outcome: String, loot: Array[String])
signal museum_visit_requested(extracted_fossils: Array[String])
signal closed

enum Tool { CHISEL = 0, SLEDGEHAMMER = 1 }

const GRID_W: int = 13
const GRID_H: int = 10
const CELL_PX: int = 16

const LAYER_SLAB: int = 0
const LAYER_SILT: int = 1
const LAYER_SHALE: int = 2
const LAYER_BASALT: int = 3
const LAYER_OBSIDIAN: int = 4
const LAYER_BEDROCK: int = LAYER_OBSIDIAN # Backward-compatible alias

const MAX_DURABILITY: int = 100
const MAX_COLLAPSE: float = 100.0
const CHISEL_DURABILITY_COST: int = 2
const SLEDGE_DURABILITY_COST: int = 4
const DANGER_DURABILITY_THRESHOLD: int = 25

const SHAKE_CHISEL: float = 2.0
const SHAKE_SLEDGE: float = 6.5
const SHAKE_COLLAPSE: float = 10.0

const DIG_WALL_SITES: Array[String] = [
	"route_1_basalt_wall",
	"amber_spine_pass",
	"worldhearth_ridge",
	"caldera_ascent",
]

const ASSET_DIR: String = "res://assets/excavation/"
const CUSTOM_ART_DIR: String = "res://assets/art/excavation/"

## Buried loot definitions with 2D boolean shape masks (row-major [y][x])
const TREASURE_CATALOG: Array[Dictionary] = [
	{
		"item_id": "amber_claw_fossil",
		"name": "Raptor Claw Fossil",
		"short_name": "Raptor Claw",
		"category": "fossil",
		"hot_swap_texture": "loot_raptor_claw.png",
		"texture": "item_raptor_claw.png",
		"mask": [
			[1, 0],
			[1, 0],
			[1, 1],
		],
		"color": Color(0.92, 0.68, 0.28),
		"accent": Color(1.0, 0.92, 0.62),
	},
	{
		"item_id": "ammonite_coil_fossil",
		"name": "Ammonite Coil Fossil",
		"short_name": "Ammonite Coil",
		"category": "fossil",
		"hot_swap_texture": "loot_ammonite.png",
		"texture": "item_ammonite_coil.png",
		"mask": [
			[1, 1, 1],
			[1, 1, 1],
			[1, 1, 1],
		],
		"color": Color(0.84, 0.60, 0.30),
		"accent": Color(1.0, 0.88, 0.56),
	},
	{
		"item_id": "tyrant_skull_fossil",
		"name": "Tyrant Skull Fossil",
		"short_name": "Tyrant Skull",
		"category": "fossil",
		"hot_swap_texture": "loot_tyrant_skull.png",
		"texture": "item_tyrant_skull.png",
		"mask": [
			[0, 1, 1],
			[1, 1, 1],
			[1, 1, 1],
			[1, 1, 0],
		],
		"color": Color(0.88, 0.78, 0.58),
		"accent": Color(1.0, 0.94, 0.76),
	},
	{
		"item_id": "amber_mosquito",
		"name": "Amber Mosquito",
		"short_name": "Amber Mosquito",
		"category": "relic",
		"hot_swap_texture": "loot_amber_mosquito.png",
		"texture": "item_amber_mosquito.png",
		"mask": [
			[1, 1],
			[1, 1],
		],
		"color": Color(0.98, 0.64, 0.16),
		"accent": Color(1.0, 0.92, 0.52),
	},
	{
		"item_id": "amber_shard",
		"name": "Raw Amber Shard",
		"short_name": "Amber Shard",
		"category": "shard",
		"hot_swap_texture": "loot_raw_amber.png",
		"texture": "item_amber_shard.png",
		"mask": [
			[1],
			[1],
		],
		"color": Color(1.0, 0.72, 0.18),
		"accent": Color(1.0, 0.96, 0.68),
	},
	{
		"item_id": "volcanic_core",
		"name": "Volcanic Core",
		"short_name": "Volcanic Core",
		"category": "core",
		"hot_swap_texture": "loot_volcanic_core.png",
		"texture": "item_volcanic_core.png",
		"mask": [
			[1, 1],
			[1, 1],
		],
		"color": Color(0.96, 0.36, 0.14),
		"accent": Color(1.0, 0.82, 0.34),
	},
]

const SHINE_SHADER_CODE: String = """
shader_type canvas_item;

uniform float shine_progress : hint_range(-0.6, 1.6) = -0.6;
uniform float shine_width : hint_range(0.05, 0.45) = 0.22;
uniform float rim_glow : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shine_color : source_color = vec4(1.0, 0.95, 0.64, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	float diag = UV.x * 0.72 + UV.y * 0.55;
	float band = 1.0 - smoothstep(0.0, shine_width, abs(diag - shine_progress));
	vec3 col = mix(tex.rgb, shine_color.rgb, clamp(band * 0.90, 0.0, 1.0));
	col += shine_color.rgb * rim_glow * 0.16;
	COLOR = vec4(col, tex.a);
}
"""

var wall_site_id: String = "amber_spine_pass"
var active_tool: Tool = Tool.CHISEL
var wall_durability: int = MAX_DURABILITY
var collapse_meter: float = 0.0 # Synced as float(MAX_DURABILITY - wall_durability)
var is_finished: bool = false
var outcome: String = ""

## 2D grid [y][x] storing layer thickness (0..4)
var grid_layers: Array = []
## Array of buried loot dictionaries (each has item_id, name, rect, cells, mask, rotation_steps, excavated, ...)
var hidden_treasures: Array[Dictionary] = []
var excavated_loot: Array[String] = []
var strikes_count: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _shine_shader: Shader = null
var _strata_textures: Array[Texture2D] = []
var _rubble_textures: Array[Texture2D] = []
var _dust_puff_tex: Texture2D = null
var _item_textures: Dictionary = {} # item_id -> Texture2D (base unrotated)
var _cursor_textures: Dictionary = {} # Tool -> Texture2D
var _mystery_slot_tex: Texture2D = null
var _pixel_particle_tex: Texture2D = null

# UI references
var _console_root: Control = null
var _console_frame: PanelContainer = null
var _console_base_pos: Vector2 = Vector2.ZERO
var _site_title_lbl: Label = null
var _unearthed_hdr_lbl: Label = null
var _fissure_canvas: _FissureHeaderCanvas = null
var _grid_host: Control = null
var _slab_canvas: _SlabCanvas = null
var _loot_layer: Control = null
var _strata_canvas: _StrataCanvas = null
var _fx_canvas: _GridFXCanvas = null
var _particles_host: Node2D = null
var _ceiling_dust_fx: GPUParticles2D = null
var _grid_input: _GridInputLayer = null
var _ghost_layer: Control = null

var _chisel_btn: Button = null
var _sledge_btn: Button = null
var _chisel_bevel: _ToolBevelGlowOverlay = null
var _sledge_bevel: _ToolBevelGlowOverlay = null
var _chisel_title_lbl: Label = null
var _chisel_sub_lbl: Label = null
var _sledge_title_lbl: Label = null
var _sledge_sub_lbl: Label = null
var _tray_count_lbl: Label = null
var _tray_slots_box: VBoxContainer = null
var _tray_slot_nodes: Array[Dictionary] = []
var _strata_scan_canvas: _StrataScanRadarCanvas = null
var _strata_integrity_lbl: Label = null
var _loot_sprite_nodes: Array[TextureRect] = []
const HAUL_LIST_MIN_H: float = 42.0 # 126px at 3x (1152x720) — compact for 1-2 items
const HAUL_LIST_MAX_H: float = 86.0 # 258px at 3x (1152x720) — scrollable cap for large hauls

static var _cached_bold_pixel_font: Font = null
static var _cached_body_pixel_font: Font = null


static func _get_title_font() -> Font:
	return MesozoicUIStyle.get_title_font()


static func _get_body_font() -> Font:
	## Clean uncompressed pixel-sharp body font (wdth=100, variation_embolden=0.0, integer pixel sizes)
	## so sub-labels like "Raptor Claw Fossil", "Precision Cross", and "Buried Signal" never crunch.
	if _cached_body_pixel_font != null:
		return _cached_body_pixel_font
	var base := HD2DMenuIcons.get_display_font()
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.0
		fv.variation_opentype = { "wght": 500, "wdth": 100 }
		fv.spacing_glyph = 0
		fv.spacing_space = 1
		_cached_body_pixel_font = fv
		return _cached_body_pixel_font
	return MesozoicUIStyle.get_pixel_font()


var _close_btn: Button = null
var _haul_modal: Control = null
var _haul_card: PanelContainer = null
var _haul_loot_scroll: ScrollContainer = null

# Juice & animation state
var _shake_intensity: float = 0.0
var _shake_time: float = 0.0
var _hitstop_timer: float = 0.0
var _shimmer_t: float = 0.0
var _fissure_seed: int = 1337
var _sonar_active: bool = false
var _sonar_t: float = 0.0
var _sonar_pings: Array[Dictionary] = []
var _collapse_boulders: Array[Dictionary] = []
var _collapse_dust_puffs: Array[Dictionary] = []
var _settled_rubble: Array[Dictionary] = []
var _danger_dust_active: bool = false
var _ui_built: bool = false
var _cursor_cell: Vector2i = Vector2i(6, 5)


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shine_shader = Shader.new()
	_shine_shader.code = SHINE_SHADER_CODE
	_load_or_build_textures()
	if grid_layers.is_empty():
		generate_wall(wall_site_id)
	_build_ui()
	_rebuild_loot_sprites()
	_rebuild_loot_tray()
	if AudioManager != null:
		AudioManager.bookmark_overworld_bgm()
		AudioManager.play_bgm("bgm_underground", 0.45, false)
	_start_paleo_sonar_ping()
	_refresh_ui()


func _process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		return

	# Screen shake decay
	if _shake_intensity > 0.05 and is_instance_valid(_console_frame):
		_shake_time += delta * 58.0
		var ox := sin(_shake_time * 1.37) * _shake_intensity
		var oy := cos(_shake_time * 1.91) * _shake_intensity * 0.85
		_console_frame.position = _console_base_pos + Vector2(roundf(ox), roundf(oy))
		_shake_intensity = maxf(0.0, _shake_intensity - delta * 24.0)
	elif is_instance_valid(_console_frame) and _console_frame.position != _console_base_pos:
		_console_frame.position = _console_base_pos

	# One-time Paleo-Sonar sweep + 1.2s sparkle pings
	var redraw_fx := false
	if _sonar_active:
		_sonar_t += delta
		var sweep_dur := 0.82
		var scan_row := (_sonar_t / sweep_dur) * float(GRID_H)
		var any_alive := _sonar_t < sweep_dur
		for ping in _sonar_pings:
			var cell: Vector2i = ping["cell"] as Vector2i
			if not bool(ping["triggered"]) and scan_row >= float(cell.y) + 0.35:
				ping["triggered"] = true
				ping["age"] = 0.0
			if bool(ping["triggered"]):
				var age := float(ping["age"]) + delta
				ping["age"] = age
				if age < 1.2:
					any_alive = true
		redraw_fx = true
		if not any_alive:
			_sonar_active = false
			_sonar_pings.clear()

	# Collapse rubble boulder & dust puff physics
	if not _collapse_boulders.is_empty():
		var active_b := false
		for b in _collapse_boulders:
			var dly := float(b["delay"])
			if dly > 0.0:
				b["delay"] = dly - delta
				active_b = true
				continue
			var pos: Vector2 = b["pos"] as Vector2
			var vel: Vector2 = b["vel"] as Vector2
			vel.y += 420.0 * delta
			pos += vel * delta
			b["pos"] = pos
			b["vel"] = vel
			b["rot"] = float(b["rot"]) + float(b["rot_spd"]) * delta
			if pos.y < float(GRID_H * CELL_PX) + 28.0:
				active_b = true
		redraw_fx = true
		if not active_b:
			_collapse_boulders.clear()

	if not _collapse_dust_puffs.is_empty():
		for i in range(_collapse_dust_puffs.size() - 1, -1, -1):
			var dp: Dictionary = _collapse_dust_puffs[i]
			dp["age"] = float(dp["age"]) + delta
			var pos: Vector2 = dp["pos"] as Vector2
			var vel: Vector2 = dp["vel"] as Vector2
			pos += vel * delta
			dp["pos"] = pos
			if float(dp["age"]) >= float(dp["life"]):
				_collapse_dust_puffs.remove_at(i)
		redraw_fx = true

	if redraw_fx and is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()
	if wall_durability < DANGER_DURABILITY_THRESHOLD and not is_finished and is_instance_valid(_fissure_canvas):
		_fissure_canvas.pulse_time += delta
		_fissure_canvas.queue_redraw()
	if is_instance_valid(_strata_scan_canvas) and not is_finished:
		_strata_scan_canvas.scan_t += delta
		_strata_scan_canvas.queue_redraw()

	# Continuous subtle amber-gold shimmer & sparkle particles across unearthed / exposed fossils!
	_shimmer_t += delta
	var any_exposed_loot := not excavated_loot.is_empty()
	for ti in range(mini(hidden_treasures.size(), _loot_sprite_nodes.size())):
		var t_dict: Dictionary = hidden_treasures[ti]
		if not bool(t_dict.get("excavated", false)):
			continue
		var spr := _loot_sprite_nodes[ti]
		if is_instance_valid(spr) and spr.material is ShaderMaterial:
			var smat := spr.material as ShaderMaterial
			var cycle := fmod(_shimmer_t * 0.65 + float(ti) * 0.45, 2.6)
			var prog := lerpf(-0.45, 1.50, clampf(cycle / 0.80, 0.0, 1.0)) if cycle < 0.80 else -0.6
			var pulse := 0.12 + 0.10 * (0.5 + 0.5 * sin(_shimmer_t * 3.4 + float(ti) * 1.4))
			smat.set_shader_parameter("shine_progress", prog)
			smat.set_shader_parameter("rim_glow", pulse)
	if is_instance_valid(_fx_canvas) and (any_exposed_loot or not hidden_treasures.is_empty()):
		_fx_canvas.shimmer_t = _shimmer_t
		if any_exposed_loot:
			_fx_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_finished and is_instance_valid(_haul_modal) and _haul_modal.visible:
		if event is InputEventKey:
			var mk := event as InputEventKey
			if mk.pressed and not mk.echo and mk.keycode == KEY_M:
				get_viewport().set_input_as_handled()
				_on_visit_museum_pressed()
				return
		var dismiss_haul := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
		if not dismiss_haul and event is InputEventKey:
			var hk := event as InputEventKey
			dismiss_haul = hk.pressed and not hk.echo and hk.keycode in [KEY_ESCAPE, KEY_E, KEY_ENTER, KEY_SPACE]
		elif not dismiss_haul and event is InputEventJoypadButton:
			var hjb := event as InputEventJoypadButton
			dismiss_haul = hjb.pressed and hjb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]
		if dismiss_haul:
			get_viewport().set_input_as_handled()
			close_minigame()
			return

	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_1:
				get_viewport().set_input_as_handled()
				select_tool(Tool.CHISEL)
			elif k.keycode == KEY_2:
				get_viewport().set_input_as_handled()
				select_tool(Tool.SLEDGEHAMMER)
			elif k.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				close_minigame()
			elif k.keycode in [KEY_LEFT, KEY_A]:
				get_viewport().set_input_as_handled()
				_move_cursor_cell(-1, 0)
			elif k.keycode in [KEY_RIGHT, KEY_D]:
				get_viewport().set_input_as_handled()
				_move_cursor_cell(1, 0)
			elif k.keycode in [KEY_UP, KEY_W]:
				get_viewport().set_input_as_handled()
				_move_cursor_cell(0, -1)
			elif k.keycode in [KEY_DOWN, KEY_S]:
				get_viewport().set_input_as_handled()
				_move_cursor_cell(0, 1)
			elif k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				get_viewport().set_input_as_handled()
				set_hover_cell(_cursor_cell)
				strike_cell(_cursor_cell.x, _cursor_cell.y)
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					close_minigame()
				JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_X:
					get_viewport().set_input_as_handled()
					select_tool(Tool.CHISEL)
				JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					select_tool(Tool.SLEDGEHAMMER)
				JOY_BUTTON_DPAD_LEFT:
					get_viewport().set_input_as_handled()
					_move_cursor_cell(-1, 0)
				JOY_BUTTON_DPAD_RIGHT:
					get_viewport().set_input_as_handled()
					_move_cursor_cell(1, 0)
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_move_cursor_cell(0, -1)
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_move_cursor_cell(0, 1)
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					set_hover_cell(_cursor_cell)
					strike_cell(_cursor_cell.x, _cursor_cell.y)


func _move_cursor_cell(dx: int, dy: int) -> void:
	_cursor_cell = Vector2i(
		clampi(_cursor_cell.x + dx, 0, GRID_W - 1),
		clampi(_cursor_cell.y + dy, 0, GRID_H - 1)
	)
	set_hover_cell(_cursor_cell)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -8.0)


# ==============================================================================
# WALL GENERATION & 2D BOOLEAN MASK ROTATION
# ==============================================================================

## Regional walls draw one guaranteed specimen and ordinary supplies. Other
## walls retain the existing treasure table and RNG sequence.
static func specimen_for(site: String) -> Dictionary:
	for key in GameState.FOSSIL_CATALOG:
		var meta: Dictionary = GameState.FOSSIL_CATALOG[key]
		if not meta.has("deposit") or meta.deposit != site:
			continue
		var accent: Color = meta.accent_color
		return {
			"item_id": key,
			"name": meta.display_name,
			"short_name": meta.display_name.trim_suffix(" Fossil"),
			"category": "fossil",
			"mask": meta.strata,
			"color": accent,
			"accent": accent.lightened(0.49),
			"regional": true,
		}
	return {}


func generate_wall(site_id: String = "amber_spine_pass", seed_val: int = 0) -> Dictionary:
	wall_site_id = site_id.strip_edges().to_lower()
	if wall_site_id.is_empty():
		wall_site_id = "amber_spine_pass"
	if seed_val > 0:
		_rng.seed = seed_val
		_fissure_seed = seed_val
	else:
		_rng.randomize()
		_fissure_seed = _rng.randi()

	wall_durability = MAX_DURABILITY
	collapse_meter = 0.0
	is_finished = false
	outcome = ""
	strikes_count = 0
	excavated_loot.clear()
	hidden_treasures.clear()
	grid_layers.clear()
	_collapse_boulders.clear()
	_collapse_dust_puffs.clear()
	_settled_rubble.clear()
	_danger_dust_active = false
	if is_instance_valid(_ceiling_dust_fx):
		_ceiling_dust_fx.emitting = false
	if is_instance_valid(_haul_modal):
		_haul_modal.visible = false

	# 1. Organic 13x10 geological strata contours (Layers 1..3)
	var ph1 := _rng.randf_range(0.0, TAU)
	var ph2 := _rng.randf_range(0.0, TAU)
	var ph3 := _rng.randf_range(0.0, TAU)
	for y in range(GRID_H):
		var row: Array[int] = []
		for x in range(GRID_W):
			var fx := float(x) * 0.48
			var fy := float(y) * 0.56
			var ridge := (
				sin(fx + ph1) * 0.45
				+ cos(fy + ph2) * 0.42
				+ sin((fx - fy) * 0.65 + ph3) * 0.35
				+ _rng.randf_range(-0.32, 0.32)
			)
			var lv := LAYER_SHALE
			if ridge > 0.36:
				lv = LAYER_BASALT
			elif ridge < -0.34:
				lv = LAYER_SILT
			row.append(lv)
		grid_layers.append(row)

	# 2. Place 2–4 non-overlapping UNIQUE buried items (always >= 1 fossil, 90-deg mask rotations)
	var target_cnt := _rng.randi_range(2, 4)
	var occupied: Dictionary = {}
	var used_ids: Dictionary = {}
	var local := specimen_for(wall_site_id)
	var fossil_pool: Array[Dictionary] = []
	var supplies: Array[Dictionary] = []
	for entry in TREASURE_CATALOG:
		if str(entry["category"]) == "fossil":
			fossil_pool.append(entry)
		else:
			supplies.append(entry)
	if not local.is_empty():
		fossil_pool.assign([local])

	for ti in range(target_cnt):
		var base_pool: Array[Dictionary] = fossil_pool if ti == 0 else TREASURE_CATALOG
		if ti > 0 and not local.is_empty():
			base_pool = supplies
		var pool: Array[Dictionary] = []
		for cand in base_pool:
			if not used_ids.has(str(cand["item_id"])):
				pool.append(cand)
		if pool.is_empty():
			pool = base_pool
		var chosen: Dictionary = pool[_rng.randi() % pool.size()]
		var base_mask: Array = chosen["mask"] as Array
		var placed := false

		for _attempt in range(48):
			var rot_steps := _rng.randi_range(0, 3)
			var rot_mask := _rotate_mask(base_mask, rot_steps)
			var mh: int = rot_mask.size()
			var mw: int = (rot_mask[0] as Array).size()
			if mw > GRID_W or mh > GRID_H:
				continue
			var gx := _rng.randi_range(0, GRID_W - mw)
			var gy := _rng.randi_range(0, GRID_H - mh)

			# Keep full bounding rect clear of other items for crisp visual separation
			var clear := true
			for oy in range(mh):
				for ox in range(mw):
					if occupied.has("%d,%d" % [gx + ox, gy + oy]):
						clear = false
						break
				if not clear:
					break
			if not clear:
				continue

			var cells: Array[Vector2i] = []
			for oy in range(mh):
				var mrow: Array = rot_mask[oy] as Array
				for ox in range(mw):
					occupied["%d,%d" % [gx + ox, gy + oy]] = true
					if int(mrow[ox]) != 0:
						cells.append(Vector2i(gx + ox, gy + oy))
						# Ensure buried item cells are covered by 1..3 rock strata
						var cur_lv: int = int((grid_layers[gy + oy] as Array)[gx + ox])
						(grid_layers[gy + oy] as Array)[gx + ox] = clampi(cur_lv, LAYER_SILT, LAYER_BASALT)

			var chosen_id := str(chosen["item_id"])
			used_ids[chosen_id] = true
			hidden_treasures.append({
				"item_id": chosen_id,
				"name": str(chosen["name"]),
				"short_name": str(chosen.get("short_name", chosen["name"])),
				"category": str(chosen["category"]),
				"texture_file": str(chosen.get("texture", "")),
				"rect": Rect2i(gx, gy, mw, mh),
				"mask": rot_mask,
				"cells": cells,
				"rotation_steps": rot_steps,
				"color": chosen["color"] as Color,
				"accent": chosen["accent"] as Color,
				"excavated": false,
			})
			placed = true
			break

		if not placed and ti == 0:
			var fallback_mask := _rotate_mask(chosen["mask"] as Array, 0)
			var fh := fallback_mask.size()
			var fw := (fallback_mask[0] as Array).size()
			var fcells: Array[Vector2i] = []
			for oy in range(fh):
				for ox in range(fw):
					occupied["%d,%d" % [1 + ox, 1 + oy]] = true
					if int((fallback_mask[oy] as Array)[ox]) != 0:
						fcells.append(Vector2i(1 + ox, 1 + oy))
						(grid_layers[1 + oy] as Array)[1 + ox] = LAYER_SHALE
			hidden_treasures.append({
				"item_id": chosen.item_id,
				"name": chosen.name,
				"short_name": chosen.short_name,
				"category": "fossil",
				"texture_file": chosen.get("texture", ""),
				"rect": Rect2i(1, 1, fw, fh),
				"mask": fallback_mask,
				"cells": fcells,
				"rotation_steps": 0,
				"color": chosen.color,
				"accent": chosen.accent,
				"excavated": false,
			})

	# 3. Place 4–7 indestructible Layer 4 Obsidian / Iron Veins ONLY outside treasure rects
	if not local.is_empty() and is_inside_tree() and not _item_textures.has(local.item_id):
		_item_textures[local.item_id] = _build_fallback_item_texture(local)
	var obsidian_cnt := _rng.randi_range(4, 7)
	var placed_obs := 0
	for _oa in range(60):
		if placed_obs >= obsidian_cnt:
			break
		var ox := _rng.randi_range(0, GRID_W - 1)
		var oy := _rng.randi_range(0, GRID_H - 1)
		var key := "%d,%d" % [ox, oy]
		if not occupied.has(key):
			(grid_layers[oy] as Array)[ox] = LAYER_OBSIDIAN
			occupied[key] = true
			placed_obs += 1

	if _ui_built:
		_rebuild_loot_sprites()
		_rebuild_loot_tray()
		_start_paleo_sonar_ping()
		_refresh_ui()

	dig_started.emit(wall_site_id, hidden_treasures.size())
	return {
		"wall_site_id": wall_site_id,
		"grid_size": Vector2i(GRID_W, GRID_H),
		"hidden_count": hidden_treasures.size(),
		"wall_durability": wall_durability,
	}


static func _rotate_mask(mask: Array, steps_cw: int) -> Array:
	var cur: Array = []
	for row in mask:
		cur.append((row as Array).duplicate())
	var s := ((steps_cw % 4) + 4) % 4
	for _i in range(s):
		var h := cur.size()
		var w := (cur[0] as Array).size()
		var nxt: Array = []
		for nx in range(w):
			var nrow: Array[int] = []
			for ny in range(h - 1, -1, -1):
				nrow.append(int((cur[ny] as Array)[nx]))
			nxt.append(nrow)
		cur = nxt
	return cur


# ==============================================================================
# TOOLS & EXACT UNDERGROUND STRIKE MATH
# ==============================================================================

func select_tool(tool: Tool) -> void:
	active_tool = tool
	if AudioManager != null:
		AudioManager.play_cue("sfx_tool_switch", false, -2.5)
	_refresh_ui()


func set_hover_cell(cell: Vector2i) -> void:
	if is_instance_valid(_fx_canvas):
		_fx_canvas.hover_cell = cell
		_fx_canvas.queue_redraw()


func strike_cell(cx: int, cy: int, tool_override: int = -1) -> Dictionary:
	if is_finished or cx < 0 or cx >= GRID_W or cy < 0 or cy >= GRID_H:
		return { "ok": false, "reason": "invalid_or_finished" }

	var used_tool: Tool = (tool_override as Tool) if tool_override >= 0 else active_tool
	strikes_count += 1

	var center_before: int = int((grid_layers[cy] as Array)[cx])
	var hit_obsidian := (center_before == LAYER_OBSIDIAN)
	var chips_removed := 0
	var struck_layer_for_fx := center_before

	# Exact Underground damage patterns
	var pattern: Array[Array] = []
	if used_tool == Tool.CHISEL:
		# Precision Cross: Center -2, 4 orthogonal neighbors -1
		pattern = [
			[0, 0, 2],
			[-1, 0, 1], [1, 0, 1], [0, -1, 1], [0, 1, 1],
		]
	else:
		# Heavy Sledgehammer 3x3: Center & 4 orth -2, 4 corners -1
		pattern = [
			[0, 0, 2],
			[-1, 0, 2], [1, 0, 2], [0, -1, 2], [0, 1, 2],
			[-1, -1, 1], [1, -1, 1], [-1, 1, 1], [1, 1, 1],
		]

	for entry in pattern:
		var nx: int = cx + int(entry[0])
		var ny: int = cy + int(entry[1])
		var dmg: int = int(entry[2])
		if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H:
			continue
		var cur: int = int((grid_layers[ny] as Array)[nx])
		if cur == LAYER_OBSIDIAN:
			continue
		if cur > LAYER_SLAB:
			var next_v: int = maxi(LAYER_SLAB, cur - dmg)
			chips_removed += (cur - next_v)
			(grid_layers[ny] as Array)[nx] = next_v

	# Exact Wall Durability deduction (Chisel = 2, Sledge = 4, including on Obsidian)
	var cost: int = CHISEL_DURABILITY_COST if used_tool == Tool.CHISEL else SLEDGE_DURABILITY_COST
	wall_durability = maxi(0, wall_durability - cost)
	collapse_meter = float(MAX_DURABILITY - wall_durability)

	# Audio, Screen Shake & GPUParticles2D Bursts
	_trigger_strike_feedback(cx, cy, used_tool, struck_layer_for_fx, hit_obsidian)

	# Danger state (< 25 durability): glowing fissure pulse + ceiling dust particles
	if wall_durability > 0 and wall_durability < DANGER_DURABILITY_THRESHOLD and not _danger_dust_active:
		_danger_dust_active = true
		if is_instance_valid(_ceiling_dust_fx):
			_ceiling_dust_fx.restart()
		if AudioManager != null:
			AudioManager.play_cue("sfx_wall_crack_warn", false, -1.0)

	# Check 100% mask clearance for every buried item
	var newly_found: Array[String] = []
	var all_found := true
	for ti in range(hidden_treasures.size()):
		var t: Dictionary = hidden_treasures[ti]
		if bool(t.get("excavated", false)):
			continue
		var cells: Array = t["cells"] as Array
		var fully_clear := true
		for c_v in cells:
			var cell: Vector2i = c_v as Vector2i
			if int((grid_layers[cell.y] as Array)[cell.x]) > LAYER_SLAB:
				fully_clear = false
				break
		if fully_clear:
			t["excavated"] = true
			var iid := str(t["item_id"])
			excavated_loot.append(iid)
			newly_found.append(iid)
			_trigger_extraction_pop(ti, t)
			treasure_excavated.emit(iid, str(t["name"]))
		else:
			all_found = false

	# Check Win (100% unearthed) or Collapse (durability == 0)
	if all_found and not hidden_treasures.is_empty():
		_finish_dig("all_excavated")
	elif wall_durability <= 0:
		_finish_dig("wall_collapsed")
	else:
		_refresh_ui()

	return {
		"ok": true,
		"tool": used_tool,
		"chips_removed": chips_removed,
		"hit_obsidian": hit_obsidian,
		"hit_bedrock": hit_obsidian,
		"wall_durability": wall_durability,
		"collapse_meter": collapse_meter,
		"newly_found": newly_found,
		"is_finished": is_finished,
		"outcome": outcome,
	}


func _finish_dig(end_outcome: String) -> void:
	if is_finished:
		return
	is_finished = true
	outcome = end_outcome

	if is_instance_valid(_ceiling_dust_fx):
		_ceiling_dust_fx.emitting = false

	# Immediately award all unearthed items to GameState.bag
	if GameState != null:
		for iid in excavated_loot:
			GameState.bag[iid] = int(GameState.bag.get(iid, 0)) + 1
		GameState.fossil_walls_excavated += 1

	if end_outcome == "wall_collapsed":
		_shake_intensity = maxf(_shake_intensity, SHAKE_COLLAPSE)
		_spawn_collapse_boulders()
		if AudioManager != null:
			AudioManager.play_cue("dig_wall_collapse", false, 0.5)
	elif end_outcome == "all_excavated":
		if AudioManager != null:
			AudioManager.play_cue("dig_fossil_found", false, 0.0)
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)

	_refresh_ui()
	if end_outcome != "exited_early":
		var show_delay := 0.72 if end_outcome == "wall_collapsed" else 0.42
		if DisplayServer.get_name() == "headless" or not is_inside_tree():
			_show_haul_summary_modal()
		else:
			var modal_tw := create_tween()
			modal_tw.tween_interval(show_delay)
			modal_tw.tween_callback(_show_haul_summary_modal)

	dig_completed.emit(outcome, excavated_loot.duplicate())


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)


func close_minigame() -> void:
	if not is_finished:
		_finish_dig("exited_early")
	if AudioManager != null and AudioManager.current_track_id == "bgm_underground":
		AudioManager.resume_overworld_bgm("route_1", 0.45)
	closed.emit()
	queue_free()


# ==============================================================================
# JUICE: SONAR PING, PARTICLES, EXTRACTION POP & BOULDER COLLAPSE
# ==============================================================================

func _start_paleo_sonar_ping() -> void:
	_sonar_pings.clear()
	_sonar_t = 0.0
	_sonar_active = true

	var candidate_cells: Array[Vector2i] = []
	for t in hidden_treasures:
		var cells: Array = t["cells"] as Array
		if not cells.is_empty():
			candidate_cells.append(cells[_rng.randi() % cells.size()] as Vector2i)
	# Pick 2-3 buried item cells to briefly flash golden sparkle rings
	var ping_cnt := mini(candidate_cells.size(), _rng.randi_range(2, 3))
	for i in range(ping_cnt):
		_sonar_pings.append({
			"cell": candidate_cells[i],
			"triggered": false,
			"age": 0.0,
		})
	if AudioManager != null:
		AudioManager.play_cue("sfx_sonar_ping", false, -2.0)
	if is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()


func _trigger_strike_feedback(cx: int, cy: int, used_tool: Tool, struck_layer: int, hit_obsidian: bool) -> void:
	var shake_amt := SHAKE_CHISEL if used_tool == Tool.CHISEL else SHAKE_SLEDGE
	_shake_intensity = maxf(_shake_intensity, shake_amt)

	if AudioManager != null:
		if hit_obsidian:
			AudioManager.play_cue("sfx_iron_clang", true, 0.0)
		elif used_tool == Tool.CHISEL:
			AudioManager.play_cue("dig_chisel_tap", true, -1.0)
		else:
			AudioManager.play_cue("dig_sledge_crack", true, -0.5)

	if is_instance_valid(_fx_canvas):
		_fx_canvas.trigger_strike_fx(cx, cy, used_tool, hit_obsidian)

	var local_pos := Vector2((float(cx) + 0.5) * float(CELL_PX), (float(cy) + 0.5) * float(CELL_PX))
	if hit_obsidian:
		_spawn_gpu_burst(local_pos, Color(1.0, 0.62, 0.12), Color(1.0, 0.96, 0.45), 18, 42.0, 96.0, 0.36, true)
	else:
		var c_base := _get_layer_chip_color(struck_layer)
		var c_hi := c_base.lightened(0.28)
		var p_cnt := 10 if used_tool == Tool.CHISEL else 20
		var spd_max := 64.0 if used_tool == Tool.CHISEL else 94.0
		_spawn_gpu_burst(local_pos, c_base, c_hi, p_cnt, 26.0, spd_max, 0.44, false)


func _get_layer_chip_color(lv: int) -> Color:
	match lv:
		LAYER_SILT:
			return Color(0.84, 0.72, 0.50)
		LAYER_SHALE:
			return Color(0.68, 0.46, 0.25)
		LAYER_BASALT:
			return Color(0.32, 0.30, 0.35)
		LAYER_OBSIDIAN:
			return Color(1.0, 0.66, 0.16)
		_:
			return Color(0.56, 0.50, 0.44)


func _spawn_gpu_burst(pos: Vector2, col_a: Color, col_b: Color, amount: int, spd_min: float, spd_max: float, life: float, bright_sparks: bool) -> void:
	if not is_instance_valid(_particles_host) or not is_inside_tree():
		return
	var p := GPUParticles2D.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.position = pos
	p.texture = _pixel_particle_tex
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.94
	p.visibility_rect = Rect2(-256.0, -256.0, 512.0, 512.0)

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 180.0 if bright_sparks else 135.0
	mat.initial_velocity_min = spd_min
	mat.initial_velocity_max = spd_max
	mat.gravity = Vector3(0.0, 140.0 if bright_sparks else 240.0, 0.0)
	mat.scale_min = 0.8 if bright_sparks else 1.0
	mat.scale_max = 1.6 if bright_sparks else 2.2
	var grad := Gradient.new()
	grad.set_color(0, col_b)
	grad.set_color(1, Color(col_a.r, col_a.g, col_a.b, 0.0))
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	mat.color_ramp = gtex
	p.process_material = mat

	_particles_host.add_child(p)
	p.restart()
	var p_tw := p.create_tween()
	p_tw.tween_interval(life + 0.28)
	p_tw.tween_callback(p.queue_free)


func _trigger_extraction_pop(treasure_idx: int, t: Dictionary) -> void:
	# 1. Brief 0.08s hit-stop (skipped cleanly in headless mode)
	if DisplayServer.get_name() != "headless":
		_hitstop_timer = 0.08

	# 2. Triumphant discovery chime (auto-ducks bgm_underground by -10 dB for 1.5s!)
	if AudioManager != null:
		AudioManager.play_cue("dig_fossil_found", false, 0.0)

	# 3. Golden flash shader sweep on the uncovered fossil sprite + golden burst particles
	var tr: Rect2i = t["rect"] as Rect2i
	var center_px := Vector2(
		(float(tr.position.x) + float(tr.size.x) * 0.5) * float(CELL_PX),
		(float(tr.position.y) + float(tr.size.y) * 0.5) * float(CELL_PX)
	)
	_spawn_gpu_burst(center_px, Color(1.0, 0.82, 0.24), Color(1.0, 0.98, 0.78), 22, 30.0, 74.0, 0.52, true)

	if treasure_idx >= 0 and treasure_idx < _loot_sprite_nodes.size():
		var spr := _loot_sprite_nodes[treasure_idx]
		if is_instance_valid(spr) and spr.material is ShaderMaterial:
			var smat := spr.material as ShaderMaterial
			smat.set_shader_parameter("shine_progress", -0.35)
			smat.set_shader_parameter("rim_glow", 1.0)
			if is_inside_tree():
				var tw := create_tween()
				tw.set_parallel(true)
				tw.tween_method(func(v: float) -> void:
					if is_instance_valid(spr):
						smat.set_shader_parameter("shine_progress", v)
				, -0.35, 1.45, 0.48).set_trans(Tween.TRANS_SINE)
				tw.tween_method(func(v: float) -> void:
					if is_instance_valid(spr):
						smat.set_shader_parameter("rim_glow", v)
				, 1.0, 0.35, 0.60)

	# 4. Soaring ghost icon tween into the right-hand LOOT TRAY sidebar
	_spawn_loot_soar_ghost(treasure_idx, t, center_px)


func _spawn_loot_soar_ghost(treasure_idx: int, t: Dictionary, grid_center_px: Vector2) -> void:
	if not is_instance_valid(_ghost_layer) or not is_instance_valid(_grid_host) or not is_inside_tree():
		return
	var tex: Texture2D = _item_textures.get(str(t["item_id"]), null) as Texture2D
	if tex == null:
		return

	var start_pos := _grid_host.global_position + grid_center_px - Vector2(12.0, 12.0)
	var end_pos := start_pos + Vector2(128.0, 0.0)
	if treasure_idx >= 0 and treasure_idx < _tray_slot_nodes.size():
		var slot_panel: Control = _tray_slot_nodes[treasure_idx].get("panel", null) as Control
		if is_instance_valid(slot_panel):
			end_pos = slot_panel.global_position + Vector2(6.0, 3.0)

	var ghost := TextureRect.new()
	ghost.texture = tex
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.size = Vector2(24.0, 24.0)
	ghost.position = start_pos
	ghost.modulate = Color(1.15, 1.10, 0.90, 0.96)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost_layer.add_child(ghost)

	var mid_pos := (start_pos + end_pos) * 0.5 + Vector2(0.0, -26.0)
	var tw := create_tween()
	tw.tween_method(func(p: float) -> void:
		if not is_instance_valid(ghost):
			return
		var inv := 1.0 - p
		ghost.position = inv * inv * start_pos + 2.0 * inv * p * mid_pos + p * p * end_pos
		var sc := lerpf(1.15, 0.68, p)
		ghost.scale = Vector2(sc, sc)
	, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ghost):
			ghost.queue_free()
		_refresh_loot_tray_slots()
	)


func _spawn_collapse_boulders() -> void:
	_collapse_boulders.clear()
	_collapse_dust_puffs.clear()
	_settled_rubble.clear()
	var gw_px := float(GRID_W * CELL_PX)
	var gh_px := float(GRID_H * CELL_PX)
	for i in range(26):
		var bx := _rng.randf_range(8.0, gw_px - 12.0)
		var b_sz := _rng.randf_range(14.0, 22.0)
		_collapse_boulders.append({
			"pos": Vector2(bx, -b_sz - _rng.randf_range(0.0, 38.0)),
			"vel": Vector2(_rng.randf_range(-22.0, 22.0), _rng.randf_range(38.0, 96.0)),
			"size": b_sz,
			"delay": _rng.randf_range(0.0, 0.24),
			"rot": _rng.randf_range(0.0, TAU),
			"rot_spd": _rng.randf_range(-4.2, 4.2),
			"variant": i % 3,
		})
	# Subtle mineral dust puffs drifting upward during cave-in
	for j in range(14):
		_collapse_dust_puffs.append({
			"pos": Vector2(_rng.randf_range(10.0, gw_px - 10.0), _rng.randf_range(gh_px * 0.42, gh_px - 6.0)),
			"vel": Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-16.0, -6.0)),
			"size": _rng.randf_range(14.0, 22.0),
			"age": 0.0,
			"life": _rng.randf_range(1.1, 1.9),
		})
	# Shaded multi-tone pixel-art rubble pile & soft dust settled along bottom rim behind the haul modal
	var pile_specs := [
		[16.0, gh_px - 9.0, 18.0, 0, -0.25],
		[34.0, gh_px - 6.0, 16.0, 1, 0.35],
		[54.0, gh_px - 10.0, 20.0, 2, -0.15],
		[76.0, gh_px - 7.0, 16.0, 0, 0.48],
		[118.0, gh_px - 7.0, 17.0, 1, -0.32],
		[142.0, gh_px - 10.0, 20.0, 0, 0.22],
		[166.0, gh_px - 6.0, 16.0, 2, -0.42],
		[188.0, gh_px - 9.0, 19.0, 1, 0.18],
	]
	for ps in pile_specs:
		_settled_rubble.append({
			"pos": Vector2(float(ps[0]), float(ps[1])),
			"size": float(ps[2]),
			"variant": int(ps[3]),
			"rot": float(ps[4]),
		})
	if is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()


# ==============================================================================
# TEXTURE LOADING WITH GRACEFUL PROCEDURAL PIXEL-ART FALLBACKS
# ==============================================================================

func _load_or_build_textures() -> void:
	# 1. 5-Layer Pixel-Art Rock Strata (strata_0_slab.png .. strata_4_obsidian.png)
	_strata_textures.clear()
	var strata_files := [
		"strata_0_slab.png",
		"strata_1_silt.png",
		"strata_2_shale.png",
		"strata_3_basalt.png",
		"strata_4_obsidian.png",
	]
	for i in range(strata_files.size()):
		var tex := _load_excavation_tex_candidates([strata_files[i]])
		if tex == null:
			tex = _build_fallback_strata_texture(i)
		_strata_textures.append(tex)

	# 2. Buried loot items (checks exact res://assets/art/excavation/loot_*.png hot-swap names FIRST!)
	_item_textures.clear()
	var entries := TREASURE_CATALOG.duplicate()
	var local := specimen_for(wall_site_id)
	if not local.is_empty():
		entries.append(local)
	for entry in entries:
		var iid := str(entry["item_id"])
		var candidates: Array[String] = []
		var hot_name := str(entry.get("hot_swap_texture", "")).strip_edges()
		if not hot_name.is_empty():
			candidates.append(hot_name)
		var def_name := str(entry.get("texture", "")).strip_edges()
		if not def_name.is_empty() and not candidates.has(def_name):
			candidates.append(def_name)
		var tex := _load_excavation_tex_candidates(candidates)
		if tex == null:
			tex = _build_fallback_item_texture(entry)
		_item_textures[iid] = tex

	# 3. Pixel-Art Tool Icons & Cursors (Cyan Paleo-Pickaxe Chisel + Amber-Bronze Sledgehammer)
	var c_tex := _load_excavation_tex_candidates(["icon_chisel.png", "cursor_chisel.png"])
	if c_tex == null:
		c_tex = _build_fallback_cursor_texture(Tool.CHISEL)
	_cursor_textures[Tool.CHISEL] = c_tex

	var s_tex := _load_excavation_tex_candidates(["icon_sledge.png", "cursor_sledge.png"])
	if s_tex == null:
		s_tex = _build_fallback_cursor_texture(Tool.SLEDGEHAMMER)
	_cursor_textures[Tool.SLEDGEHAMMER] = s_tex

	# 4. Shaded Pixel-Art Collapse Rubble Boulders & Mineral Dust Puff Sprites (zero flat polygons!)
	_rubble_textures.clear()
	for ri in range(3):
		var rtex := _load_excavation_tex_candidates(["rubble_boulder_%d.png" % ri])
		if rtex == null:
			rtex = _build_fallback_rubble_texture(ri)
		_rubble_textures.append(rtex)
	_dust_puff_tex = _load_excavation_tex_candidates(["rubble_dust_puff.png"])
	if _dust_puff_tex == null:
		_dust_puff_tex = _build_fallback_dust_puff_texture()

	# 5. Crisp 3x3 pixel square for GPUParticles2D rock chips & sparks + mystery tray radar icon
	var pimg := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	pimg.fill(Color.WHITE)
	_pixel_particle_tex = ImageTexture.create_from_image(pimg)
	_mystery_slot_tex = _build_mystery_slot_texture()


func _load_excavation_tex_candidates(filenames: Array[String]) -> Texture2D:
	# Priority 1: Hot-swap custom PNGs dropped in res://assets/art/excavation/ (even before Godot reimport!)
	for fn in filenames:
		if fn.is_empty():
			continue
		var hot_tex := _load_tex_safe(CUSTOM_ART_DIR + fn)
		if hot_tex != null:
			return hot_tex
	# Priority 2: Bundled pixel-art assets in res://assets/excavation/
	for fn in filenames:
		if fn.is_empty():
			continue
		var base_tex := _load_tex_safe(ASSET_DIR + fn)
		if base_tex != null:
			return base_tex
	return null


func _load_excavation_tex(filename: String) -> Texture2D:
	return _load_excavation_tex_candidates([filename])


func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var r := load(res_path)
		if r is Texture2D:
			return r as Texture2D
	# Raw disk fallback so artists can hot-drop PNGs into res://assets/art/excavation/ immediately!
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _get_rotated_item_texture(item_id: String, rot_steps: int) -> Texture2D:
	var base: Texture2D = _item_textures.get(item_id, null) as Texture2D
	if base == null:
		return null
	var s := ((rot_steps % 4) + 4) % 4
	if s == 0:
		return base
	var img := base.get_image()
	if img == null:
		return base
	var rot_img := img.duplicate() as Image
	for _i in range(s):
		rot_img.rotate_90(CLOCKWISE)
	return ImageTexture.create_from_image(rot_img)


static func _add_pixel_outline(img: Image, outline_col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var pts: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.08:
				continue
			for off in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h and img.get_pixel(nx, ny).a > 0.08:
					pts.append(Vector2i(x, y))
					break
	for pt in pts:
		img.set_pixel(pt.x, pt.y, outline_col)


static func _build_fallback_strata_texture(layer_idx: int) -> ImageTexture:
	## Procedural 16x16 nearest-neighbor pixel-art rock strata (beveled edges, dithered grain,
	## fracture crack overlays, amber flecks, and metallic iron sheen on Layer 4 Obsidian — ZERO '\'/'X'!).
	var img := Image.create(CELL_PX, CELL_PX, false, Image.FORMAT_RGBA8)
	var palettes := [
		[Color("#242226"), Color("#322E34"), Color("#18161B")], # 0: Exposed recessed slab
		[Color("#C4A06A"), Color("#E2C086"), Color("#8A683E")], # 1: Loose tan silt
		[Color("#8C562C"), Color("#B2743E"), Color("#563018")], # 2: Cracked amber shale
		[Color("#383A44"), Color("#585C6A"), Color("#1E2028")], # 3: Dense volcanic basalt
		[Color("#181C26"), Color("#5E6C82"), Color("#0B0D14")], # 4: Indestructible obsidian/iron
	]
	var pal: Array = palettes[clampi(layer_idx, 0, palettes.size() - 1)]
	var base_c: Color = pal[0] as Color
	var hi_c: Color = pal[1] as Color
	var lo_c: Color = pal[2] as Color
	for y in range(CELL_PX):
		for x in range(CELL_PX):
			var h := ((x * 37 + y * 59 + layer_idx * 17) ^ (x * 13 + y * 29)) % 13
			var c := base_c
			if layer_idx == LAYER_SHALE and ((y + (h % 2)) % 5 == 0):
				c = lo_c.lerp(base_c, 0.35)
			elif layer_idx == LAYER_OBSIDIAN and ((x + y) == 7 or (x + y) == 8 or (x + y) == 19):
				c = Color("#465066")
			elif h < 2:
				c = hi_c.lerp(base_c, 0.30)
			elif h > 9:
				c = lo_c.lerp(base_c, 0.35)
			img.set_pixel(x, y, c)

	# Geological crack overlays & material signature accents
	if layer_idx == LAYER_SILT:
		for pt in [Vector2i(4, 4), Vector2i(11, 6), Vector2i(7, 11)]:
			img.set_pixel(pt.x, pt.y, Color("#EACC94"))
			img.set_pixel(pt.x + 1, pt.y + 1, lo_c)
	elif layer_idx == LAYER_SHALE:
		for pt in [Vector2i(3, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 5), Vector2i(10, 9), Vector2i(11, 10), Vector2i(12, 11)]:
			img.set_pixel(pt.x, pt.y, Color("#482612"))
		img.set_pixel(12, 4, Color("#EAA230"))
		img.set_pixel(4, 11, Color("#DA902A"))
	elif layer_idx == LAYER_BASALT:
		for pt in [Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 7), Vector2i(7, 8), Vector2i(8, 8), Vector2i(9, 9), Vector2i(10, 9), Vector2i(11, 8)]:
			img.set_pixel(pt.x, pt.y, Color("#1E2028"))
			img.set_pixel(pt.x, pt.y - 1, Color("#565B6B"))
	elif layer_idx == LAYER_OBSIDIAN:
		# Gleaming forged iron ore veins + steel specular points (unmistakably indestructible!)
		for v in [
			[3, 4, Color("#BCCCE2")], [4, 3, Color("#E8F2FF")], [5, 3, Color("#BCCCE2")], [6, 4, Color("#4A5468")],
			[10, 6, Color("#808EA6")], [11, 5, Color("#E8F2FF")], [12, 5, Color("#BCCCE2")], [13, 6, Color("#808EA6")],
			[4, 11, Color("#808EA6")], [5, 10, Color("#E8F2FF")], [6, 10, Color("#BCCCE2")], [7, 11, Color("#4A5468")],
			[11, 12, Color("#808EA6")], [12, 11, Color("#E8F2FF")],
		]:
			img.set_pixel(int(v[0]), int(v[1]), v[2] as Color)
	return ImageTexture.create_from_image(img)


static func _build_fallback_rubble_texture(variant: int) -> ImageTexture:
	## Procedural 16x16 shaded multi-tone pixel-art rubble chunk fallback.
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pals := [
		[Color("#20242E"), Color("#424858"), Color("#6C758C")],
		[Color("#4E2614"), Color("#8E4E28"), Color("#C67C46")],
		[Color("#6A4B28"), Color("#A67C46"), Color("#DCB87A")],
	]
	var pal: Array = pals[clampi(variant, 0, 2)]
	for y in range(2, 14):
		for x in range(2, 14):
			var d := Vector2(float(x) - 7.5, float(y) - 7.5).length()
			if d <= 5.4:
				var c: Color = (pal[2] as Color) if (x + y < 12) else ((pal[0] as Color) if (x + y > 17) else (pal[1] as Color))
				img.set_pixel(x, y, c)
	_add_pixel_outline(img, Color("#101116"))
	return ImageTexture.create_from_image(img)


static func _build_fallback_dust_puff_texture() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(2, 14):
		for x in range(2, 14):
			var d := Vector2(float(x) - 7.5, float(y) - 8.0).length()
			if d <= 5.2:
				img.set_pixel(x, y, Color(0.84, 0.78, 0.66, 0.72 if d <= 3.6 else 0.40))
	return ImageTexture.create_from_image(img)


# Four pixels of the engraving occupy one excavation cell. The survey
# markers use the same drawing, so a find can be recognised before digging.
const IMPRESSIONS := {
	"frond_fossil": [
		"....*###*...", "...*####*...", "..*+##+##*..", ".*#+###+#*..",
		".##++#*##...", ".+##*###+...", "..+###*.....", "...+##......",
		"....##......", ".....##.....", "......##....", "............"],
	"lace_fossil": [
		"............", ".........**.", ".***....*##.", "*##**..*#+#.",
		"#++##*##+#+.", "+##++###++..", "..+##*##*...", ".+##+#*##*..",
		".###++#*##..", ".++...##++..", ".......+....", "............"],
	"scale_fossil": [
		".....*......", "...*###*....", "..*#++##*...", ".*#*###*#*..",
		"*#*#+++##**.", "##+#####*##.", ".#+#+++##*..", ".+#######+..",
		"..+#####+...", "...+###+....", ".....+......", "............"],
	"quill_fossil": [
		"........**..", "......*###..", "....*####*..", "...*##+##*..",
		"..###*###...", "..##+###*...", ".##+####....", ".#*###......",
		".+##........", ".*#.........", "#...........", "............"],
	"kiln_fossil": [
		"....*#**....", "...*####*...", "..*#+++##*..", ".###*##+##..",
		".##+#+#*##..", ".##+#++*##..", ".##+####+#..", ".##*++++#+..",
		".+######+...", ".##+##+#....", ".##+##......", "..+........."],
	"lamp_fossil": [
		"............", "....**......", ".*..##..**..", ".##*##*##*..",
		".########*..", "..#++++#*...", "...####*....", "....++###...",
		".......##...", "........##*.", "........*##.", ".........*.."],
	"helix_fossil": [
		".....****...", "....*####*..", "....##++##*.", "....++++###.",
		"..***##+###.", ".*######+##.", "*##++*##+##.", "##+*#+##+#..",
		"##+##+##....", "+##++###....", ".+####+.....", "..++++......"],
	"dome_fossil": [
		".....**.....", "....*##*....", "....*###....", "....####....",
		"..**####**..", ".*###++###*.", "*##+####+##*", "###++++++###",
		"###+....+###", "##+......+##", "+#........#+", "+..........+"],
	"old_amber": [
		"......*.....", ".....*#*....", "....*###....", "....*###....",
		"..**###*#*..", ".*###+##*#*.", "*##++#+###*.", "+###+#++##+.",
		"....##+###+.", "....+####+..", ".....+##+...", "......++...."],
	"root_fossil": [
		".**......**.", ".##......##.", "..##....##..", "..##....##..",
		"..*#*..*#*..", "...*####*...", "..##+##+##..", ".##..##..##.",
		"....*##.....", "....##+.....", ".....##.....", "......+....."],
	"claw_fossil": [
		"..........*.", ".........*#.", "........*##.", "........##+.",
		"......**##..", ".....*###+..", "....*###+#..", "....###+....",
		"..**###+....", ".*####+.....", "*##++.......", "++.........."],
	"skull_fossil": [
		"..****......", ".*####*.....", "*######*....", "####+###....",
		"##++#+##**..", "##+..+####*.", ".##++#+###+.", "..++++#++#+.",
		"....###.....", "....#++#....", ".....##+....", "......+....."],
	"armor_fossil": [
		"..**....**..", ".*###**###*.", "*####++####*", "##+######+##",
		"##+#*##*#+##", "##++####++##", ".##+#++#+##.", "..+######+..",
		"....####....", "....+##+....", ".....##.....", ".....++....."],
	"jaw_fossil": [
		".*........*.", ".##......##.", ".##*....*##.", ".##+....+##.",
		".##......##.", ".##*....*##.", ".##+....+##.", ".+#......#+.",
		"..##*..*##..", "..+##**##+..", "...+####+...", "....++++...."],
	"sail_fossil": [
		"........***.", "......**##+.", ".....*##+...", "....*##+....",
		"..**##+.....", ".*##+##.....", "*##+..#+....", "##+....+....",
		"###+........", "+##.........", ".##.........", ".+.........."],
}

static func _engrave(img: Image, key: String, body: Color, tip: Color) -> void:
	var drawing: Array = IMPRESSIONS[key]
	for y in drawing.size():
		var row: String = drawing[y]
		for x in row.length():
			if row[x] == ".":
				continue
			var ink := body
			if row[x] == "*":
				ink = tip
			elif row[x] == "+":
				ink = body.darkened(0.43)
			var start := Vector2i(x, y) * 4
			img.fill_rect(Rect2i(start, Vector2i(4, 4)), ink)
			img.fill_rect(Rect2i(start, Vector2i(4, 1)), ink.lightened(0.17))


static func _build_fallback_item_texture(entry: Dictionary) -> ImageTexture:
	## Detailed procedural pixel-art fossil & relic silhouettes matching exact multi-cell masks!
	var mask: Array = entry["mask"] as Array
	var mh := mask.size()
	var mw := (mask[0] as Array).size()
	var w := mw * CELL_PX
	var h := mh * CELL_PX
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var iid := str(entry.get("item_id", "")).to_lower()
	var base_c: Color = entry.get("color", Color(0.92, 0.68, 0.28)) as Color
	var acc_c: Color = entry.get("accent", Color(1.0, 0.92, 0.62)) as Color
	var sh_c := base_c.darkened(0.38)

	if IMPRESSIONS.has(iid):
		_engrave(img, iid, base_c, acc_c)
	elif iid == "amber_claw_fossil" and w == 32 and h == 48:
		for step in range(140):
			var t := float(step) / 140.0
			var cx := (8.5 - sin((t / 0.55) * PI) * 2.4) if t < 0.55 else (8.5 + ((t - 0.55) / 0.45) * 17.0)
			var cy := (6.0 + (t / 0.55) * 26.0) if t < 0.55 else (32.0 + sin(((t - 0.55) / 0.45) * PI * 0.5) * 6.5)
			var rad := (1.6 + (t / 0.55) * 3.6) if t < 0.55 else (5.2 - ((t - 0.55) / 0.45) * 1.4)
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					if float(dx * dx + dy * dy) <= rad * rad:
						var xx := int(roundf(cx + float(dx)))
						var yy := int(roundf(cy + float(dy)))
						if xx >= 1 and xx < w - 1 and yy >= 1 and yy < h - 1:
							img.set_pixel(xx, yy, Color("#FCE8B6") if (dx < 0 or dy < -1) else (Color("#A87A42") if (dx > 2 or dy > 2) else Color("#E0BA78")))
	elif iid == "ammonite_coil_fossil":
		var cx := float(w) * 0.5
		var cy := float(h) * 0.5
		var max_r := minf(cx, cy) - 3.0
		for y in range(h):
			for x in range(w):
				var dx := float(x) - cx
				var dy := float(y) - cy
				var r := sqrt(dx * dx + dy * dy)
				if r <= max_r:
					var ang := atan2(dy, dx)
					var rib := sin(ang * 14.0 + r * 0.45)
					var col := Color("#8A5C2E") if r >= max_r - 2.2 else (Color("#F8DE9E") if rib > 0.35 else (Color("#926232") if rib < -0.45 else Color("#D4A660")))
					img.set_pixel(x, y, col)
		for step in range(360):
			var t := float(step) / 360.0
			var th := t * 3.1 * PI + 0.4
			var sr := 1.6 + (max_r - 2.5) * t
			var sx := int(roundf(cx + cos(th) * sr))
			var sy := int(roundf(cy + sin(th) * sr))
			if sx >= 1 and sx < w - 1 and sy >= 1 and sy < h - 1:
				img.set_pixel(sx, sy, Color("#563016"))
	elif iid == "tyrant_skull_fossil":
		for y in range(4, h - 4):
			for x in range(4, w - 4):
				var fx := float(x) / float(w)
				var fy := float(y) / float(h)
				var cran := pow((fx - 0.60) / 0.28, 2.0) + pow((fy - 0.30) / 0.22, 2.0) <= 1.0
				var snout := pow((fx - 0.38) / 0.28, 2.0) + pow((fy - 0.53) / 0.22, 2.0) <= 1.0
				var jaw := pow((fx - 0.44) / 0.26, 2.0) + pow((fy - 0.80) / 0.10, 2.0) <= 1.0
				var mouth := (fx > 0.14 and fx < 0.56 and fy > 0.67 and fy < 0.77)
				if (cran or snout or jaw) and not mouth:
					var eye := pow((fx - 0.64) / 0.09, 2.0) + pow((fy - 0.28) / 0.08, 2.0) <= 1.0
					var fen := pow((fx - 0.38) / 0.07, 2.0) + pow((fy - 0.45) / 0.06, 2.0) <= 1.0
					img.set_pixel(x, y, Color("#2E1E14") if (eye or fen) else (acc_c if (fx + fy < 0.85) else (base_c if (fx + fy < 1.15) else sh_c)))
	elif iid == "amber_mosquito" or iid == "volcanic_core":
		var is_core := iid == "volcanic_core"
		for y in range(2, h - 2):
			for x in range(2, w - 2):
				var dx := (float(x) - float(w) * 0.5) / (float(w) * 0.42)
				var dy := (float(y) - float(h) * 0.5) / (float(h) * 0.42)
				var d := sqrt(dx * dx + dy * dy)
				if d <= 1.0:
					if is_core:
						var ang := atan2(dy, dx)
						var crack := absf(sin(ang * 3.0 + d * 2.4)) < 0.18
						img.set_pixel(x, y, Color("#FFE87C") if d < 0.24 else (Color("#FF8022") if (d < 0.44 or crack) else (Color("#4E424A") if dx + dy < -0.2 else Color("#2C262E"))))
					else:
						img.set_pixel(x, y, Color("#98440E") if d > 0.84 else (Color("#FFF0AC") if dx + dy < -0.45 else (Color("#FFCC44") if d < 0.52 else Color("#E88A18"))))
		if not is_core:
			for pt in [Vector2i(w / 2, h / 2 - 2), Vector2i(w / 2, h / 2), Vector2i(w / 2 + 2, h / 2 + 2), Vector2i(w / 2 - 2, h / 2 - 3), Vector2i(w / 2 + 2, h / 2 - 2)]:
				img.set_pixel(clampi(pt.x, 2, w - 3), clampi(pt.y, 2, h - 3), Color("#34180A"))
	elif iid == "amber_shard":
		for y in range(2, h - 2):
			var hw := maxi(1, int(float(y - 2) * 0.85)) if y < 9 else (maxi(1, int(float(h - 3 - y) * 0.85)) if y > h - 9 else 5)
			for x in range(w / 2 - hw, w / 2 + hw):
				if x >= 1 and x < w - 1:
					img.set_pixel(x, y, Color("#FFF8C4") if x == w / 2 - 1 else (acc_c if x < w / 2 else (base_c if y < h / 2 else sh_c)))
	else:
		for my in range(mh):
			for mx in range(mw):
				if int((mask[my] as Array)[mx]) == 0:
					continue
				var cx0 := (float(mx) + 0.5) * float(CELL_PX)
				var cy0 := (float(my) + 0.5) * float(CELL_PX)
				for py in range(CELL_PX):
					for px in range(CELL_PX):
						var gx := mx * CELL_PX + px
						var gy := my * CELL_PX + py
						var d := Vector2(float(gx) - cx0, float(gy) - cy0).length()
						if d <= float(CELL_PX) * 0.52:
							img.set_pixel(gx, gy, acc_c if (px + py < CELL_PX - 2) else (sh_c if d > float(CELL_PX) * 0.38 else base_c))

	_add_pixel_outline(img, Color("#18100C"))
	return ImageTexture.create_from_image(img)


static func _build_mystery_slot_texture() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ring := Color("#5A4D38")
	var glow := Color("#B88B44")
	var ctr := Vector2(7.5, 7.5)
	for y in range(16):
		for x in range(16):
			var d := Vector2(float(x), float(y)).distance_to(ctr)
			if absf(d - 5.5) < 0.75:
				img.set_pixel(x, y, ring)
			elif d < 2.2:
				img.set_pixel(x, y, glow)
			elif (x == 7 or x == 8) and (y <= 2 or y >= 13):
				img.set_pixel(x, y, ring)
			elif (y == 7 or y == 8) and (x <= 2 or x >= 13):
				img.set_pixel(x, y, ring)
	return ImageTexture.create_from_image(img)


static func _build_fallback_cursor_texture(tool: Tool) -> ImageTexture:
	## Procedural 16x16 nearest-neighbor pixel-art icons:
	##  - CHISEL: Cyan-accented paleo-pickaxe / precision chisel
	##  - SLEDGE: Amber-bronze heavy sledgehammer
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	if tool == Tool.CHISEL:
		for i in range(5, 14):
			img.set_pixel(i, i, Color("#8A5226"))
			if i + 1 < 15:
				img.set_pixel(i + 1, i, Color("#B6763E"))
				img.set_pixel(i, i + 1, Color("#562E14"))
		img.set_pixel(14, 14, Color("#F2C65C"))
		img.set_pixel(5, 5, Color("#F2C65C"))
		for p in [
			[1, 7, Color("#C2FCFF")], [2, 6, Color("#C2FCFF")], [2, 7, Color("#42E8FF")],
			[3, 5, Color("#C2FCFF")], [3, 6, Color("#42E8FF")], [4, 4, Color("#E0EEFA")], [4, 5, Color("#8C9EB6")],
			[5, 3, Color("#E0EEFA")], [5, 4, Color("#8C9EB6")], [6, 3, Color("#E0EEFA")], [6, 4, Color("#8C9EB6")],
			[7, 2, Color("#C2FCFF")], [7, 3, Color("#E0EEFA")], [8, 2, Color("#C2FCFF")], [8, 3, Color("#42E8FF")],
			[9, 2, Color("#42E8FF")], [10, 2, Color("#C2FCFF")], [2, 2, Color("#C2FCFF")], [3, 3, Color("#42E8FF")],
		]:
			img.set_pixel(int(p[0]), int(p[1]), p[2] as Color)
		_add_pixel_outline(img, Color("#0E121A"))
	else:
		for i in range(6, 14):
			img.set_pixel(i, i, Color("#9E602E"))
			if i + 1 < 15:
				img.set_pixel(i + 1, i, Color("#C68644"))
				img.set_pixel(i, i + 1, Color("#603416"))
		img.set_pixel(14, 14, Color("#E8B662"))
		for y in range(1, 10):
			for x in range(1, 11):
				var u := x + y
				var v := x - y
				if u >= 6 and u <= 11 and v >= -4 and v <= 4:
					var col := Color("#E8B662") if u == 6 else (Color("#5C3A1E") if u == 11 else (Color("#FFE876") if abs(v) == 4 else (Color("#FF982A") if (abs(v) == 3 or (v == 0 and u <= 9)) else Color("#A87236"))))
					img.set_pixel(x, y, col)
		_add_pixel_outline(img, Color("#140E0C"))
	return ImageTexture.create_from_image(img)


# ==============================================================================
# PALEO-EXCAVATION CONSOLE UI CONSTRUCTION
# ==============================================================================

func _make_sb(_bg: Color, _border: Color, _bw: int = 1, _rad: int = 3, pad_h: int = 5, pad_v: int = 3, asset_name: String = "plaque_slate_row") -> StyleBoxTexture:
	return MesozoicUIStyle.load_paleo_tech_stylebox(asset_name, float(pad_h), float(pad_v), float(pad_h), float(pad_v))


func _apply_btn_style(btn: Button, is_active: bool = false, is_crimson: bool = false, pad_h: int = 4, pad_v: int = 2) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if is_crimson:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_color_override("font_color", Color("#FFF3DC"))
	else:
		var base_key := "plaque_amber_selected" if is_active else "plaque_slate_row"
		var hov_key := "plaque_amber_selected" if is_active else "plaque_slate_hover"
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox(base_key, float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox(hov_key, float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", float(pad_h), float(pad_v), float(pad_h), float(pad_v)))
		btn.add_theme_color_override("font_color", Color("#FFF7D6") if is_active else Color("#EAE0C8"))


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	var title_font := _get_title_font()
	var body_font := _get_body_font()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_console_root = Control.new()
	_console_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_console_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MesozoicUIStyle.apply_theme(_console_root)
	add_child(_console_root)

	# Centered 376x236 Carved-Bronze Paleo-Excavation Console frame (exact integer fit in 384x240)
	_console_base_pos = Vector2(4.0, 2.0)
	_console_frame = PanelContainer.new()
	_console_frame.name = "PaleoExcavationConsole"
	_console_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_console_frame.position = _console_base_pos
	_console_frame.size = Vector2(376.0, 236.0)
	_console_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 7.0, 4.0, 7.0, 4.0))
	_console_root.add_child(_console_frame)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 2)
	_console_frame.add_child(main_vb)

	# --- TOP CONSOLE HEADER ---
	var hdr := HBoxContainer.new()
	hdr.custom_minimum_size = Vector2(0.0, 12.0)
	hdr.add_theme_constant_override("separation", 6)
	main_vb.add_child(hdr)

	_site_title_lbl = Label.new()
	_site_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_site_title_lbl.add_theme_font_override("font", title_font)
	_site_title_lbl.add_theme_font_size_override("font_size", 8)
	_site_title_lbl.add_theme_color_override("font_color", Color("#FFD278"))
	hdr.add_child(_site_title_lbl)

	_unearthed_hdr_lbl = Label.new()
	_unearthed_hdr_lbl.add_theme_font_override("font", title_font)
	_unearthed_hdr_lbl.add_theme_font_size_override("font_size", 8)
	_unearthed_hdr_lbl.add_theme_color_override("font_color", Color("#8CF0B8"))
	hdr.add_child(_unearthed_hdr_lbl)

	# --- MAIN SPLIT: EXCAVATION WALL (LEFT) + TOOLS & LOOT TRAY SIDEBAR (RIGHT) ---
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	main_vb.add_child(body)

	# Left Column (214px wide)
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(214.0, 0.0)
	left_col.add_theme_constant_override("separation", 2)
	body.add_child(left_col)

	# Top-Edge Jagged Fissure Stone Header Bar (framed in carved bronze 9-slice!)
	var fissure_frame := PanelContainer.new()
	fissure_frame.custom_minimum_size = Vector2(214.0, 24.0)
	fissure_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fissure_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 3.0, 2.0, 3.0, 2.0))
	left_col.add_child(fissure_frame)

	_fissure_canvas = _FissureHeaderCanvas.new()
	_fissure_canvas.name = "FissureHeader"
	_fissure_canvas.owner_game = self
	_fissure_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fissure_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fissure_frame.add_child(_fissure_canvas)

	# 13x10 Rock Wall Bezel (exact 208x160 interior framed in carved bronze 9-slice!)
	var wall_frame := PanelContainer.new()
	wall_frame.custom_minimum_size = Vector2(214.0, 164.0)
	wall_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 3.0, 2.0, 3.0, 2.0))
	left_col.add_child(wall_frame)

	_grid_host = Control.new()
	_grid_host.name = "ExcavationGridHost"
	_grid_host.custom_minimum_size = Vector2(float(GRID_W * CELL_PX), float(GRID_H * CELL_PX))
	_grid_host.clip_contents = true
	_grid_host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall_frame.add_child(_grid_host)

	# Layer 1: Exposed Stone Slab (Layer 0)
	_slab_canvas = _SlabCanvas.new()
	_slab_canvas.owner_game = self
	_slab_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slab_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_host.add_child(_slab_canvas)

	# Layer 2: Buried Loot Sprites (TextureRects with Golden Shine ShaderMaterial)
	_loot_layer = Control.new()
	_loot_layer.name = "BuriedLootLayer"
	_loot_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_host.add_child(_loot_layer)

	# Layer 3: Covering Rock Strata (Layers 1..4) + Height-Based Drop Shadows
	_strata_canvas = _StrataCanvas.new()
	_strata_canvas.owner_game = self
	_strata_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_strata_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_host.add_child(_strata_canvas)

	# Layer 4: Sonar Sweep, Sparkle Pings, Hover Footprint, Tool Cursor & Collapse Boulders
	_fx_canvas = _GridFXCanvas.new()
	_fx_canvas.owner_game = self
	_fx_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_host.add_child(_fx_canvas)

	# Layer 5: GPUParticles2D Host (Rock Chips, Obsidian Sparks, Ceiling Dust)
	_particles_host = Node2D.new()
	_particles_host.name = "ParticlesHost"
	_particles_host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_grid_host.add_child(_particles_host)
	_setup_ceiling_dust_particles()

	# Layer 6: Mouse Input Capture across the 208x160 grid
	_grid_input = _GridInputLayer.new()
	_grid_input.owner_game = self
	_grid_input.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grid_host.add_child(_grid_input)

	# Compact Bottom Keybind Bar under Grid (crisp integer pixel font size)
	var controls_lbl := Label.new()
	controls_lbl.text = "[LMB] STRIKE  [1] CHISEL  [2] SLEDGE  [ESC] EXIT"
	controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_lbl.add_theme_font_override("font", body_font)
	controls_lbl.add_theme_font_size_override("font_size", 6)
	controls_lbl.add_theme_color_override("font_color", Color("#AEA490"))
	left_col.add_child(controls_lbl)

	# --- RIGHT CONSOLE SIDEBAR (140px wide) ---
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 2)
	body.add_child(side)

	var tools_hdr := Label.new()
	tools_hdr.text = "EXCAVATION TOOLS"
	tools_hdr.add_theme_font_override("font", title_font)
	tools_hdr.add_theme_font_size_override("font_size", 7)
	tools_hdr.add_theme_color_override("font_color", Color("#FFB84D"))
	side.add_child(tools_hdr)

	_chisel_btn = _build_tool_dock_button(
		"ToolChiselBtn",
		"[1] CHISEL",
		"Precision Cross",
		_cursor_textures.get(Tool.CHISEL, null) as Texture2D,
		Color("#4BE8FF"),
		false,
		title_font,
		body_font,
		func() -> void: select_tool(Tool.CHISEL)
	)
	_chisel_bevel = _chisel_btn.get_meta("bevel_overlay") as _ToolBevelGlowOverlay
	_chisel_title_lbl = _chisel_btn.get_meta("title_lbl") as Label
	_chisel_sub_lbl = _chisel_btn.get_meta("sub_lbl") as Label
	side.add_child(_chisel_btn)

	_sledge_btn = _build_tool_dock_button(
		"ToolSledgeBtn",
		"[2] SLEDGE",
		"Heavy 3x3 Smash",
		_cursor_textures.get(Tool.SLEDGEHAMMER, null) as Texture2D,
		Color("#FF9638"),
		true,
		title_font,
		body_font,
		func() -> void: select_tool(Tool.SLEDGEHAMMER)
	)
	_sledge_bevel = _sledge_btn.get_meta("bevel_overlay") as _ToolBevelGlowOverlay
	_sledge_title_lbl = _sledge_btn.get_meta("title_lbl") as Label
	_sledge_sub_lbl = _sledge_btn.get_meta("sub_lbl") as Label
	side.add_child(_sledge_btn)

	# LOOT TRAY Panel (compact recessed carved-slate 9-slice — zero wasted void!)
	var tray_panel := PanelContainer.new()
	tray_panel.name = "LootTrayPanel"
	tray_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tray_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tray_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 3.0, 4.0, 3.0))
	side.add_child(tray_panel)

	var tray_vb := VBoxContainer.new()
	tray_vb.add_theme_constant_override("separation", 2)
	tray_panel.add_child(tray_vb)

	var tray_hdr := HBoxContainer.new()
	tray_vb.add_child(tray_hdr)

	var tray_lbl := Label.new()
	tray_lbl.text = "LOOT TRAY"
	tray_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray_lbl.add_theme_font_override("font", title_font)
	tray_lbl.add_theme_font_size_override("font_size", 6)
	tray_lbl.add_theme_color_override("font_color", Color("#FFD278"))
	tray_hdr.add_child(tray_lbl)

	_tray_count_lbl = Label.new()
	_tray_count_lbl.add_theme_font_override("font", title_font)
	_tray_count_lbl.add_theme_font_size_override("font_size", 6)
	_tray_count_lbl.add_theme_color_override("font_color", Color("#8CF0B8"))
	tray_hdr.add_child(_tray_count_lbl)

	_tray_slots_box = VBoxContainer.new()
	_tray_slots_box.add_theme_constant_override("separation", 1)
	tray_vb.add_child(_tray_slots_box)

	# STRATA SCAN Radar Widget below LOOT TRAY (live rock-hardness layers + unique buried-signal telemetry)
	var scan_panel := PanelContainer.new()
	scan_panel.name = "StrataScanPanel"
	scan_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scan_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scan_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 3.0, 4.0, 3.0))
	side.add_child(scan_panel)

	var scan_vb := VBoxContainer.new()
	scan_vb.add_theme_constant_override("separation", 2)
	scan_panel.add_child(scan_vb)

	var scan_hdr := HBoxContainer.new()
	scan_vb.add_child(scan_hdr)

	var scan_lbl := Label.new()
	scan_lbl.text = "STRATA SCAN"
	scan_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scan_lbl.add_theme_font_override("font", title_font)
	scan_lbl.add_theme_font_size_override("font_size", 6)
	scan_lbl.add_theme_color_override("font_color", Color("#F4A236"))
	scan_hdr.add_child(scan_lbl)

	_strata_integrity_lbl = Label.new()
	_strata_integrity_lbl.name = "StrataSignalLabel"
	_strata_integrity_lbl.text = "SIGNAL: DETECTED"
	_strata_integrity_lbl.add_theme_font_override("font", body_font)
	_strata_integrity_lbl.add_theme_font_size_override("font_size", 6)
	_strata_integrity_lbl.add_theme_color_override("font_color", Color("#52EEFF"))
	scan_hdr.add_child(_strata_integrity_lbl)

	_strata_scan_canvas = _StrataScanRadarCanvas.new()
	_strata_scan_canvas.name = "StrataScanRadar"
	_strata_scan_canvas.owner_game = self
	_strata_scan_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strata_scan_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_strata_scan_canvas.custom_minimum_size = Vector2(0.0, 16.0)
	scan_vb.add_child(_strata_scan_canvas)

	_close_btn = Button.new()
	_close_btn.name = "FossilDigCloseBtn"
	_close_btn.text = "EXIT CONSOLE [ESC]"
	_close_btn.custom_minimum_size = Vector2(0.0, 15.0)
	_close_btn.add_theme_font_override("font", title_font)
	_close_btn.add_theme_font_size_override("font_size", 6)
	_apply_btn_style(_close_btn, false, true, 4, 1)
	_close_btn.pressed.connect(close_minigame)
	side.add_child(_close_btn)

	# Floating Ghost Layer (for Extraction Pop soaring icons)
	_ghost_layer = Control.new()
	_ghost_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ghost_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_console_root.add_child(_ghost_layer)

	# Excavation Haul Summary Modal (hidden until finished)
	_build_haul_modal()


func _build_tool_dock_button(
	btn_name: String,
	title_txt: String,
	sub_txt: String,
	icon_tex: Texture2D,
	accent_col: Color,
	is_square_pattern: bool,
	title_font: Font,
	body_font: Font,
	on_press: Callable
) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = ""
	btn.custom_minimum_size = Vector2(0.0, 25.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	btn.pressed.connect(on_press)

	var bevel := _ToolBevelGlowOverlay.new()
	bevel.name = btn_name + "_BevelGlow"
	bevel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bevel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bevel.accent_color = accent_col
	btn.add_child(bevel)

	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 3.0
	hb.offset_right = -3.0
	hb.offset_top = 2.0
	hb.offset_bottom = -2.0
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 3)
	btn.add_child(hb)

	var sock := PanelContainer.new()
	sock.custom_minimum_size = Vector2(18.0, 18.0)
	sock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sock.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 2.0, 2.0, 2.0, 2.0))
	hb.add_child(sock)

	var ico := TextureRect.new()
	ico.name = btn_name + "_PixelIcon"
	ico.texture = icon_tex
	ico.custom_minimum_size = Vector2(14.0, 14.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sock.add_child(ico)

	var txt_vb := VBoxContainer.new()
	txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	txt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_vb.add_theme_constant_override("separation", -1)
	hb.add_child(txt_vb)

	var tl := Label.new()
	tl.text = title_txt
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_font_override("font", title_font)
	tl.add_theme_font_size_override("font_size", 8)
	tl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.90))
	tl.add_theme_constant_override("shadow_offset_x", 1)
	tl.add_theme_constant_override("shadow_offset_y", 1)
	txt_vb.add_child(tl)

	var sl := Label.new()
	sl.text = sub_txt
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.add_theme_font_override("font", body_font)
	sl.add_theme_font_size_override("font_size", 8)
	txt_vb.add_child(sl)

	# Mini 3x3 impact pattern preview icon (5-tile cross for Chisel, 3x3 square for Sledge)
	var pat := _ImpactPatternIcon.new()
	pat.name = btn_name + "_ImpactPattern"
	pat.is_square = is_square_pattern
	pat.accent_color = accent_col
	pat.custom_minimum_size = Vector2(15.0, 15.0)
	pat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(pat)

	btn.set_meta("bevel_overlay", bevel)
	btn.set_meta("title_lbl", tl)
	btn.set_meta("sub_lbl", sl)
	return btn


func _setup_ceiling_dust_particles() -> void:
	_ceiling_dust_fx = GPUParticles2D.new()
	_ceiling_dust_fx.name = "CeilingDustParticles"
	_ceiling_dust_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ceiling_dust_fx.position = Vector2(float(GRID_W * CELL_PX) * 0.5, 2.0)
	_ceiling_dust_fx.texture = _pixel_particle_tex
	_ceiling_dust_fx.amount = 26
	_ceiling_dust_fx.lifetime = 1.25
	_ceiling_dust_fx.one_shot = false
	_ceiling_dust_fx.emitting = false
	_ceiling_dust_fx.visibility_rect = Rect2(-256.0, -256.0, 512.0, 512.0)

	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(float(GRID_W * CELL_PX) * 0.48, 2.0, 0.0)
	mat.direction = Vector3(0.0, 1.0, 0.0)
	mat.spread = 22.0
	mat.initial_velocity_min = 16.0
	mat.initial_velocity_max = 42.0
	mat.gravity = Vector3(0.0, 85.0, 0.0)
	mat.scale_min = 0.6
	mat.scale_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(0.86, 0.74, 0.54, 0.85))
	grad.set_color(1, Color(0.56, 0.42, 0.30, 0.0))
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	mat.color_ramp = gtex
	_ceiling_dust_fx.process_material = mat
	_particles_host.add_child(_ceiling_dust_fx)


func _rebuild_loot_sprites() -> void:
	if not is_instance_valid(_loot_layer):
		return
	for ch in _loot_layer.get_children():
		ch.queue_free()
	_loot_sprite_nodes.clear()

	for t in hidden_treasures:
		var tr: Rect2i = t["rect"] as Rect2i
		var rot_steps: int = int(t.get("rotation_steps", 0))
		var tex := _get_rotated_item_texture(str(t["item_id"]), rot_steps)
		var rect_node := TextureRect.new()
		rect_node.texture = tex
		rect_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect_node.stretch_mode = TextureRect.STRETCH_SCALE
		rect_node.position = Vector2(float(tr.position.x * CELL_PX), float(tr.position.y * CELL_PX))
		rect_node.size = Vector2(float(tr.size.x * CELL_PX), float(tr.size.y * CELL_PX))
		rect_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var smat := ShaderMaterial.new()
		smat.shader = _shine_shader
		smat.set_shader_parameter("shine_progress", -0.6)
		smat.set_shader_parameter("rim_glow", 0.35 if bool(t.get("excavated", false)) else 0.0)
		rect_node.material = smat
		_loot_layer.add_child(rect_node)
		_loot_sprite_nodes.append(rect_node)


func _rebuild_loot_tray() -> void:
	if not is_instance_valid(_tray_slots_box):
		return
	for ch in _tray_slots_box.get_children():
		ch.queue_free()
	_tray_slot_nodes.clear()

	var body_font := _get_body_font()
	var title_font := _get_title_font()
	for i in range(hidden_treasures.size()):
		var t: Dictionary = hidden_treasures[i]
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(0.0, 14.0)
		_tray_slots_box.add_child(slot)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 3)
		slot.add_child(hb)

		var icon := TextureRect.new()
		icon.texture = _item_textures.get(str(t["item_id"]), null) as Texture2D
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(12.0, 12.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(icon)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_override("font", body_font)
		lbl.add_theme_font_size_override("font_size", 6)
		hb.add_child(lbl)

		var badge := Label.new()
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_override("font", title_font)
		badge.add_theme_font_size_override("font_size", 6)
		hb.add_child(badge)

		_tray_slot_nodes.append({
			"panel": slot,
			"icon": icon,
			"label": lbl,
			"badge": badge,
		})
	_refresh_loot_tray_slots()


func _refresh_loot_tray_slots() -> void:
	for i in range(mini(hidden_treasures.size(), _tray_slot_nodes.size())):
		var t: Dictionary = hidden_treasures[i]
		var nodes: Dictionary = _tray_slot_nodes[i]
		var slot: PanelContainer = nodes["panel"] as PanelContainer
		var icon: TextureRect = nodes["icon"] as TextureRect
		var lbl: Label = nodes["label"] as Label
		var badge: Label = nodes["badge"] as Label
		var done := bool(t.get("excavated", false))
		if done:
			slot.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 3.0, 1.0, 3.0, 1.0))
			icon.texture = _item_textures.get(str(t["item_id"]), null) as Texture2D
			icon.modulate = Color.WHITE
			lbl.text = str(t.get("short_name", t["name"]))
			lbl.add_theme_color_override("font_color", Color("#FFF3D4"))
			badge.text = "OK"
			badge.add_theme_color_override("font_color", Color("#8CF0B8"))
		else:
			slot.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 1.0, 3.0, 1.0))
			icon.texture = _mystery_slot_tex
			icon.modulate = Color(0.82, 0.74, 0.56, 0.85)
			lbl.text = "Buried Signal"
			lbl.add_theme_color_override("font_color", Color("#7C7A84"))
			badge.text = "?"
			badge.add_theme_color_override("font_color", Color("#8B754C"))


func _build_haul_modal() -> void:
	var title_font := _get_title_font()
	var body_font := _get_body_font()

	_haul_modal = Control.new()
	_haul_modal.name = "ExcavationHaulModal"
	_haul_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_haul_modal.visible = false
	_console_root.add_child(_haul_modal)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.02, 0.04, 0.76)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_haul_modal.add_child(shade)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_haul_modal.add_child(cc)

	var card := PanelContainer.new()
	card.name = "HaulCard"
	card.custom_minimum_size = Vector2(246.0, 0.0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(10, 8, true))
	cc.add_child(card)
	_haul_card = card

	var vb := VBoxContainer.new()
	vb.name = "HaulVBox"
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.name = "HaulTitle"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", title_font)
	hdr.add_theme_font_size_override("font_size", 8)
	hdr.add_theme_color_override("font_color", Color("#FFD278"))
	vb.add_child(hdr)

	var sub := Label.new()
	sub.name = "HaulSubtitle"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", body_font)
	sub.add_theme_font_size_override("font_size", 7)
	sub.add_theme_color_override("font_color", Color("#C8BFA8"))
	vb.add_child(sub)

	var list_panel := PanelContainer.new()
	list_panel.name = "HaulLootPanel"
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	list_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(6, 4, MesozoicUIStyle.COL_BRONZE_BORDER))
	vb.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.name = "HaulLootScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scroll.custom_minimum_size = Vector2(0.0, HAUL_LIST_MIN_H)
	list_panel.add_child(scroll)
	_haul_loot_scroll = scroll

	var items_vb := VBoxContainer.new()
	items_vb.name = "HaulItemsList"
	items_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_vb.add_theme_constant_override("separation", 4)
	scroll.add_child(items_vb)

	var museum_strip := PanelContainer.new()
	museum_strip.name = "NaturalHistoryHallLinkStrip"
	museum_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	museum_strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	museum_strip.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 3.0, 6.0, 3.0))
	vb.add_child(museum_strip)

	var museum_lbl := Label.new()
	museum_lbl.name = "NaturalHistoryHallLinkLabel"
	museum_lbl.text = "◆ KINDLE NATURAL HISTORY HALL — READY TO DONATE SPECIMENS"
	museum_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	museum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	museum_lbl.add_theme_font_override("font", body_font)
	museum_lbl.add_theme_font_size_override("font_size", 6)
	museum_lbl.add_theme_color_override("font_color", Color("#F4D484"))
	museum_strip.add_child(museum_lbl)

	var btn_bar := HBoxContainer.new()
	btn_bar.add_theme_constant_override("separation", 5)
	vb.add_child(btn_bar)

	var museum_btn := Button.new()
	museum_btn.name = "HaulMuseumBtn"
	museum_btn.text = "NATURAL HISTORY HALL [M]"
	museum_btn.custom_minimum_size = Vector2(0.0, 18.0)
	museum_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	museum_btn.add_theme_font_override("font", title_font)
	museum_btn.add_theme_font_size_override("font_size", 6)
	_apply_btn_style(museum_btn, true, false, 5, 3)
	museum_btn.pressed.connect(_on_visit_museum_pressed)
	btn_bar.add_child(museum_btn)

	var done_btn := Button.new()
	done_btn.name = "HaulReturnBtn"
	done_btn.text = "RETURN [ESC]"
	done_btn.custom_minimum_size = Vector2(78.0, 18.0)
	done_btn.add_theme_font_override("font", title_font)
	done_btn.add_theme_font_size_override("font_size", 6)
	_apply_btn_style(done_btn, false, true, 5, 3)
	done_btn.pressed.connect(close_minigame)
	btn_bar.add_child(done_btn)


static func is_kindle_museum_unlocked() -> bool:
	if GameState == null:
		return false
	if GameState.is_zone_visited("kindle_museum"):
		return true
	return bool(GameState.get_flag("map_discovered_kindle_museum", false))


func _on_visit_museum_pressed() -> void:
	if not is_kindle_museum_unlocked():
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("Visit Kindle Museum in Central Station first.")
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	if GameState != null:
		GameState.set_flag("kindle_museum_pending_donation", not excavated_loot.is_empty(), false)
	museum_visit_requested.emit(excavated_loot.duplicate())
	var museum_scene := "res://scenes/pois/KindleMuseum.tscn"
	var tree := get_tree()
	if GameState != null and tree != null and tree.current_scene != null:
		var cur_sc := str(tree.current_scene.scene_file_path)
		if not cur_sc.is_empty() and cur_sc != museum_scene and ResourceLoader.exists(cur_sc):
			var ret_pos := Vector2.ZERO
			var players := tree.get_nodes_in_group("player")
			if not players.is_empty() and players[0] is Node2D:
				ret_pos = (players[0] as Node2D).global_position
			GameState.set_last_building_exit(cur_sc, ret_pos, Vector2.DOWN, "kindle_museum", false)
	close_minigame()
	if tree != null and ResourceLoader.exists(museum_scene) and DisplayServer.get_name() != "headless":
		if GameState != null and GameState.has_method("transition_to_scene"):
			GameState.call("transition_to_scene", museum_scene)


func _show_haul_summary_modal() -> void:
	if not is_instance_valid(_haul_modal):
		return
	var vb := _haul_modal.find_child("HaulVBox", true, false) as VBoxContainer
	var hdr := vb.get_node("HaulTitle") as Label
	var sub := vb.get_node("HaulSubtitle") as Label
	var items_vb := _haul_modal.find_child("HaulItemsList", true, false) as VBoxContainer

	if outcome == "all_excavated":
		hdr.text = "EXCAVATION HAUL — COMPLETE!"
		hdr.add_theme_color_override("font_color", Color("#8CF0B8"))
		sub.text = "All %d treasures extracted cleanly & stored in Bag." % excavated_loot.size()
	else:
		hdr.text = "WALL COLLAPSED — EXCAVATION HAUL"
		hdr.add_theme_color_override("font_color", Color("#FF9A5C"))
		sub.text = "Secured %d of %d item(s) before cave-in." % [excavated_loot.size(), hidden_treasures.size()]

	for ch in items_vb.get_children():
		ch.queue_free()

	var title_font := _get_title_font()
	var body_font := _get_body_font()
	var shown_rows := 0
	var local := specimen_for(wall_site_id)
	if not local.is_empty():
		if local.item_id in excavated_loot:
			sub.text = "%s secured! Visit the Revival Matrix in Basalt Haven." % local.name
		else:
			sub.text = "%s still buried. Return to this vein to try again." % local.name

	if excavated_loot.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No specimens fully unearthed this dig."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_lbl.custom_minimum_size = Vector2(0.0, 20.0)
		empty_lbl.add_theme_font_override("font", body_font)
		empty_lbl.add_theme_font_size_override("font_size", 7)
		empty_lbl.add_theme_color_override("font_color", Color("#989088"))
		items_vb.add_child(empty_lbl)
		shown_rows = 1
	else:
		for t in hidden_treasures:
			if not bool(t.get("excavated", false)):
				continue
			shown_rows += 1
			var row_plate := PanelContainer.new()
			row_plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_plate.custom_minimum_size = Vector2(0.0, 20.0)
			row_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row_plate.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 5.0, 2.0, 5.0, 2.0))
			items_vb.add_child(row_plate)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			row_plate.add_child(row)

			var ico := TextureRect.new()
			ico.texture = _item_textures.get(str(t["item_id"]), null) as Texture2D
			ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ico.custom_minimum_size = Vector2(16.0, 16.0)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(ico)

			var nl := Label.new()
			nl.text = str(t["name"])
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			nl.add_theme_font_override("font", body_font)
			nl.add_theme_font_size_override("font_size", 8)
			nl.add_theme_color_override("font_color", Color("#F2EAD3"))
			row.add_child(nl)

			var qty := Label.new()
			qty.text = "+1 BAG"
			qty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			qty.add_theme_font_override("font", title_font)
			qty.add_theme_font_size_override("font_size", 7)
			qty.add_theme_color_override("font_color", Color("#8CF0B8"))
			row.add_child(qty)

	# Dynamic compact loot-list height: min 42px (126px at 3x), max 86px (258px at 3x)
	var content_h := float(maxi(1, shown_rows)) * 20.0 + float(maxi(0, shown_rows - 1)) * 4.0 + 4.0
	var target_scroll_h := clampf(content_h, HAUL_LIST_MIN_H, HAUL_LIST_MAX_H)
	if is_instance_valid(_haul_loot_scroll):
		_haul_loot_scroll.custom_minimum_size = Vector2(0.0, target_scroll_h)
		_haul_loot_scroll.scroll_vertical = 0
	if shown_rows <= 2:
		items_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		items_vb.custom_minimum_size = Vector2(0.0, target_scroll_h)
	else:
		items_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
		items_vb.custom_minimum_size = Vector2(0.0, 0.0)

	var museum_unlocked := is_kindle_museum_unlocked()
	var museum_btn := _haul_modal.find_child("HaulMuseumBtn", true, false) as Button
	var done_btn := _haul_modal.find_child("HaulReturnBtn", true, false) as Button
	if is_instance_valid(museum_btn):
		museum_btn.visible = museum_unlocked
		museum_btn.disabled = not museum_unlocked
	if is_instance_valid(done_btn):
		if museum_unlocked:
			done_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
			done_btn.custom_minimum_size = Vector2(78.0, 18.0)
			_apply_btn_style(done_btn, false, true, 5, 3)
		else:
			done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			done_btn.custom_minimum_size = Vector2(0.0, 18.0)
			_apply_btn_style(done_btn, true, false, 5, 3)

	var museum_lbl := _haul_modal.find_child("NaturalHistoryHallLinkLabel", true, false) as Label
	if is_instance_valid(museum_lbl):
		if not museum_unlocked:
			museum_lbl.text = "◆ DISCOVER KINDLE MUSEUM IN CENTRAL STATION TO TRAVEL"
			museum_lbl.add_theme_color_override("font_color", Color("#C4BCA8"))
		elif excavated_loot.is_empty():
			museum_lbl.text = "◆ KINDLE NATURAL HISTORY HALL — DIG FOSSILS TO EXPAND EXHIBITS"
			museum_lbl.add_theme_color_override("font_color", Color("#F4D484"))
		else:
			museum_lbl.text = "◆ KINDLE NATURAL HISTORY HALL — %d SPECIMEN(S) READY FOR CURATION!" % excavated_loot.size()
			museum_lbl.add_theme_color_override("font_color", Color("#F4D484"))

	_haul_modal.visible = true
	if is_instance_valid(_haul_card):
		_haul_card.reset_size()


func _refresh_ui() -> void:
	if is_instance_valid(_site_title_lbl):
		_site_title_lbl.text = "PALEO-EXCAVATION — %s" % wall_site_id.replace("_", " ").to_upper()
	if is_instance_valid(_unearthed_hdr_lbl):
		_unearthed_hdr_lbl.text = "UNEARTHED: %d / %d" % [excavated_loot.size(), hidden_treasures.size()]
	if is_instance_valid(_tray_count_lbl):
		_tray_count_lbl.text = "%d/%d" % [excavated_loot.size(), hidden_treasures.size()]
	if is_instance_valid(_chisel_btn):
		var c_act := active_tool == Tool.CHISEL
		_apply_btn_style(_chisel_btn, c_act, false, 2, 2)
		if is_instance_valid(_chisel_bevel):
			_chisel_bevel.active = c_act
			_chisel_bevel.queue_redraw()
		if is_instance_valid(_chisel_title_lbl):
			_chisel_title_lbl.add_theme_color_override("font_color", Color("#FFF8DC") if c_act else Color("#C4BCA8"))
		if is_instance_valid(_chisel_sub_lbl):
			_chisel_sub_lbl.add_theme_color_override("font_color", Color("#98E8F8") if c_act else Color("#847F78"))
	if is_instance_valid(_sledge_btn):
		var s_act := active_tool == Tool.SLEDGEHAMMER
		_apply_btn_style(_sledge_btn, s_act, false, 2, 2)
		if is_instance_valid(_sledge_bevel):
			_sledge_bevel.active = s_act
			_sledge_bevel.queue_redraw()
		if is_instance_valid(_sledge_title_lbl):
			_sledge_title_lbl.add_theme_color_override("font_color", Color("#FFF3DC") if s_act else Color("#C4BCA8"))
		if is_instance_valid(_sledge_sub_lbl):
			_sledge_sub_lbl.add_theme_color_override("font_color", Color("#F8C47C") if s_act else Color("#847F78"))

	_refresh_loot_tray_slots()

	if is_instance_valid(_strata_integrity_lbl):
		var all_cleared: bool = not hidden_treasures.is_empty() and excavated_loot.size() >= hidden_treasures.size()
		if all_cleared:
			_strata_integrity_lbl.text = "SIGNAL: CLEAR"
			_strata_integrity_lbl.add_theme_color_override("font_color", Color("#8CF0B8"))
		else:
			_strata_integrity_lbl.text = "SIGNAL: DETECTED"
			_strata_integrity_lbl.add_theme_color_override("font_color", Color("#52EEFF"))
	if is_instance_valid(_strata_scan_canvas):
		_strata_scan_canvas.queue_redraw()
	if is_instance_valid(_slab_canvas):
		_slab_canvas.queue_redraw()
	if is_instance_valid(_fissure_canvas):
		_fissure_canvas.queue_redraw()
	if is_instance_valid(_strata_canvas):
		_strata_canvas.queue_redraw()
	if is_instance_valid(_fx_canvas):
		_fx_canvas.queue_redraw()


# ==============================================================================
# CUSTOM RENDER LAYERS (FISSURE HEADER, SLAB, LAYERED STRATA + SHADOWS, FX)
# ==============================================================================

class _FissureHeaderCanvas extends Control:
	var owner_game: FossilExcavation = null
	var pulse_time: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_game == null:
			return
		var w := size.x
		var h := size.y
		var damage_ratio := clampf(float(FossilExcavation.MAX_DURABILITY - owner_game.wall_durability) / float(FossilExcavation.MAX_DURABILITY), 0.0, 1.0)
		var danger := owner_game.wall_durability < FossilExcavation.DANGER_DURABILITY_THRESHOLD
		var glow_pulse := 0.55 + 0.45 * sin(pulse_time * 9.0) if danger else 0.55

		# Sculpted beveled carved stone-slab lintel (layered prehistoric masonry, zero flat brown fill!)
		draw_rect(Rect2(0.0, 0.0, w, h), Color("#2B2629"))
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h * 0.45), Color("#383236"))
		draw_rect(Rect2(0.0, 0.0, w, 2.0), Color("#584F4B"))
		draw_rect(Rect2(0.0, 2.0, w, 1.0), Color("#463E3B"))
		draw_rect(Rect2(0.0, h - 2.0, w, 2.0), Color("#151216"))
		draw_rect(Rect2(0.0, h - 3.0, w, 1.0), Color("#201B1F"))

		# Recessed horizontal stone-slab fracture trough in lower two-thirds
		var trough := Rect2(7.0, 8.0, w - 14.0, h - 11.0)
		draw_rect(trough, Color("#18151A"))
		draw_rect(Rect2(trough.position.x, trough.position.y, trough.size.x, 1.0), Color("#0C0A0E"))
		draw_rect(Rect2(trough.position.x, trough.end.y - 1.0, trough.size.x, 1.0), Color("#463E3B"))

		# Intact carved sandstone-slate slab segments inside the stability trough (crumbling left -> right)
		var seg_count := 10
		var seg_w := (trough.size.x - 2.0) / float(seg_count)
		var cracked_x := trough.position.x + 1.0 + (trough.size.x - 2.0) * damage_ratio
		for si in range(seg_count):
			var sx := trough.position.x + 1.0 + float(si) * seg_w
			var intact_frac := clampf((sx + seg_w - cracked_x) / seg_w, 0.0, 1.0)
			var sr := Rect2(sx + 0.5, trough.position.y + 1.5, seg_w - 1.0, trough.size.y - 3.0)
			if intact_frac > 0.05:
				# Intact carved stone segment with top bevel & subtle mineral speckle
				var stone_c := Color("#6E655E") if (si % 2 == 0) else Color("#625A54")
				draw_rect(sr, stone_c)
				draw_rect(Rect2(sr.position.x, sr.position.y, sr.size.x, 1.5), Color("#92887D"))
				draw_rect(Rect2(sr.position.x, sr.end.y - 1.5, sr.size.x, 1.5), Color("#3A3432"))
			else:
				# Fractured darkened rubble cavity behind the glowing fissure
				draw_rect(sr, Color("#1D1315"))
				draw_rect(Rect2(sr.position.x, sr.position.y, sr.size.x, 1.0), Color("#0F090B"))

		# Aged-bronze corner rivets on the carved slab frame
		for rx in [3.0, w - 5.0]:
			draw_rect(Rect2(rx, 2.0, 2.0, 2.0), Color("#F4A236"))
			draw_rect(Rect2(rx, h - 4.0, 2.0, 2.0), Color("#8C6239"))

		# Engraved crisp top-left STABILITY METER header + right integrity percentage (integer pixel size)
		var fnt := FossilExcavation._get_title_font()
		draw_string(fnt, Vector2(8.0, 6.8), "STABILITY METER", HORIZONTAL_ALIGNMENT_LEFT, 120.0, 6, Color("#E6D4B4"))
		var pct := int(roundf(clampf(float(owner_game.wall_durability) / float(FossilExcavation.MAX_DURABILITY), 0.0, 1.0) * 100.0))
		if danger and not owner_game.is_finished:
			var warn_a := 0.62 + 0.38 * glow_pulse
			draw_string(fnt, Vector2(w - 76.0, 6.8), "UNSTABLE! %d%%" % pct, HORIZONTAL_ALIGNMENT_RIGHT, 68.0, 6, Color(1.0, 0.36, 0.22, warn_a))
		else:
			var pct_col := Color("#8CF0B8") if pct >= 55 else Color("#F4A236")
			draw_string(fnt, Vector2(w - 48.0, 6.8), "%d%%" % pct, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 6, pct_col)

		# Progressive left -> right glowing red-amber magma fissure cracking across the stone meter
		if damage_ratio > 0.005:
			var start_x := trough.position.x + 2.0
			var span_x := (trough.size.x - 4.0) * damage_ratio
			var seg_len := 6.0
			var segs := maxi(2, int(ceilf(span_x / seg_len)))
			var rng := RandomNumberGenerator.new()
			rng.seed = owner_game._fissure_seed + 77

			var pts := PackedVector2Array()
			var mid_y := trough.position.y + trough.size.y * 0.50
			for i in range(segs + 1):
				var frac := float(i) / float(segs)
				var px := start_x + span_x * frac
				var jitter := rng.randf_range(-3.2, 3.2) if i > 0 else 0.0
				var py := clampf(mid_y + jitter, trough.position.y + 2.0, trough.end.y - 2.0)
				pts.append(Vector2(px, py))

			# Warm crimson-amber subsurface glow radiating from the fractured stone
			var glow_a := (0.42 + 0.36 * glow_pulse) if danger else 0.32
			draw_polyline(pts, Color(1.0, 0.26, 0.12, glow_a), 5.0)
			draw_polyline(pts, Color(1.0, 0.54, 0.18, 0.92), 2.8)
			draw_polyline(pts, Color("#1A0A0C"), 1.4)

			# Jagged branching diagonal fracture splinters + chipped rubble notches
			for i in range(1, pts.size()):
				var bp := pts[i]
				if i % 2 == 0:
					var dir_y := -1.0 if (i % 4 == 0) else 1.0
					var branch_end := Vector2(
						clampf(bp.x + rng.randf_range(1.5, 5.5), trough.position.x + 1.0, trough.end.x - 1.0),
						clampf(bp.y + dir_y * rng.randf_range(3.0, 5.5), trough.position.y + 1.0, trough.end.y - 1.0)
					)
					draw_line(bp, branch_end, Color(0.98, 0.44, 0.18, 0.85), 1.4)
					draw_line(bp, branch_end, Color("#1C0B0D"), 0.8)

			# Blazing leading crack-tip ember
			var tip := pts[pts.size() - 1]
			draw_circle(tip, 3.0 if danger else 2.2, Color(1.0, 0.36, 0.14, 0.55))
			draw_circle(tip, 1.6 if danger else 1.2, Color("#FFE28A"))


class _SlabCanvas extends Control:
	var owner_game: FossilExcavation = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if owner_game == null or owner_game._strata_textures.is_empty():
			return
		var slab_tex := owner_game._strata_textures[FossilExcavation.LAYER_SLAB]
		var cs := float(FossilExcavation.CELL_PX)
		var is_sheet := slab_tex.get_width() >= 64 and slab_tex.get_height() >= 64
		for gy in range(FossilExcavation.GRID_H):
			for gx in range(FossilExcavation.GRID_W):
				var dr := Rect2(float(gx) * cs, float(gy) * cs, cs, cs)
				if is_sheet:
					var sr := Rect2(float(gx % 4) * cs, float(gy % 4) * cs, cs, cs)
					draw_texture_rect_region(slab_tex, dr, sr)
				else:
					draw_texture_rect(slab_tex, dr, false)

		# Carve dark recessed bedrock cavities directly under uncovered loot footprints so fossils POP!
		if owner_game.grid_layers.is_empty():
			return
		var grid := owner_game.grid_layers
		for t in owner_game.hidden_treasures:
			var cells: Array = t.get("cells", []) as Array
			var is_done := bool(t.get("excavated", false))
			for c_v in cells:
				var cell: Vector2i = c_v as Vector2i
				if cell.y < 0 or cell.y >= FossilExcavation.GRID_H or cell.x < 0 or cell.x >= FossilExcavation.GRID_W:
					continue
				if int((grid[cell.y] as Array)[cell.x]) == FossilExcavation.LAYER_SLAB:
					var cr := Rect2(float(cell.x) * cs, float(cell.y) * cs, cs, cs)
					# Deep carved obsidian-bedrock pocket with subtle inner bevel
					draw_rect(cr.grow(-0.5), Color(0.055, 0.050, 0.075, 0.78))
					draw_rect(Rect2(cr.position.x + 1.0, cr.position.y + 1.0, cs - 2.0, 1.5), Color(0.02, 0.02, 0.03, 0.85))
					draw_rect(Rect2(cr.position.x + 1.0, cr.position.y + 1.0, 1.5, cs - 2.0), Color(0.02, 0.02, 0.03, 0.85))
					if is_done:
						draw_rect(cr.grow(-1.0), Color(0.957, 0.635, 0.212, 0.16))


class _StrataCanvas extends Control:
	var owner_game: FossilExcavation = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if owner_game == null or owner_game.grid_layers.is_empty() or owner_game._strata_textures.size() < 5:
			return
		var cs := float(FossilExcavation.CELL_PX)
		var grid := owner_game.grid_layers

		# Layer-specific sunlit cliff-top bevel & overhang rim colors (zero grid boxes between matching strata!)
		var bevel_hi := [
			Color.TRANSPARENT,
			Color("#F8DFAA"), # 1: Silt warm sandstone highlight
			Color("#DA9658"), # 2: Shale terracotta rim highlight
			Color("#848CA4"), # 3: Basalt cool slate highlight
			Color("#B8CCF0"), # 4: Obsidian gleaming iron-crystal rim
		]
		var bevel_lo := [
			Color.TRANSPARENT,
			Color("#7D5830"), # 1: Silt cliff shadow edge
			Color("#4E2612"), # 2: Shale overhang shadow
			Color("#1E202B"), # 3: Basalt cliff edge
			Color("#0A0D16"), # 4: Obsidian forged shadow
		]

		# Pass 1: Seamless world-aligned organic strata fill + neighbor-aware beveled cliff rims ONLY on layer transitions
		for gy in range(FossilExcavation.GRID_H):
			for gx in range(FossilExcavation.GRID_W):
				var lv: int = int((grid[gy] as Array)[gx])
				if lv <= FossilExcavation.LAYER_SLAB:
					continue
				var tex: Texture2D = owner_game._strata_textures[clampi(lv, 1, 4)]
				var r := Rect2(float(gx) * cs, float(gy) * cs, cs, cs)
				# Seamless 4x4 world-aligned quadrant sampling eliminates ALL inner box seams between same-layer cells!
				if tex.get_width() >= 64 and tex.get_height() >= 64:
					var src_r := Rect2(float(gx % 4) * cs, float(gy % 4) * cs, cs, cs)
					draw_texture_rect_region(tex, r, src_r, Color.WHITE)
				else:
					draw_texture_rect(tex, r, false, Color.WHITE)

				# Neighbor heights for smooth organic cliff-edge beveling (ONLY where layer steps down!)
				var top_lv: int = int((grid[gy - 1] as Array)[gx]) if gy > 0 else lv
				var left_lv: int = int((grid[gy] as Array)[gx - 1]) if gx > 0 else lv
				var right_lv: int = int((grid[gy] as Array)[gx + 1]) if gx < FossilExcavation.GRID_W - 1 else lv
				var bot_lv: int = int((grid[gy + 1] as Array)[gx]) if gy < FossilExcavation.GRID_H - 1 else lv

				var hi_c: Color = bevel_hi[clampi(lv, 1, 4)] as Color
				var lo_c: Color = bevel_lo[clampi(lv, 1, 4)] as Color

				if top_lv < lv:
					draw_rect(Rect2(r.position.x, r.position.y, cs, 1.5), Color(hi_c.r, hi_c.g, hi_c.b, 0.72))
					draw_rect(Rect2(r.position.x, r.position.y + 1.5, cs, 1.0), Color(hi_c.r, hi_c.g, hi_c.b, 0.28))
				if left_lv < lv:
					draw_rect(Rect2(r.position.x, r.position.y, 1.5, cs), Color(hi_c.r, hi_c.g, hi_c.b, 0.62))
					draw_rect(Rect2(r.position.x + 1.5, r.position.y, 1.0, cs), Color(hi_c.r, hi_c.g, hi_c.b, 0.22))
				if right_lv < lv:
					draw_rect(Rect2(r.end.x - 1.8, r.position.y, 1.8, cs), Color(lo_c.r, lo_c.g, lo_c.b, 0.88))
					draw_rect(Rect2(r.end.x - 2.8, r.position.y, 1.0, cs), Color(lo_c.r, lo_c.g, lo_c.b, 0.35))
				if bot_lv < lv:
					draw_rect(Rect2(r.position.x, r.end.y - 2.0, cs, 2.0), Color(lo_c.r, lo_c.g, lo_c.b, 0.90))
					draw_rect(Rect2(r.position.x, r.end.y - 3.0, cs, 1.0), Color(lo_c.r, lo_c.g, lo_c.b, 0.38))

				# Crisp bright sunlit ridge dot where top & left cliff edges meet
				if top_lv < lv and left_lv < lv:
					draw_rect(Rect2(r.position.x, r.position.y, 2.0, 2.0), Color(1.0, 0.98, 0.90, 0.55))

		# Pass 2: Soft multi-step drop shadows cast from elevated strata onto lower adjacent neighbors
		for gy in range(FossilExcavation.GRID_H):
			for gx in range(FossilExcavation.GRID_W):
				var lv: int = int((grid[gy] as Array)[gx])
				var x0 := float(gx) * cs
				var y0 := float(gy) * cs
				var top_lv: int = int((grid[gy - 1] as Array)[gx]) if gy > 0 else 0
				var left_lv: int = int((grid[gy] as Array)[gx - 1]) if gx > 0 else 0
				var tl_lv: int = int((grid[gy - 1] as Array)[gx - 1]) if (gx > 0 and gy > 0) else 0

				if top_lv > lv:
					var diff := float(top_lv - lv)
					var sh_h := clampf(2.2 + diff * 1.1, 2.2, 5.2)
					draw_rect(Rect2(x0, y0, cs, sh_h * 0.52), Color(0.03, 0.02, 0.05, clampf(0.32 + diff * 0.11, 0.32, 0.62)))
					draw_rect(Rect2(x0, y0 + sh_h * 0.52, cs, sh_h * 0.48), Color(0.03, 0.02, 0.05, clampf(0.14 + diff * 0.05, 0.14, 0.30)))
				if left_lv > lv:
					var diff := float(left_lv - lv)
					var sh_w := clampf(2.0 + diff * 1.0, 2.0, 4.8)
					draw_rect(Rect2(x0, y0, sh_w * 0.52, cs), Color(0.03, 0.02, 0.05, clampf(0.28 + diff * 0.10, 0.28, 0.56)))
					draw_rect(Rect2(x0 + sh_w * 0.52, y0, sh_w * 0.48, cs), Color(0.03, 0.02, 0.05, clampf(0.12 + diff * 0.04, 0.12, 0.26)))
				elif tl_lv > lv and top_lv <= lv and left_lv <= lv:
					draw_rect(Rect2(x0, y0, 3.0, 3.0), Color(0.03, 0.02, 0.05, 0.28))


class _ImpactPatternIcon extends Control:
	## Crisp pixel-art mini 3x3 impact pattern preview: 5-tile cyan cross (Chisel) vs 3x3 amber square (Sledge).
	var is_square: bool = false
	var accent_color: Color = Color("#4BE8FF")

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var cell := 4.0
		var gap := 1.0
		var ox := floorf((size.x - (3.0 * cell + 2.0 * gap)) * 0.5)
		var oy := floorf((size.y - (3.0 * cell + 2.0 * gap)) * 0.5)
		for gy in range(3):
			for gx in range(3):
				var r := Rect2(ox + float(gx) * (cell + gap), oy + float(gy) * (cell + gap), cell, cell)
				var is_center := (gx == 1 and gy == 1)
				var is_orth := (gx == 1 or gy == 1)
				if is_center:
					draw_rect(r, Color(1.0, 0.98, 0.88, 0.96))
					draw_rect(r, accent_color, false, 1.0)
				elif is_orth:
					draw_rect(r, Color(accent_color.r, accent_color.g, accent_color.b, 0.85))
				elif is_square:
					draw_rect(r, Color(accent_color.r, accent_color.g, accent_color.b, 0.48))
				else:
					draw_rect(r, Color(0.12, 0.13, 0.17, 0.72))
					draw_rect(r, Color(0.28, 0.30, 0.36, 0.45), false, 0.8)


class _StrataScanRadarCanvas extends Control:
	## Compact Paleo-Tech STRATA SCAN widget below LOOT TRAY:
	## Shows live rock-hardness strata composition (Silt / Shale / Basalt / Obsidian)
	## and a live integrity / sonar pulse waveform so the sidebar has zero empty void!
	var owner_game: FossilExcavation = null
	var scan_t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		if owner_game == null or size.x < 16.0 or size.y < 14.0:
			return
		var w := size.x
		var h := size.y
		var fnt := FossilExcavation._get_body_font()

		# Count remaining rock strata across the 13x10 wall
		var counts := [0, 0, 0, 0, 0]
		var total_rock := 0
		for row in owner_game.grid_layers:
			for v in (row as Array):
				var lv := clampi(int(v), 0, 4)
				counts[lv] += 1
				if lv > 0:
					total_rock += 1

		# 1. Segmented Rock-Hardness Composition Bar
		var bar_y := 1.0
		var bar_h := 6.0
		draw_rect(Rect2(0.0, bar_y, w, bar_h), Color("#111216"))
		var cols := [
			Color("#2A2832"),
			Color("#D8B074"), # Silt
			Color("#B46C38"), # Shale
			Color("#585E70"), # Basalt
			Color("#7B8FB0"), # Obsidian
		]
		var denom := float(maxi(1, total_rock))
		var cur_x := 1.0
		var usable_w := w - 2.0
		for lv in range(1, 5):
			var frac := float(counts[lv]) / denom
			var sw := usable_w * frac
			if sw > 0.4:
				draw_rect(Rect2(cur_x, bar_y + 1.0, sw, bar_h - 2.0), cols[lv])
				draw_rect(Rect2(cur_x, bar_y + 1.0, sw, 1.0), (cols[lv] as Color).lightened(0.24))
				cur_x += sw
		draw_rect(Rect2(0.0, bar_y, w, bar_h), Color("#5A4027"), false, 1.0)

		# 2. Compact 4-Stratum Hardness Key Row (SILT / SHALE / BSLT / OBS) at crisp integer font size
		var leg_y := bar_y + bar_h + 2.0
		var labels := ["SILT", "SHALE", "BSLT", "OBS"]
		var col_w := w / 4.0
		for i in range(4):
			var lx := float(i) * col_w
			var c: Color = cols[i + 1] as Color
			draw_rect(Rect2(lx, leg_y + 1.5, 3.0, 3.0), c)
			draw_string(fnt, Vector2(lx + 4.5, leg_y + 5.8), labels[i], HORIZONTAL_ALIGNMENT_LEFT, col_w - 4.5, 6, Color("#D2C7B0"))

		# 3. Live Paleo-Sonar & Stability Telemetry Strip filling lower half cleanly
		var scope_y := leg_y + 8.5
		var scope_h := maxf(8.0, h - scope_y - 1.0)
		var scope_r := Rect2(0.0, scope_y, w, scope_h)
		draw_rect(scope_r, Color("#0E1218"))
		draw_rect(scope_r, Color("#4D3B26"), false, 1.0)

		# Faint telemetry grid
		var mid_y := scope_y + scope_h * 0.5
		draw_line(Vector2(1.0, mid_y), Vector2(w - 1.0, mid_y), Color(0.24, 0.44, 0.50, 0.25), 0.8)
		for gx in range(16, int(w), 18):
			draw_line(Vector2(float(gx), scope_y + 1.0), Vector2(float(gx), scope_r.end.y - 1.0), Color(0.24, 0.44, 0.50, 0.16), 0.8)

		# Live integrity & sonar resonance wave
		var integ := clampf(float(owner_game.wall_durability) / float(FossilExcavation.MAX_DURABILITY), 0.0, 1.0)
		var wave_col := Color("#52EEFF") if integ >= 0.55 else (Color("#F4A236") if integ >= 0.25 else Color("#FF563E"))
		var pts := PackedVector2Array()
		var amp := (scope_h * 0.30) * (1.25 - integ * 0.45)
		var steps := 24
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var px := 2.0 + u * (w - 4.0)
			var env := sin(u * PI)
			var py := mid_y + sin(u * TAU * 2.5 - scan_t * 4.5) * amp * env
			pts.append(Vector2(px, clampf(py, scope_y + 2.0, scope_r.end.y - 2.0)))
		draw_polyline(pts, Color(wave_col.r, wave_col.g, wave_col.b, 0.26), 2.5)
		draw_polyline(pts, wave_col, 1.1)

		# Sweeping vertical sonar cursor blip
		var sx := 2.0 + fmod(scan_t * 0.45, 1.0) * (w - 4.0)
		draw_line(Vector2(sx, scope_y + 1.0), Vector2(sx, scope_r.end.y - 1.0), Color(0.95, 0.82, 0.38, 0.50), 1.0)


class _ToolBevelGlowOverlay extends Control:
	## Subtle inner top/left bevel highlight + soft icon aura when a tool is selected!
	var active: bool = false
	var accent_color: Color = Color("#4BE8FF")

	func _draw() -> void:
		if not active or size.x < 8.0 or size.y < 8.0:
			return
		var r := Rect2(Vector2.ZERO, size)
		# Crisp inner top & left bright bevel highlight
		draw_line(Vector2(2.0, 2.5), Vector2(size.x - 2.0, 2.5), Color(accent_color.r, accent_color.g, accent_color.b, 0.55), 1.0)
		draw_line(Vector2(2.5, 2.0), Vector2(2.5, size.y - 2.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.42), 1.0)
		# Inner bottom-right subtle shadow bevel + soft radial icon glow
		draw_line(Vector2(2.0, size.y - 2.5), Vector2(size.x - 2.0, size.y - 2.5), Color(0.02, 0.03, 0.05, 0.48), 1.0)
		draw_circle(Vector2(15.0, size.y * 0.5), 13.0, Color(accent_color.r, accent_color.g, accent_color.b, 0.18))
		draw_rect(r.grow(-2.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.22), false, 1.0)


class _GridFXCanvas extends Control:
	var owner_game: FossilExcavation = null
	var hover_cell: Vector2i = Vector2i(-1, -1)
	var shimmer_t: float = 0.0
	var _strike_rings: Array[Dictionary] = []
	var _swing_t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func trigger_strike_fx(cx: int, cy: int, tool: FossilExcavation.Tool, hit_obsidian: bool) -> void:
		_swing_t = 1.0
		_strike_rings.append({
			"cell": Vector2i(cx, cy),
			"t": 0.24,
			"max_t": 0.24,
			"col": Color(1.0, 0.66, 0.16) if hit_obsidian else (Color(1.0, 0.56, 0.22) if tool == FossilExcavation.Tool.SLEDGEHAMMER else Color(0.38, 0.95, 1.0)),
			"radius_end": 12.0 if tool == FossilExcavation.Tool.CHISEL else 20.0,
		})
		queue_redraw()

	func _process(delta: float) -> void:
		var dirty := false
		if _swing_t > 0.0:
			_swing_t = maxf(0.0, _swing_t - delta * 7.5)
			dirty = true
		if not _strike_rings.is_empty():
			for i in range(_strike_rings.size() - 1, -1, -1):
				_strike_rings[i]["t"] = float(_strike_rings[i]["t"]) - delta
				if float(_strike_rings[i]["t"]) <= 0.0:
					_strike_rings.remove_at(i)
			dirty = true
		if dirty:
			queue_redraw()

	func _draw() -> void:
		if owner_game == null:
			return
		var cs := float(FossilExcavation.CELL_PX)
		var gw_px := float(FossilExcavation.GRID_W) * cs
		var gh_px := float(FossilExcavation.GRID_H) * cs

		# 1. One-time Paleo-Sonar horizontal cyan/gold scanline + 1.2s fading golden sparkle rings
		if owner_game._sonar_active:
			var sweep_dur := 0.82
			if owner_game._sonar_t < sweep_dur:
				var sy := (owner_game._sonar_t / sweep_dur) * gh_px
				draw_rect(Rect2(0.0, sy - 7.0, gw_px, 7.0), Color(0.22, 0.90, 1.0, 0.14))
				draw_line(Vector2(0.0, sy), Vector2(gw_px, sy), Color(0.45, 0.98, 1.0, 0.88), 1.6)
				draw_line(Vector2(0.0, sy + 1.2), Vector2(gw_px, sy + 1.2), Color(1.0, 0.86, 0.36, 0.60), 1.0)
			for ping in owner_game._sonar_pings:
				if not bool(ping["triggered"]):
					continue
				var age := float(ping["age"])
				if age >= 1.2:
					continue
				var p := age / 1.2
				var alpha := sin(p * PI)
				var pc: Vector2i = ping["cell"] as Vector2i
				var ctr := Vector2((float(pc.x) + 0.5) * cs, (float(pc.y) + 0.5) * cs)
				var rad := lerpf(3.0, 10.5, p)
				draw_arc(ctr, rad, 0.0, TAU, 16, Color(1.0, 0.86, 0.30, alpha * 0.92), 1.4)
				# Crisp 4-point golden glint star
				var arm := 4.5 * alpha
				draw_line(ctr - Vector2(arm, 0.0), ctr + Vector2(arm, 0.0), Color(1.0, 0.98, 0.72, alpha), 1.0)
				draw_line(ctr - Vector2(0.0, arm), ctr + Vector2(0.0, arm), Color(1.0, 0.98, 0.72, alpha), 1.0)

		# 1.5 Subtle amber-gold shimmer sparkles on 100% unearthed multi-tile fossils!
		for ti in range(owner_game.hidden_treasures.size()):
			var t_info: Dictionary = owner_game.hidden_treasures[ti]
			if not bool(t_info.get("excavated", false)):
				continue
			var t_cells: Array = t_info.get("cells", []) as Array
			if t_cells.is_empty():
				continue
			for sp_i in range(mini(2, t_cells.size())):
				var scell: Vector2i = t_cells[(sp_i * 2) % t_cells.size()] as Vector2i
				var phase := shimmer_t * 3.4 + float(ti) * 1.9 + float(sp_i) * 2.5
				var twk := maxf(0.0, sin(phase))
				if twk > 0.25:
					var sp_pos := Vector2(
						(float(scell.x) + (0.32 if sp_i == 0 else 0.72)) * cs,
						(float(scell.y) + (0.30 if sp_i == 0 else 0.68)) * cs
					)
					var arm := 2.8 * twk
					draw_line(sp_pos - Vector2(arm, 0.0), sp_pos + Vector2(arm, 0.0), Color(1.0, 0.94, 0.56, twk * 0.90), 1.0)
					draw_line(sp_pos - Vector2(0.0, arm), sp_pos + Vector2(0.0, arm), Color(1.0, 0.94, 0.56, twk * 0.90), 1.0)
					draw_rect(Rect2(sp_pos - Vector2(0.5, 0.5), Vector2(1.0, 1.0)), Color(1.0, 1.0, 0.88, twk))

		# 2. Hover footprint preview + Custom Pixel-Art Tool Cursor Sprite
		if hover_cell.x >= 0 and hover_cell.x < FossilExcavation.GRID_W and hover_cell.y >= 0 and hover_cell.y < FossilExcavation.GRID_H and not owner_game.is_finished:
			var is_chisel := owner_game.active_tool == FossilExcavation.Tool.CHISEL
			var prim := Color("#4BE8FF") if is_chisel else Color("#FF9436")
			var offsets: Array[Array] = [[0, 0, 2], [-1, 0, 1], [1, 0, 1], [0, -1, 1], [0, 1, 1]]
			if not is_chisel:
				offsets.append_array([[-1, -1, 0], [1, -1, 0], [-1, 1, 0], [1, 1, 0]])
			for off in offsets:
				var tx := hover_cell.x + int(off[0])
				var ty := hover_cell.y + int(off[1])
				var tier := int(off[2])
				if tx < 0 or tx >= FossilExcavation.GRID_W or ty < 0 or ty >= FossilExcavation.GRID_H:
					continue
				var tr := Rect2(float(tx) * cs, float(ty) * cs, cs, cs)
				if tier == 2:
					draw_rect(tr, Color(prim.r, prim.g, prim.b, 0.16))
					draw_rect(tr, prim, false, 1.4)
				elif tier == 1:
					draw_rect(tr.grow(-1.0), Color(prim.r, prim.g, prim.b, 0.10))
					draw_rect(tr.grow(-1.0), Color(prim.r, prim.g, prim.b, 0.55), false, 1.0)
				else:
					draw_rect(tr.grow(-2.0), Color(prim.r, prim.g, prim.b, 0.08))
					draw_rect(tr.grow(-2.0), Color(prim.r, prim.g, prim.b, 0.32), false, 1.0)

			var ctex: Texture2D = owner_game._cursor_textures.get(owner_game.active_tool, null) as Texture2D
			if ctex != null:
				var anchor := Vector2((float(hover_cell.x) + 0.5) * cs, (float(hover_cell.y) + 0.5) * cs)
				var swing_ang := -0.45 * sin(_swing_t * PI)
				draw_set_transform(anchor + Vector2(4.0, -3.0), swing_ang, Vector2.ONE)
				draw_texture_rect(ctex, Rect2(-6.0, -6.0, 16.0, 16.0), false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. Impact flash rings
		for rinfo in _strike_rings:
			var rc: Vector2i = rinfo["cell"] as Vector2i
			var vp := Vector2((float(rc.x) + 0.5) * cs, (float(rc.y) + 0.5) * cs)
			var p := 1.0 - (float(rinfo["t"]) / maxf(0.01, float(rinfo["max_t"])))
			var vcol: Color = rinfo["col"] as Color
			vcol.a = 1.0 - p
			draw_arc(vp, lerpf(3.0, float(rinfo["radius_end"]), p), 0.0, TAU, 16, vcol, 1.6)

		# 4. Shaded Multi-Tone Pixel-Art Collapse Rubble Boulders & Subtle Mineral Dust Puffs (ZERO flat polygons!)
		var dust_tex := owner_game._dust_puff_tex
		if dust_tex != null:
			for dp in owner_game._collapse_dust_puffs:
				var p_age := clampf(float(dp["age"]) / maxf(0.01, float(dp["life"])), 0.0, 1.0)
				var a := sin(p_age * PI) * 0.72
				var dsz := float(dp["size"]) * lerpf(0.85, 1.25, p_age)
				var dpos: Vector2 = dp["pos"] as Vector2
				draw_texture_rect(dust_tex, Rect2(dpos - Vector2(dsz * 0.5, dsz * 0.5), Vector2(dsz, dsz)), false, Color(1.0, 1.0, 1.0, a))

		var r_texs := owner_game._rubble_textures
		if not r_texs.is_empty():
			# Settled shaded rubble boulders & soft ground dust along bottom rim after cave-in
			for sr in owner_game._settled_rubble:
				var spos: Vector2 = sr["pos"] as Vector2
				var ssz := float(sr["size"])
				var sv := clampi(int(sr["variant"]), 0, r_texs.size() - 1)
				if dust_tex != null:
					draw_texture_rect(dust_tex, Rect2(spos - Vector2(ssz * 0.72, ssz * 0.42), Vector2(ssz * 1.44, ssz * 0.90)), false, Color(1.0, 1.0, 1.0, 0.36))
				draw_set_transform(spos, float(sr["rot"]), Vector2.ONE)
				draw_texture_rect(r_texs[sv], Rect2(-ssz * 0.5, -ssz * 0.5, ssz, ssz), false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# Active tumbling shaded pixel-art collapse boulder curtain
			for b in owner_game._collapse_boulders:
				if float(b["delay"]) > 0.0:
					continue
				var pos: Vector2 = b["pos"] as Vector2
				var bsz := float(b["size"])
				var bv := clampi(int(b.get("variant", 0)), 0, r_texs.size() - 1)
				draw_set_transform(pos, float(b["rot"]), Vector2.ONE)
				draw_texture_rect(r_texs[bv], Rect2(-bsz * 0.5, -bsz * 0.5, bsz, bsz), false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _GridInputLayer extends Control:
	var owner_game: FossilExcavation = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_exited.connect(func() -> void:
			if owner_game != null:
				owner_game.set_hover_cell(Vector2i(-1, -1))
		)

	func _gui_input(event: InputEvent) -> void:
		if owner_game == null or owner_game.is_finished:
			return
		var cs := float(FossilExcavation.CELL_PX)
		if event is InputEventMouseMotion:
			var mp := (event as InputEventMouseMotion).position
			var gx := int(floor(mp.x / cs))
			var gy := int(floor(mp.y / cs))
			if gx >= 0 and gx < FossilExcavation.GRID_W and gy >= 0 and gy < FossilExcavation.GRID_H:
				owner_game.set_hover_cell(Vector2i(gx, gy))
			else:
				owner_game.set_hover_cell(Vector2i(-1, -1))
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var gx := int(floor(mb.position.x / cs))
				var gy := int(floor(mb.position.y / cs))
				if gx >= 0 and gx < FossilExcavation.GRID_W and gy >= 0 and gy < FossilExcavation.GRID_H:
					owner_game.set_hover_cell(Vector2i(gx, gy))
					owner_game.strike_cell(gx, gy)
