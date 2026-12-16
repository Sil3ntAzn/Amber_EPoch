#!/usr/bin/env python3
"""
Builds and validates the complete 151-species Mesozoic Regional Pokedex
for Pokemon: Amber Epoch (BW2 2.5D x Infinite Fusion 2 x PB Ranked).
Outputs:
  - data/mesozoic_dex_151.json
"""

import json
from pathlib import Path

# Tuple schema:
# (dex, name, prefix, suffix, types, era, biome, inspiration, evolves_from, stats[hp,atk,def,spa,spd,spe], ability, sig_move, move_kind, lore)
SPECIES_DATA = [
    # --- STARTERS (#001 - #009) ---
    (1, "Sproutops", "Sprout", "tops", ["Grass"], "Cretaceous", "giant_fern_basin", "Primal Bulbasaur / Baby Triceratops", None, [52,54,58,56,54,44], "Canopy Bloom", "Fern Horn", "lunge", "Its tiny bone frill sprouts prehistoric fern buds that photosynthesize volcanic sunlight."),
    (2, "Fernocerat", "Ferno", "cerat", ["Grass", "Ground"], "Cretaceous", "giant_fern_basin", "Primal Ivysaur / Juvenile Triceratops", "Sproutops", [72,74,80,76,72,56], "Canopy Bloom", "Root Charge", "lunge", "Thick cycad fronds erupt from its armored collar, releasing invigorating jungle spores when it charges."),
    (3, "Triceroot", "Trice", "root", ["Grass", "Ground"], "Cretaceous", "giant_fern_basin", "Primal Venusaur / Blooming Triceratops", "Fernocerat", [96,94,104,102,94,65], "Canopy Bloom", "Canopy Stamp", "proj", "A walking prehistoric grove whose ivory horns channel geothermal earth tremors."),

    (4, "Emberclaw", "Ember", "claw", ["Fire"], "Cretaceous", "caldera_ridge", "Primal Charmander / Hatchling Raptor", None, [44,60,44,62,48,62], "Volcanic Plume", "Cinder Talon", "lunge", "The glowing orange down on its tail ignites whenever it hunts swift insects in ash-warm ferns."),
    (5, "Pyroraptor", "Pyro", "raptor", ["Fire", "Dragon"], "Cretaceous", "caldera_ridge", "Primal Charmeleon / Feathered Velociraptor", "Emberclaw", [64,82,58,86,62,88], "Volcanic Plume", "Magma Rush", "lunge", "A sleek feathered hunter that leaps across basalt ridges leaving trails of floating embers."),
    (6, "Ignisdrake", "Ignis", "drake", ["Fire", "Dragon"], "Cretaceous", "caldera_ridge", "Primal Charizard / Volcanic Wyvern-Raptor", "Pyroraptor", [84,104,78,114,82,108], "Volcanic Plume", "Caldera Beam", "beam", "Apex winged theropod whose burning plumage illuminates Pangea Basin's night sky like a comet."),

    (7, "Sailkit", "Sail", "kit", ["Water"], "Cretaceous", "panthalassic_reef", "Primal Squirtle / Hatchling Spinosaur", None, [50,52,58,56,54,48], "Geyser Carapace", "River Fang", "lunge", "Its translucent dorsal fin stores warm lagoon water to propel itself like a dart."),
    (8, "Spinosurge", "Spino", "surge", ["Water", "Rock"], "Cretaceous", "panthalassic_reef", "Primal Wartortle / Spinosaur-Turtle", "Sailkit", [74,72,82,78,74,60], "Geyser Carapace", "Sail Surge", "beam", "Steaming geothermal vents along its mossy carapace fire pressurized jets across the river."),
    (9, "Hydrocarapace", "Hydro", "carapace", ["Water", "Rock"], "Cretaceous", "panthalassic_reef", "Primal Blastoise / Archelon-Spinosaur", "Spinosurge", [98,92,110,104,96,65], "Geyser Carapace", "Geyser Cannon", "beam", "An armored river leviathan whose twin volcanic shell vents boil water into scalding beams."),

    # --- PREHISTORIC BUGS (#010 - #015) ---
    (10, "Grubera", "Grub", "era", ["Bug"], "Triassic", "giant_fern_basin", "Prehistoric Nymph Larva", None, [42,38,40,32,36,42], "Swarm Instinct", "Chitin Nib", "lunge", "Clings to giant horsetail reeds in steaming marshes while gathering resin energy."),
    (11, "Amberpupa", "Amber", "pupa", ["Bug", "Rock"], "Triassic", "amber_canopy", "Resin-Encased Chrysalis", "Grubera", [58,30,78,35,62,25], "Resin Shell", "Amber Harden", "buff", "Hardens tree sap around its cocoon into golden armor tough enough to deflect raptor teeth."),
    (12, "Meganeurix", "Mega", "neurix", ["Bug", "Flying"], "Triassic", "giant_fern_basin", "Giant Meganeura Dragonfly", "Amberpupa", [74,92,68,86,70,112], "High Oxygen", "Sonic Buzzbeam", "beam", "An eagle-sized prehistoric dragonfly whose four iridescent wings slice clean through jungle mist."),
    (13, "Arthrokit", "Arthro", "kit", ["Bug", "Ground"], "Triassic", "giant_fern_basin", "Baby Arthropleura", None, [46,56,64,28,38,44], "Segmented Armor", "Roll Crunch", "lunge", "Curls into a spiked fossil wheel to escape hungry early theropods."),
    (14, "Millicrust", "Milli", "crust", ["Bug", "Rock"], "Triassic", "caldera_ridge", "Armored Prehistoric Millipede", "Arthrokit", [64,78,94,40,56,58], "Segmented Armor", "Shale Rush", "lunge", "Minerals from ancient riverbeds fuse directly into its overlapping plates."),
    (15, "Titanopede", "Titano", "pede", ["Bug", "Steel"], "Triassic", "caldera_ridge", "Giant Armored Arthropleura", "Millicrust", [86,108,124,52,72,68], "Segmented Armor", "Obsidian Coil", "lunge", "Ten feet of ore-plated prehistoric centipede capable of tunneling straight through basalt."),

    # --- EARLY FLYERS & PACK RUNNERS (#016 - #022) ---
    (16, "Plumeling", "Plume", "ling", ["Normal", "Flying"], "Jurassic", "amber_canopy", "Baby Archaeopteryx", None, [44,50,40,42,42,60], "Canopy Glide", "Feather Dart", "proj", "Climbs tall cycads with wing-claws before gliding between sunbeams."),
    (17, "Archaeowing", "Archaeo", "wing", ["Normal", "Flying"], "Jurassic", "sky_cliffs", "Archaeopteryx", "Plumeling", [66,76,58,64,62,88], "Canopy Glide", "Gale Plume", "proj", "Bridges reptile and bird; its razor wing feathers whistle like flutes during dives."),
    (18, "Zephyropteryx", "Zephyr", "pteryx", ["Dragon", "Flying"], "Jurassic", "sky_cliffs", "Apex Feathered Archaeopteryx", "Archaeowing", [84,104,76,94,80,116], "Mesozoic Gust", "Tempest Pinion", "beam", "Rides volcanic updrafts so high its emerald feathers shimmer with static aurora."),
    (19, "Glideling", "Glide", "ling", ["Dark", "Flying"], "Cretaceous", "amber_canopy", "Juvenile Microraptor", None, [45,58,42,46,45,74], "Shadow Wing", "Dusk Swoop", "lunge", "Uses four feathered limbs to glide silently beneath the twilight jungle canopy."),
    (20, "Microrapt", "Micro", "rapt", ["Dark", "Flying"], "Cretaceous", "amber_canopy", "Four-Winged Microraptor", "Glideling", [68,94,64,74,68,112], "Shadow Wing", "Eclipse Talon", "lunge", "Its glossy indigo plumage vanishes in bioluminescent night shadows before striking."),
    (21, "Compsyp", "Comp", "syp", ["Normal"], "Jurassic", "giant_fern_basin", "Compsognathus", None, [40,54,38,36,40,72], "Pack Tactics", "Quick Nip", "lunge", "Playful, inquisitive tiny dinosaur that steals shiny amber pebbles from explorers."),
    (22, "Packraptor", "Pack", "raptor", ["Normal", "Dark"], "Jurassic", "giant_fern_basin", "Alpha Compsognathus Pack", "Compsyp", [70,92,66,58,64,106], "Pack Tactics", "Frenzy Swarm", "lunge", "Coordinates complex ambushes with chirps that echo across fern clearings."),

    # --- PRIMAL PIKACHU LINE (#023 - #025) ---
    (23, "Sparkit", "Spark", "it", ["Electric"], "Cretaceous", "amber_canopy", "Primal Pichu / Electric Proto-Raptor", None, [40,52,36,56,42,74], "Amber Static", "Static Chirp", "proj", "Rubs fossilized amber against its feathery cheeks to build startling electric charges."),
    (24, "Voltraptor", "Volt", "raptor", ["Electric"], "Cretaceous", "amber_canopy", "Primal Pikachu / Spark Velociraptor", "Sparkit", [58,78,52,84,60,104], "Amber Static", "Spark Fang", "lunge", "Darts faster than the eye can follow, trailing jagged golden lightning from its tail plumes."),
    (25, "Thundraptor", "Thun", "draptor", ["Electric", "Fighting"], "Cretaceous", "sky_cliffs", "Primal Raichu / Storm Apex Raptor", "Voltraptor", [76,106,68,108,78,124], "Amber Static", "Thunder Lance", "beam", "Channels monsoon lightning down its crest to unleash blinding electric lances."),

    # --- PROTO-MAMMALS & BURROWERS (#026 - #031) ---
    (26, "Cynopup", "Cyno", "pup", ["Ground"], "Triassic", "caldera_ridge", "Triassic Cynodont", None, [50,62,54,36,44,54], "Sand Burrow", "Burrow Fang", "lunge", "An ancient proto-mammal that shelters beneath warm volcanic roots during ashfall."),
    (27, "Saberdont", "Saber", "dont", ["Ground", "Dark"], "Triassic", "caldera_ridge", "Apex Sabre-Toothed Cynodont", "Cynopup", [82,108,86,58,70,84], "Sand Burrow", "Fossil Rend", "lunge", "Its curved fangs crack mineralized rock to unearth sleeping grubs and gems."),
    (28, "Burrowdon", "Burrow", "don", ["Ground", "Normal"], "Cretaceous", "giant_fern_basin", "Repenomamus Pup", None, [58,64,58,38,50,48], "Fearless", "Dig Slam", "lunge", "Fearless prehistoric badger-mammal known to raid raptor nests without hesitation."),
    (29, "Terrawalker", "Terra", "walker", ["Ground", "Normal"], "Cretaceous", "giant_fern_basin", "Giant Repenomamus", "Burrowdon", [98,104,92,58,78,66], "Fearless", "Seismic Stomp", "proj", "Unflinching subterranean brawler whose dense fur shrugs off fire and thorns alike."),
    (30, "Shrewite", "Shrew", "ite", ["Normal", "Fairy"], "Jurassic", "amber_canopy", "Juramaia Early Mammal", None, [48,42,46,60,64,66], "Biolum Glow", "Spore Gleam", "proj", "A nimble tree-dwelling Jurassic ancestor that communicates with soft teal flashes at night."),
    (31, "Noctotherium", "Nocto", "therium", ["Normal", "Fairy"], "Jurassic", "amber_canopy", "Bioluminescent Mesozoic Mammal", "Shrewite", [80,66,74,98,104,92], "Biolum Glow", "Moonlit Pulse", "beam", "Guides lost travelers across bioluminescent canopy bridges with soothing psychic chimes."),

    # --- HORNED & DOMED ROYAL LINES (#032 - #037) ---
    (32, "Domekid", "Dome", "kid", ["Rock"], "Cretaceous", "caldera_ridge", "Baby Pachycephalosaurus", None, [52,66,68,30,42,50], "Rock Head", "Skull Tap", "lunge", "Practices headbutting fallen petrified logs all day to thicken its bony crown."),
    (33, "Craghead", "Crag", "head", ["Rock", "Fighting"], "Cretaceous", "caldera_ridge", "Juvenile Pachycephalosaurus", "Domekid", [72,92,94,42,58,68], "Rock Head", "Basalt Ram", "lunge", "Its solid stone-like dome glows faintly red from the friction of high-speed collisions."),
    (34, "Pachyrex", "Pachy", "rex", ["Rock", "Fighting"], "Cretaceous", "caldera_ridge", "Apex Pachycephalosaurus", "Craghead", [94,122,118,54,74,82], "Rock Head", "Meteor Headbutt", "lunge", "One running charge from Pachyrex can shatter an obsidian pillar in a single shockwave."),
    (35, "Frillpip", "Frill", "pip", ["Ground", "Poison"], "Cretaceous", "tar_marshes", "Baby Styracosaurus", None, [54,58,62,48,50,42], "Venom Spike", "Thorn Jab", "lunge", "Its budding collar spikes secrete bitter prehistoric sap to deter predators."),
    (36, "Crownhorn", "Crown", "horn", ["Ground", "Poison"], "Cretaceous", "tar_marshes", "Juvenile Styracosaurus", "Frillpip", [76,82,86,68,70,56], "Venom Spike", "Toxin Frill", "proj", "Six vivid purple horns crown its frill, spraying misting venom when cornered."),
    (37, "Styracoreign", "Styraco", "reign", ["Ground", "Poison"], "Cretaceous", "tar_marshes", "Royal Styracosaurus", "Crownhorn", [102,108,110,84,88,62], "Venom Spike", "Blight Gore", "lunge", "Sovereign of the marsh borders whose horned crown commands entire ceratopsian herds."),

    # --- AMBER FAIRIES & PREHISTORIC FLORA (#038 - #042) ---
    (38, "Resinisp", "Resin", "isp", ["Fairy"], "Cretaceous", "amber_canopy", "Primal Clefairy / Living Amber Spirit", None, [62,42,54,68,72,48], "Amber Guard", "Golden Gleam", "proj", "Born when starlight strikes fresh tree resin; floats gently around sacred amber crystals."),
    (39, "Lumifairy", "Lumi", "fairy", ["Fairy", "Psychic"], "Cretaceous", "amber_canopy", "Primal Clefable / Amber Dryad Sprite", "Resinisp", [96,64,80,104,110,68], "Amber Guard", "Resin Nova", "beam", "Dances over ancient ruins at dusk, mending cracked fossils with warm golden waves."),
    (40, "Cycadbud", "Cycad", "bud", ["Grass", "Poison"], "Jurassic", "giant_fern_basin", "Primal Oddish / Prehistoric Cycad", None, [50,48,56,64,58,34], "Spore Cloud", "Pollen Puff", "proj", "Buries its pineapple-like stem by day and waddles through damp ferns at twilight."),
    (41, "Frondbloom", "Frond", "bloom", ["Grass", "Poison"], "Jurassic", "giant_fern_basin", "Primal Gloom / Blooming Cycad", "Cycadbud", [68,64,76,86,78,44], "Spore Cloud", "Acid Frond", "proj", "Its massive crimson cone emits a sweet aroma that lulls hungry sauropods to sleep."),
    (42, "Rafflesaur", "Raffle", "saur", ["Grass", "Poison"], "Cretaceous", "tar_marshes", "Primal Vileplume / Giant Rafflesia Dino", "Frondbloom", [94,82,94,114,98,54], "Spore Cloud", "Miasma Bloom", "beam", "A lumbering prehistoric flower-beast whose giant petals unleash paralytic spore beams."),

    # --- DILOPHOSAUR & TAR AMPHIBIANS (#043 - #051) ---
    (43, "Venomfrill", "Venom", "frill", ["Poison", "Dragon"], "Jurassic", "tar_marshes", "Hatchling Dilophosaurus", None, [46,58,44,64,50,64], "Acid Spray", "Spit Fang", "proj", "Flares bright neon crests along its neck whenever startled by larger beasts."),
    (44, "Dilopho", "Dilo", "pho", ["Poison", "Dragon"], "Jurassic", "tar_marshes", "Crested Dilophosaurus", "Venomfrill", [66,80,60,90,68,88], "Acid Spray", "Venom Arc", "proj", "Hunts in pairs along misty riverbanks, blinding prey with pressurized toxic arcs."),
    (45, "Crestoxin", "Cres", "toxin", ["Poison", "Dragon"], "Jurassic", "tar_marshes", "Apex Dilophosaurus", "Dilopho", [84,100,76,118,86,104], "Acid Spray", "Caustic Beam", "beam", "Its twin glowing head crests superheat venom into a searing emerald plasma stream."),
    (46, "Tarling", "Tar", "ling", ["Poison", "Ground"], "Cretaceous", "tar_marshes", "Primordial Tar Slime", None, [62,54,58,52,56,28], "Sticky Tar", "Asphalt Glob", "proj", "Bubbles up from natural oil seeps, absorbing ancient leaves and tiny bones."),
    (47, "Sootcrawler", "Soot", "crawler", ["Poison", "Ground"], "Cretaceous", "tar_marshes", "Primal Muk / Tar Pit Salamander", "Tarling", [106,88,92,86,90,42], "Sticky Tar", "Tar Surge", "beam", "Glides across bubbling pits leaving footprints that slow even massive tyrannosaurs."),
    (48, "Tadcroak", "Tad", "croak", ["Water", "Poison"], "Cretaceous", "panthalassic_reef", "Giant Tadpole", None, [56,54,50,56,52,48], "Swamp Leap", "Bubble Gulp", "proj", "Its booming croak ripples entire lagoons and warns herds of approaching storms."),
    (49, "Beelzetoade", "Beelze", "toade", ["Water", "Poison"], "Cretaceous", "tar_marshes", "Beelzebufo Devil Frog", "Tadcroak", [104,96,90,88,84,58], "Swamp Leap", "Titan Tongue", "lunge", "An armored prehistoric devil-frog large enough to swallow young raptors whole."),
    (50, "Siltnewt", "Silt", "newt", ["Water", "Ground"], "Triassic", "panthalassic_reef", "Juvenile Koolasuchus", None, [58,52,54,56,56,42], "Cold Mud", "Mud Wave", "proj", "Thrives in chilly Triassic glacial streams where warm-blooded rivals cannot follow."),
    (51, "Koolasuch", "Koola", "such", ["Water", "Ground"], "Cretaceous", "panthalassic_reef", "Giant Koolasuchus", "Siltnewt", [108,88,94,92,94,50], "Cold Mud", "Benthic Crush", "beam", "A fifteen-foot flat-headed swamp sovereign that ambushes foes from river silt."),

    # --- VOLCANIC & GORGONOPSID FIRE LINES (#052 - #057) ---
    (52, "Ashcub", "Ash", "cub", ["Fire", "Normal"], "Triassic", "caldera_ridge", "Primal Growlithe / Gorgonopsid Cub", None, [56,70,48,60,50,64], "Caldera Heart", "Ember Bite", "lunge", "Loyal prehistoric hunter whose warm ash-gray fur smells faintly of campfire smoke."),
    (53, "Pyrodon", "Pyro", "don", ["Fire", "Normal"], "Triassic", "caldera_ridge", "Primal Arcanine / Apex Gorgonopsid", "Ashcub", [92,114,82,96,82,102], "Caldera Heart", "Volcanic Blitz", "lunge", "Sprints across lava fields with a blazing mane, revered by ancient camp scouts."),
    (54, "Cinderfox", "Cinder", "fox", ["Fire", "Fairy"], "Jurassic", "amber_canopy", "Primal Vulpix / Ember Cynodont", None, [46,44,46,66,68,68], "Amber Flame", "Will-o-Resin", "proj", "Its glowing amber tail tips float like lantern sparks through misty fern glades."),
    (55, "Ignisvulp", "Ignis", "vulp", ["Fire", "Fairy"], "Jurassic", "amber_canopy", "Primal Ninetales / Nine-Plume Spirit", "Cinderfox", [78,72,76,106,108,104], "Amber Flame", "Solar Mirage", "beam", "Legend says its nine golden resin plumes preserve memories from the dawn of the Triassic."),
    (56, "Magmashell", "Magma", "shell", ["Fire", "Steel"], "Cretaceous", "caldera_ridge", "Hydrothermal Vent Crab", None, [52,60,82,58,58,34], "Vent Armor", "Slag Snap", "lunge", "Forges its own iron shell beside underwater caldera fissures."),
    (57, "Calderon", "Calde", "ron", ["Fire", "Steel"], "Cretaceous", "caldera_ridge", "Volcanic Ore Trilobite-Titan", "Magmashell", [84,96,126,92,88,46], "Vent Armor", "Molten Forge", "beam", "Superheated lava circulates beneath its riveted obsidian carapace."),

    # --- PSYCHIC TROODON & AMBER ORACLE KIN (#058 - #063) ---
    (58, "Troopip", "Troo", "pip", ["Psychic"], "Cretaceous", "fossil_ruins", "Primal Abra / Clever Troodon", None, [42,40,38,76,58,76], "Sharp Mind", "Mind Flicker", "proj", "Possesses the largest brain of any small dinosaur; bends ferns with telekinesis."),
    (59, "Cerebrodon", "Cerebro", "don", ["Psychic"], "Cretaceous", "fossil_ruins", "Primal Kadabra / Psychic Troodon", "Troopip", [60,54,54,104,78,98], "Sharp Mind", "Psyche Lance", "beam", "Carries a floating amber crystal between its talons to amplify mental waves."),
    (60, "Psychoraptor", "Psycho", "raptor", ["Psychic", "Dark"], "Cretaceous", "fossil_ruins", "Primal Alakazam / Telepathic Raptor", "Cerebrodon", [76,72,68,132,96,116], "Sharp Mind", "Synapse Storm", "beam", "Reads enemy muscle twitches a full second early, making it a master of Timed Guards."),
    (61, "Ambergem", "Amber", "gem", ["Psychic", "Fairy"], "Cretaceous", "amber_canopy", "Primal Ralts / Amber Oracle Sprout", None, [44,34,40,66,64,52], "Resin Empathy", "Crystal Whisper", "proj", "A gentle mossy sprite that senses the emotions of fossils buried beneath the soil."),
    (62, "Runesprout", "Rune", "sprout", ["Psychic", "Fairy"], "Cretaceous", "amber_canopy", "Primal Kirlia / Canopy Oracle", "Ambergem", [62,48,56,92,90,74], "Resin Empathy", "Amber Waltz", "proj", "Twirls atop stone steles, leaving rings of glowing golden runes suspended in midair."),
    (63, "Sylvalith", "Sylva", "lith", ["Psychic", "Grass"], "Cretaceous", "amber_canopy", "Mortal Kin of Primal Gardevoir", "Runesprout", [84,68,78,124,122,92], "Resin Empathy", "Canopy Sanctum", "beam", "Descendant of Aurevoir's blessing; shields wounded dinosaurs inside domes of living amber."),

    # --- FIGHTERS & SCYTHE HERBIVORES (#064 - #069) ---
    (64, "Thumbspike", "Thumb", "spike", ["Fighting"], "Cretaceous", "giant_fern_basin", "Primal Machop / Young Iguanodon", None, [60,76,58,34,44,48], "Iron Thumb", "Spike Jab", "lunge", "Trains its conical bone thumbs by punching tough prehistoric palms."),
    (65, "Iguanobrawl", "Iguano", "brawl", ["Fighting"], "Cretaceous", "giant_fern_basin", "Primal Machoke / Iguanodon Brawler", "Thumbspike", [82,102,80,46,62,64], "Iron Thumb", "Double Spike", "lunge", "Stands upright to box apex predators away from its herd with bone-splitting precision."),
    (66, "Titanodon", "Titano", "don", ["Fighting", "Rock"], "Cretaceous", "caldera_ridge", "Primal Machamp / Armored Iguanodon", "Iguanobrawl", [104,132,104,58,78,74], "Iron Thumb", "Strata Breaker", "lunge", "Its fossilized gauntlet-thumbs strike with enough kinetic force to crack tectonic plates."),
    (67, "Scythechick", "Scythe", "chick", ["Grass", "Steel"], "Cretaceous", "amber_canopy", "Hatchling Therizinosaurus", None, [50,74,52,40,46,62], "Razor Claw", "Leaf Slice", "lunge", "Fluffy chick whose oversized metallic claws already trim vines effortlessly."),
    (68, "Clawzino", "Claw", "zino", ["Grass", "Steel"], "Cretaceous", "amber_canopy", "Juvenile Therizinosaurus", "Scythechick", [72,102,74,56,64,80], "Razor Claw", "Scythe Flurry", "lunge", "Slices falling boulders in half while peacefully harvesting high canopy fruit."),
    (69, "Therizblade", "Theriz", "blade", ["Grass", "Steel"], "Cretaceous", "amber_canopy", "Primal Scizor / Apex Therizinosaurus", "Clawzino", [92,130,96,68,82,92], "Razor Claw", "Canopy Guillotine", "lunge", "Wields three-foot mineral-edged claws that even Tyrannosaurs refuse to challenge."),

    # --- ARMORED TANKS: ANKYLOSAUR & STEGOSAUR (#070 - #075) ---
    (70, "Pebbleback", "Pebble", "back", ["Steel", "Ground"], "Cretaceous", "caldera_ridge", "Hatchling Ankylosaurus", None, [58,64,84,32,48,30], "Obsidian Hide", "Tail Bonk", "lunge", "Eats iron-rich volcanic pebbles to harden the budding knobs along its back."),
    (71, "Ankylosteel", "Ankylo", "steel", ["Steel", "Ground"], "Cretaceous", "caldera_ridge", "Magma-Spiked Ankylosaurus", "Pebbleback", [80,90,114,48,70,42], "Obsidian Hide", "Obsidian Club", "lunge", "Heats its spiked tail club in lava fissures before swinging it like a wrecking ball."),
    (72, "Obsidiankylo", "Obsidi", "ankylo", ["Steel", "Ground"], "Cretaceous", "caldera_ridge", "Primal Aggron / Fortress Ankylosaurus", "Ankylosteel", [104,118,144,60,88,46], "Obsidian Hide", "Tectonic Club", "proj", "A living basalt fortress whose molten mace tail sends shockwaves across entire valleys."),
    (73, "Platelet", "Plate", "let", ["Rock", "Fire"], "Jurassic", "caldera_ridge", "Hatchling Stegosaurus", None, [56,62,72,46,48,38], "Solar Plates", "Warm Tail", "lunge", "Basks on sunlit cliffs, charging its triangular dorsal plates with amber warmth."),
    (74, "Stegospike", "Stego", "spike", ["Rock", "Fire"], "Jurassic", "caldera_ridge", "Juvenile Stegosaurus", "Platelet", [78,86,98,68,68,50], "Solar Plates", "Thagomizer", "lunge", "Four heated tail spikes glow like forged spears whenever a predator approaches."),
    (75, "Solarstego", "Solar", "stego", ["Rock", "Fire"], "Jurassic", "caldera_ridge", "Sun-Plated Apex Stegosaurus", "Stegospike", [104,110,124,94,86,54], "Solar Plates", "Helios Array", "beam", "Focuses absorbed Mesozoic sunlight through its dorsal plates into a searing solar beam."),

    # --- MARINE REPTILES & ANCIENT SEAS (#076 - #088) ---
    (76, "Finlet", "Fin", "let", ["Water", "Electric"], "Jurassic", "panthalassic_reef", "Baby Ichthyosaurus", None, [48,54,46,62,52,78], "Swift Current", "Volt Splash", "proj", "Darts in playful pods through moonlit kelp forests, leaving glowing cyan wakes."),
    (77, "Ichthyodash", "Ichthyo", "dash", ["Water", "Electric"], "Jurassic", "panthalassic_reef", "Ichthyosaurus", "Finlet", [68,76,64,88,72,108], "Swift Current", "Hydro Spark", "lunge", "Torpedo-shaped marine reptile that stuns ammonite swarms with pulsing electric arcs."),
    (78, "Pelagiosaur", "Pelagio", "saur", ["Water", "Electric"], "Jurassic", "panthalassic_reef", "Giant Shonisaurus Ichthyosaur", "Ichthyodash", [92,94,82,114,92,118], "Swift Current", "Abyssal Volt", "beam", "Cuts through monsoon swells like living lightning, lighting up the deep Panthalassic trench."),
    (79, "Nessiepup", "Nessie", "pup", ["Water", "Fairy"], "Jurassic", "panthalassic_reef", "Baby Plesiosaur", None, [68,46,56,62,68,44], "Lagoon Song", "Ripple Hum", "proj", "Sings gentle harmonic notes that calm turbulent river rapids."),
    (80, "Plesiowave", "Plesio", "wave", ["Water", "Fairy"], "Cretaceous", "panthalassic_reef", "Plesiosaurus", "Nessiepup", [96,64,76,86,94,62], "Lagoon Song", "Tidal Aria", "beam", "Carries scouts across deep misty gorges beneath the Fossil-Arch Suspension Bridge."),
    (81, "Elasmotide", "Elasmo", "tide", ["Water", "Fairy"], "Cretaceous", "panthalassic_reef", "Primal Lapras / Elasmosaurus", "Plesiowave", [124,80,92,108,118,70], "Lagoon Song", "Panthalassa Hymn", "beam", "Graceful long-necked sovereign whose resonant songs heal allied sea creatures."),
    (82, "Spiralit", "Spira", "lit", ["Psychic", "Rock"], "Jurassic", "panthalassic_reef", "Baby Ammonite", None, [46,38,68,68,62,48], "Fossil Mind", "Amber Spin", "proj", "Drifts on psychic currents inside a polished golden-amber spiral shell."),
    (83, "Ambershell", "Amber", "shell", ["Psychic", "Rock"], "Cretaceous", "fossil_ruins", "Primal Omastar / Glowing Amber Ammonite", "Spiralit", [68,54,94,102,90,68], "Fossil Mind", "Amber Pulse", "proj", "Luminescent tentacles weave telekinetic shields around its swirling resin spiral."),
    (84, "Ammonarch", "Ammo", "narch", ["Psychic", "Rock"], "Cretaceous", "fossil_ruins", "Giant Parapuzosia Ammonite", "Ambershell", [90,68,116,128,112,78], "Fossil Mind", "Epoch Beam", "beam", "Six-foot crystalline ammonite whose ancient shell preserves visions of forgotten seas."),
    (85, "Buzzjaw", "Buzz", "jaw", ["Water", "Steel"], "Triassic", "panthalassic_reef", "Young Helicoprion", None, [54,78,66,38,46,66], "Sawtooth", "Spiral Bite", "lunge", "Its circular lower jaw spins like a living bone saw through coral reefs."),
    (86, "Helicoprime", "Helico", "prime", ["Water", "Steel"], "Triassic", "panthalassic_reef", "Apex Helicoprion Shark", "Buzzjaw", [84,122,100,58,72,94], "Sawtooth", "Whorl Shredder", "lunge", "Ancient buzzsaw-jawed shark capable of cleaving armored sea shells in one rush."),
    (87, "Anomalet", "Anoma", "let", ["Water", "Bug"], "Triassic", "panthalassic_reef", "Juvenile Anomalocaris", None, [50,74,56,48,50,72], "Compound Eye", "Pincer Dart", "lunge", "An ancient living relic from before the Mesozoic that survived in deep amber springs."),
    (88, "Cambrorax", "Cambro", "rax", ["Water", "Bug"], "Triassic", "panthalassic_reef", "Apex Anomalocaris", "Anomalet", [82,118,88,74,78,104], "Compound Eye", "Primeval Rip", "lunge", "Its undulating side fins propel it effortlessly as it locks onto prey with crystal eyes."),

    # --- TAR-PIT GHOSTS & AMBER PHANTOMS (#089 - #095) ---
    (89, "Fossilwisp", "Fossil", "wisp", ["Ghost", "Rock"], "Cretaceous", "tar_marshes", "Primal Gastly / Amber-Tar Spirit", None, [42,40,46,84,56,72], "Tar Veil", "Strata Hex", "proj", "A grinning purple mist rising from ancient fossil beds whenever lightning strikes."),
    (90, "Tarshade", "Tar", "shade", ["Ghost", "Rock"], "Cretaceous", "tar_marshes", "Primal Haunter / Tar Pit Phantom", "Fossilwisp", [58,56,64,108,74,94], "Tar Veil", "Obsidian Wail", "beam", "Shapes floating claw-hands out of dark prehistoric pitch to snag careless explorers."),
    (91, "Grimfossil", "Grim", "fossil", ["Ghost", "Rock"], "Cretaceous", "fossil_ruins", "Primal Gengar / Skeletal Tar Sovereign", "Tarshade", [76,74,82,134,94,114], "Tar Veil", "Extinction Pulse", "beam", "Wears a fractured fossil ribcage like armor, laughing as it phases straight through stone."),
    (92, "Bonechime", "Bone", "chime", ["Ghost", "Steel"], "Cretaceous", "fossil_ruins", "Haunted Fossil Skull", None, [54,60,84,68,78,40], "Hollow Echo", "Rattle Clang", "proj", "Rattles fossilized vertebrae in hollow caves to warn trespassers away from sacred tombs."),
    (93, "Reliquary", "Reli", "quary", ["Ghost", "Steel"], "Cretaceous", "fossil_ruins", "Primal Cofagrigus / Dino Skull Totem", "Bonechime", [84,88,128,96,112,50], "Hollow Echo", "Tomb Beam", "beam", "An ancient stone-and-bone sentinel animated by the willpower of a vanished tribe."),
    (94, "Ambermoth", "Amber", "moth", ["Bug", "Ghost"], "Cretaceous", "amber_canopy", "Prehistoric Ghost Moth", None, [48,44,48,74,68,68], "Resin Dust", "Amber Flutter", "proj", "Its translucent golden wings look like stained glass frozen inside sunlit tree sap."),
    (95, "Epochwing", "Epoch", "wing", ["Bug", "Ghost"], "Cretaceous", "amber_canopy", "Spectral Amber Moth", "Ambermoth", [76,66,74,114,104,98], "Resin Dust", "Timeless Gleam", "beam", "Scatters glowing scales that briefly show travelers ghostly silhouettes of Pangea past."),

    # --- PTEROSAURS & SKY RULERS (#096 - #102) ---
    (96, "Galebeak", "Gale", "beak", ["Electric", "Flying"], "Cretaceous", "sky_cliffs", "Young Pteranodon", None, [50,62,48,66,52,82], "Thermal Ride", "Beak Zap", "lunge", "Nests atop jagged volcanic spires where thunderclouds brush the peaks."),
    (97, "Pteravolt", "Ptera", "volt", ["Electric", "Flying"], "Cretaceous", "sky_cliffs", "Storm-Winged Pteranodon", "Galebeak", [68,84,64,92,70,108], "Thermal Ride", "Storm Dive", "lunge", "Spreads crackling storm membranes wide to harvest lightning directly from monsoon skies."),
    (98, "Quetzalstorm", "Quetz", "storm", ["Electric", "Flying"], "Cretaceous", "sky_cliffs", "Giant Quetzalcoatlus", "Pteravolt", [88,106,82,118,88,122], "Thermal Ride", "Skybolt", "beam", "A giraffe-tall sky titan whose shadow spans entire valleys before lightning erupts from its beak."),
    (99, "Fangwing", "Fang", "wing", ["Dark", "Flying"], "Jurassic", "sky_cliffs", "Young Dimorphodon", None, [52,72,54,48,48,72], "Cliff Ambush", "Jaw Dive", "lunge", "Clings upside down beneath fossil bridge arches waiting for dusk."),
    (100, "Dimorphon", "Dimor", "phon", ["Dark", "Flying"], "Jurassic", "sky_cliffs", "Apex Dimorphodon", "Fangwing", [78,108,82,72,72,98], "Cliff Ambush", "Night Fang", "lunge", "Its oversized fanged skull lets it snatch armored prey straight off cliffside trails."),
    (101, "Crestglide", "Crest", "glide", ["Fairy", "Flying"], "Cretaceous", "amber_canopy", "Young Tapejara", None, [54,48,50,70,70,76], "Prism Crest", "Dazzle Wing", "proj", "Displays a shimmering rainbow head-sail that reflects bioluminescent jungle light."),
    (102, "Tapejara", "Tape", "jara", ["Fairy", "Flying"], "Cretaceous", "amber_canopy", "Rainbow-Crested Tapejara", "Crestglide", [82,70,76,108,106,106], "Prism Crest", "Aurora Crest", "beam", "Soars in dazzling flocks over Fernhollow Camp to announce the change of seasons."),

    # --- MUSICAL CRESTS & HADROSAURS (#103 - #108) ---
    (103, "Honklet", "Honk", "let", ["Normal", "Psychic"], "Cretaceous", "giant_fern_basin", "Baby Parasaurolophus", None, [58,46,52,66,64,54], "Resonant Crest", "Echo Call", "proj", "Blows joyful trumpet calls through its hollow crest to keep in touch with its herd."),
    (104, "Parasound", "Para", "sound", ["Normal", "Psychic"], "Cretaceous", "giant_fern_basin", "Parasaurolophus", "Honklet", [80,64,72,92,88,74], "Resonant Crest", "Sonic Crest", "beam", "Modulates pitch inside its curved skull tube to unleash focused acoustic shockwaves."),
    (105, "Resonodon", "Resono", "don", ["Normal", "Psychic"], "Cretaceous", "giant_fern_basin", "Apex Parasaurolophus", "Parasound", [106,78,88,118,112,86], "Resonant Crest", "Cretaceous Chorus", "beam", "Its harmonic beam can shatter incoming projectiles mid-air in a shimmering soundwave."),
    (106, "Duckbill", "Duck", "bill", ["Grass", "Water"], "Cretaceous", "panthalassic_reef", "Baby Hadrosaur", None, [64,54,56,56,60,46], "Marsh Grazer", "Reed Splash", "proj", "Wades calmly through lotus lagoons grazing on prehistoric water lilies."),
    (107, "Hadromire", "Hadro", "mire", ["Grass", "Water"], "Cretaceous", "panthalassic_reef", "Marsh Edmontosaurus", "Duckbill", [90,74,78,78,84,60], "Marsh Grazer", "Marsh Surge", "proj", "Its wide tail acts like a paddle, churning serene pools into protective walls of water."),
    (108, "Edmontitan", "Edmon", "titan", ["Grass", "Water"], "Cretaceous", "panthalassic_reef", "Colossal Edmontosaurus", "Hadromire", [122,94,98,96,104,68], "Marsh Grazer", "Delta Deluge", "beam", "Gentle wetland giant whose migratory paths carve lush green valleys across the Basin."),

    # --- POLAR CRETACEOUS ICE DINOSAURS (#109 - #115) ---
    (109, "Frostcrest", "Frost", "crest", ["Ice", "Dragon"], "Jurassic", "fossil_ruins", "Hatchling Cryolophosaurus", None, [52,66,52,66,52,68], "Polar Crest", "Rime Fang", "lunge", "A chilly feathered hunter with an icy pompadour crest discovered in polar strata."),
    (110, "Cryolopho", "Cryo", "lopho", ["Ice", "Dragon"], "Jurassic", "fossil_ruins", "Cryolophosaurus", "Frostcrest", [72,90,72,92,72,90], "Polar Crest", "Glacier Slash", "lunge", "Exhales freezing mist that crystallizes jungle humidity into razor hail."),
    (111, "Glaciorex", "Glacio", "rex", ["Ice", "Dragon"], "Jurassic", "fossil_ruins", "Apex Antarctic Cryolophosaurus", "Cryolopho", [94,114,90,116,90,104], "Polar Crest", "Permafrost Beam", "beam", "Monarch of the frozen high-altitude ridge whose ice crest refracts aurora beams."),
    (112, "Snowboss", "Snow", "boss", ["Ice", "Ground"], "Cretaceous", "fossil_ruins", "Young Pachyrhinosaurus", None, [66,76,78,40,56,40], "Thick Coat", "Frost Bash", "lunge", "Uses the thick frosted boss on its nose to plow deep snowdrifts."),
    (113, "Pachyrhino", "Pachy", "rhino", ["Ice", "Ground"], "Cretaceous", "fossil_ruins", "Polar Pachyrhinosaurus", "Snowboss", [106,116,118,58,84,54], "Thick Coat", "Tundra Ram", "lunge", "Shaggy polar ceratopsian that forms unbreakable defensive rings against blizzards."),
    (114, "Flurrystalk", "Flurry", "stalk", ["Ice", "Dark"], "Cretaceous", "fossil_ruins", "Young Nanuqsaurus", None, [52,78,48,54,48,76], "Arctic Hunt", "Chill Ambush", "lunge", "White-feathered polar stalker invisible amid winter ash and mountain frost."),
    (115, "Nanuqfang", "Nanuq", "fang", ["Ice", "Dark"], "Cretaceous", "fossil_ruins", "Apex Nanuqsaurus", "Flurrystalk", [80,118,74,80,74,108], "Arctic Hunt", "Polar Execution", "lunge", "Relentless snowy tyrannosaurid that tracks prey across miles of frozen cliffs."),

    # --- GIANT SAUROPOD TITANS (#116 - #122) ---
    (116, "Longneck", "Long", "neck", ["Grass", "Dragon"], "Jurassic", "amber_canopy", "Baby Brachiosaurus", None, [72,56,64,60,64,34], "Canopy Reach", "Branch Whip", "lunge", "Stretches eagerly toward the highest sunlit amber-bearing branches."),
    (117, "Brachioleaf", "Brachio", "leaf", ["Grass", "Dragon"], "Jurassic", "amber_canopy", "Brachiosaurus", "Longneck", [102,78,88,84,88,44], "Canopy Reach", "Canopy Beam", "beam", "Vines drape from its towering neck like living banners as it strolls over treetops."),
    (118, "Canopytitan", "Canopy", "titan", ["Grass", "Dragon"], "Jurassic", "amber_canopy", "Colossal Brachiosaurus", "Brachioleaf", [136,100,112,108,112,52], "Canopy Reach", "Verdant Skyfall", "beam", "Its head rises above the jungle mist; entire flocks of Plumeling nest among its leafy shoulders."),
    (119, "Spinecalf", "Spine", "calf", ["Electric", "Dragon"], "Cretaceous", "sky_cliffs", "Young Amargasaurus", None, [66,64,68,78,66,46], "Tesla Spines", "Spark Neck", "proj", "Twin rows of parallel neck spines crackle like miniature lightning rods."),
    (120, "Amargavolt", "Amarga", "volt", ["Electric", "Dragon"], "Cretaceous", "sky_cliffs", "Tesla-Spined Amargasaurus", "Spinecalf", [102,90,98,122,96,64], "Tesla Spines", "Arc Discharge", "beam", "Arcs of brilliant plasma leap between its twin dorsal sails to unleash thunderous beams."),
    (121, "Tremorcalf", "Tremor", "calf", ["Ground", "Rock"], "Cretaceous", "caldera_ridge", "Baby Argentinosaurus", None, [78,76,84,38,54,24], "Heavy Stride", "Quake Step", "proj", "Even as a hatchling, its footsteps rattle loose pebbles down canyon slopes."),
    (122, "Argentolith", "Argento", "lith", ["Ground", "Rock"], "Cretaceous", "caldera_ridge", "Colossal Argentinosaurus", "Tremorcalf", [148,124,132,58,84,32], "Heavy Stride", "Continental Crash", "proj", "One of the heaviest creatures to ever walk Pangea; its passage reshapes entire hills."),

    # --- APEX THEROPOD PREDATORS (#123 - #129) ---
    (123, "Bullhorn", "Bull", "horn", ["Fire", "Dark"], "Cretaceous", "caldera_ridge", "Young Carnotaurus", None, [54,76,52,52,48,68], "Charging Bull", "Horn Charge", "lunge", "Lowered brow horns ignite with friction heat as it sprints down volcanic canyons."),
    (124, "Carnotaur", "Carno", "taur", ["Fire", "Dark"], "Cretaceous", "caldera_ridge", "Carnotaurus", "Bullhorn", [76,104,72,72,66,94], "Charging Bull", "Inferno Rush", "lunge", "Blistering sprinter that rams headfirst through stone barriers in a blaze of dark fire."),
    (125, "Diablotaurus", "Diablo", "taurus", ["Fire", "Dark"], "Cretaceous", "caldera_ridge", "Apex Horned Carnotaurus", "Carnotaur", [92,128,88,92,80,108], "Charging Bull", "Hellhorn Blitz", "lunge", "Feared demon-bull of the Caldera Ridge whose curved horns blaze like twin torches."),
    (126, "Ridgejaw", "Ridge", "jaw", ["Fighting", "Dragon"], "Jurassic", "giant_fern_basin", "Young Allosaurus", None, [58,78,56,48,50,68], "Axe Jaw", "Hatchet Bite", "lunge", "Swings its upper jaw downward like a hatchet to split tough bark and bone."),
    (127, "Alloslash", "Allo", "slash", ["Fighting", "Dragon"], "Jurassic", "giant_fern_basin", "Apex Allosaurus", "Ridgejaw", [90,124,88,74,76,98], "Axe Jaw", "Jurassic Cleave", "lunge", "The undisputed lion of the Jurassic whose relentless lunges overwhelm armored foes."),
    (128, "Hookclaw", "Hook", "claw", ["Water", "Fighting"], "Cretaceous", "panthalassic_reef", "Young Baryonyx", None, [56,76,58,52,52,66], "River Spear", "Talon Hook", "lunge", "Waits knee-deep in foaming waterfalls to spear giant prehistoric fish."),
    (129, "Baryoshark", "Baryo", "shark", ["Water", "Fighting"], "Cretaceous", "panthalassic_reef", "Apex Baryonyx", "Hookclaw", [88,120,90,78,80,96], "River Spear", "Torrent Rend", "lunge", "Its giant sickle thumb-claws slice clean through surging rapids and tough scales."),

    # --- GIANT CROCS & AMBER MIMIC (#130 - #132) ---
    (130, "Swampjaw", "Swamp", "jaw", ["Water", "Dark"], "Cretaceous", "tar_marshes", "Juvenile Deinosuchus", None, [64,80,68,46,52,48], "Apex Clamp", "Mire Snap", "lunge", "Lurks beneath floating fern mats with only its amber-yellow eyes breaking the surface."),
    (131, "Deinosuch", "Deino", "such", ["Water", "Dark"], "Cretaceous", "tar_marshes", "Primal Gyarados / Giant Deinosuchus", "Swampjaw", [104,128,106,72,82,66], "Apex Clamp", "Abyssal Crunch", "lunge", "Forty-foot terror-crocodile whose jaws can pull charging apex dinosaurs straight under."),
    (132, "Mimicamber", "Mimic", "amber", ["Normal"], "Cretaceous", "amber_canopy", "Primal Ditto / Living Liquid Amber", None, [68,68,68,68,68,68], "Resin Morph", "Amber Copy", "buff", "A curious droplet of living golden resin that copies any fossil's DNA and fuses with anyone."),

    # --- TWO 600-BST PSEUDO-LEGENDARY LINES (#133 - #138) ---
    (133, "Rexling", "Rex", "ling", ["Rock", "Dragon"], "Cretaceous", "caldera_ridge", "Primal Larvitar / Hatchling T-Rex", None, [58,76,62,46,52,56], "Apex Instinct", "Crag Chomp", "lunge", "Tiny obsidian-scaled tyrant hatchling that refuses to back down from giants ten times its size."),
    (134, "Tyrantjaw", "Tyrant", "jaw", ["Rock", "Dragon"], "Cretaceous", "caldera_ridge", "Juvenile Tyrannosaurus", "Rexling", [80,104,86,66,72,72], "Apex Instinct", "Basalt Crunch", "lunge", "Volcanic basalt plates fuse across its spine as its bite force doubles every season."),
    (135, "Rexolith", "Rexo", "lith", ["Rock", "Dragon"], "Cretaceous", "caldera_ridge", "Primal Tyranitar / Obsidian T-Rex (600 BST)", "Tyrantjaw", [108,140,114,88,94,56], "Apex Instinct", "Tyrant Cataclysm", "beam", "The 600-BST Obsidian Tyrant King; its thundering roar sends ripples through every pool in the Basin."),

    (136, "Giganpup", "Gigan", "pup", ["Dragon", "Steel"], "Cretaceous", "fossil_ruins", "Primal Gible / Hatchling Giganotosaurus", None, [56,74,56,56,48,60], "Blade Tooth", "Steel Nip", "lunge", "Its serrated mineral teeth gleam like forged silver even in dim cave shadows."),
    (137, "Carcharo", "Carcha", "ro", ["Dragon", "Steel"], "Cretaceous", "fossil_ruins", "Carcharodontosaurus", "Giganpup", [78,102,78,78,68,76], "Blade Tooth", "Serrated Rush", "lunge", "Carves deep glowing grooves into canyon walls to mark its hunting territory."),
    (138, "Gigantapex", "Gigant", "apex", ["Dragon", "Steel"], "Cretaceous", "fossil_ruins", "Primal Garchomp / Blade Giganotosaurus (600 BST)", "Carcharo", [104,136,102,94,84,80], "Blade Tooth", "Titanium Fang", "lunge", "The 600-BST Silver-Fanged Rival to Rexolith, capable of clashing beams with pure blade fury."),

    # --- THE 13 NEW MESOZOIC LEGENDARIES & MYTHICALS (#139 - #151) ---
    (139, "Voltaeryx", "Volta", "eryx", ["Electric", "Flying"], "Triassic", "sky_cliffs", "Legendary #1 — Triassic Storm Herald", None, [84,105,78,125,82,126], "Monsoon Charge", "Cretaceous Bolt", "beam", "Storm-feathered herald that rides monsoon squalls above the fossil bridges at supersonic speed."),
    (140, "Tarwraith", "Tar", "wraith", ["Ghost", "Poison"], "Cretaceous", "tar_marshes", "Legendary #2 — La Brea Unrevived Fossil Phantom", None, [92,80,88,132,108,100], "Fossil Grudge", "Asphalt Requiem", "proj", "Born from the sorrow of ancient creatures trapped in primordial tar pits; leaves slowing tar pools."),
    (141, "Glaciomast", "Glacio", "mast", ["Ice", "Steel"], "Cretaceous", "fossil_ruins", "Legendary #3 — Permafrost Stratum Warden", None, [110,120,132,78,96,64], "Glacial Lock", "Cryo Stratum", "beam", "Armored permafrost warden guarding the polar cavern where Ice-Age relics sleep in stasis."),
    (142, "Gondwaroot", "Gondwa", "root", ["Grass", "Ground"], "Jurassic", "giant_fern_basin", "Legendary #4 — World-Tree Sauropod Titan", None, [138,122,130,105,115,60], "Continental Drift", "Pangea Tremor", "proj", "A living continental rainforest sauropod whose footsteps sprout ancient cycads and towering ferns."),
    (143, "Calderex", "Calde", "rex", ["Fire", "Rock"], "Cretaceous", "caldera_ridge", "Legendary #5 — Molten Mantle Tyrant Sovereign", None, [112,150,136,100,90,92], "Permian Mantle", "Caldera Rupture", "beam", "Worshipped by the Caldera Wardens; every roar cracks basalt crust into rivers of glowing magma."),
    (144, "Thalassor", "Thalas", "sor", ["Water", "Dragon"], "Cretaceous", "panthalassic_reef", "Legendary #6 — Panthalassic Mosasaur Leviathan", None, [116,108,100,148,120,88], "Abyssal Trench", "Tidal Cataclysm", "beam", "Bioluminescent deep-sea sovereign worshipped by the Abyssal Current to awaken the primeval ocean."),
    (145, "Chicxulith", "Chicxu", "lith", ["Rock", "Dark"], "Zero Stratum", "zero_stratum", "Legendary #7 — Extinction Meteor Fusion Husk (Kyurem-role)", None, [125,130,100,130,95,90], "Impact Winter", "K-Pg Crater", "proj", "The alien meteoric core buried beneath the Seventh Stratum; Dr. Vesper seeks to force it into a Triple Fusion."),
    (146, "Aurevoir", "Aure", "voir", ["Psychic", "Fairy"], "Cretaceous", "amber_canopy", "Legendary #8 — PRIMAL GARDEVOIR (The Amber Oracle)", None, [96,75,90,150,154,115], "Resin Foresight", "Amber Singularity", "proj", "The First Oracle who foresaw the Cretaceous Extinction and sealed Pangea Basin inside her own golden amber barrier."),
    (147, "Quetzalquaza", "Quetzal", "quaza", ["Dragon", "Flying"], "Cretaceous", "sky_cliffs", "Legendary #9 — ANCIENT PRIMAL RAYQUAZA (Sky-Sovereign)", None, [110,145,95,145,95,110], "Mesozoic Jetstream", "Stratosphere Plume", "beam", "Feathered emerald Sky-Sovereign of Pangea whose molten-gold plumage parted the Cretaceous ash clouds."),
    (148, "Solatitan", "Sola", "titan", ["Bug", "Fire"], "Triassic", "amber_canopy", "Mythical #10 — Dawn-Amber Sun Scarab", None, [90,85,95,130,105,95], "Amber Stasis", "Epoch Flare", "proj", "Rolls miniature suns of hardened golden resin capable of freezing a fatal blow in timeless amber."),
    (149, "Aetheronyx", "Aether", "onyx", ["Fighting", "Psychic"], "Cretaceous", "fossil_ruins", "Mythical #11 — Star-Claw First Natural Fusion", None, [86,124,80,114,80,116], "Spliced Instinct", "Helix Slash", "lunge", "The very first natural fusion born where meteoric amber collided with primeval jungle DNA."),
    (150, "Nautilore", "Nauti", "lore", ["Water", "Psychic"], "Jurassic", "panthalassic_reef", "Mythical #12 — Spiral Archive of Every Fossil", None, [104,72,116,116,118,74], "Strata Recall", "Shell of Ages", "proj", "Every chamber inside its luminous spiral shell encodes the complete genetic memory of an extinct species."),
    (151, "Chronofossil", "Chrono", "fossil", ["Normal", "Dragon"], "Zero Stratum", "zero_stratum", "Mythical #13 — Zero-Stratum Uncut Amber Heart", None, [100,100,100,100,100,100], "Prime Genome", "Genesis Splice", "beam", "Sleeping at the Zero Stratum beneath all fossils; holds the ancestral blueprint of every Mesozoic creature."),
]

assert len(SPECIES_DATA) == 151, f"Expected 151 species, got {len(SPECIES_DATA)}"
names = [row[1] for row in SPECIES_DATA]
assert len(names) == len(set(names)), "Duplicate species names found!"
dex_nums = [row[0] for row in SPECIES_DATA]
assert dex_nums == list(range(1, 152)), "Dex numbers must be strictly 1..151!"

# Build forward evolution links automatically
evolves_to_map = {}
for row in SPECIES_DATA:
    if row[8]:
        assert row[8] in names, f"Missing evolves_from parent: {row[8]}"
        evolves_to_map.setdefault(row[8], []).append(row[1])

records = []
for row in SPECIES_DATA:
    dex, name, prefix, suffix, types, era, biome, insp, ev_from, st, abil, move, mkind, lore = row
    rec = {
        "dex": dex,
        "id": name.lower(),
        "name": name,
        "prefix": prefix,
        "suffix": suffix,
        "types": types,
        "era": era,
        "biome": biome,
        "inspiration": insp,
        "evolves_from": ev_from,
        "evolves_to": evolves_to_map.get(name, []),
        "base_stats": {
            "hp": st[0], "atk": st[1], "def": st[2],
            "spa": st[3], "spd": st[4], "spe": st[5]
        },
        "bst": sum(st),
        "ability": abil,
        "signature_move": {"name": move, "kind": mkind},
        "lore": lore,
    }
    records.append(rec)

out_json = Path("/home/antigravity/amber_epoch_godot/data/mesozoic_dex_151.json")
out_json.write_text(json.dumps({
    "region": "Pangea Basin (Amber Epoch)",
    "total_species": len(records),
    "mesozoic_fusion_combinations": len(records) * len(records),
    "species": records
}, indent=2), encoding="utf-8")

# Type distribution summary
type_counts = {}
for r in records:
    for t in r["types"]:
        type_counts[t] = type_counts.get(t, 0) + 1

print(f"SUCCESS: Wrote {len(records)} unique Mesozoic species to {out_json}")
print("Type coverage:", dict(sorted(type_counts.items())))
