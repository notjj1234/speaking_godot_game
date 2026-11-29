class_name LookOutfit
extends Resource
## A ready-made look ("Knight", "Wizard"...): only the parts it names change.

@export var id: String = ""
@export var display_name: String = ""
## {category: option id}
@export var look: Dictionary = {}
@export var icon: Texture2D
## "girl" / "boy" when the outfit sets a body, else "" (anyone).
@export var gender: String = ""
