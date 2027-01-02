class_name WorldhearthObservatory
extends LandmarkStageBase

## Side-Mission POI #1 — Caldera Observatory (res://scenes/pois/WorldhearthObservatory.tscn).
## Domed paleo-tech astrolabe tower:
##  - Side Quest (`side_worldhearth_observatory`): track incoming meteoroid on the bronze
##    astrolabe console, collect 3 Meteorite Shards from volcanic craters, and unlock a rooftop
##    Cosmic Legendary encounter (Jirachi / Deoxys) routed via LegendaryEncounterDirector!
## Target Capture: _visual_check/80c_worldhearth_observatory.png

signal meteoroid_tracked
signal meteorite_shard_collected(shard_index: int, total_collected: int)
signal cosmic_legendary_awakened(species_id: String, is_shiny: bool, battle_context: Dictionary)
signal ultra_rift_breach_entered(species_id: String, battle_context: Dictionary)
signal fractured_sky_opening_triggered(result: Dictionary)
signal fractured_sky_summit_triggered(result: Dictionary)
signal fractured_sky_climax_completed(result: Dictionary)

const Gallery = preload("res://scripts/world/pois/observatory_gallery.gd")
const CAMERA_HOME := Vector3(0, 7.65, 15.1)
var _gallery := Gallery.new()
var _nearby := ""
const ALTAR_OBSERVATORY_PATH: String = "res://assets/tiles/legendary_domains/altar_worldhearth_observatory.png"
const ASTROLABE_PROP_PATH: String = "res://assets/tiles/legendary_domains/prop_observatory_astrolabe.png"
const SHARD_PEDESTAL_PATH: String = "res://assets/tiles/legendary_domains/prop_shard_pedestal.png"
const SHARD_GOLD_PATH: String = "res://assets/tiles/legendary_domains/prop_meteorite_shard_gold.png"
const SHARD_CYAN_PATH: String = "res://assets/tiles/legendary_domains/prop_meteorite_shard_cyan.png"
const VOLUMETRIC_BEAM_PATH: String = "res://assets/tiles/legendary_domains/vfx_volumetric_beam.png"

var director: LegendaryEncounterDirector = null
var cosmic_data: Resource = null
var meteoroid_locked: bool = false
var meteorite_shards_collected: int = 0
var cosmic_unlocked: bool = false
@export var auto_trigger_roamer_cutscene: bool = true
@export var auto_trigger_fractured_sky: bool = true

var _astrolabe_outer: Node3D = null
var _astrolabe_mid: Node3D = null
var _astrolabe_inner: Node3D = null
var _astrolabe_sprite: Sprite3D = null
var _astro_beam_sprite: Sprite3D = null
var _meteor_orb: Node3D = null
var _shard_pedestal_orbs: Array[Node3D] = []
var _cosmic_sprite: Sprite3D = null
var _astronomer_sprite: Sprite3D = null
var meteorite_pedestal: MeteoritePedestal = null
var ultra_rift_portal: Node3D = null
var _ultra_rift_outer_ring: Node3D = null
var _ultra_rift_inner_ring: Node3D = null
var _ultra_rift_core: Node3D = null
var _ultra_rift_light: OmniLight3D = null
var _ultra_rift_flash_layer: CanvasLayer = null
var _ultra_rift_time: float = 0.0
var _skylight_rift_root: Node3D = null
var _skylight_outer_ring: MeshInstance3D = null
var _skylight_inner_ring: MeshInstance3D = null
var _skylight_beam: MeshInstance3D = null
var _ginkgo_sprite: Sprite3D = null
var _vex_sprite: Sprite3D = null
var _nihilego_cutscene_sprite: Sprite3D = null
var _guzzlord_summit_sprite: Sprite3D = null
var _sky_rift_layer: CanvasLayer = null
var observatory_sky_rift: ObservatorySkyRift = null
var _star_mote_tex: ImageTexture = null
var _rift_vortex_tex: ImageTexture = null


func _ready() -> void:
	landmark_id = "worldhearth_observatory"
	landmark_title = "CALDERA OBSERVATORY"
	landmark_subtitle = "PALEO-TECH ASTROLABE TOWER"
	super._ready()
	_build_cosmic_encounter_data()
	if QuestManager != null:
		meteoroid_locked = bool(QuestManager.get_poi_flag("observatory_meteoroid_locked", false))
		meteorite_shards_collected = int(QuestManager.get_poi_flag("observatory_meteorite_shards", 0))
		cosmic_unlocked = bool(QuestManager.get_poi_flag("observatory_cosmic_unlocked", false))
		_refresh_shard_visuals()
	if auto_trigger_roamer_cutscene or auto_trigger_fractured_sky:
		call_deferred("_play_arrival_scenes")
	refresh_fractured_sky_visuals()
	_refresh_observatory_hint_bar()


func _refresh_observatory_hint_bar() -> void:
	var fs_step := SideStoryManager.get_step(SideStoryManager.STORY_FRACTURED_SKY) if SideStoryManager != null else 0
	var rift_txt := "[R] SUMMIT GUZZLORD" if (fs_step == 2 or fs_step == 3) else "[R] ULTRA RIFT"
	if fs_step >= 4:
		rift_txt = "[R] CHOOSE ULTRA BEAST"
	elif fs_step == 1:
		rift_txt += " %d/3" % SideStoryManager.get_ultra_breaches_sealed()
	var astro_txt := "[Q] JIRACHI ALTAR" if cosmic_unlocked else ("[Q] SHARD (%d/3)" % meteorite_shards_collected if meteoroid_locked else "[Q] ASTROLABE")
	var focus := _nearby.to_upper() if not _nearby.is_empty() else "METEORITE"
	add_action_hint_bar("WASD   [E] %s   %s   %s   [ESC] EXIT" % [focus, astro_txt, rift_txt])


func _play_arrival_scenes() -> void:
	# Two separate first visits can coincide after the credits. Let the
	# lunar scene release input before putting up the professor's dialogue.
	if auto_trigger_roamer_cutscene:
		await _try_auto_roamer_cutscene()
	if is_inside_tree() and auto_trigger_fractured_sky:
		await _try_auto_fractured_sky_opening()


func _try_auto_fractured_sky_opening() -> void:
	if SideStoryManager == null:
		return
	if SideStoryManager.has_pending_fractured_sky_climax():
		await play_fractured_sky_climax_cutscene({ "fast_mode": DisplayServer.get_name() == "headless", "auto_save": true })
		_refresh_observatory_hint_bar()
		return
	if SideStoryManager.has_pending_vex_poipole_dialogue():
		var vlines := SideStoryManager.consume_pending_vex_poipole_dialogue()
		if not vlines.is_empty() and SyndicateStoryDirector != null:
			await SyndicateStoryDirector._play_dialogue_lines(vlines, 0.10, false, DisplayServer.get_name() == "headless")
		refresh_fractured_sky_visuals()
		_refresh_observatory_hint_bar()
		return
	if SideStoryManager.can_trigger_fractured_sky_opening():
		var story := SideStoryManager.get_story_def(SideStoryManager.STORY_FRACTURED_SKY)
		var lines: Array = story.get("dialogues", {}).get("opening_ginkgo", [])
		if DisplayServer.get_name() != "headless":
			for line: Dictionary in lines.slice(0, maxi(0, lines.size() - 1)):
				var portrait := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_FRACTURED_SKY, "ginkgo")
				show_bronze_dialogue(line.speaker, line.title_tag, line.text, portrait)
				await landmark_dialogue_closed
		play_fractured_sky_opening_cutscene(false, false)


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector != null and bool(RoamingCutsceneDirector.can_trigger_cutscene("event_sinnoh_roamers", "cresselia").get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	var opts := options.duplicate(true)
	opts["sub_key"] = "cresselia"
	return await RoamingCutsceneDirector.play_cutscene("event_sinnoh_roamers", self, opts)


func _get_pixel_viewport_size() -> Vector2i:
	## Render handcrafted 16-bit HD-2D observatory art at native resolution (matches Basalt Chasm / Sky Pillar / Hall of Origin).
	return Vector2i(1152, 720)


func _use_pixel_3d_outline() -> bool:
	## Handcrafted pixel-art sprites & altar already carry crisp 1px dark outlines; skip blocky 3D silhouette pass.
	return false


func _get_default_camera_pose() -> Dictionary:
	return { "pos": CAMERA_HOME, "rot": Vector3(-22.0, 0.0, 0.0), "fov": 34.5 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#070A18"),
		"ambient": Color("#7688C4"),
		"ambient_energy": 0.78,
		"sun_color": Color("#C8DCFF"),
		"sun_energy": 0.92,
		"sun_rot": Vector3(-36.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#0D132B"),
		"fog_density": 0.008,
		"glow_intensity": 0.36,
	}


func _build_cosmic_encounter_data() -> void:
	var d: Resource = EncounterDataScript.new()
	d.set("species_id", "jirachi")
	d.set("display_name", "Jirachi")
	d.set("level", 70)
	d.set("title_tag", "STARFALL COSMIC ANOMALY")
	d.set("roar_dialogue_line", "CHIII-RAAH!! Starlight pours through the observatory dome as Jirachi awakens from the meteoroid's resonance!")
	d.set("cry_sfx", "jirachi")
	d.set("encounter_bgm", "bgm_battle_legendary_psychic")
	d.set("arena_environment_id", "epoch_observatory")
	d.set("cinematic_style", 0)
	d.set("element_color", Color("#70E8FF"))
	d.set("secondary_color", Color("#FFE474"))
	d.set("lighting_mood", "void_eclipse")
	d.set("encounter_flag", "poi_worldhearth_observatory_cosmic")
	cosmic_data = d

	director = DirectorScript.new()
	director.name = "ObservatoryEncounterDirector"
	add_child(director)


func _load_obs_tex(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as Texture2D


func _make_obs_shadow(rx: float, rz: float, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.01
	cm.radial_segments = 24
	mi.mesh = cm
	mi.scale = Vector3(rx, 1.0, rz)
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.06, 0.54)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _get_star_mote_tex() -> ImageTexture:
	if _star_mote_tex != null:
		return _star_mote_tex
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p: Vector2i in [
		Vector2i(2, 0), Vector2i(2, 4), Vector2i(0, 2), Vector2i(4, 2),
		Vector2i(2, 1), Vector2i(2, 3), Vector2i(1, 2), Vector2i(3, 2),
		Vector2i(2, 2),
	]:
		var a := 1.0 if p == Vector2i(2, 2) else (0.80 if (absi(p.x - 2) + absi(p.y - 2) == 1) else 0.42)
		img.set_pixelv(p, Color(1.0, 1.0, 1.0, a))
	_star_mote_tex = ImageTexture.create_from_image(img)
	return _star_mote_tex


func _get_rift_vortex_tex() -> ImageTexture:
	if _rift_vortex_tex != null:
		return _rift_vortex_tex
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5, float(y) + 0.5) - c
			var r := d.length() / (sz * 0.48)
			if r > 1.0:
				continue
			var ang := atan2(d.y, d.x)
			var swirl := sin(ang * 3.0 + r * 9.0) * 0.5 + 0.5
			if r < 0.38:
				var core_col := Color("#16082E").lerp(Color("#7C34EC"), clampf(r / 0.38, 0.0, 1.0))
				img.set_pixel(x, y, Color(core_col.r, core_col.g, core_col.b, 0.94))
			elif r < 0.72:
				var mid_col := Color("#8E36F4").lerp(Color("#FFE47A"), swirl * 0.65)
				img.set_pixel(x, y, Color(mid_col.r, mid_col.g, mid_col.b, 0.88))
			else:
				var fade := clampf((1.0 - r) / 0.28, 0.0, 1.0)
				if swirl > 0.35:
					var rim_col := Color("#C978FF").lerp(Color("#FFF0A6"), (swirl - 0.35) * 1.4)
					img.set_pixel(x, y, Color(rim_col.r, rim_col.g, rim_col.b, fade * 0.82))
	_rift_vortex_tex = ImageTexture.create_from_image(img)
	return _rift_vortex_tex


func _build_landmark_geometry() -> void:
	_gallery.build(self)
	# 2. Handcrafted 256x256 Circular Engraved Zodiac & Constellation Observatory Floor Dais
	var dais_center := Vector3(0.0, 0.02, -0.55)
	stage_root.add_child(_make_obs_shadow(4.55, 4.55, dais_center + Vector3(0.0, -0.015, 0.0)))
	var altar_tex := _load_obs_tex(ALTAR_OBSERVATORY_PATH)
	if altar_tex != null:
		var altar_disc := MeshInstance3D.new()
		altar_disc.name = "ObservatoryZodiacAltarDisc"
		var apm := PlaneMesh.new()
		apm.size = Vector2(8.8, 8.8)
		altar_disc.mesh = apm
		altar_disc.position = dais_center
		var amat := StandardMaterial3D.new()
		amat.albedo_texture = altar_tex
		amat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.disable_fog = true
		altar_disc.material_override = amat
		altar_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_root.add_child(altar_disc)

	# 3. Soft Volumetric Starlight Shaft descending from the Glass Dome onto the Astrolabe
	var beam_tex := _load_obs_tex(VOLUMETRIC_BEAM_PATH)
	if beam_tex != null:
		_astro_beam_sprite = Sprite3D.new()
		_astro_beam_sprite.name = "ObservatoryStarlightBeam"
		_astro_beam_sprite.set_meta("no_contact_shadow", true)
		_astro_beam_sprite.texture = beam_tex
		_astro_beam_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_astro_beam_sprite.shaded = false
		_astro_beam_sprite.pixel_size = 6.8 / maxf(1.0, float(beam_tex.get_height()))
		_astro_beam_sprite.position = Vector3(0.0, 3.35, -1.95)
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_texture = beam_tex
		b_mat.albedo_color = Color(0.62, 0.86, 1.0, 0.24)
		b_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		b_mat.disable_fog = true
		_astro_beam_sprite.material_override = b_mat
		_astro_beam_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_root.add_child(_astro_beam_sprite)

	# 4. Handcrafted Antique Engraved Bronze Filigree Astrolabe Centerpiece (open hollow center!)
	var astro_base := Vector3(0.0, 0.02, -2.35)
	stage_root.add_child(_make_obs_shadow(1.32, 0.72, astro_base + Vector3(0.0, 0.01, 0.0)))
	var astro_tex := _load_obs_tex(ASTROLABE_PROP_PATH)
	if astro_tex != null:
		_astrolabe_sprite = Sprite3D.new()
		_astrolabe_sprite.name = "ObservatoryAstrolabeSprite3D"
		_astrolabe_sprite.set_meta("no_contact_shadow", true)
		_astrolabe_sprite.texture = astro_tex
		_astrolabe_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_astrolabe_sprite.shaded = false
		_astrolabe_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		var astro_h := 3.55
		_astrolabe_sprite.pixel_size = astro_h / maxf(1.0, float(astro_tex.get_height()))
		_astrolabe_sprite.offset = Vector2(0.0, float(astro_tex.get_height()) * 0.5)
		_astrolabe_sprite.position = astro_base
		_astrolabe_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_root.add_child(_astrolabe_sprite)

	# Lightweight animation anchor nodes (preserve public/internal references safely)
	var astro_c := Vector3(0.0, 1.98, -2.22)
	_astrolabe_outer = Node3D.new()
	_astrolabe_outer.name = "AstrolabeOuterAnchor"
	_astrolabe_outer.position = astro_c
	stage_root.add_child(_astrolabe_outer)
	_astrolabe_mid = Node3D.new()
	_astrolabe_mid.name = "AstrolabeMidAnchor"
	_astrolabe_mid.position = astro_c
	stage_root.add_child(_astrolabe_mid)
	_astrolabe_inner = Node3D.new()
	_astrolabe_inner.name = "AstrolabeInnerAnchor"
	_astrolabe_inner.position = astro_c
	stage_root.add_child(_astrolabe_inner)

	# Unawakened Meteorite Star Core floating inside the open hollow Astrolabe center
	var cyan_shard_tex := _load_obs_tex(SHARD_CYAN_PATH)
	var gold_shard_tex := _load_obs_tex(SHARD_GOLD_PATH)
	var core_sp := Sprite3D.new()
	core_sp.name = "AstrolabeStarCoreSprite3D"
	core_sp.set_meta("no_contact_shadow", true)
	core_sp.texture = cyan_shard_tex
	core_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	core_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	core_sp.shaded = false
	core_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	core_sp.pixel_size = 0.72 / maxf(1.0, float(cyan_shard_tex.get_height()) if cyan_shard_tex != null else 28.0)
	core_sp.position = astro_c
	core_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage_root.add_child(core_sp)
	_meteor_orb = core_sp
	_floating_nodes.append({ "node": core_sp, "base_y": astro_c.y, "amp": 0.08, "speed": 2.6, "phase": 0.0 })

	add_omni(stage_root, astro_c + Vector3(0.0, 0.25, 0.65), Color("#8CE8FF"), 1.85, 9.5)
	add_omni(stage_root, Vector3(0.0, 1.35, 0.85), Color("#FFD084"), 1.15, 7.5)

	# 5. Three Handcrafted Carved-Bronze Meteorite Shard Altar Pedestals + Faceted Pixel Shards
	var shard_ped_tex := _load_obs_tex(SHARD_PEDESTAL_PATH)
	var shard_positions: Array[Vector3] = [
		Vector3(-2.55, 0.02, -0.35),
		Vector3(0.0, 0.02, -3.25),
		Vector3(2.55, 0.02, -0.35),
	]
	for si in range(shard_positions.size()):
		var sp := shard_positions[si]
		_gallery._block(Vector2(sp.x, sp.z), 0.48, 0.42)
		stage_root.add_child(_make_obs_shadow(0.56, 0.38, sp + Vector3(0.0, 0.01, 0.0)))
		if shard_ped_tex != null:
			var ped_sp := Sprite3D.new()
			ped_sp.name = "ShardPedestalSprite3D_%d" % si
			ped_sp.set_meta("no_contact_shadow", true)
			ped_sp.texture = shard_ped_tex
			ped_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			ped_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			ped_sp.shaded = false
			ped_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			var ped_h := 1.46
			ped_sp.pixel_size = ped_h / maxf(1.0, float(shard_ped_tex.get_height()))
			ped_sp.offset = Vector2(0.0, float(shard_ped_tex.get_height()) * 0.5)
			ped_sp.position = sp
			ped_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stage_root.add_child(ped_sp)

		var shard_sp := Sprite3D.new()
		shard_sp.name = "MeteoriteShardCrystal_%d" % si
		shard_sp.set_meta("no_contact_shadow", true)
		var stex: Texture2D = cyan_shard_tex if si == 1 else gold_shard_tex
		shard_sp.texture = stex
		shard_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		shard_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		shard_sp.shaded = false
		shard_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		shard_sp.pixel_size = 0.54 / maxf(1.0, float(stex.get_height()) if stex != null else 28.0)
		shard_sp.position = sp + Vector3(0.0, 1.54, 0.06)
		shard_sp.visible = false
		shard_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage_root.add_child(shard_sp)
		_shard_pedestal_orbs.append(shard_sp)
		_floating_nodes.append({ "node": shard_sp, "base_y": 1.54, "amp": 0.065, "speed": 3.0, "phase": float(si) * 1.4 })

	# 6. Interactive Deoxys Cosmic Meteorite Pedestal (cleanly framed on the left zodiac edge above dialogue!)
	meteorite_pedestal = stage_root.get_node_or_null("MeteoritePedestal") as MeteoritePedestal
	if meteorite_pedestal == null:
		meteorite_pedestal = get_node_or_null("MeteoritePedestal") as MeteoritePedestal
		if meteorite_pedestal != null:
			meteorite_pedestal.reparent(stage_root, false)
	if meteorite_pedestal == null:
		meteorite_pedestal = MeteoritePedestal.new()
		meteorite_pedestal.name = "MeteoritePedestal"
		stage_root.add_child(meteorite_pedestal)
	meteorite_pedestal.position = Vector3(Gallery.WEST.x, 0.02, Gallery.WEST.y)

	# 6b. Post-Game Pulsing Violet-Gold Ultra Rift Breach Portal (cycles uncaught Ultra Beasts!)
	_build_ultra_rift_portal(null, null)
	# 6c. Post-Act 3 Skylight Violet-Gold Rift (The Fractured Sky Opening Cutscene!)
	_build_skylight_rift()
	# 6d. Persistent 6-FPS Pixel ObservatorySkyRift Overlay above the Dome (shattered && fractured_sky < 4)
	_sky_rift_layer = CanvasLayer.new()
	_sky_rift_layer.name = "ObservatorySkyRiftLayer"
	_sky_rift_layer.layer = 25
	add_child(_sky_rift_layer)
	observatory_sky_rift = ObservatorySkyRift.new()
	observatory_sky_rift.name = "ObservatorySkyRift"
	observatory_sky_rift.position = Vector2(192.0, 32.0)
	_sky_rift_layer.add_child(observatory_sky_rift)

	# 7. Actors: Player, Astronomer Salma, Prof. von Valencius, Rival Rory, Nihilego, Guzzlord & Rooftop Jirachi!
	spawn_player_at(Vector3(0.0, 0.02, 1.55), 3)
	_astronomer_sprite = spawn_character_3d("trial_guide", Vector3(-4.35, 0.02, -2.12), 2, 1.38)
	_ginkgo_sprite = spawn_character_3d("valencius", Vector3(-1.88, 0.02, 1.04), 2, 1.44)
	_ginkgo_sprite.visible = false
	_vex_sprite = spawn_character_3d("rival_vex", Vector3(1.88, 0.02, 1.04), 1, 1.42)
	_vex_sprite.visible = false
	_nihilego_cutscene_sprite = spawn_creature_3d("nihilego", Vector3(0.0, 2.05, -0.55), 1.85, false, false, 0.08)
	_nihilego_cutscene_sprite.visible = false
	_guzzlord_summit_sprite = spawn_creature_3d("guzzlord", Vector3(0.0, 0.1, -0.78), 2.95, false, false, 0.05)
	_guzzlord_summit_sprite.visible = false
	_cosmic_sprite = spawn_creature_3d("jirachi", Vector3(0.0, 1.98, -1.40), 1.56, false, false, 0.09)
	_cosmic_sprite.visible = false

	# Delicate 5x5 Pixel Diamond Starlight Motes framing the dome (zero clunky oversized quads!)
	var gp := GPUParticles3D.new()
	gp.name = "ObservatoryStarlightMotes"
	gp.position = Vector3(0.0, 2.6, -1.6)
	gp.amount = 34
	gp.lifetime = 3.6
	gp.preprocess = 1.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(5.8, 2.5, 3.8)
	pm.gravity = Vector3(0.0, 0.12, 0.0)
	pm.scale_min = 0.75
	pm.scale_max = 1.3
	pm.color = Color("#FFEBA8", 0.88)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.095, 0.095)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = _get_star_mote_tex()
	qmat.albedo_color = Color("#FFEBA8", 0.90)
	qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.billboard_keep_scale = true
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.disable_fog = true
	qm.material = qmat
	gp.draw_pass_1 = qm
	stage_root.add_child(gp)


func _build_ultra_rift_portal(_stone_mat: Material, _bronze_mat: Material) -> void:
	ultra_rift_portal = Node3D.new()
	ultra_rift_portal.name = "UltraRiftBreachPortal"
	ultra_rift_portal.position = Vector3(Gallery.EAST.x, 0.02, Gallery.EAST.y)
	stage_root.add_child(ultra_rift_portal)

	ultra_rift_portal.add_child(_make_obs_shadow(0.68, 0.44, Vector3(0.0, 0.01, 0.0)))
	var ped_tex := _load_obs_tex(SHARD_PEDESTAL_PATH)
	if ped_tex != null:
		var base_sp := Sprite3D.new()
		base_sp.name = "UltraRiftPedestalBase"
		base_sp.set_meta("no_contact_shadow", true)
		base_sp.texture = ped_tex
		base_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		base_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		base_sp.shaded = false
		base_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		base_sp.pixel_size = 1.15 / maxf(1.0, float(ped_tex.get_height()))
		base_sp.offset = Vector2(0.0, float(ped_tex.get_height()) * 0.5)
		base_sp.position = Vector3.ZERO
		base_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ultra_rift_portal.add_child(base_sp)

	var center := Vector3(0.0, 1.85, 0.08)
	var vortex_tex := _get_rift_vortex_tex()

	var outer_sp := Sprite3D.new()
	outer_sp.name = "UltraRiftOuterVortex"
	outer_sp.set_meta("no_contact_shadow", true)
	outer_sp.texture = vortex_tex
	outer_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	outer_sp.shaded = false
	outer_sp.modulate = Color("#D68AFF", 0.92)
	outer_sp.pixel_size = 1.65 / float(vortex_tex.get_height())
	outer_sp.position = center
	outer_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ultra_rift_portal.add_child(outer_sp)
	_ultra_rift_outer_ring = outer_sp

	var inner_sp := Sprite3D.new()
	inner_sp.name = "UltraRiftInnerVortex"
	inner_sp.set_meta("no_contact_shadow", true)
	inner_sp.texture = vortex_tex
	inner_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	inner_sp.shaded = false
	inner_sp.modulate = Color("#FFE882", 0.85)
	inner_sp.pixel_size = 1.10 / float(vortex_tex.get_height())
	inner_sp.position = center + Vector3(0.0, 0.0, 0.04)
	inner_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ultra_rift_portal.add_child(inner_sp)
	_ultra_rift_inner_ring = inner_sp

	_ultra_rift_core = Node3D.new()
	_ultra_rift_core.name = "UltraRiftCoreAnchor"
	_ultra_rift_core.position = center
	ultra_rift_portal.add_child(_ultra_rift_core)

	_ultra_rift_light = add_omni(ultra_rift_portal, center + Vector3(0.0, 0.0, 0.35), Color("#C266FF"), 1.85, 6.8)

	# Nearest-neighbor 5x5 pixel diamond cosmic rift sparks
	var r_gp := GPUParticles3D.new()
	r_gp.position = center
	r_gp.amount = 18
	r_gp.lifetime = 1.6
	r_gp.preprocess = 0.8
	var r_pm := ParticleProcessMaterial.new()
	r_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	r_pm.emission_ring_radius = 0.88
	r_pm.emission_ring_inner_radius = 0.48
	r_pm.emission_ring_height = 0.22
	r_pm.gravity = Vector3(0.0, 0.24, 0.0)
	r_gp.process_material = r_pm
	var r_qm := QuadMesh.new()
	r_qm.size = Vector2(0.09, 0.09)
	var r_qmat := StandardMaterial3D.new()
	r_qmat.albedo_texture = _get_star_mote_tex()
	r_qmat.albedo_color = Color("#E89BFF", 0.90)
	r_qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	r_qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	r_qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	r_qmat.billboard_keep_scale = true
	r_qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r_qmat.disable_fog = true
	r_qm.material = r_qmat
	r_gp.draw_pass_1 = r_qm
	ultra_rift_portal.add_child(r_gp)

	refresh_ultra_rift_visibility()


func _build_skylight_rift() -> void:
	## Overhead violet-gold skylight fracture for Side Story 1: THE FRACTURED SKY!
	_skylight_rift_root = Node3D.new()
	_skylight_rift_root.name = "FracturedSkySkylightRift"
	_skylight_rift_root.position = Vector3(0.0, 4.33, -2.18)
	_skylight_rift_root.visible = false
	stage_root.add_child(_skylight_rift_root)

	var sky_violet := make_px_mat("", Color("#CC74FF"), Vector3.ONE, 0.18, Color("#9F38FF"), 2.6)
	sky_violet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sky_gold := make_px_mat("", Color("#FFE87C"), Vector3.ONE, 0.18, Color("#F4A236"), 2.4)
	sky_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.76, 0.44, 1.0, 0.09)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color("#C268FF")
	beam_mat.emission_energy_multiplier = 0.7
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_skylight_outer_ring = MeshInstance3D.new()
	var s_or := TorusMesh.new()
	s_or.inner_radius = 1.62
	s_or.outer_radius = 1.84
	s_or.rings = 40
	_skylight_outer_ring.mesh = s_or
	_skylight_outer_ring.material_override = sky_violet
	_skylight_rift_root.add_child(_skylight_outer_ring)

	_skylight_inner_ring = MeshInstance3D.new()
	var s_ir := TorusMesh.new()
	s_ir.inner_radius = 1.04
	s_ir.outer_radius = 1.18
	s_ir.rings = 32
	_skylight_inner_ring.mesh = s_ir
	_skylight_inner_ring.position = Vector3(0.0, -0.14, 0.0)
	_skylight_inner_ring.material_override = sky_gold
	_skylight_rift_root.add_child(_skylight_inner_ring)

	_skylight_beam = add_cyl(_skylight_rift_root, 1.18, 0.68, 4.4, 20, Vector3(0.0, -2.25, 0.0), beam_mat, Vector3.ZERO, false)
	add_omni(_skylight_rift_root, Vector3(0.0, -0.6, 0.4), Color("#D27CFF"), 3.1, 12.5)
	add_omni(_skylight_rift_root, Vector3(0.0, -2.6, 0.6), Color("#FFE278"), 2.2, 9.5)


func refresh_fractured_sky_visuals() -> void:
	refresh_ultra_rift_visibility()
	if is_instance_valid(observatory_sky_rift):
		observatory_sky_rift.refresh_rift_state()
	if SideStoryManager == null:
		return
	var step := SideStoryManager.get_step(SideStoryManager.STORY_FRACTURED_SKY)
	if is_instance_valid(_cosmic_sprite):
		_cosmic_sprite.visible = cosmic_unlocked and step not in [2, 3] and not GameState.is_species_caught("jirachi")
	if is_instance_valid(_vex_sprite):
		_vex_sprite.visible = (step == 2)
	if is_instance_valid(_guzzlord_summit_sprite):
		_guzzlord_summit_sprite.visible = (step == 2 or step == 3)
	if is_instance_valid(_skylight_rift_root):
		if step >= 4 and not SideStoryManager.has_pending_fractured_sky_climax():
			_skylight_rift_root.visible = false
		elif step >= 2:
			_skylight_rift_root.visible = true


func play_fractured_sky_opening_cutscene(instant_showcase: bool = false, do_scene_change: bool = false) -> Dictionary:
	## Step 0 -> 1 opening cutscene: Prof. von Valencius + violet-gold skylight rift + descending Nihilego
	## + 5x Beast Orb grant + carved-bronze Side Story Updated banner + Nihilego battle context!
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var res := SideStoryManager.trigger_fractured_sky_opening(false, instant_showcase)
	if not bool(res.get("ok", false)):
		return res
	if is_instance_valid(_skylight_rift_root):
		_skylight_rift_root.visible = true
	if is_instance_valid(_ginkgo_sprite):
		_ginkgo_sprite.visible = true
	if is_instance_valid(_nihilego_cutscene_sprite):
		_nihilego_cutscene_sprite.visible = true
		if not instant_showcase:
			_nihilego_cutscene_sprite.position.y = 4.35
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(_nihilego_cutscene_sprite, "position:y", 2.25, 0.55)
		else:
			_nihilego_cutscene_sprite.position.y = 2.25
	spawn_shiny_starburst_at(Vector3(0.0, 2.85, -0.55), 1.15, instant_showcase)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.02, -2.0)

	var ginkgo_portrait := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_FRACTURED_SKY, "ginkgo")
	var dlgs: Array = res.get("dialogue", []) as Array
	var show_line: Dictionary = (dlgs[dlgs.size() - 1] as Dictionary) if not dlgs.is_empty() else {}
	show_bronze_dialogue(
		str(show_line.get("speaker", "PROF. VON VALENCIUS")),
		str(show_line.get("title_tag", "ULTRA RIFT ALERT · +5 BEAST BALLS")),
		str(show_line.get("text", "A violet-gold skylight rift just opened—Nihilego is descending! Take these five Beast Balls. Press [R] to enter the rift.")),
		ginkgo_portrait
	)
	refresh_ultra_rift_visibility()
	var bctx: Dictionary = res.get("battle_context", {}) as Dictionary
	bctx["landmark_id"] = landmark_id
	launch_landmark_battle(bctx, do_scene_change)
	fractured_sky_opening_triggered.emit(res.duplicate(true))
	return res


func trigger_vex_poipole_gift_scene(pin_banner: bool = false) -> Dictionary:
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var res := SideStoryManager.record_ultra_rift_breach_sealed("xurkitree", false, pin_banner)
	refresh_fractured_sky_visuals()
	if bool(res.get("vex_triggered", false)):
		var vex_portrait := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_FRACTURED_SKY, "vex")
		var dlgs: Array = res.get("dialogue", []) as Array
		var ln: Dictionary = (dlgs[dlgs.size() - 1] as Dictionary) if not dlgs.is_empty() else {}
		show_bronze_dialogue(
			str(ln.get("speaker", "RIVAL RORY")),
			str(ln.get("title_tag", "RECEIVED LV.60 POIPOLE!")),
			str(ln.get("text", "Take this Lv. 60 Poipole—and brace yourself for the summit Guzzlord breach!")),
			vex_portrait
		)
	return res


func trigger_guzzlord_summit_encounter(do_scene_change: bool = false, pin_banner: bool = false) -> Dictionary:
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	var res := SideStoryManager.start_guzzlord_summit_boss(false, pin_banner)
	if not bool(res.get("ok", false)):
		return res
	refresh_fractured_sky_visuals()
	var ginkgo_portrait := SideStoryManager.get_portrait_texture(SideStoryManager.STORY_FRACTURED_SKY, "ginkgo")
	var dlgs: Array = res.get("dialogue", []) as Array
	var ln: Dictionary = (dlgs[0] as Dictionary) if not dlgs.is_empty() else {}
	show_bronze_dialogue(
		str(ln.get("speaker", "PROF. VON VALENCIUS")),
		str(ln.get("title_tag", "SUMMIT BREACH BOSS · GUZZLORD")),
		str(ln.get("text", "UB-05 Glutton, Guzzlord, is devouring the skylight distortion! Bring it down!")),
		ginkgo_portrait
	)
	var bctx: Dictionary = res.get("battle_context", {}) as Dictionary
	bctx["landmark_id"] = landmark_id
	launch_landmark_battle(bctx, do_scene_change)
	fractured_sky_summit_triggered.emit(res.duplicate(true))
	return res


func play_fractured_sky_climax_cutscene(options: Dictionary = {}) -> Dictionary:
	## Runs the full post-Guzzlord Observatory Climax cutscene via SideStoryManager:
	## reveals Prof. von Valencius & Rival Rory, hides Guzzlord, fires the amber-dish resonance pillar,
	## collapses both the 3D skylight rings and the persistent ObservatorySkyRift, awards +15
	## Relic Shards + Trophy Room plaque record, and displays the carved-bronze completion banner!
	if SideStoryManager == null:
		return { "ok": false, "reason": "no_side_story_manager" }
	if is_instance_valid(_guzzlord_summit_sprite):
		_guzzlord_summit_sprite.visible = false
	if is_instance_valid(_ginkgo_sprite):
		_ginkgo_sprite.visible = true
	if is_instance_valid(_vex_sprite):
		_vex_sprite.visible = true

	var opts := options.duplicate(true)
	opts["scene_node"] = self
	opts["on_collapse_3d_rift"] = func() -> void:
		if is_instance_valid(_skylight_rift_root) and _skylight_rift_root.visible:
			var rtw := create_tween()
			rtw.tween_property(_skylight_rift_root, "scale", Vector3(1.15, 0.06, 1.15), 0.22).set_trans(Tween.TRANS_QUAD)
			rtw.tween_property(_skylight_rift_root, "scale", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_BACK)
			rtw.tween_callback(func() -> void:
				if is_instance_valid(_skylight_rift_root):
					_skylight_rift_root.visible = false
					_skylight_rift_root.scale = Vector3.ONE
			)

	var res: Dictionary = await SideStoryManager.play_fractured_sky_climax(
		self,
		_ginkgo_sprite,
		_vex_sprite,
		observatory_sky_rift,
		camera,
		opts
	)
	refresh_fractured_sky_visuals()
	if bool(res.get("ok", false)):
		# Keep Prof. von Valencius & Rival Rory visible in the Observatory right after sealing the sky tear
		if is_instance_valid(_ginkgo_sprite):
			_ginkgo_sprite.visible = true
		if is_instance_valid(_vex_sprite):
			_vex_sprite.visible = true
		fractured_sky_climax_completed.emit(res.duplicate(true))
	return res


func refresh_ultra_rift_visibility() -> bool:
	var unlocked: bool = (ChronoRiftManager != null and ChronoRiftManager.is_postgame_unlocked())
	if is_instance_valid(ultra_rift_portal):
		ultra_rift_portal.visible = unlocked
	return unlocked


func _play_cosmic_rift_flash(instant_mode: bool = false) -> void:
	if is_instance_valid(_ultra_rift_flash_layer):
		_ultra_rift_flash_layer.queue_free()
		_ultra_rift_flash_layer = null
	var cl := CanvasLayer.new()
	cl.name = "UltraRiftCosmicFlash"
	cl.layer = 96
	add_child(cl)
	_ultra_rift_flash_layer = cl

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(root)

	# Distorted violet-gold scan bands + bright cosmic core flash
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color("#3A106E", 0.72)
	root.add_child(veil)

	var stripe_colors: Array[Color] = [
		Color("#FFDF6E", 0.85),
		Color("#C664FF", 0.78),
		Color("#FFF6D4", 0.92),
		Color("#8E34FF", 0.75),
	]
	for si in range(6):
		var band := ColorRect.new()
		band.position = Vector2(0.0, float(si * 40 + (si % 2) * 8))
		band.size = Vector2(384.0, float(6 + (si % 3) * 4))
		band.color = stripe_colors[si % stripe_colors.size()]
		root.add_child(band)

	if AudioManager != null:
		AudioManager.play_sfx("sfx_shrine_awaken", 0.04, -2.0)

	if not instant_mode and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(root, "modulate:a", 0.0, 0.35).set_delay(0.14)
		tw.tween_callback(func() -> void:
			if is_instance_valid(cl):
				cl.queue_free()
		)


func open_ultra_rift_picker() -> void:
	if not SideStoryManager.is_free_select_ultra_rift_unlocked() or is_instance_valid(_modal_layer):
		return
	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "UltraRiftPicker"
	_modal_layer.layer = 82
	add_child(_modal_layer)
	var shade := ColorRect.new()
	shade.color = Color("#090518be")
	_modal_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12, 10, 12, 10))
	shade.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	card.add_child(rows)
	var title := Label.new()
	title.text = "ULTRA RIFT    /    CALDERA OBSERVATORY"
	title.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	title.add_theme_font_size_override("font_size", 8)
	title.add_theme_color_override("font_color", Color("#ffda8d"))
	rows.add_child(title)
	var grid := GridContainer.new()
	grid.name = "Signals"
	grid.columns = 2
	grid.add_theme_constant_override("v_separation", 3)
	rows.add_child(grid)
	for species_id in SideStoryManager.get_available_ultra_rift_pool():
		var entry := ChronoRiftManager.get_ultra_beast_def(species_id)
		var caption := str(entry.get("display_name", species_id.capitalize()))
		if ChronoRiftManager.is_ultra_beast_caught(species_id):
			caption += "   +"
		var option := build_bronze_button(caption, false, Vector2(144, 20))
		option.name = species_id
		option.tooltip_text = "%s    /    %s" % [entry.get("codename", ""), " · ".join(entry.get("types", []))]
		option.pressed.connect(_select_ultra_rift.bind(species_id))
		grid.add_child(option)
	var back := build_bronze_button("BACK   [ESC]", true, Vector2(144, 20))
	back.pressed.connect(close_modal)
	grid.add_child(back)
	var guide := Label.new()
	guide.text = "WASD   Move       E   Battle Lv.70       +   Caught"
	guide.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	guide.add_theme_font_size_override("font_size", 6)
	guide.add_theme_color_override("font_color", Color("#b9f4ee"))
	rows.add_child(guide)
	(grid.get_child(0) as Button).grab_focus()


func _select_ultra_rift(species_id: String) -> void:
	if not is_instance_valid(_modal_layer) or not SideStoryManager.is_free_select_ultra_rift_unlocked():
		return
	if not ChronoRiftManager.is_ultra_beast(species_id):
		return
	close_modal()
	enter_ultra_rift_breach(species_id, perform_scene_change or is_live_standalone_scene())


func _handle_rift_picker_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if event.keycode == KEY_ESCAPE:
		close_modal()
		return
	var button := get_viewport().gui_get_focus_owner() as Button
	if not is_instance_valid(button) or not _modal_layer.is_ancestor_of(button):
		return
	if event.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER]:
		button.pressed.emit()
		return
	var grid := button.get_parent()
	var offset := int({KEY_W: -2, KEY_S: 2, KEY_A: -1, KEY_D: 1}.get(event.keycode, 0))
	if offset:
		var next := posmod(button.get_index() + offset, grid.get_child_count())
		(grid.get_child(next) as Button).grab_focus()


func enter_ultra_rift_breach(species_override: String = "", do_scene_change: bool = false, instant_flash: bool = false) -> Dictionary:
	## Steps into the Post-Game Caldera Observatory Ultra Rift breach, cycling uncaught Ultra Beasts
	## with a distorted violet-gold cosmic intro flash before transitioning to BattleArena!
	if ChronoRiftManager == null:
		return { "ok": false, "reason": "missing_chrono_rift_manager" }
	refresh_ultra_rift_visibility()
	var sp := species_override.strip_edges().to_lower()
	if sp.is_empty():
		if SideStoryManager.get_step(SideStoryManager.STORY_FRACTURED_SKY) == 1:
			# Anchor the three story battles to saved progress, even after a reload.
			# The old transient cursor could skip a visitor on capture or repeat it after a KO.
			var pool := SideStoryManager.get_available_ultra_rift_pool()
			var sealed := SideStoryManager.get_ultra_breaches_sealed()
			sp = pool[posmod(sealed, pool.size())] if not pool.is_empty() else "nihilego"
		else:
			sp = ChronoRiftManager.get_next_uncaught_ultra_beast(true)
	_play_cosmic_rift_flash(instant_flash)
	var bctx: Dictionary = ChronoRiftManager.build_ultra_beast_battle_context(sp, 70)
	bctx["landmark_id"] = landmark_id
	ultra_rift_breach_entered.emit(sp, bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func _station_at_player() -> String:
	var nearest := ""
	var limit := 2.1
	var point := Vector2(player_sprite.position.x, player_sprite.position.z)
	for key: String in Gallery.STATIONS:
		if key == "breach" and not ultra_rift_portal.visible:
			continue
		var dist := point.distance_to(Gallery.STATIONS[key])
		if dist < limit:
			limit = dist
			nearest = key
	return nearest


func _walkable(point: Vector2) -> bool:
	if point.y < -4.95 or point.y > 3.85 or Vector2(point.x, point.y*1.82).length() > 10.48:
		return false
	for box in _gallery.obstacles:
		if box.has_point(point):
			return false
	for actor in [_astronomer_sprite, _vex_sprite, _ginkgo_sprite, _guzzlord_summit_sprite]:
		if is_instance_valid(actor) and actor.visible:
			var radius := 1.36 if actor == _guzzlord_summit_sprite else 0.76
			if point.distance_to(Vector2(actor.position.x, actor.position.z)) < radius:
				return false
	return true


func _walk_gallery(delta: float) -> void:
	_gallery.place_sky()
	if observatory_sky_rift.visible:
		var projected := camera.unproject_position(_skylight_rift_root.global_position)
		observatory_sky_rift.position = (projected * get_viewport().get_visible_rect().size / Vector2(world_subviewport.size)).round()
	if input_locked or is_instance_valid(_modal_layer) or is_instance_valid(_dialogue_layer):
		return
	if is_instance_valid(meteorite_pedestal._active_modal) or SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open():
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var current := player_sprite.position
	if direction.is_zero_approx():
		player_sprite.frame_coords = Vector2i(0, player_sprite.frame_coords.y)
	else:
		var running := Input.is_key_pressed(KEY_SHIFT)
		var stride := direction * (5.8 if running else 3.85) * minf(delta, 0.05)
		if _walkable(Vector2(current.x + stride.x, current.z)):
			current.x += stride.x
		if _walkable(Vector2(current.x, current.z + stride.y)):
			current.z += stride.y
		var row := 2 if direction.x > 0 else 1
		if absf(direction.y) > absf(direction.x):
			row = 0 if direction.y > 0 else 3
		player_sprite.frame_coords = Vector2i(int(_anim_t*(10 if running else 7))%4, row)
		player_sprite.position = current
		var shadow := player_sprite.get_meta("contact_shadow_node") as MeshInstance3D
		if is_instance_valid(shadow):
			shadow.position = current + Vector3.UP * 0.02
	var target := CAMERA_HOME + Vector3(current.x * 0.67, 0, (current.z-1.55)*0.56)
	camera.position = camera.position.lerp(target, 1.0 - exp(-6.0*delta))
	var nearby := _station_at_player()
	if nearby != _nearby:
		_nearby = nearby
		_refresh_observatory_hint_bar()


func _on_landmark_process(delta: float) -> void:
	_walk_gallery(delta)
	if is_instance_valid(_astro_beam_sprite):
		var bm := _astro_beam_sprite.material_override as StandardMaterial3D
		if bm != null:
			bm.albedo_color.a = 0.20 + sin(_anim_t * 2.1) * 0.05
	if is_instance_valid(_astrolabe_outer):
		_astrolabe_outer.rotation.y += delta * 0.45
	if is_instance_valid(_astrolabe_mid):
		_astrolabe_mid.rotation.y -= delta * 0.72
		_astrolabe_mid.rotation.x += delta * 0.30
	if is_instance_valid(_astrolabe_inner):
		_astrolabe_inner.rotation.z += delta * 0.95
	if is_instance_valid(ultra_rift_portal) and ultra_rift_portal.visible:
		_ultra_rift_time += delta
		if is_instance_valid(_ultra_rift_outer_ring):
			_ultra_rift_outer_ring.rotation.z += delta * 1.15
		if is_instance_valid(_ultra_rift_inner_ring):
			_ultra_rift_inner_ring.rotation.z -= delta * 1.85
		if is_instance_valid(_ultra_rift_core):
			var p := 1.0 + sin(_ultra_rift_time * 3.8) * 0.06
			_ultra_rift_core.scale = Vector3(p, p, 1.0)
		if is_instance_valid(_ultra_rift_light):
			_ultra_rift_light.light_energy = 1.75 + sin(_ultra_rift_time * 3.4) * 0.40
	if is_instance_valid(_skylight_rift_root) and _skylight_rift_root.visible:
		if is_instance_valid(_skylight_outer_ring):
			_skylight_outer_ring.rotation.y += delta * 0.95
		if is_instance_valid(_skylight_inner_ring):
			_skylight_inner_ring.rotation.y -= delta * 1.65


func _refresh_shard_visuals() -> void:
	for i in range(_shard_pedestal_orbs.size()):
		if is_instance_valid(_shard_pedestal_orbs[i]):
			_shard_pedestal_orbs[i].visible = (i < meteorite_shards_collected)
	if is_instance_valid(_cosmic_sprite):
		_cosmic_sprite.visible = cosmic_unlocked and not GameState.is_species_caught("jirachi") and not (is_instance_valid(_guzzlord_summit_sprite) and _guzzlord_summit_sprite.visible)
	if is_instance_valid(_meteor_orb):
		_meteor_orb.visible = not cosmic_unlocked


func track_incoming_meteoroid() -> Dictionary:
	meteoroid_locked = true
	if QuestManager != null:
		QuestManager.start_quest("side_worldhearth_observatory", false)
		QuestManager.set_poi_flag("observatory_meteoroid_locked", true)
		QuestManager.set_quest_progress("side_worldhearth_observatory", 1, 1, true)
	meteoroid_tracked.emit()
	return { "ok": true, "meteoroid_locked": true }


func collect_meteorite_shard(shard_idx: int) -> Dictionary:
	meteorite_shards_collected = clampi(maxi(meteorite_shards_collected + 1, shard_idx + 1), 0, 3)
	if QuestManager != null:
		if not QuestManager.is_quest_active("side_worldhearth_observatory") and not QuestManager.is_quest_completed("side_worldhearth_observatory"):
			QuestManager.start_quest("side_worldhearth_observatory", false)
		QuestManager.set_poi_flag("observatory_meteorite_shards", meteorite_shards_collected)
		if meteorite_shards_collected >= 3:
			cosmic_unlocked = true
			QuestManager.set_poi_flag("observatory_cosmic_unlocked", true)
			QuestManager.set_quest_progress("side_worldhearth_observatory", 2, 2, true)
		else:
			QuestManager.set_quest_progress("side_worldhearth_observatory", 1, 1, true)
	_refresh_shard_visuals()
	meteorite_shard_collected.emit(shard_idx, meteorite_shards_collected)
	return { "ok": true, "shards": meteorite_shards_collected, "cosmic_unlocked": cosmic_unlocked }


func trigger_cosmic_legendary_encounter(force_shiny: bool = false, instant_showcase: bool = false, do_scene_change: bool = false) -> Dictionary:
	## Routes rooftop Cosmic Legendary reveal cleanly through LegendaryEncounterDirector!
	if GameState.is_species_caught("jirachi"):
		# A retained Dex can predate the shards on this journey.
		if QuestManager != null and QuestManager.is_quest_active("side_worldhearth_observatory") and meteorite_shards_collected >= 3:
			QuestManager.complete_quest("side_worldhearth_observatory", not instant_showcase)
		show_bronze_dialogue("BRONZE ASTROLABE", "[A WISH KEPT]", "The three shards turn together. A tiny star follows your reflection across the brass.")
		return { "ok": false, "reason": "already_caught" }
	cosmic_unlocked = true
	_refresh_shard_visuals()
	var roll: Dictionary = cosmic_data.call("roll_encounter_shiny", null, force_shiny) as Dictionary
	var is_sh: bool = bool(roll.get("is_shiny", false))
	if is_instance_valid(_cosmic_sprite) and is_sh:
		ShinyVisuals.apply_to_sprite_3d(_cosmic_sprite, "jirachi", true, false)
	spawn_shiny_starburst_at(Vector3(0.0, 2.02, -1.35), 0.72, instant_showcase)
	var bctx: Dictionary = cosmic_data.call("build_battle_context", roll) as Dictionary
	bctx.landmark_id = landmark_id
	bctx.enemy_species_id = "jirachi"
	bctx.field_effect_id = FieldEffectManager.FIELD_GRASSY
	if is_instance_valid(director):
		director._show_carved_bronze_dialogue(
			"Jirachi",
			"jirachi",
			70,
			"[STARFALL COSMIC ANOMALY]",
			"CHIII-RAAH!! All three Meteorite Shards resonate inside the bronze astrolabe—Jirachi descends from the starlit dome!",
			is_sh,
			cosmic_data
		)
	if QuestManager != null:
		QuestManager.complete_quest("side_worldhearth_observatory", not instant_showcase)
	cosmic_legendary_awakened.emit("jirachi", is_sh, bctx.duplicate(true))
	landmark_legendary_triggered.emit("jirachi", is_sh)
	return launch_landmark_battle(bctx, do_scene_change)


func interact_meteorite_pedestal(auto_save: bool = true) -> Dictionary:
	## Interacts with the Caldera Observatory Cosmic Meteorite Pedestal to open DeoxysFormModal.
	if not is_instance_valid(meteorite_pedestal):
		return { "ok": false, "reason": "missing_pedestal" }
	return meteorite_pedestal.interact(self, auto_save)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if is_instance_valid(_modal_layer) and _modal_layer.name == "UltraRiftPicker":
		_handle_rift_picker_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
		return
	if is_instance_valid(meteorite_pedestal) and is_instance_valid(meteorite_pedestal._active_modal):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/geyserwind_hall.tscn")
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		var live_sc := perform_scene_change or is_live_standalone_scene()
		if kc == KEY_E:
			if Gallery.NOTES.has(_nearby):
				get_viewport().set_input_as_handled()
				var note: Array = Gallery.NOTES[_nearby]
				show_bronze_dialogue(note[0], note[1], note[2])
				return
			if _nearby == "astrolabe":
				kc = KEY_Q
			elif _nearby == "breach":
				kc = KEY_R
		if kc == KEY_E:
			if is_instance_valid(meteorite_pedestal) and not is_instance_valid(meteorite_pedestal._active_modal):
				var res := interact_meteorite_pedestal(true)
				if bool(res.get("opened_modal", false)):
					get_viewport().set_input_as_handled()
					return
		elif kc == KEY_Q:
			get_viewport().set_input_as_handled()
			if not meteoroid_locked:
				track_incoming_meteoroid()
				show_bronze_dialogue("BRONZE ASTROLABE", "[STARFALL OVER CALDERA]", "Trajectory locked! Three resonant Meteorite Shards are descending onto the Observatory terrace—press [Q] to gather them!")
			elif meteorite_shards_collected < 3:
				collect_meteorite_shard(meteorite_shards_collected)
				show_bronze_dialogue("METEORITE SHARD", "[SHARDS %d/3]" % meteorite_shards_collected, "Recovered a glowing starfall shard! (%d/3 slotted into the Astrolabe)" % meteorite_shards_collected)
			else:
				trigger_cosmic_legendary_encounter(false, DisplayServer.get_name() == "headless", live_sc)
			_refresh_observatory_hint_bar()
			return
		elif kc == KEY_R:
			get_viewport().set_input_as_handled()
			var fs_step := SideStoryManager.get_step(SideStoryManager.STORY_FRACTURED_SKY) if SideStoryManager != null else 0
			if fs_step == 2 or fs_step == 3:
				trigger_guzzlord_summit_encounter(live_sc, false)
			elif fs_step >= 4:
				open_ultra_rift_picker()
			elif is_instance_valid(ultra_rift_portal) and ultra_rift_portal.visible:
				enter_ultra_rift_breach("", live_sc, false)
			else:
				show_bronze_dialogue("ULTRA RIFT PORTAL", "[DORMANT]", "Complete the Great Caldera climax to open the Observatory's Ultra Rift skylight!")
			_refresh_observatory_hint_bar()
			return
	super._unhandled_input(event)


func stage_observatory_showcase() -> void:
	## Deterministic framing for 80c_worldhearth_observatory.png!
	meteoroid_locked = true
	meteorite_shards_collected = 3
	cosmic_unlocked = true
	_refresh_shard_visuals()
	trigger_cosmic_legendary_encounter(false, true)
	if QuestManager != null:
		QuestManager.show_quest_toast_pinned(
			"STARFALL OVER CALDERA",
			"Meteorite Shards (3/3) — Cosmic Legendary awakened!",
			"ANOMALY",
			true
		)
