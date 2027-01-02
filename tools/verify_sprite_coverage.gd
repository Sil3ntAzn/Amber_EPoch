extends Node

var errors: Array[String] = []
var preview := TextureRect.new()
var actual := TextureRect.new()
var samples: Array[Image] = []

func _ready() -> void:
	call_deferred("run")

func inspect(mon: Dictionary, id: String, show_art: bool = false, show_original: bool = false) -> void:
	var options := FusionSpriteBuilder.get_available_sprites(mon)
	var hashes := {}
	var reference := false
	var base: Image
	var last: Image
	for opt in options:
		preview.texture = null
		FusionSpriteBuilder.apply_sprite_option(preview, mon, opt)
		if preview.texture == null:
			errors.append(id + " missing " + opt.key)
			continue
		var img := preview.texture.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_used_rect().has_area():
			hashes[hash(img.get_data())] = true
		mon.selected_sprite_key = opt.key
		actual.texture = null
		FusionSpriteBuilder.apply_creature_visual(actual, mon)
		if actual.texture == null or actual.texture.get_image().get_data() != preview.texture.get_image().get_data():
			errors.append(id + " render mismatch " + opt.key)
		if not base:
			base = img
		last = img
		if opt.category == "REFERENCE":
			reference = true
	if hashes.size() < 2 or (hashes.size() < 3 and not reference):
		errors.append("%s has %s choices, %s unique" % [id, options.size(), hashes.size()])
	if show_art and base and last:
		if show_original:
			samples.append(base)
		samples.append(last)

func sheet(output: String) -> void:
	if samples.is_empty():
		return
	var grid := Image.create(960, ceili(samples.size()/10.0) * 96, false, Image.FORMAT_RGBA8)
	grid.fill(Color("8091a0"))
	for i in samples.size():
		var img := samples[i]
		var ratio := 92.0 / maxi(img.get_width(), img.get_height())
		img.resize(maxi(1, roundi(img.get_width()*ratio)), maxi(1, roundi(img.get_height()*ratio)), Image.INTERPOLATE_NEAREST)
		grid.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i%10, i/10)*96 + (Vector2i(96,96) - img.get_size())/2)
	grid.save_png("res://.godot/" + output + ".png")
	samples.clear()

func run() -> void:
	var catalog := GameState.get_national_paleodex_catalog()
	var originals: Array[String] = []
	for row in catalog:
		var id: String = row.id
		var local := not GameState.ported_species_db.has(id) or GameState.SPECIES_BASE_DATA.has(id)
		if local:
			originals.append(id)
		inspect({"species_id":id}, id, local)
	sheet("myth_roster")
	print("SPECIES ", catalog.size(), " local ", originals.size(), " issues ", errors.size())
	GameState.reset_for_new_game(false)
	for t in TriCoreRegistry.get_all_trios():
		GameState.party.clear()
		var fid := TriCoreRegistry.resolve_triple_fusion_id(t.species)
		GameState.defeated_triple_bosses[fid] = true
		GameState.completed_quests.append("guardian_" + fid)
		for id in t.species:
			GameState.party.append(GameState.create_creature(id, 75))
		var res := GameState.fuse_triple_party_members([0,1,2], [], "", "", false, false)
		if not res.ok or GameState.party.size() != 1:
			errors.append(t.trio_id + " fusion " + str(res.get("reason", "")))
			continue
		var member: Dictionary = GameState.party[0]
		inspect(member, t.trio_id, true, true)
		if member.moves.is_empty() or member.moves.size() > 4 or member.hp != member.max_hp:
			errors.append(t.trio_id + " party stats")
		res = GameState.unfuse_party_member(0, false)
		if not res.ok or GameState.party.size() != 3:
			errors.append(t.trio_id + " split")
		for parent in GameState.party:
			if parent.species_id not in t.species:
				errors.append(t.trio_id + " parent mismatch")
	sheet("myth_triples")
	print("TRIPLES ", TriCoreRegistry.get_all_trios().size(), " issues ", errors.size())
	var pairs := 0
	# Cover both orientations of every species with at least one original.
	for row in catalog:
		inspect({"is_fused":true, "head_species_id":row.id, "body_species_id":"pyrodon"}, row.id + ".pyrodon")
		inspect({"is_fused":true, "head_species_id":"tidalyx", "body_species_id":row.id}, "tidalyx." + row.id)
		pairs += 2
	print("PARTNER ORIENTATIONS ", pairs, " issues ", errors.size())
	for pair in [["eevee","pikachu"],["pikachu","eevee"],["rotom","deoxys"],["eevee","eevee"],["dragonite","tyranitar"]]:
		inspect({"is_fused":true, "head_species_id":pair[0], "body_species_id":pair[1]}, ".".join(pair))
		pairs += 1
	for id in originals:
		for pair in [[id, "kindlony"], ["finnyx", id], ["eevee", id], [id, "eevee"]]:
			inspect({"is_fused":true, "head_species_id":pair[0], "body_species_id":pair[1]}, ".".join(pair), pairs % 61 == 0, true)
			pairs += 1
	sheet("myth_pairs")
	print("PAIRS ", pairs, " issues ", errors.size())
	for err in errors.slice(0, 40):
		print("FAIL ", err)
	preview.free()
	actual.free()
	get_tree().quit(0 if errors.is_empty() else 1)
