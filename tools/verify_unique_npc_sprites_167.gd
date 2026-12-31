extends Node

const OUT_GALLERY_PATH: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc/12_kindle_museum_volo.png"
const OUT_V167_PATH: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc/v167_kindle_museum_unique_npcs.png"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		printerr("[FAIL] ", label)


func _ready() -> void:
	await get_tree().process_frame
	_run.call_deferred()


func _run() -> void:
	print("=== VERIFY UNIQUE NPC SPRITES (v1.6.7) ===")

	# 1. Verify Volo & Alder bespoke sheets + portraits resolve directly
	var volo_sheet := BW2CharacterSprite.resolve_sheet_path("volo")
	var volo_port := BW2CharacterSprite.resolve_portrait_path("volo")
	var alder_sheet := BW2CharacterSprite.resolve_sheet_path("alder")
	var alder_port := BW2CharacterSprite.resolve_portrait_path("alder")
	var orin_sheet := BW2CharacterSprite.resolve_sheet_path("lorekeeper")
	var ginkgo_sheet := BW2CharacterSprite.resolve_sheet_path("prof_ginkgo")
	var taro_sheet := BW2CharacterSprite.resolve_sheet_path("warden_taro")

	_check(volo_sheet == "res://assets/characters/bw2/volo_walk.png" and ResourceLoader.exists(volo_sheet), "Volo resolves bespoke walk sheet: " + volo_sheet)
	_check(volo_port == "res://assets/characters/bw2/portraits/volo_portrait.png" and BW2CharacterSprite.load_portrait("volo") != null, "Volo resolves bespoke portrait: " + volo_port)
	_check(alder_sheet == "res://assets/characters/bw2/alder_walk.png" and ResourceLoader.exists(alder_sheet), "Alder resolves bespoke walk sheet: " + alder_sheet)
	_check(alder_port == "res://assets/characters/bw2/portraits/alder_portrait.png" and BW2CharacterSprite.load_portrait("alder") != null, "Alder resolves bespoke portrait: " + alder_port)
	_check(volo_sheet != orin_sheet and volo_sheet != ginkgo_sheet and orin_sheet != ginkgo_sheet, "Kindle Museum trio (Buckland, Basil, Volo) use 3 distinct sprite sheets")
	_check(alder_sheet != taro_sheet, "Champion Alder uses a distinct sprite sheet from Warden Monty")

	# 2. Unlock 10/10 Accord Seals + Post-game so Volo spawns beside Orin & Ginkgo in Kindle Museum
	GameState.reset_for_new_game(false)
	GameState.set_flag("epoch_council_cleared", true, false)
	GameState.add_item("flame_plate", 1)
	for bid in GameState.TRIPLE_BOSS_RECORD_ORDER:
		GameState.record_triple_boss_clear(str(bid), 42.0, ["ignisaur", "glacisaur", "aerorix"])

	var km_ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var km := km_ps.instantiate()
	add_child(km)
	for _i in range(6):
		await get_tree().process_frame

	# Inspect live Sprite3D textures inside Kindle Museum
	var npc_tex_map: Dictionary = {}
	var dup_found := false
	for spr in _collect_char_sprites(km):
		var sname := spr.name
		if sname.begins_with("Char3D_player"):
			continue
		var tpath := spr.texture.resource_path if spr.texture != null else ""
		print("  Museum NPC: ", sname, " -> ", tpath, " visible=", spr.visible)
		if spr.visible:
			if npc_tex_map.has(tpath):
				dup_found = true
				printerr("  DUPLICATE NPC TEXTURE IN MUSEUM: ", sname, " == ", npc_tex_map[tpath], " (", tpath, ")")
			npc_tex_map[tpath] = sname

	_check(npc_tex_map.size() >= 3, "Kindle Museum renders at least 3 visible NPC sprites (found %d)" % npc_tex_map.size())
	_check(not dup_found, "Zero duplicate NPC sprites in Kindle Museum")

	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(1152, 720)
		for _f in range(6):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			img.save_png(OUT_GALLERY_PATH)
			img.save_png(OUT_V167_PATH)
			print("CAPTURED: ", OUT_V167_PATH)

	print("=== UNIQUE NPC SPRITES SUMMARY: %d passed / %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _collect_char_sprites(node: Node) -> Array[Sprite3D]:
	var out: Array[Sprite3D] = []
	if node is Sprite3D:
		var sp := node as Sprite3D
		if sp.name.begins_with("Char3D_") or sp.name.contains("Volo") or sp.name.contains("Basil"):
			out.append(sp)
	for ch in node.get_children():
		out.append_array(_collect_char_sprites(ch))
	return out
