class_name AdventureMenuButton extends AnimatedButton
## 主菜单的冒险模式入口

## 关卡数字的图集
@export var number_texture: Texture2D

## 大关数字对应的渲染矩形
@export var area_number: TextureRect

## 小关数字对应的渲染矩形
@export var sub_level_number: TextureRect

var _number_gap: float

func _ready() -> void:
	super._ready()
	_number_gap = sub_level_number.position.x - area_number.position.x - area_number.size.x

func configure(area: int, sub_level: int) -> void:
	area_number.texture = _create_number_texture(area)
	sub_level_number.texture = _create_number_texture(sub_level)
	area_number.size = area_number.texture.get_size()
	sub_level_number.size = sub_level_number.texture.get_size()
	sub_level_number.position.x = area_number.position.x + area_number.size.x + _number_gap

func _create_number_texture(value: int) -> Texture2D:
	var text := str(value)
	var atlas := number_texture.get_image()
	var digit_size := Vector2i(int(atlas.get_width() / 10.0), atlas.get_height())
	var image := Image.create(digit_size.x * text.length(), digit_size.y, false, atlas.get_format())
	for index in text.length():
		image.blit_rect(atlas, Rect2i(Vector2i(int(text[index]) * digit_size.x, 0), digit_size),
			Vector2i(index * digit_size.x, 0))
	return ImageTexture.create_from_image(image)
