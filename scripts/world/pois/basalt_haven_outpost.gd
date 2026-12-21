class_name BasaltHavenOutpost
extends LandmarkStageBase

## Side-Mission POI #8 — Basalt Haven Outpost (res://scenes/pois/BasaltHavenOutpost.tscn).
## Customizable personal cabin synced with SecretBaseManager + GameState Paleodex & Apex Crest
## milestones: automatically unlocks cabin furniture, mounted fossil trophies, Apex Crest racks,
## and visiting NPC guests (Prof. Ginkgo, Rival Vex, Warden Taro, Master Cog) as milestones are hit!

signal outpost_milestones_synced(unlocked_items: Array[String], visitors: Array[String])

const MILESTONE_UNLOCKS: Array[Dictionary] = [
	{ "id": "camp_bed", "label": "Field Camp Bed (Free Party Heal)", "dex_req": 0, "crest_req": 0, "visitor": "" },
	{ "id": "kindlony_plush", "label": "Starter Plush Shelf", "dex_req": 3, "crest_req": 0, "visitor": "prof_ginkgo" },
	{ "id": "fossil_pedestal", "label": "Excavated Fossil Mount", "dex_req": 6, "crest_req": 1, "visitor": "warden_taro" },
	{ "id": "trophy_plaque", "label": "Apex Crest Wall Rack", "dex_req": 10, "crest_req": 2, "visitor": "rival_vex" },
	{ "id": "apex_legend_statue", "label": "Golden Worldhearth Statue", "dex_req": 15, "crest_req": 4, "visitor": "master_cog" },
]

const SUPERBOSS_OUTPOST_UNLOCKS: Array[Dictionary] = [
	{ "id": "outpost_summit_lantern", "trainer_key": "red", "label": "Worldhearth Summit Lantern", "jukebox_track": "red_battle", "jukebox_label": "Red — Champion Summit Theme", "color": "#E63B3B", "pos": Vector3(-5.0, 0.0, -1.2) },
	{ "id": "outpost_cynthia_piano", "trainer_key": "cynthia", "label": "Tideglass Grand Piano", "jukebox_track": "cynthia_encounter", "jukebox_label": "Cynthia — Seaside Villa Piano", "color": "#26232C", "pos": Vector3(-3.6, 0.0, -0.2) },
	{ "id": "outpost_monarch_trophy", "trainer_key": "ash", "label": "World Monarch Cap Stand", "jukebox_track": "ash_battle", "jukebox_label": "Ash — World Monarch Theme", "color": "#3C9CFF", "pos": Vector3(5.0, 0.0, -1.2) },
	{ "id": "outpost_meteorite_case", "trainer_key": "steven", "label": "Hoenn Star-Iron Display", "jukebox_track": "steven_battle", "jukebox_label": "Steven — Champion Theme", "color": "#8EC8EA", "pos": Vector3(3.6, 0.0, -0.2) },
	{ "id": "outpost_ferris_prism", "trainer_key": "n", "label": "Harmonia Accord Prism Lamp", "jukebox_track": "n_battle", "jukebox_label": "N — Hero of Ideals Theme", "color": "#5AE6A0", "pos": Vector3(-5.0, 0.0, 1.1) },
	{ "id": "outpost_kanto_banner", "trainer_key": "blue", "label": "Kanto Champion Pennant", "jukebox_track": "blue_battle", "jukebox_label": "Blue — Kanto Legend Theme", "color": "#D89A48", "pos": Vector3(-3.0, 2.2, -4.84) },
	{ "id": "outpost_dragon_standard", "trainer_key": "lance", "label": "Drakeperch Dragon Standard", "jukebox_track": "lance_battle", "jukebox_label": "Lance — Dragon Master Theme", "color": "#D9383A", "pos": Vector3(3.0, 2.2, -4.84) },
]

var unlocked_decor_ids: Array[String] = []
var unlocked_superboss_decor_ids: Array[String] = []
var unlocked_jukebox_tracks: Array[String] = []
var active_visitor_ids: Array[String] = []
var _decor_meshes: Dictionary = {}
var _superboss_decor_meshes: Dictionary = {}
var _visitor_sprites: Dictionary = {}


func _ready() -> void:
	landmark_id = "basalt_haven_outpost"
	landmark_title = "BASALT HAVEN OUTPOST"
	landmark_subtitle = "PERSONAL CABIN · MILESTONE TROPHIES & GUESTS"
	super._ready()
	sync_milestone_unlocks()


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#241B14"),
		"ambient": Color("#7C6852"),
		"ambient_energy": 0.92,
		"sun_color": Color("#FFE6B8"),
		"sun_energy": 1.32,
		"sun_rot": Vector3(-38.0, -28.0, 0.0),
		"fog_enabled": false,
		"fog_color": Color("#281F18"),
		"fog_density": 0.0,
		"glow_intensity": 0.34,
	}


func _build_landmark_geometry() -> void:
	## Warm Professor's-Lab-grade Personal Explorer Cabin (honey-oak planks, cream sandstone walls,
	## oak wainscoting, sunlit curtained windows, woven rug, stone hearth & handcrafted milestone decor!).
	var floor_mat := make_px_mat("res://assets/interiors/house_soft_oak_floor.png", Color("#F5EAD8"), Vector3(5.0, 4.2, 1.0), 0.88)
	var wall_mat := HD2DEnvironment.make_interior_plaster_mat(Color(0.86, 0.80, 0.69))
	var wainscot := make_pixel_preset_mat("wood_plank_grain", Color("#8E5D36"), Vector3(2.4, 1.0, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var walnut := make_pixel_preset_mat("wood_plank_grain", Color("#563620"), Vector3(1.8, 1.4, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var masonry := make_pixel_preset_mat("hearth_stone_masonry", Color("#8C7E70"), Vector3(1.6, 1.4, 1.0))
	var bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#D8AE68"), Vector3(1.5, 1.0, 1.0), true)
	var quilt_mat := make_pixel_preset_mat("woven_runner_rug", Color("#D86048"), Vector3(1.2, 1.2, 1.0))
	var pillow_mat := make_px_mat("", Color("#F6EFE2"), Vector3.ONE, 0.92)
	var gold_mat := make_px_mat("", Color("#E6B038"), Vector3.ONE, 0.32, Color("#F4A236"), 0.58, 0.45)

	# 1. Warm Honey-Oak Floor, Persian Center Rug & 3 Enclosed Timber-Framed Sandstone Walls
	add_plane(stage_root, Vector2(14.0, 11.2), Vector3(0.0, 0.0, -0.4), floor_mat)
	var rug_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_1f/living_rug_red_orange.png")
	if rug_tex != null:
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = rug_tex
		rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.roughness = 0.94
		HD2DEnvironment.add_quad_screen(stage_root, Vector2(5.4, 3.6), Vector3(0.0, 0.02, 0.55), rmat, Vector3(-90.0, 0.0, 0.0))
	else:
		add_plane(stage_root, Vector2(5.4, 3.6), Vector3(0.0, 0.02, 0.55), quilt_mat)

	# North, West & East Walls + Wainscoting + Crown Molding + Corner Pilasters
	add_box(stage_root, Vector3(14.2, 4.4, 0.45), Vector3(0.0, 2.2, -5.2), wall_mat)
	add_box(stage_root, Vector3(0.45, 4.4, 11.4), Vector3(-6.8, 2.2, -0.3), wall_mat)
	add_box(stage_root, Vector3(0.45, 4.4, 11.4), Vector3(6.8, 2.2, -0.3), wall_mat)
	add_box(stage_root, Vector3(14.0, 1.12, 0.52), Vector3(0.0, 0.56, -5.14), wainscot)
	add_box(stage_root, Vector3(0.52, 1.12, 11.2), Vector3(-6.74, 0.56, -0.3), wainscot)
	add_box(stage_root, Vector3(0.52, 1.12, 11.2), Vector3(6.74, 0.56, -0.3), wainscot)
	add_box(stage_root, Vector3(14.2, 0.16, 0.56), Vector3(0.0, 4.32, -5.12), walnut)
	for px: float in [-6.45, -2.55, 2.55, 6.45]:
		add_box(stage_root, Vector3(0.32, 4.35, 0.34), Vector3(px, 2.18, -4.94), walnut)

	# Twin Sunlit Curtained Windows + Volumetric Sunbeams + Framed Kindle Isles Wall Map
	var win_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_curtained_window.png")
	var wmat := StandardMaterial3D.new()
	if win_tex != null:
		wmat.albedo_texture = win_tex
		wmat.emission_texture = win_tex
	wmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	wmat.emission_enabled = true
	wmat.emission = Color("#FFE2A6")
	wmat.emission_energy_multiplier = 0.55
	for wx: float in [-4.5, 4.5]:
		add_box(stage_root, Vector3(1.78, 1.46, 0.14), Vector3(wx, 2.38, -4.94), walnut)
		HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.54, 1.24), Vector3(wx, 2.38, -4.85), wmat)
		stage_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.15, -3.55), 1.35, 3.4, Vector3(22.0, -14.0 if wx < 0.0 else 14.0, 12.0), Color("#FFE4A6"), 0.12))
	# Framed Kindle Isles Map on West Wall + Baseline Explorer Furnishings (Study Desk, Bookcase, Wall Map & Lamp!)
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.42, 1.02), Vector3(-6.45, 2.32, -1.65), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/house_2f/map_kindle_isles.png"), Vector3(0.0, 90.0, 0.0))
	# Baseline Center North Wall Expedition Hearth Fireplace + Mantlepiece + Volcanic Landscape Painting
	var hearth_dark := make_px_mat("", Color("#1B1412"), Vector3.ONE, 0.95)
	var ember_mat := make_px_mat("", Color("#FF7424"), Vector3.ONE, 0.4, Color("#FF8E34"), 1.35, 0.0)
	add_box(stage_root, Vector3(2.46, 0.14, 1.02), Vector3(0.0, 0.07, -4.55), masonry)
	add_box(stage_root, Vector3(2.22, 1.36, 0.72), Vector3(0.0, 0.80, -4.68), masonry)
	add_box(stage_root, Vector3(1.16, 0.86, 0.42), Vector3(0.0, 0.56, -4.46), hearth_dark)
	add_cyl(stage_root, 0.10, 0.10, 0.78, 6, Vector3(0.0, 0.24, -4.44), walnut, Vector3(0.0, 0.0, 90.0))
	add_cyl(stage_root, 0.24, 0.34, 0.38, 7, Vector3(0.0, 0.42, -4.44), ember_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(2.44, 0.14, 0.84), Vector3(0.0, 1.54, -4.62), walnut)
	add_box(stage_root, Vector3(2.32, 0.06, 0.76), Vector3(0.0, 1.63, -4.62), bronze_mat)
	# Mantle keepsakes: twin brass candlesticks & amber crystal specimen
	for mx: float in [-0.88, 0.88]:
		add_cyl(stage_root, 0.07, 0.10, 0.22, 8, Vector3(mx, 1.76, -4.56), bronze_mat)
		add_cyl(stage_root, 0.04, 0.04, 0.16, 6, Vector3(mx, 1.94, -4.56), pillow_mat)
		add_cyl(stage_root, 0.04, 0.02, 0.08, 6, Vector3(mx, 2.05, -4.56), gold_mat, Vector3.ZERO, false)
	add_omni(stage_root, Vector3(0.0, 0.78, -3.95), Color("#FF9B3E"), 1.35, 5.2)
	add_box(stage_root, Vector3(1.88, 1.24, 0.10), Vector3(0.0, 2.78, -4.92), walnut)
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.66, 1.04), Vector3(0.0, 2.78, -4.85), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/posters/poster_triassic_volcano.png"))
	# Cozy Low Walnut Expedition Coffee Table centered on Persian Rug (with open Field Atlas & Amber Paperweight!)
	add_box(stage_root, Vector3(1.68, 0.10, 0.94), Vector3(0.0, 0.42, 0.48), walnut)
	add_box(stage_root, Vector3(1.58, 0.04, 0.84), Vector3(0.0, 0.48, 0.48), bronze_mat)
	for lx: float in [-0.70, 0.70]:
		for lz: float in [-0.34, 0.34]:
			add_box(stage_root, Vector3(0.10, 0.40, 0.10), Vector3(lx, 0.20, 0.48 + lz), walnut)
	add_box(stage_root, Vector3(0.52, 0.05, 0.36), Vector3(-0.24, 0.52, 0.48), pillow_mat)
	add_cyl(stage_root, 0.11, 0.14, 0.18, 8, Vector3(0.36, 0.59, 0.44), gold_mat)
	# Baseline East Explorer Study Desk + Field Journal + Warm Desk Lamp + Tall Bookshelf
	add_box(stage_root, Vector3(1.75, 0.72, 0.82), Vector3(4.55, 0.36, -1.85), walnut)
	add_box(stage_root, Vector3(1.84, 0.08, 0.88), Vector3(4.55, 0.76, -1.85), bronze_mat)
	add_box(stage_root, Vector3(0.46, 0.06, 0.34), Vector3(4.25, 0.83, -1.82), pillow_mat)
	add_cyl(stage_root, 0.14, 0.18, 0.34, 8, Vector3(5.05, 0.96, -1.92), gold_mat)
	add_omni(stage_root, Vector3(5.05, 1.28, -1.75), Color("#FFD274"), 1.05, 4.4)
	add_box(stage_root, Vector3(1.18, 1.72, 0.48), Vector3(5.85, 0.86, 0.55), walnut, Vector3(0.0, -90.0, 0.0))
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.04, 1.54), Vector3(5.59, 0.88, 0.55), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/house_1f/bookshelf_tall.png"), Vector3(0.0, -90.0, 0.0))
	# Framed East Wall Honor Banner balancing the West Wall Map
	HD2DEnvironment.add_quad_screen(stage_root, Vector2(1.26, 0.96), Vector3(6.45, 2.32, -1.65), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/dojo_honor_banner.png"), Vector3(0.0, -90.0, 0.0))
	# Cozy Reading Armchair & Low Oak Side Table with Lantern beside the Woven Rug
	add_box(stage_root, Vector3(1.12, 0.44, 0.96), Vector3(-4.85, 0.22, 0.72), quilt_mat)
	add_box(stage_root, Vector3(0.22, 0.96, 0.96), Vector3(-5.32, 0.48, 0.72), walnut)
	add_box(stage_root, Vector3(0.68, 0.52, 0.68), Vector3(-4.85, 0.26, -0.52), walnut)
	add_cyl(stage_root, 0.12, 0.15, 0.26, 8, Vector3(-4.85, 0.65, -0.52), gold_mat)
	add_omni(stage_root, Vector3(-4.85, 0.92, -0.45), Color("#FFD478"), 0.85, 3.6)
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/house_plant_triassic_fern.png")
	if fern_tex != null:
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(-5.85, 0.0, 3.15), 1.35)
		add_pixel_prop_sprite(stage_root, fern_tex, Vector3(5.85, 0.0, 3.15), 1.35)
	add_brazier(stage_root, Vector3(-5.85, 0.0, -4.15), Color("#FF9838"), 1.22)
	add_brazier(stage_root, Vector3(5.85, 0.0, -4.15), Color("#FF9838"), 1.22)

	# 2. Handcrafted Milestone Decor Props (grouped cleanly under Node3D roots for sync_milestone_unlocks!)
	# (a) Field Camp Bed (walnut frame, headboard, patchwork quilt & cream pillow)
	var bed_root := Node3D.new()
	bed_root.name = "Decor_CampBed"
	bed_root.position = Vector3(-4.2, 0.0, -3.2)
	stage_root.add_child(bed_root)
	add_box(bed_root, Vector3(2.26, 0.34, 1.28), Vector3(0.0, 0.17, 0.0), walnut)
	add_box(bed_root, Vector3(0.16, 1.05, 1.32), Vector3(-1.08, 0.52, 0.0), walnut)
	add_box(bed_root, Vector3(2.08, 0.24, 1.16), Vector3(0.04, 0.44, 0.0), quilt_mat)
	add_box(bed_root, Vector3(0.46, 0.16, 0.88), Vector3(-0.74, 0.60, 0.0), pillow_mat)
	_decor_meshes["camp_bed"] = bed_root

	# (b) Starter Plush Shelf (mahogany bookcase displaying dino_plushies_shelf.png!)
	var plush_root := Node3D.new()
	plush_root.name = "Decor_KindlonyPlushShelf"
	plush_root.position = Vector3(-1.85, 0.0, -4.35)
	stage_root.add_child(plush_root)
	add_box(plush_root, Vector3(1.42, 1.72, 0.54), Vector3(0.0, 0.86, 0.0), walnut)
	add_box(plush_root, Vector3(1.50, 0.12, 0.60), Vector3(0.0, 1.74, 0.0), bronze_mat)
	HD2DEnvironment.add_quad_screen(plush_root, Vector2(1.26, 1.54), Vector3(0.0, 0.88, 0.28), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/dino_plushies_shelf.png"))
	_decor_meshes["kindlony_plush"] = plush_root

	# (c) Excavated Fossil Mount (glass-and-brass specimen case displaying lab_amber_showcase_fossil.png!)
	var fos_root := Node3D.new()
	fos_root.name = "Decor_FossilPedestal"
	fos_root.position = Vector3(1.85, 0.0, -4.25)
	stage_root.add_child(fos_root)
	add_box(fos_root, Vector3(1.06, 0.78, 0.82), Vector3(0.0, 0.39, 0.0), walnut)
	add_box(fos_root, Vector3(1.14, 0.10, 0.88), Vector3(0.0, 0.82, 0.0), bronze_mat)
	var glass_m := StandardMaterial3D.new()
	glass_m.albedo_color = Color(0.96, 0.76, 0.34, 0.26)
	glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_box(fos_root, Vector3(0.90, 1.05, 0.66), Vector3(0.0, 1.38, 0.0), glass_m, Vector3.ZERO, false)
	var fos_tex := HD2DEnvironment.load_pixel_tex("res://assets/interiors/lab_amber_showcase_fossil.png")
	if fos_tex != null:
		add_pixel_prop_sprite(fos_root, fos_tex, Vector3(0.0, 0.88, 0.0), 0.96)
	add_omni(fos_root, Vector3(0.0, 1.45, 0.35), Color("#FFC248"), 1.05, 4.4)
	_decor_meshes["fossil_pedestal"] = fos_root

	# (d) Apex Crest Wall Rack (framed bronze-and-walnut gallery plaque!)
	var plaque_root := Node3D.new()
	plaque_root.name = "Decor_TrophyPlaque"
	plaque_root.position = Vector3(0.0, 2.52, -4.88)
	stage_root.add_child(plaque_root)
	add_box(plaque_root, Vector3(2.26, 1.34, 0.12), Vector3.ZERO, walnut)
	add_box(plaque_root, Vector3(2.14, 1.22, 0.14), Vector3(0.0, 0.0, 0.01), bronze_mat)
	HD2DEnvironment.add_quad_screen(plaque_root, Vector2(1.94, 1.06), Vector3(0.0, 0.0, 0.09), HD2DEnvironment.make_framed_poster_mat("res://assets/interiors/guild_crest_plaque.png"))
	_decor_meshes["trophy_plaque"] = plaque_root

	# (e) Golden Worldhearth Monument (stepped carved-masonry pedestal + radiant amber crystal & crown!)
	var stat_root := Node3D.new()
	stat_root.name = "Decor_ApexLegendStatue"
	stat_root.position = Vector3(4.2, 0.0, -3.4)
	stage_root.add_child(stat_root)
	add_cyl(stat_root, 0.72, 0.84, 0.26, 12, Vector3(0.0, 0.13, 0.0), masonry)
	add_cyl(stat_root, 0.48, 0.56, 0.96, 12, Vector3(0.0, 0.74, 0.0), walnut)
	add_cyl(stat_root, 0.54, 0.52, 0.12, 12, Vector3(0.0, 1.28, 0.0), bronze_mat)
	var crown_orb := add_cyl(stat_root, 0.28, 0.34, 0.62, 8, Vector3(0.0, 1.68, 0.0), gold_mat)
	_floating_nodes.append({ "node": crown_orb, "base_y": 1.68, "amp": 0.05, "speed": 2.4, "phase": 0.0 })
	add_omni(stat_root, Vector3(0.0, 1.85, 0.25), Color("#FFD258"), 1.25, 5.2)
	_decor_meshes["apex_legend_statue"] = stat_root

	# 3. Superboss Commemorative Cabin Decor & Jukebox Unlocks (detailed sculpted props!)
	var ivory_mat := make_px_mat("", Color("#F6EFE0"), Vector3.ONE, 0.55)
	for sb in SUPERBOSS_OUTPOST_UNLOCKS:
		var uid := str(sb["id"])
		var col := Color(str(sb["color"]))
		var pos: Vector3 = sb["pos"] as Vector3
		var sb_mat := make_px_mat("", col, Vector3.ONE, 0.42, col.lightened(0.15), 0.45, 0.25)
		var prop_node := Node3D.new()
		prop_node.name = "SuperbossOutpostProp_%s" % uid
		prop_node.position = pos
		stage_root.add_child(prop_node)
		if uid == "outpost_cynthia_piano":
			add_box(prop_node, Vector3(1.22, 0.34, 0.86), Vector3(0.0, 0.68, 0.0), sb_mat)
			add_box(prop_node, Vector3(1.06, 0.08, 0.26), Vector3(0.0, 0.58, 0.46), ivory_mat)
			for lx: float in [-0.48, 0.48]:
				add_cyl(prop_node, 0.05, 0.04, 0.54, 6, Vector3(lx, 0.27, 0.32), sb_mat)
				add_cyl(prop_node, 0.05, 0.04, 0.54, 6, Vector3(lx, 0.27, -0.32), sb_mat)
		elif uid == "outpost_kanto_banner" or uid == "outpost_dragon_standard":
			add_box(prop_node, Vector3(1.04, 0.10, 0.14), Vector3(0.0, 0.72, 0.0), bronze_mat)
			add_box(prop_node, Vector3(0.92, 1.32, 0.08), Vector3(0.0, 0.0, 0.0), sb_mat)
			add_box(prop_node, Vector3(0.76, 1.12, 0.10), Vector3(0.0, 0.0, 0.01), bronze_mat, Vector3.ZERO, false)
		else:
			add_cyl(prop_node, 0.34, 0.42, 0.68, 10, Vector3(0.0, 0.34, 0.0), walnut)
			add_cyl(prop_node, 0.38, 0.36, 0.08, 10, Vector3(0.0, 0.72, 0.0), bronze_mat)
			add_cyl(prop_node, 0.20, 0.24, 0.42, 8, Vector3(0.0, 0.98, 0.0), sb_mat)
			add_omni(prop_node, Vector3(0.0, 1.15, 0.15), col, 0.85, 3.6)
		prop_node.visible = false
		_superboss_decor_meshes[uid] = prop_node

	add_omni(stage_root, Vector3(0.0, 3.4, -0.8), Color("#FFE2A6"), 1.65, 11.5)
	spawn_player_at(Vector3(0.0, 0.0, 2.6), 3)

	_visitor_sprites["prof_ginkgo"] = spawn_character_3d("prof_ginkgo", Vector3(-2.6, 0.0, -0.8), 0, 1.50)
	_visitor_sprites["warden_taro"] = spawn_character_3d("warden_taro", Vector3(2.6, 0.0, -0.8), 0, 1.50)
	_visitor_sprites["rival_vex"] = spawn_character_3d("rival_vex", Vector3(0.0, 0.0, -2.2), 0, 1.50)


func sync_milestone_unlocks() -> Dictionary:
	## Automatically unlocks furniture, fossil mounts & NPC visitors from Paleodex & Apex Crest progress!
	var caught_cnt := 0
	var crest_cnt := 0
	if GameState != null:
		for raw_sp in GameState.paleodex.keys():
			var entry: Variant = GameState.paleodex[raw_sp]
			if entry is Dictionary and bool((entry as Dictionary).get("caught", false)):
				caught_cnt += 1
		crest_cnt = GameState.get_cleared_trials_count()

	unlocked_decor_ids.clear()
	active_visitor_ids.clear()
	for m in MILESTONE_UNLOCKS:
		var ok := caught_cnt >= int(m["dex_req"]) and crest_cnt >= int(m["crest_req"])
		var mid := str(m["id"])
		if ok:
			unlocked_decor_ids.append(mid)
			var vis := str(m["visitor"])
			if not vis.is_empty():
				active_visitor_ids.append(vis)
		if _decor_meshes.has(mid) and is_instance_valid(_decor_meshes[mid]):
			(_decor_meshes[mid] as Node3D).visible = ok

	for v_key in _visitor_sprites.keys():
		if is_instance_valid(_visitor_sprites[v_key]):
			(_visitor_sprites[v_key] as Sprite3D).visible = active_visitor_ids.has(str(v_key))

	# Sync Superboss Decor & Jukebox Unlocks from GameState.defeated_superbosses
	unlocked_superboss_decor_ids.clear()
	unlocked_jukebox_tracks.clear()
	for sb in SUPERBOSS_OUTPOST_UNLOCKS:
		var uid := str(sb["id"])
		var owned := GameState != null and GameState.is_outpost_superboss_unlock_owned(uid)
		if owned:
			unlocked_superboss_decor_ids.append(uid)
			unlocked_jukebox_tracks.append(str(sb["jukebox_track"]))
			if not unlocked_decor_ids.has(uid):
				unlocked_decor_ids.append(uid)
		if _superboss_decor_meshes.has(uid) and is_instance_valid(_superboss_decor_meshes[uid]):
			(_superboss_decor_meshes[uid] as Node3D).visible = owned

	if QuestManager != null:
		QuestManager.set_poi_flag("outpost_unlocked_decor", unlocked_decor_ids.duplicate())
		QuestManager.set_poi_flag("outpost_superboss_decor", unlocked_superboss_decor_ids.duplicate())
		QuestManager.set_poi_flag("outpost_jukebox_tracks", unlocked_jukebox_tracks.duplicate())
		QuestManager.set_poi_flag("outpost_active_visitors", active_visitor_ids.duplicate())
		if unlocked_decor_ids.size() >= 2:
			QuestManager.complete_quest("side_basalt_haven_outpost", false)

	outpost_milestones_synced.emit(unlocked_decor_ids.duplicate(), active_visitor_ids.duplicate())
	return {
		"caught_count": caught_cnt,
		"crest_count": crest_cnt,
		"unlocked_decor": unlocked_decor_ids.duplicate(),
		"superboss_decor": unlocked_superboss_decor_ids.duplicate(),
		"jukebox_tracks": unlocked_jukebox_tracks.duplicate(),
		"visitors": active_visitor_ids.duplicate(),
	}


static func get_superboss_unlock_display_name(unlock_id: String) -> String:
	var norm := unlock_id.strip_edges().to_lower()
	for sb in SUPERBOSS_OUTPOST_UNLOCKS:
		if str(sb["id"]) == norm:
			return "%s + Jukebox" % str(sb["label"])
	return unlock_id.replace("_", " ").capitalize()


func get_visitor_dialogue(visitor_id: String) -> String:
	match visitor_id.strip_edges().to_lower():
		"prof_ginkgo":
			return "Your Outpost is shaping up wonderfully! Those Paleodex entries are rewriting Mesozoic history."
		"warden_taro":
			return "Seeing our Basalt Crest mounted on your cabin wall brings a grin to this old smith's face!"
		"rival_vex":
			return "Not bad for a home base. Don't get too cozy—I'm already scouting the next Trial ahead of you."
		_:
			return "Welcome home to your Basalt Haven Outpost! Rest at the Camp Bed anytime to heal your squad."
