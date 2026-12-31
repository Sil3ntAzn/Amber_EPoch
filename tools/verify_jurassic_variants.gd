extends Node

func _ready() -> void:
	call_deferred("_test")

func _test() -> void:
	var sheet := Image.create(768, 480, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#b7cbd0"))
	var checked := 0
	var errors := []
	var cases := ["pyrodon", "tidalyx", "verdalo", "velorix", "resinmaw", "tricerock", "pteravolt", "microrapt", "ankylith", "amberglow"]
	for id in GameState.SPECIES_BASE_DATA:
		if FusionSpriteBuilder.FossilArt.original(id) and not cases.has(id):
			cases.append(id)
	for id in cases:
		for forward in [true, false]:
			var partner := "aggron" if checked % 4 == 0 else "velorix"
			var head: String = id if forward else partner
			var body: String = partner if forward else id
			var mon := {"is_fused": true, "head_species_id": head, "body_species_id": body, "selected_sprite_key": "reference:0"}
			var options := FusionSpriteBuilder.get_available_sprites(mon)
			if options.size() != 2 or FusionSpriteBuilder.resolve_effective_sprite_key(mon) != "procedural_reference":
				errors.append("Gallery " + head + "." + body)
			var last: Image = null
			for style in ["badass", "reference"]:
				var vis := FusionSpriteBuilder.build_fusion_visual(head, body, false, "", style)
				var tex: Texture2D = vis.get("texture")
				if tex == null or tex.get_size() != Vector2(96, 96):
					errors.append("Missing " + head + "." + body)
					continue
				var img := tex.get_image()
				if not img.get_used_rect().has_area() or (last != null and img.get_data() == last.get_data()):
					errors.append("Blank or duplicate " + head + "." + body)
				if checked < 40:
					sheet.blend_rect(img, Rect2i(0, 0, 96, 96), Vector2i(checked % 8, checked / 8) * 96)
				last = img
				checked += 1
	if FusionSpriteBuilder.is_jurassic_pair("audino", "aggron"):
		errors.append("Unrelated pair changed")
	sheet.save_png("user://crests.png")
	print("JURASSIC VARIANTS: ", checked, " rendered, ", errors.size(), " issues ", errors.slice(0, 8))
	get_tree().quit(0 if errors.is_empty() else 1)
