class_name TreeOfWisdom extends Node2D
## 智慧树

const FEED_HIGHLIGHT_SHADER := preload("res://vanilla/scenes/tree_of_wisdom_scene/tree_of_wisdom/tree_feed_highlight.gdshader")

var _trunk_highlight: ShaderMaterial
var _foliage_highlight: ShaderMaterial

@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_trunk_highlight = ShaderMaterial.new()
	_trunk_highlight.shader = FEED_HIGHLIGHT_SHADER
	_foliage_highlight = ShaderMaterial.new()
	_foliage_highlight.shader = FEED_HIGHLIGHT_SHADER
	for part in get_children():
		if part is Sprite2D:
			if part.name.begins_with("Tree"):
				part.material = _trunk_highlight
			elif part.name.begins_with("Leaf") or part.name.begins_with("Bunch") or part.name.begins_with("Overlay"):
				part.material = _foliage_highlight


## 显示指定树高。成长时从头播放，静态展示时停在最后一帧。
func show_height(height: int, animate := false) -> void:
	var animation := &"Start" if height <= 0 else StringName("Grow%d" % mini(height, 51 if animate else 50))
	_animation_player.play(animation, -1.0, 8.0 / 12.0)
	if animate:
		_animation_player.seek(0.0, true)
	else:
		_animation_player.seek(_animation_player.get_animation(animation).length, true)
		_animation_player.pause()


func set_feed_highlight(active: bool, height: int) -> void:
	var trunk_strength := 0.0
	var foliage_strength := 0.0
	if active:
		trunk_strength = 0.50 if height < 18 else 0.19
		foliage_strength = 0.13
	_trunk_highlight.set_shader_parameter(&"strength", trunk_strength)
	_foliage_highlight.set_shader_parameter(&"strength", foliage_strength)
