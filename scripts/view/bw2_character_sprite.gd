class_name BW2CharacterSprite
extends Node2D

## Crisp Gen 5 (Black 2 & White 2) 4-directional animated overworld character sprite
## backed by 4x4 walk sheets (row 0=down, 1=left, 2=right, 3=up; cols 0..3 = idle/stepA/idle/stepB).
## Renders a grounded elliptical drop shadow beneath the character's feet and enforces
## CanvasItem.TEXTURE_FILTER_NEAREST with zero programmer-art rectangles.

const SHEET_BY_ROLE: Dictionary = {
	"player_male": "res://assets/characters/bw2/player_male_walk.png",
	"player_female": "res://assets/characters/bw2/player_female_walk.png",
	"player_male_bike": "res://assets/characters/bw2/player_male_bike.png",
	"player_female_bike": "res://assets/characters/bw2/player_female_bike.png",
	"scout_a": "res://assets/characters/bw2/player_male_walk.png",
	"scout_b": "res://assets/characters/bw2/player_female_walk.png",
	"scout_a_bike": "res://assets/characters/bw2/player_male_bike.png",
	"scout_b_bike": "res://assets/characters/bw2/player_female_bike.png",
	"chrono_tech": "res://assets/characters/bw2/player_female_walk.png",
	"chrono_tech_bike": "res://assets/characters/bw2/player_female_bike.png",
	"mom": "res://assets/characters/bw2/mom_walk.png",
	"professor": "res://assets/characters/bw2/professor_walk.png",
	"valencius": "res://assets/characters/bw2/professor_walk.png",
	"vex": "res://assets/characters/bw2/rival_vex_walk.png",
	"rival": "res://assets/characters/bw2/rival_vex_walk.png",
	"vespera": "res://assets/characters/bw2/vespera_walk.png",
	"director_vespera": "res://assets/characters/bw2/vespera_walk.png",
	"stranger_obsidian": "res://assets/characters/bw2/vespera_walk.png",
	"korr": "res://assets/characters/bw2/korr_walk.png",
	"admin_korr": "res://assets/characters/bw2/korr_walk.png",
	"sera": "res://assets/characters/bw2/sera_walk.png",
	"admin_sera": "res://assets/characters/bw2/sera_walk.png",
	"taro": "res://assets/characters/bw2/taro_walk.png",
	"warden_taro": "res://assets/characters/bw2/taro_walk.png",
	"mirei": "res://assets/characters/main_characters/overworld/mika_walk.png",
	"warden_mirei": "res://assets/characters/main_characters/overworld/mika_walk.png",
	"mika": "res://assets/characters/main_characters/overworld/mika_walk.png",
	"garrick": "res://assets/characters/main_characters/overworld/bram_walk.png",
	"warden_garrick": "res://assets/characters/main_characters/overworld/bram_walk.png",
	"bram": "res://assets/characters/main_characters/overworld/bram_walk.png",
	"soren": "res://assets/characters/main_characters/overworld/ezra_walk.png",
	"warden_soren": "res://assets/characters/main_characters/overworld/ezra_walk.png",
	"ezra": "res://assets/characters/main_characters/overworld/ezra_walk.png",
	"yara": "res://assets/characters/main_characters/overworld/juno_walk.png",
	"warden_yara": "res://assets/characters/main_characters/overworld/juno_walk.png",
	"juno": "res://assets/characters/main_characters/overworld/juno_walk.png",
	"cael": "res://assets/characters/main_characters/overworld/lys_walk.png",
	"warden_cael": "res://assets/characters/main_characters/overworld/lys_walk.png",
	"orin": "res://assets/characters/main_characters/overworld/rowan_walk.png",
	"warden_orin": "res://assets/characters/main_characters/overworld/rowan_walk.png",
	"draka": "res://assets/characters/main_characters/overworld/odessa_walk.png",
	"warden_draka": "res://assets/characters/main_characters/overworld/odessa_walk.png",
	"aurelius": "res://assets/characters/bw2/aurelius_walk.png",
	"grand_warden_aurelius": "res://assets/characters/bw2/aurelius_walk.png",
	"scout_male": "res://assets/characters/bw2/scout_male_walk.png",
	"field_scout": "res://assets/characters/bw2/scout_male_walk.png",
	"scout_female": "res://assets/characters/bw2/scout_female_walk.png",
	"ace_trainer": "res://assets/characters/bw2/scout_female_walk.png",
	"youngster": "res://assets/characters/bw2/archetype_youngster_walk.png",
	"lab_assistant_m": "res://assets/characters/bw2/lab_assistant_m_walk.png",
	"lab_assistant_f": "res://assets/characters/bw2/lab_assistant_f_walk.png",
	"scientist": "res://assets/characters/bw2/lab_assistant_m_walk.png",
	"nurse": "res://assets/characters/bw2/med_nurse_walk.png",
	"med_nurse": "res://assets/characters/bw2/med_nurse_walk.png",
	"medbay_nurse": "res://assets/characters/bw2/med_nurse_walk.png",
	"nurse_joy": "res://assets/characters/bw2/med_nurse_walk.png",
	"nursery_caretaker": "res://assets/characters/bw2/nursery_caretaker_walk.png",
	"caretaker_vera": "res://assets/characters/bw2/nursery_caretaker_walk.png",
	"mart_clerk": "res://assets/characters/bw2/mart_clerk_walk.png",
	"medbay_mart_clerk": "res://assets/characters/bw2/mart_clerk_walk.png",
	"shop_clerk": "res://assets/characters/bw2/mart_clerk_walk.png",
	"guild_clerk": "res://assets/characters/bw2/guild_clerk_walk.png",
	"relic_appraiser": "res://assets/characters/bw2/relic_appraiser_walk.png",
	"appraiser": "res://assets/characters/bw2/relic_appraiser_walk.png",
	"curator": "res://assets/characters/bw2/relic_appraiser_walk.png",
	"dojo_master": "res://assets/characters/bw2/dojo_master_walk.png",
	"master_kenji": "res://assets/characters/bw2/dojo_master_walk.png",
	"sensei": "res://assets/characters/bw2/dojo_master_walk.png",
	"tea_master": "res://assets/characters/bw2/tea_master_walk.png",
	"tea_host": "res://assets/characters/bw2/tea_master_walk.png",
	"apricorn_artisan": "res://assets/characters/bw2/apricorn_artisan_walk.png",
	"artisan_kurtis": "res://assets/characters/bw2/apricorn_artisan_walk.png",
	"artisan": "res://assets/characters/bw2/apricorn_artisan_walk.png",
	"baker": "res://assets/characters/bw2/apricorn_artisan_walk.png",
	"villager_botanist": "res://assets/characters/bw2/villager_botanist_walk.png",
	"botanist": "res://assets/characters/bw2/villager_botanist_walk.png",
	"herbalist": "res://assets/characters/bw2/villager_botanist_walk.png",
	"arcade_host": "res://assets/characters/bw2/arcade_host_walk.png",
	"clerk": "res://assets/characters/bw2/arcade_host_walk.png",
	"concierge": "res://assets/characters/bw2/arcade_host_walk.png",
	"villager_lass": "res://assets/characters/bw2/villager_lass_walk.png",
	"town_lass": "res://assets/characters/bw2/villager_lass_walk.png",
	"kaia": "res://assets/characters/bw2/villager_lass_walk.png",
	"villager_elder_f": "res://assets/characters/bw2/villager_elder_f_walk.png",
	"elder_woman": "res://assets/characters/bw2/villager_elder_f_walk.png",
	"aurora": "res://assets/characters/main_characters/overworld/aurora_walk.png",
	"noble_envoy": "res://assets/characters/main_characters/overworld/aurora_walk.png",
	"cartographer": "res://assets/characters/main_characters/overworld/aurora_walk.png",
	"flint": "res://assets/characters/main_characters/overworld/flint_walk.png",
	"forge_coach": "res://assets/characters/main_characters/overworld/flint_walk.png",
	"sparring_attendant": "res://assets/characters/main_characters/overworld/flint_walk.png",
	"lys": "res://assets/characters/main_characters/overworld/lys_walk.png",
	"sanctum_keeper": "res://assets/characters/main_characters/overworld/lys_walk.png",
	"mystic_oracle": "res://assets/characters/main_characters/overworld/lys_walk.png",
	"marla": "res://assets/characters/main_characters/overworld/marla_walk.png",
	"tech_analyst": "res://assets/characters/main_characters/overworld/marla_walk.png",
	"arcade_prize_clerk": "res://assets/characters/main_characters/overworld/marla_walk.png",
	"receptionist": "res://assets/characters/main_characters/overworld/marla_walk.png",
	"rowan": "res://assets/characters/main_characters/overworld/rowan_walk.png",
	"martial_ace": "res://assets/characters/main_characters/overworld/rowan_walk.png",
	"odessa": "res://assets/characters/main_characters/overworld/odessa_walk.png",
	"tournament_director": "res://assets/characters/main_characters/overworld/odessa_walk.png",
	"ranger": "res://assets/characters/bw2/ranger_walk.png",
	"grunt": "res://assets/characters/bw2/syndicate_grunt_walk.png",
	"master_cog": "res://assets/characters/bw2/master_cog_walk.png",
	"wheelwright": "res://assets/characters/bw2/master_cog_walk.png",
	"spectator_hiker": "res://assets/characters/bw2/spectator_hiker_walk.png",
	"spectator_lass": "res://assets/characters/bw2/spectator_lass_walk.png",
	"spectator_youngster": "res://assets/characters/bw2/spectator_youngster_walk.png",
	"spectator_scholar": "res://assets/characters/bw2/spectator_scholar_walk.png",
	"spectator_cyclist": "res://assets/characters/bw2/spectator_cyclist_walk.png",
	"spectator_elder": "res://assets/characters/bw2/spectator_elder_walk.png",
	"paleo_tech_guy": "res://assets/characters/bw2/archetype_paleo_tech_guy_walk.png",
	"trial_guide": "res://assets/characters/bw2/archetype_trial_guide_walk.png",
	"splicer_geek": "res://assets/characters/bw2/archetype_splicer_geek_walk.png",
	"ruin_maniac": "res://assets/characters/bw2/archetype_ruin_maniac_walk.png",
	"reef_diver": "res://assets/characters/bw2/archetype_reef_diver_walk.png",
	"campfire_lorekeeper": "res://assets/characters/bw2/archetype_campfire_lorekeeper_walk.png",
	"team_talon_grunt": "res://assets/characters/bw2/syndicate_grunt_walk.png",
	"syndicate_grunt": "res://assets/characters/bw2/syndicate_grunt_walk.png",
	"director_kael": "res://assets/characters/main_characters/overworld/hale_walk.png",
	"kael": "res://assets/characters/main_characters/overworld/hale_walk.png",
	"admin_petra": "res://assets/characters/main_characters/overworld/vesper_walk.png",
	"petra": "res://assets/characters/main_characters/overworld/vesper_walk.png",
	"vesper": "res://assets/characters/main_characters/overworld/vesper_walk.png",
	"admin_voss": "res://assets/characters/main_characters/overworld/rook_walk.png",
	"voss": "res://assets/characters/main_characters/overworld/rook_walk.png",
	"rook": "res://assets/characters/main_characters/overworld/rook_walk.png",
	"ginkgo": "res://assets/characters/bw2/relic_appraiser_walk.png",
	"prof_ginkgo": "res://assets/characters/bw2/relic_appraiser_walk.png",
	"ashcradle_warden": "res://assets/characters/main_characters/overworld/bram_walk.png",
	"fernhollow_warden": "res://assets/characters/main_characters/overworld/mika_walk.png",
	"volo": "res://assets/characters/bw2/volo_walk.png",
	"wielder_volo": "res://assets/characters/bw2/volo_walk.png",
	"superboss_volo": "res://assets/characters/bw2/volo_walk.png",
	"alder": "res://assets/characters/bw2/alder_walk.png",
	"champion_alder": "res://assets/characters/bw2/alder_walk.png",
	"superboss_alder": "res://assets/characters/bw2/alder_walk.png",
	"sun_chronicler_itzel": "res://assets/characters/bw2/sun_chronicler_itzel_walk.png",
	"itzel": "res://assets/characters/bw2/sun_chronicler_itzel_walk.png",
	"sun_chronicler": "res://assets/characters/bw2/sun_chronicler_itzel_walk.png",
}

const PORTRAIT_BY_ROLE: Dictionary = {
	"valencius": "res://assets/characters/bw2/portraits/valencius_portrait.png",
	"prof_valencius": "res://assets/characters/bw2/portraits/valencius_portrait.png",
	"professor": "res://assets/characters/bw2/portraits/valencius_portrait.png",
	"vex": "res://assets/characters/bw2/portraits/vex_portrait.png",
	"rival": "res://assets/characters/bw2/portraits/vex_portrait.png",
	"vespera": "res://assets/characters/bw2/portraits/vespera_portrait.png",
	"director_vespera": "res://assets/characters/bw2/portraits/vespera_portrait.png",
	"stranger_obsidian": "res://assets/characters/bw2/portraits/vespera_portrait.png",
	"korr": "res://assets/characters/bw2/portraits/korr_portrait.png",
	"admin_korr": "res://assets/characters/bw2/portraits/korr_portrait.png",
	"sera": "res://assets/characters/bw2/portraits/sera_portrait.png",
	"admin_sera": "res://assets/characters/bw2/portraits/sera_portrait.png",
	"taro": "res://assets/characters/bw2/portraits/taro_portrait.png",
	"warden_taro": "res://assets/characters/bw2/portraits/taro_portrait.png",
	"mirei": "res://assets/portraits/mika.png",
	"warden_mirei": "res://assets/portraits/mika.png",
	"garrick": "res://assets/portraits/bram.png",
	"warden_garrick": "res://assets/portraits/bram.png",
	"soren": "res://assets/portraits/ezra.png",
	"warden_soren": "res://assets/portraits/ezra.png",
	"yara": "res://assets/portraits/juno.png",
	"warden_yara": "res://assets/portraits/juno.png",
	"cael": "res://assets/portraits/lys.png",
	"warden_cael": "res://assets/portraits/lys.png",
	"orin": "res://assets/portraits/rowan.png",
	"warden_orin": "res://assets/portraits/rowan.png",
	"draka": "res://assets/portraits/odessa.png",
	"warden_draka": "res://assets/portraits/odessa.png",
	"aurelius": "res://assets/characters/bw2/portraits/aurelius_portrait.png",
	"grand_warden_aurelius": "res://assets/characters/bw2/portraits/aurelius_portrait.png",
	"master_cog": "res://assets/characters/bw2/portraits/master_cog_portrait.png",
	"wheelwright": "res://assets/characters/bw2/portraits/master_cog_portrait.png",
	"mom": "res://assets/portraits/wren.png",
	"director_kael": "res://assets/portraits/hale.png",
	"kael": "res://assets/portraits/hale.png",
	"admin_petra": "res://assets/portraits/vesper.png",
	"petra": "res://assets/portraits/vesper.png",
	"admin_voss": "res://assets/portraits/rook.png",
	"voss": "res://assets/portraits/rook.png",
	"syndicate_grunt": "res://assets/characters/main_characters/portraits/talon_grunt.png",
	"ginkgo": "res://assets/characters/bw2/portraits/relic_appraiser_portrait.png",
	"prof_ginkgo": "res://assets/characters/bw2/portraits/relic_appraiser_portrait.png",
	"ashcradle_warden": "res://assets/portraits/bram.png",
	"fernhollow_warden": "res://assets/portraits/mika.png",
	"volo": "res://assets/characters/bw2/portraits/volo_portrait.png",
	"wielder_volo": "res://assets/characters/bw2/portraits/volo_portrait.png",
	"superboss_volo": "res://assets/characters/bw2/portraits/volo_portrait.png",
	"alder": "res://assets/characters/bw2/portraits/alder_portrait.png",
	"champion_alder": "res://assets/characters/bw2/portraits/alder_portrait.png",
	"superboss_alder": "res://assets/characters/bw2/portraits/alder_portrait.png",
	"sun_chronicler_itzel": "res://assets/characters/bw2/portraits/sun_chronicler_itzel_portrait.png",
	"itzel": "res://assets/characters/bw2/portraits/sun_chronicler_itzel_portrait.png",
	"sun_chronicler": "res://assets/characters/bw2/portraits/sun_chronicler_itzel_portrait.png",
}

const MAIN_STORY_CAST_IDS: Array[String] = [
	"valencius",
	"vex",
	"vespera",
	"korr",
	"sera",
	"taro",
	"aurelius",
]

static var _sheet_cache: Dictionary = {}
static var _portrait_cache: Dictionary = {}

@export var role_id: String = "player_male"
@export var target_height_px: float = 28.0
@export var walk_fps: float = 7.5
@export var run_fps: float = 11.5
@export var draw_shadow: bool = true

var _sprite: Sprite2D = null
var _facing: Vector2 = Vector2.DOWN
var _anim_t: float = 0.0
var _is_moving: bool = false
var _is_running: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_sprite()
	set_character_role(role_id)


func _ensure_sprite() -> void:
	if is_instance_valid(_sprite):
		return
	_sprite = Sprite2D.new()
	_sprite.name = "CharSprite2D"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.centered = true
	_sprite.hframes = 4
	_sprite.vframes = 4
	_sprite.frame_coords = Vector2i(0, 0)
	add_child(_sprite)


static func resolve_sheet_path(role_or_hint: String) -> String:
	var k := CharacterArchetypeRegistry.cast_key(role_or_hint)
	# Exact explicit role keys always win FIRST so unique NPCs are never collapsed onto a generic archetype!
	if SHEET_BY_ROLE.has(k):
		return str(SHEET_BY_ROLE[k])
	# Fallback to CharacterArchetypeRegistry for alias / keyword / persona lookups
	var reg_sheet := CharacterArchetypeRegistry.get_overworld_sheet_path(role_or_hint)
	if not reg_sheet.is_empty():
		return reg_sheet
	return str(SHEET_BY_ROLE["scout_male"])


static func _is_custom_rival_label(low_key: String) -> bool:
	if low_key.is_empty() or GameState == null:
		return false
	var rlow := GameState.get_rival_name().strip_edges().to_lower()
	if rlow.is_empty():
		return false
	return (
		low_key == rlow
		or low_key == ("rival " + rlow)
		or low_key == ("champion " + rlow)
		or low_key == ("prime sovereign " + rlow)
		or low_key.begins_with("rival ")
	)


static func resolve_portrait_path(role_or_hint: String, mood: String = "neutral") -> String:
	var k := CharacterArchetypeRegistry.cast_key(role_or_hint)
	if k.is_empty():
		return ""
	if PORTRAIT_BY_ROLE.has(k):
		return str(PORTRAIT_BY_ROLE[k])
	if _is_custom_rival_label(k):
		return str(PORTRAIT_BY_ROLE["vex"])
	var reg_p := CharacterArchetypeRegistry.get_portrait_path(role_or_hint, mood)
	if not reg_p.is_empty():
		return reg_p
	return ""


static func load_portrait(role_or_hint: String, mood: String = "neutral") -> Texture2D:
	var k := CharacterArchetypeRegistry.cast_key(role_or_hint)
	var lookup_key := k if PORTRAIT_BY_ROLE.has(k) else ("vex" if _is_custom_rival_label(k) else "")
	if not lookup_key.is_empty():
		var direct_path := str(PORTRAIT_BY_ROLE[lookup_key])
		if _portrait_cache.has(direct_path):
			return _portrait_cache[direct_path] as Texture2D
		if ResourceLoader.exists(direct_path):
			var dtex := ResourceLoader.load(direct_path) as Texture2D
			if dtex != null:
				_portrait_cache[direct_path] = dtex
				return dtex
	var reg_tex := CharacterArchetypeRegistry.load_portrait(role_or_hint, mood)
	if reg_tex != null:
		return reg_tex
	var path := resolve_portrait_path(role_or_hint, mood)
	if path.is_empty():
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_portrait_cache[path] = tex
			return tex
	return null


static func audit_story_cast_assets() -> Dictionary:
	var missing_sheets: Array[String] = []
	var missing_portraits: Array[String] = []
	for cid in MAIN_STORY_CAST_IDS:
		var sp := resolve_sheet_path(cid)
		if load_sheet(sp) == null:
			missing_sheets.append(cid + ":" + sp)
		var pp := resolve_portrait_path(cid)
		if load_portrait(cid) == null:
			missing_portraits.append(cid + ":" + pp)
	return {
		"cast_count": MAIN_STORY_CAST_IDS.size(),
		"missing_sheets": missing_sheets,
		"missing_portraits": missing_portraits,
		"ok": missing_sheets.is_empty() and missing_portraits.is_empty(),
	}


static func load_sheet(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _sheet_cache.has(path):
		return _sheet_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := ResourceLoader.load(path) as Texture2D
		if tex != null:
			_sheet_cache[path] = tex
			return tex
	return null


func set_character_role(role_or_hint: String, person_id: String = "") -> bool:
	role_id = role_or_hint
	var path := resolve_sheet_path(role_or_hint)
	return set_sheet_path(path, person_id, field_pose(role_or_hint))


static func field_pose(role: String) -> Texture2D:
	if role in ["player_male_bike","player_female_bike","player_male_seat","player_female_seat"]:
		return preload("res://scripts/view/field_poses.gd").sheet(role)
	return null


func set_sheet_path(path: String, person_id: String = "", pose: Texture2D = null) -> bool:
	_ensure_sprite()
	var tex := pose if pose != null else load_sheet(path)
	if tex == null:
		return false
	var host := get_parent()
	var cast_script = load("res://scripts/expedition/cast.gd")
	if person_id.is_empty() and host and (host is DynamicLoreNPC or host is OverworldTrainer):
		person_id = cast_script.identity(host)
	if person_id:
		tex = cast_script.dress(tex, person_id)
	_sprite.texture = tex
	var frame_h := maxf(1.0, float(tex.get_height()) / 4.0)
	var sc := clampf(target_height_px / frame_h, 0.16, 1.5)
	_sprite.scale = Vector2(sc, sc)
	# Plant feet squarely on local (0, 2) above grounded elliptical shadow
	_sprite.offset = Vector2(0.0, -frame_h * 0.40)
	if role_id.ends_with("_seat"):
		_sprite.offset.y -= 4.0 / sc
	_anim_t = 0.0
	_update_frame()
	queue_redraw()
	return true


func has_valid_sheet() -> bool:
	return is_instance_valid(_sprite) and _sprite.texture != null


func update_locomotion(facing: Vector2, is_moving: bool, is_running: bool, delta: float, wheel_phase := 0.0) -> void:
	if facing.length_squared() > 0.01:
		_facing = facing.normalized()
	_is_moving = is_moving
	_is_running = is_running
	if role_id.ends_with("_bike"):
		_anim_t = wheel_phase
	elif _is_moving:
		var fps := run_fps if _is_running else walk_fps
		_anim_t += delta * fps
	else:
		_anim_t = 0.0
	_update_frame()


func set_facing_dir(facing: Vector2) -> void:
	if facing.length_squared() > 0.01:
		_facing = facing.normalized()
	_update_frame()


func _facing_to_row() -> int:
	if absf(_facing.x) > absf(_facing.y):
		return 1 if _facing.x < 0.0 else 2
	return 3 if _facing.y < 0.0 else 0


func _update_frame() -> void:
	if not is_instance_valid(_sprite) or _sprite.texture == null:
		return
	var row := _facing_to_row()
	var cycling := role_id.ends_with("_bike")
	var col := (int(floor(_anim_t)) % 4) if _is_moving or cycling else 0
	_sprite.frame_coords = Vector2i(col, row)
	# Subtle Gen 5 crisp pixel-snapped step bounce while walking/running
	if _is_moving and not cycling:
		var step_bob := -1.0 if (col == 1 or col == 3) else 0.0
		_sprite.position.y = step_bob
	else:
		_sprite.position.y = 0.0


func _draw() -> void:
	if not draw_shadow:
		return
	# Crisp grounded Gen 5 elliptical contact shadow
	var pts := PackedVector2Array()
	var rx := 7.5
	var ry := 3.2
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		pts.append(Vector2(cos(a) * rx, 3.0 + sin(a) * ry))
	draw_colored_polygon(pts, Color(0.03, 0.05, 0.09, 0.42))
