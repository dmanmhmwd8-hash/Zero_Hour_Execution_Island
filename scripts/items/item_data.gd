class_name ItemData
extends Resource
## Reusable item definition resource (resources/items/*.tres).

@export var id: String = ""
@export var name_ar: String = ""
## "heavy" (main hand slot) or "small" (pocket bag).
@export var display_type: String = "small"
@export var weight: float = 0.0
@export var icon_color: Color = Color.WHITE
@export var description: String = ""
