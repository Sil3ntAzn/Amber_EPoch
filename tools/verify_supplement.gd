extends Node

const Pack := preload("res://systems/sprite_supplement.gd")
var failures := 0

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	Pack.ensure_loaded()
	var slugs := {}
	for record in GameState.get_national_paleodex_catalog():
		var n := str(int(Pack.catalog.ids.get(record.id,0)))
		slugs[n] = record.id
		if Pack.catalog.forms.has(n):
			slugs[str(int(Pack.catalog.forms[n]))] = record.id
	var count := 0
	var missing := 0
	var preview := TextureRect.new()
	var active := TextureRect.new()
	var hashes := {}
	for group in Pack.catalog.options:
		var ids := []
		for n in group.split("."):
			if slugs.has(n):
				ids.append(slugs[n])
		if ids.size() != group.count(".")+1:
			missing += Pack.catalog.options[group].size()
			continue
		var mon := {"species_id":ids[0]}
		if ids.size() == 2:
			mon.merge({"is_fused":true, "head_species_id":ids[0], "body_species_id":ids[1]})
		elif ids.size() == 3:
			mon.merge({"is_triple_fused":true,"triple_species_ids":ids})
		var options := FusionSpriteBuilder.get_available_sprites(mon)
		var available := {}
		for opt in options:
			available[opt.key] = opt
		for row in Pack.catalog.options[group]:
			var key: String = "pack:" + row[0]
			if not available.has(key):
				fail("missing %s %s" % [key,ids])
				continue
			preview.texture = null
			active.texture = null
			FusionSpriteBuilder.apply_sprite_option(preview,mon,available[key])
			mon.selected_sprite_key = key
			FusionSpriteBuilder.apply_creature_visual(active,mon)
			if not active.texture or active.texture != preview.texture or active.texture.get_size() != Vector2(96,96):
				fail("render " + key)
				continue
			var img := active.texture.get_image()
			if not img.get_used_rect().has_area():
				fail("blank " + key)
			img.convert(Image.FORMAT_RGBA8)
			var digest := img.get_data().hex_encode().sha256_text()
			if hashes.has(digest):
				fail("duplicate " + key + " " + hashes[digest])
			hashes[digest] = key
			count += 1
	preview.free()
	active.free()
	print("SUPPLEMENT ",count," rendered & reselected, ",missing," unbound, ",failures," issues")
	get_tree().quit(0 if failures == 0 and count == 10492 and missing == 845 else 1)

func fail(reason: String) -> void:
	failures += 1
	if failures < 30:
		print("FAIL ",reason)
