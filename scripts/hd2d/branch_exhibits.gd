extends RefCounted
## Branch-specific study islands. Leave the starter table, story walk and lab consoles free.
const CASES := {
	"fusion_splice_lab": [
		[-105,24,"lab_fossil_vitrine","A REEF IN A JAR","The crew kept scraping away the coral to find the fossil. The last apprentice turned the whole thing over. Roots."],
		[-63,33,"lab_cryo_ammonite","SPARE SHELL","Two partners shared this shell for a week after separation. Every night one would knock and the other would let it in."],
		[110,21,"lab_cryo_cyan","THE NIGHT SHIFT","When the harbor lights went out, one Glimray kept the ferry off the rocks. Its old tank still faces the channel."],
		[56,-48,"lab_server_mainframe","PAIRING LOG","The first pair made here could agree on everything except lunch. Dr. Pike keeps a second feeding bowl by the console."],
	],
	"fernhollow_ginkgo_lab": [
		[-96,44,"potted_cycad_fern","THE SCHOOL HERBARIUM","Each frond is tagged with a student's name. The first label is Professor von Valencius's, in very crooked writing."],
		[-58,63,"potted_bonsai_amber","A LIVING CAST","A tiny stump from west of the gym. Under the new bark is the outline of a Shieldon."],
		[-108,78,"lab_fossil_vitrine","BARK AND BONE","The first diggers took home the trunk. It took a child with a magnifying glass to spot the nest beneath it."],
		[99,69,"herb_wall_shelf","LEAF PRINTS","The long leaves came from Verdant Hollow. Look just southeast of the Med-Bay for a Frond Fossil."],
	],
	"cycad_fuse_crucible_lab": [
		[66,52,"lab_cryo_cyan","CHAMBER A","The tail flashed twice in the dark. The receiver on the far bench flashed back."],
		[111,52,"lab_server_mainframe","STATION LOG","We tried to decode the signal as numbers. Then the night guard recognized the rhythm of a nursery song."],
		[111,82,"gym2_tesla_coil","RECEIVER","The Lamp Fossil comes from west of the deep dive pool in the Abyssal Trench. Even the stone conducts."],
		[-85,60,"lab_cryo_ammonite","CHAMBER B","The two specimens are millions of years apart. Their pulses line up within seconds."],
	],
	"basalt_valencius_lab": [
		[-88,64,"lab_fossil_vitrine","FIRST REVIVAL","A penciled reminder under the glass. Leave room in your party or your new friend will meet you in AmberBox."],
		[88,64,"lab_cryo_cyan","THE FIRST EGG","The old tag says INERT. Someone has crossed that out and drawn a tiny pair of feet."],
	],
	"worldhearth_geyserwind_hall": [
		[-90,-44,"gym3_forge_valve","WEST INTAKE","When the geysers fell silent the old champions took turns at this wheel. The lift ran all night."],
		[-104,-4,"gym3_magma_crucible","THE KILN","The original lining came from a Kiln Fossil. Search the pumice uphill from the vent on the Basalt Isles."],
		[-90,36,"gym_guardian_statue","THE FIRST SHIFT","The mason carved the engineer with a spanner in her hand. The League medal is tucked away in her pocket."],
		[90,-44,"gym2_tesla_coil","EAST INTAKE","A single burst from a storm could lift the whole League. Nobody wants to be on the roof when that happens."],
		[104,-4,"gym7_solar_mirror","STEAM GLASS","Breathe on the glass. Forty years of tiny fingerprints appear beside yours."],
		[90,36,"gym_guardian_statue","THE LAST SHIFT","His plaque records a perfect record. Below it, ninety-seven little marks for all the matches he lost in practice."],
	],
}

static func place(parent: Node2D, id: String, font: Font) -> void:
	for row: Array in CASES.get(id,[]):
		var item := FlavorPropInteractable.new()
		item.name = "BranchExhibit"+str(parent.get_child_count())
		item.position = Vector2(row[0],row[1])
		item.prop_kind = "custom"
		item.speaker_title = row[3]
		item.custom_lines = PackedStringArray([row[4]])
		item.collider_size = Vector2(30,18)
		item.pixel_font = font
		parent.add_child(item)


static func draw_cases(stage: Node3D, id: String) -> void:
	var service := id=="worldhearth_geyserwind_hall"
	for row: Array in CASES.get(id,[]):
		var point := Vector3(row[0],0,row[1])/32.0
		HD2DFurnitureKit.make_hd2d_flat_rug(stage, "rug_tapestry_ornate.png" if service else "rug_emerald_runner.png",point+Vector3.UP*0.042,Vector2(1.18,1.03))
		HD2DFurnitureKit.make_hd2d_prop_sprite(stage,row[2]+".png",point,1.16,1.44,-10,false,Vector2(1.03,0.56))
