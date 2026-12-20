class_name PartyMenu
extends OverworldPauseMenu

## Dedicated class alias for the Carved-Basalt & Amber Thematic Party Menu (res://ui/party_menu.gd).
## Opens directly with focus on the 6-slot Active Party roster.


func open_menu(animate: bool = true) -> void:
	super.open_menu(animate)
	_focus_party_strip()
