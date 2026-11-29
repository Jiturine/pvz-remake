class_name ZombieNoteRewardDefinition extends AdventureRewardDefinition

@export var detail_texture: Texture2D
@export var detail_overlay_texture: Texture2D
@export var detail_overlay_offset := Vector2(51, 52)

func get_transition_color() -> Color:
	return Color.BLACK
