class_name BerryTree
extends BerrySoilPatch

## Full Ripe Overworld Berry Tree prefab extending BerrySoilPatch.
## Starts at Stage 4 (RIPE) with Gen 8 Shake-Risk harvesting & Canopy Ambushes,
## then transitions cleanly to Empty Loamy Soil for Gen 3/4 Planting & Watering!


func _init() -> void:
	initial_stage = 4 # GameState.BerryPlotStage.RIPE
