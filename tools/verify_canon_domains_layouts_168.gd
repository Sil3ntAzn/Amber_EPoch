extends Node

const CanonDomainAssemblerScript := preload("res://scripts/world/canon_domain_assembler.gd")
const DOMAIN_SCENE_PATH := "res://scenes/overworld/CanonLegendaryDomain.tscn"
const QC_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		printerr("[FAIL] ", label)


func _count_box_meshes(root: Node) -> int:
	var n := 0
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh is BoxMesh:
			n += 1
	for ch in root.get_children():
		n += _count_box_meshes(ch)
	return n


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(1152, 720)
	var domain_ps := load(DOMAIN_SCENE_PATH) as PackedScene
	_check(domain_ps != null, "CanonLegendaryDomain.tscn loaded")
	if domain_ps == null:
		get_tree().quit(1)
		return

	var specs: Array[Dictionary] = [
		{ "id": "arceus",   "entry": "v168_01_hall_of_origin_arceus_entry.png",  "gallery": "15_canon_domain_arceus.png", "climax": "v168_07_hall_of_origin_arceus_climax.png" },
		{ "id": "mew",      "entry": "v168_02_faraway_island_mew_entry.png",     "gallery": "16_canon_domain_mew.png",    "climax": "v168_08_faraway_island_mew_climax.png" },
		{ "id": "rayquaza", "entry": "v168_03_sky_pillar_rayquaza_entry.png",    "gallery": "", "climax": "" },
		{ "id": "mewtwo",   "entry": "v168_04_cerulean_cave_mewtwo_entry.png",   "gallery": "", "climax": "" },
		{ "id": "groudon",  "entry": "v168_05_cave_of_origin_groudon_entry.png", "gallery": "", "climax": "" },
		{ "id": "giratina", "entry": "v168_06_distortion_world_giratina_entry.png", "gallery": "", "climax": "" },
	]

	for spec in specs:
		var sid := str(spec["id"])
		GameState.reset_for_new_game(false)
		GameState.party = [GameState.create_creature("kindlony", 75)]
		GameState.pending_legendary_id = sid
		GameState.pending_legendary_level = 80
		var dom := domain_ps.instantiate() as CanonDomainAssemblerScript
		dom.launch_battle_on_complete = false
		add_child(dom)
		for _f in range(6):
			await get_tree().process_frame
		if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
			HUDToastManager.dismiss_all()
		for _f in range(3):
			await get_tree().process_frame

		var boxes := _count_box_meshes(dom)
		var bg_ok := is_instance_valid(dom._backdrop_mesh)
		var props_ok := dom.get_spawned_prop_count() >= 3
		_check(boxes == 0 and bg_ok and props_ok, "%s entry: boxes=%d bg=%s props=%d arch=%s" % [
			sid, boxes, str(bg_ok), dom.get_spawned_prop_count(), dom._resolve_visual_domain_archetype(dom.floor_layout)
		])

		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img != null and not img.is_empty():
				img.save_png("%s/%s" % [QC_DIR, str(spec["entry"])])
				var gal := str(spec["gallery"])
				if not gal.is_empty():
					img.save_png("%s/%s" % [QC_DIR, gal])
				print("CAPTURED: ", str(spec["entry"]))

		var clx := str(spec["climax"])
		if not clx.is_empty():
			var pre_t := dom.get_materialized_tile_count()
			await dom.trigger_canon_grand_entrance({
				"fast_mode": true,
				"skip_battle_launch": true,
				"force_shiny": false,
				"on_climax_capture": func() -> void:
					if DisplayServer.get_name() != "headless":
						await RenderingServer.frame_post_draw
						var cimg := get_viewport().get_texture().get_image()
						if cimg != null and not cimg.is_empty():
							cimg.save_png("%s/%s" % [QC_DIR, clx])
							print("CAPTURED CLIMAX: ", clx)
			})
			var post_t := dom.get_materialized_tile_count()
			_check(post_t > pre_t, "%s stepping tiles materialized (%d -> %d)" % [sid, pre_t, post_t])

		dom.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	print("=== CANON DOMAIN LAYOUT OVERHAUL SUMMARY: %d passed / %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
