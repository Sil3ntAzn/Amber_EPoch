extends Node

const CanonDomainAssemblerScript := preload("res://scripts/world/canon_domain_assembler.gd")
const DOMAIN_SCENE_PATH := "res://scenes/overworld/CanonLegendaryDomain.tscn"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: 19 CANONICAL 1-FOR-1 LEGENDARY BIOMES VERIFICATION ===")

	var domain_ps := load(DOMAIN_SCENE_PATH) as PackedScene
	_check(domain_ps != null, "CanonLegendaryDomain.tscn loads cleanly")
	if domain_ps == null:
		get_tree().quit(1)
		return

	var targets: Array[Dictionary] = [
		{ "id": "groudon",   "dex": 383, "shiny": false },
		{ "id": "kyogre",    "dex": 382, "shiny": false },
		{ "id": "dialga",    "dex": 483, "shiny": false },
		{ "id": "palkia",    "dex": 484, "shiny": false },
		{ "id": "lugia",     "dex": 249, "shiny": false },
		{ "id": "ho_oh",     "dex": 250, "shiny": false },
		{ "id": "articuno",  "dex": 144, "shiny": false },
		{ "id": "zapdos",    "dex": 145, "shiny": false },
		{ "id": "moltres",   "dex": 146, "shiny": false },
		{ "id": "reshiram",  "dex": 643, "shiny": false },
		{ "id": "zekrom",    "dex": 644, "shiny": false },
		{ "id": "kyurem",    "dex": 646, "shiny": false },
		{ "id": "regirock",  "dex": 377, "shiny": false },
		{ "id": "regice",    "dex": 378, "shiny": false },
		{ "id": "registeel", "dex": 379, "shiny": false },
		{ "id": "regigigas", "dex": 486, "shiny": false },
		{ "id": "deoxys",    "dex": 386, "shiny": false },
		{ "id": "darkrai",   "dex": 491, "shiny": false },
		{ "id": "rotom",     "dex": 479, "shiny": false },
	]

	for spec in targets:
		var sid := str(spec["id"])
		var expected_dex := int(spec["dex"])
		var out_path := "res://_visual_check/canon_19_%s.png" % sid

		GameState.reset_for_new_game(false)
		GameState.party = [GameState.create_creature("kindlony", 70)]
		GameState.pending_legendary_level = 70
		await GameState.enter_canon_legendary_domain(
			sid,
			"res://scenes/overworld/sparkcrag_city.tscn",
			Vector2(180.0, 210.0),
			Vector2.DOWN,
			false
		)

		var dom := domain_ps.instantiate() as CanonDomainAssemblerScript
		dom.launch_battle_on_complete = false
		add_child(dom)
		for _f in range(4):
			await get_tree().process_frame

		var hud_vis_during := [true]
		var dlg_vis_during := [false]
		var bctx := await dom.trigger_canon_grand_entrance({
			"fast_mode": true,
			"skip_battle_launch": true,
			"force_shiny": bool(spec["shiny"]),
			"on_climax_capture": func() -> void:
				hud_vis_during[0] = is_instance_valid(dom._hud_layer) and dom._hud_layer.visible
				dlg_vis_during[0] = is_instance_valid(dom._hd2d_dialogue_box) and dom._hd2d_dialogue_box.visible
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					var img := get_viewport().get_texture().get_image()
					if img != null:
						img.save_png(out_path)
		})

		var boxes := _count_box_meshes(dom)
		var b_spr := dom.boss_sprite
		var sh := b_spr.get_node_or_null("ContactShadow") as Sprite3D if is_instance_valid(b_spr) else null
		var grounded_ok := (
			is_instance_valid(b_spr)
			and b_spr.texture != null
			and b_spr.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST
			and b_spr.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y
			and sh != null
			and sh.axis == Vector3.AXIS_Y
			and absf(sh.position.y - 0.02) < 0.01
		)
		var cry_path := "res://assets/audio/cries/cry_%d.ogg" % expected_dex
		var cry_st := ResourceLoader.load(cry_path) as AudioStream if ResourceLoader.exists(cry_path) else null
		var cry_noloop := (cry_st != null and (not (cry_st is AudioStreamOggVorbis) or not (cry_st as AudioStreamOggVorbis).loop))
		var cry_ok := (dom.last_played_cry_dex_id == expected_dex and dom.last_played_cry_source == ("cry_%d.ogg" % expected_dex) and cry_noloop)
		var bg_ok := is_instance_valid(dom._backdrop_mesh)
		var props_ok := dom.get_spawned_prop_count() >= 3

		_check(
			boxes == 0 and grounded_ok and cry_ok and bg_ok and props_ok and not bool(hud_vis_during[0]) and bool(dlg_vis_during[0]) and str(bctx.get("species_id", "")) == sid,
			"%s (#%d — %s): boxes=%d, props=%d, cry=%s, grounded=%s" % [sid.capitalize(), expected_dex, dom.domain_name, boxes, dom.get_spawned_prop_count(), dom.last_played_cry_source, str(grounded_ok)],
			"boxes=%d grounded=%s cry=%s(%d,noloop=%s) bg=%s props=%d hud=%s dlg=%s" % [boxes, str(grounded_ok), dom.last_played_cry_source, dom.last_played_cry_dex_id, str(cry_noloop), str(bg_ok), dom.get_spawned_prop_count(), str(hud_vis_during[0]), str(dlg_vis_during[0])]
		)

		dom.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	print("CANON 19 BIOMES SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _count_box_meshes(root: Node) -> int:
	var c := 0
	if root is MeshInstance3D and (root as MeshInstance3D).mesh is BoxMesh:
		c += 1
	for ch in root.get_children():
		c += _count_box_meshes(ch)
	return c
