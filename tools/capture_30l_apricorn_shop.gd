extends Node

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30l_apricorn_craft_shop.png"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.wallet = 4500
	GameState.bag["white_apricorn"] = 3
	GameState.bag["red_apricorn"] = 2
	GameState.bag["blue_apricorn"] = 4
	GameState.bag["black_apricorn"] = 2
	GameState.bag["pink_apricorn"] = 1
	GameState.bag["green_apricorn"] = 3
	GameState.bag["yellow_apricorn"] = 2
	var shop := ApricornCraftShopPopup.new()
	add_child(shop)
	for _f in range(6):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved 30l_apricorn_craft_shop.png (%dx%d) | balls=%s" % [img.get_width(), img.get_height(), str(shop.get_displayed_ball_ids())])
	shop.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
