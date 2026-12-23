extends Node

## Live-GPU Visual QC & Assertions for the AAA HD-2D Item Overhaul
## Captures 7 screenshots in _visual_check/hd2d_items/ and verifies 0 3D geometric item meshes!

const OUT_DIR := "res://_visual_check/hd2d_items"
var _pass_cnt: int = 0
var _fail_cnt: int = 0


func _assert_ok(cond: bool, msg: String) -> void:
	if cond:
		_pass_cnt += 1
		print("[PASS] %s" % msg)
	else:
		_fail_cnt += 1
		push_error("[FAIL] %s" % msg)
		print("[FAIL] %s" % msg)


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await _wait_frames(4)
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var out_p := abs_dir.path_join(filename)
	img.save_png(out_p)
	print("[SNAP] Saved %s (%dx%d)" % [out_p, img.get_width(), img.get_height()])


func _ready() -> void:
	call_deferred("_run_all")


func _seed_inventory() -> void:
	GameState.trainer_name = "Scout"
	GameState.party = [GameState.create_creature("kindlony", 32), GameState.create_creature("finnyx", 30)]
	GameState.currency = 99999
	GameState.cleared_apex_trials = [
		"trial_1", "trial_2", "trial_3", "trial_4",
		"trial_5", "trial_6", "trial_7", "trial_8",
	]
	GameState.main_story_act = 3
	for iid: String in [
		"potion", "super_potion", "hyper_potion", "max_potion", "full_restore", "full_heal",
		"antidote", "revive", "max_revive", "amber_elixir", "rare_candy", "exp_candy_xl",
		"escape_rope", "repel", "hp_up", "protein", "iron", "calcium", "zinc", "carbos",
		"poke_ball", "great_ball", "ultra_ball", "master_ball", "quick_ball", "dusk_ball", "luxury_ball",
		"amber_sitrus_berry", "oran_sap_berry", "frost_cheri_berry", "sweet_amber_honey", "lum_amber_berry",
		"leftovers", "life_orb", "focus_sash", "assault_vest", "choice_band", "choice_specs", "choice_scarf",
		"rocky_helmet", "heavy_duty_boots", "scope_lens", "eviolite", "amber_heart", "primal_fang",
		"chrono_capacitor", "aegis_root", "apex_fang_lens", "chrono_treads", "volcanic_carapace",
		"storm_capacitor", "sovereign_heart",
		"ammonite_coil_fossil", "tyrant_skull_fossil", "amber_claw_fossil", "focus_fossil",
		"shiny_charm", "dna_splicers", "bicycle", "running_shoes", "good_paleo_rod", "amber_gourd_pail",
		"grand_accord_crown", "bone_flute", "fossilized_sap_chunk",
	]:
		GameState.add_item(iid, 3)
	for tm_id: String in ["tm_flamethrower", "tm_surf", "tm_thunderbolt", "tm_ice_beam", "tm_earthquake", "tm_dragon_pulse", "tm_flash_cannon", "tm_shadow_ball", "tm_moonblast"]:
		GameState.grant_tm(tm_id, "qc_seed", tm_id, false)


func _run_all() -> void:
	_seed_inventory()

	# 1. Verify all 6 Phase-5 Fused Relics & key HD-2D item icons resolve with non-null 32x32 textures
	for req_id: String in ["potion", "leftovers", "focus_sash", "running_shoes", "tide_raft", "aegis_root", "apex_fang_lens", "chrono_treads", "volcanic_carapace", "storm_capacitor", "sovereign_heart", "tm_flamethrower"]:
		var p := HD2DMenuIcons.get_item_icon_path(req_id)
		var t := HD2DMenuIcons.get_item_preview_icon(req_id, "RELICS")
		_assert_ok(not p.is_empty() and t != null and t.get_width() >= 24, "HD-2D icon resolved >=24px: %s -> %s" % [req_id, p])

	# 2. Capture BagUI (Medicine, Held Relics, Fossils & TMs) over a dark backdrop
	var bg_cl := CanvasLayer.new()
	bg_cl.layer = 1
	var bg_rect := ColorRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.color = Color("#12151E")
	bg_cl.add_child(bg_rect)
	add_child(bg_cl)

	var bag := BagPopup.new()
	add_child(bag)
	await _wait_frames(4)
	bag.active_pocket = 0
	bag._refresh_all()
	await _snap("01_bag_medicine_hd2d.png")

	bag.active_pocket = 3
	bag._refresh_all()
	await _snap("02_bag_held_relics_hd2d.png")

	bag.active_pocket = 4
	bag._refresh_all()
	await _snap("03_bag_fossils_tms_hd2d.png")

	bag.queue_free()
	await _wait_frames(2)

	# 3. Capture Tech-Mart ShopUI
	var shop := TradingPostShopPopup.new()
	add_child(shop)
	await _wait_frames(4)
	await _snap("04_shop_techmart_hd2d.png")
	shop.queue_free()
	bg_cl.queue_free()
	await _wait_frames(2)

	# 4. Capture 3D HD-2D Overworld Item Props Showcase (ZERO 3D geometric meshes on RelicChest / TMCapsule / AmbushItemBall / Pickups!)
	var stage3d := Node3D.new()
	add_child(stage3d)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#86C2E8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#FFEBD0")
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_node.environment = env
	stage3d.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	sun.light_color = Color("#FFF0D2")
	sun.light_energy = 1.15
	stage3d.add_child(sun)

	var gnd := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(18.0, 12.0)
	gnd.mesh = pm
	gnd.material_override = HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#6A8454"), Vector3(9.0, 6.0, 1.0), 0.92, true)
	stage3d.add_child(gnd)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 3.6, 7.6)
	cam.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	cam.fov = 38.0
	stage3d.add_child(cam)
	cam.current = true

	# Spawn RelicChest (closed + open), TMCapsule, AmbushItemBall, and 6 HD-2D Overworld Item Billboards!
	var chest_closed := RelicChest.new()
	chest_closed.relic_id = "leftovers"
	chest_closed.chest_id = "qc_chest_closed"
	chest_closed.position = Vector3(-3.4, 0.0, -1.0)
	stage3d.add_child(chest_closed)

	var chest_open := RelicChest.new()
	chest_open.relic_id = "life_orb"
	chest_open.chest_id = "qc_chest_open"
	chest_open.position = Vector3(-1.4, 0.0, -1.0)
	stage3d.add_child(chest_open)
	chest_open.is_collected = true
	chest_open._apply_visual_state()

	var tm_cap := TMCapsule.new()
	tm_cap.tm_id = "tm_thunderbolt"
	tm_cap.capsule_id = "qc_tm_capsule"
	tm_cap.position = Vector3(0.8, 0.0, -1.0)
	stage3d.add_child(tm_cap)

	var ambush := AmbushItemBall.new()
	ambush.ambush_id = "qc_ambush_ball"
	ambush.position = Vector3(2.8, 0.0, -1.0)
	stage3d.add_child(ambush)

	# Assert ZERO MeshInstance3D geometry children inside RelicChest, TMCapsule, and AmbushItemBall!
	var geom_count := 0
	for nd: Node in [chest_closed, tm_cap, ambush]:
		for ch in nd.get_children():
			if ch is MeshInstance3D:
				geom_count += 1
				print("[GEOM-ERR] Found MeshInstance3D %s inside %s" % [ch.name, nd.name])
	_assert_ok(geom_count == 0, "RelicChest, TMCapsule, and AmbushItemBall contain 0 primitive MeshInstance3D geometry")

	# Front row: 7 distinct HD-2D overworld pickup categories + Flute + Odd Keystone
	var front_items: Array[Dictionary] = [
		{ "tex": "res://assets/sprites/items/overworld_hd2d/item_ball_amber.png",    "x": -3.6, "px": 0.025 },
		{ "tex": "res://assets/sprites/items/overworld_hd2d/item_ball_pokeball.png", "x": -2.4, "px": 0.025 },
		{ "tex": "res://assets/sprites/items/overworld_hd2d/item_potion_flask.png",  "x": -1.2, "px": 0.025 },
		{ "tex": "res://assets/sprites/items/overworld_hd2d/item_berry_basket.png",  "x":  0.0, "px": 0.026 },
		{ "tex": "res://assets/sprites/items/overworld_hd2d/item_fossil_amber.png",  "x":  1.2, "px": 0.025 },
		{ "tex": "res://assets/sprites/items/overworld_hd2d/item_key_reliquary.png", "x":  2.4, "px": 0.025 },
		{ "tex": "res://assets/sprites/items/overworld_hd2d/item_odd_keystone.png",  "x":  3.6, "px": 0.025 },
	]
	for fi in front_items:
		var sp := Sprite3D.new()
		sp.texture = HD2DEnvironment.load_pixel_tex(str(fi["tex"]))
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = false
		sp.pixel_size = float(fi["px"])
		sp.position = Vector3(float(fi["x"]), 0.45, 1.35)
		stage3d.add_child(sp)
		_assert_ok(sp.texture != null, "Loaded overworld HD-2D billboard: %s" % str(fi["tex"]))

	await _snap("05_overworld_hd2d_item_props.png")
	stage3d.queue_free()
	await _wait_frames(2)

	# 5. Capture Live KindleMuseum (East Wing Arceus Plates Exhibit + Antiquarian Case — ZERO neon boxes or SphereMesh!)
	var mus_ps := ResourceLoader.load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	if mus_ps != null:
		var mus := mus_ps.instantiate()
		add_child(mus)
		await _wait_frames(8)
		# Verify ArceusPlatesExhibit has 5 HD-2D Sprite3D plates and Antiquarian display core is Sprite3D
		var plate_sprites := 0
		var apex_ex := mus.get("arceus_plates_exhibit") as Node3D
		if apex_ex != null:
			for ch in apex_ex.get_children():
				if ch is Sprite3D and ch.name.begins_with("ArceusPlateSprite_"):
					plate_sprites += 1
		_assert_ok(plate_sprites == 5, "KindleMuseum ArceusPlatesExhibit renders 5 HD-2D Sprite3D plates (found %d)" % plate_sprites)
		var ant_npc = mus.get("antiquarian_npc")
		_assert_ok(ant_npc != null and (ant_npc.get("display_orb_mesh") is Sprite3D), "RelicAntiquarianNPC display case uses HD-2D Sprite3D reliquary")
		await _snap("06_kindle_museum_hd2d_items.png")
		mus.queue_free()
		await _wait_frames(2)

	# 6. Capture Live Tech-Mart Interior (stocked 96x72 HD-2D walnut shelves + Poké/Great/Ultra Ball trio + Bargain Island!)
	var mart_ps := ResourceLoader.load("res://overworld/interiors/tech_mart_interior.tscn") as PackedScene
	if mart_ps != null:
		var mart := mart_ps.instantiate()
		add_child(mart)
		await _wait_frames(10)
		await _snap("07_techmart_interior_hd2d_items.png")
		mart.queue_free()
		await _wait_frames(2)

	print("=== HD-2D ITEMS QC SUMMARY: %d PASS, %d FAIL ===" % [_pass_cnt, _fail_cnt])
	get_tree().quit(0 if _fail_cnt == 0 else 1)
