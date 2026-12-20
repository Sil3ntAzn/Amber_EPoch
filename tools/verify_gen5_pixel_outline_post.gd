extends Node

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	var passed := [0]
	var failed := [0]

	var check := func(ok: bool, msg: String) -> void:
		if ok:
			passed[0] = int(passed[0]) + 1
			print("[PASS] %s" % msg)
		else:
			failed[0] = int(failed[0]) + 1
			push_error("[FAIL] %s" % msg)

	# 0. Verify automatic 16x16 pixel-grain fallback on opaque untextured 3D primitives (and glass/emissive guard!)
	var test_mesh := MeshInstance3D.new()
	test_mesh.mesh = BoxMesh.new()
	var flat_mat := StandardMaterial3D.new()
	flat_mat.albedo_color = Color("#8C7A6B")
	test_mesh.material_override = flat_mat
	var glass_mesh := MeshInstance3D.new()
	glass_mesh.mesh = BoxMesh.new()
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mesh.material_override = glass_mat
	add_child(test_mesh)
	add_child(glass_mesh)
	await get_tree().process_frame
	check.call(
		flat_mat.albedo_texture != null and flat_mat.uv1_triplanar and flat_mat.uv1_scale == Vector3(0.5, 0.5, 0.5),
		"PixelArtEnforcer auto-applies 16x16 triplanar pixel grain to opaque untextured 3D primitives"
	)
	check.call(
		glass_mat.albedo_texture == null,
		"PixelArtEnforcer preserves clean alpha on transparent 3D glass/decal materials"
	)
	test_mesh.queue_free()
	glass_mesh.queue_free()
	await get_tree().process_frame

	# 0b. Verify Sprite3D contact shadow grounding (upright prop gets BILLBOARD_FIXED_Y + ContactShadow; spherical UI icon skipped)
	var prop_sp := Sprite3D.new()
	prop_sp.name = "TestPrehistoricFern"
	var dummy_img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	dummy_img.fill(Color("#389648"))
	prop_sp.texture = ImageTexture.create_from_image(dummy_img)
	prop_sp.centered = false
	prop_sp.pixel_size = 0.03
	prop_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	var wall_sp := Sprite3D.new()
	wall_sp.name = "WallPainting"
	wall_sp.texture = prop_sp.texture
	wall_sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	var icon_sp := Sprite3D.new()
	icon_sp.name = "AlertIcon"
	icon_sp.texture = prop_sp.texture
	icon_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(prop_sp)
	add_child(wall_sp)
	add_child(icon_sp)
	await get_tree().process_frame
	await get_tree().process_frame
	var sh_node := prop_sp.get_node_or_null("ContactShadow") as Sprite3D
	check.call(
		prop_sp.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y and sh_node != null and sh_node.axis == Vector3.AXIS_Y and not sh_node.has_node("ContactShadow"),
		"PixelArtEnforcer auto-grounds upright Sprite3D with BILLBOARD_FIXED_Y & flat AXIS_Y ContactShadow"
	)
	check.call(
		icon_sp.billboard == BaseMaterial3D.BILLBOARD_ENABLED and not icon_sp.has_node("ContactShadow") and wall_sp.billboard == BaseMaterial3D.BILLBOARD_DISABLED and not wall_sp.has_node("ContactShadow"),
		"PixelArtEnforcer leaves spherical BILLBOARD_ENABLED icons & wall-mounted BILLBOARD_DISABLED art unshadowed"
	)
	prop_sp.queue_free()
	wall_sp.queue_free()
	icon_sp.queue_free()
	await get_tree().process_frame

	GameState.reset_for_new_game(false)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.party = [GameState.create_creature("kindlony", 32)]

	# 1. Basalt Haven (HD2DOverworldStage)
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate()
	add_child(bh)
	for _i in range(8):
		await get_tree().process_frame
	var ov_stage := bh.get_node_or_null("HD2DOverworldStage")
	var ov_layer := ov_stage.get_node_or_null("Gen5PixelOutlineLayer") as CanvasLayer if ov_stage != null else null
	var ov_rect := ov_layer.get_node_or_null("Gen5PixelOutlineRect") as ColorRect if ov_layer != null else null
	var ov_mat := ov_rect.material as ShaderMaterial if ov_rect != null else null
	check.call(ov_layer != null and ov_layer.layer == -1 and ov_mat != null, "HD2DOverworldStage mounts Gen5PixelOutlineLayer at layer=-1")
	if ov_mat != null:
		var tr: Vector2 = ov_mat.get_shader_parameter("target_resolution") as Vector2
		check.call(absf(tr.x - 480.0) < 0.1 and absf(tr.y - 300.0) < 0.1, "Aspect-matched 16:10 target_resolution is (480, 300) — got %s" % str(tr))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://_visual_check/gen5_post_basalt_haven.png")
	bh.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 2. Valencius Lab Interior (HD2DInteriorStage)
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate()
	add_child(lab)
	for _i in range(8):
		await get_tree().process_frame
	var lab_layer := lab.find_child("Gen5PixelOutlineLayer", true, false) as CanvasLayer
	check.call(lab_layer != null and lab_layer.layer == -1, "HD2DInteriorStage mounts Gen5PixelOutlineLayer at layer=-1")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://_visual_check/gen5_post_valencius_lab.png")
	lab.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 3. Battle Arena (HD2DBattleStage)
	GameState.pending_battle_context = {
		"mode": "wild",
		"species_id": "pyrotitan",
		"level": 40,
		"habitat_id": "volcanic_caldera",
		"arena_theme": "volcanic_caldera",
	}
	var ba_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var ba := ba_ps.instantiate()
	add_child(ba)
	for _i in range(10):
		await get_tree().process_frame
	var ba_stage := ba.get_node_or_null("HD2DBattleStage")
	var ba_layer := ba_stage.get_node_or_null("Gen5PixelOutlineLayer") as CanvasLayer if ba_stage != null else null
	check.call(ba_layer != null and ba_layer.layer == -1, "HD2DBattleStage mounts Gen5PixelOutlineLayer at layer=-1")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://_visual_check/gen5_post_battle_arena.png")
	ba.queue_free()
	await get_tree().process_frame

	print("GEN5 PIXEL OUTLINE SUMMARY: %d passed | %d failed" % [int(passed[0]), int(failed[0])])
	get_tree().quit(0 if int(failed[0]) == 0 else 1)
