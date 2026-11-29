class_name FogRenderer extends Node2D
## 迷雾渲染器

const CELL_SOURCE_SIZE := Vector2(210.0, 190.0)
const LOOK_VARIANTS := 8
const FOG_SHADER := preload("res://vanilla/level/rules/fog_rule/fog.gdshader")
const FOG_RGB_TEXTURE := preload("res://vanilla/scenes/boards/fog/fog.jpg")
const FOG_ALPHA_TEXTURE := preload("res://vanilla/scenes/boards/fog/fog_.png")

static var _composed_fog_texture: ImageTexture

var _material := ShaderMaterial.new()
var _fog_amounts: Array[PackedFloat32Array]
var _columns: Array[Array] = []
var _right_edge: Array[Sprite2D] = []

static func get_accelerated_fog_texture() -> ImageTexture:
	return _compose_fog_texture(FOG_RGB_TEXTURE, FOG_ALPHA_TEXTURE)

func configure(
	p_board: Board,
	p_texture: Texture2D,
	p_amounts: Array[PackedFloat32Array],
	p_looks: Array[PackedInt32Array],
) -> void:
	for child in get_children():
		child.free()
	_columns.clear()
	_right_edge.clear()
	_fog_amounts = p_amounts
	_material.shader = FOG_SHADER
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 1
	var texture := _compose_fog_texture(FOG_RGB_TEXTURE, p_texture)
	var cell_size := p_board.get_grid_cell_size()
	var texture_scale := Vector2(cell_size.x / 80.0, cell_size.y / 85.0)
	var grid_columns := p_board.get_grid_columns()
	var grid_rows := p_board.get_grid_rows()

	for x in _fog_amounts.size():
		var column: Array[Sprite2D] = []
		var phase_x := 6.0 * PI * x / grid_columns
		for y in _fog_amounts[x].size():
			var look := p_looks[x][y % grid_rows]
			var phase := Vector2(phase_x, 6.0 * PI * y / (grid_rows + 1.0))
			# 每列使用实际投影位置，屋顶高度不会被展平成原点处的水平网格。
			# 末端额外雾行从最后一行外推，不要求地图接受越界行索引。
			var row := mini(y, grid_rows - 1)
			var center := p_board.coord_grid_to_2d(x, row) + Vector2(0.0, (y - row) * cell_size.y)
			var pos := center - cell_size * 0.5 + Vector2(-55.0, -70.0) * texture_scale
			column.append(_add_fog_sprite(texture, pos, texture_scale, look, phase))
			# 保持右侧补片与对应雾片的绘制顺序。
			if x == grid_columns - 1:
				var edge_position := pos + Vector2(cell_size.x, 0.0)
				_right_edge.append(_add_fog_sprite(texture, edge_position, texture_scale, look, phase))
		_columns.append(column)

func sync(p_offset: float, p_main_counter: float) -> void:
	position.x = p_offset
	_material.set_shader_parameter(&"fog_time", fmod(p_main_counter, 4500.0) * TAU)
	for x in _columns.size():
		var column: Array[Sprite2D] = _columns[x]
		for y in column.size():
			var alpha := _fog_amounts[x][y] / 255.0
			var sprite := column[y]
			if is_equal_approx(sprite.self_modulate.a, alpha):
				continue
			_set_alpha(sprite, alpha)
			if x == _columns.size() - 1 and not _right_edge.is_empty():
				_set_alpha(_right_edge[y], alpha)

func _add_fog_sprite(texture: Texture2D, pos: Vector2, sprite_scale: Vector2,
		look: int, phase: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.region_rect = Rect2(Vector2((look % LOOK_VARIANTS) * CELL_SOURCE_SIZE.x, 0.0), CELL_SOURCE_SIZE)
	sprite.position = pos
	sprite.scale = sprite_scale
	# 每片雾随渲染器排序，保持在战场内容之上。
	sprite.material = _material
	sprite.set_instance_shader_parameter(&"phase", phase)
	sprite.set_instance_shader_parameter(&"look", float(look))
	add_child(sprite)
	return sprite

func _set_alpha(sprite: Sprite2D, alpha: float) -> void:
	sprite.self_modulate.a = alpha
	sprite.visible = alpha > 0.0

static func _compose_fog_texture(rgb_texture: Texture2D, alpha_texture: Texture2D) -> ImageTexture:
	if _composed_fog_texture != null:
		return _composed_fog_texture
	var image := rgb_texture.get_image()
	var alpha_image := alpha_texture.get_image()
	image.convert(Image.FORMAT_RGBA8)
	alpha_image.convert(Image.FORMAT_RGBA8)
	assert(image.get_size() == alpha_image.get_size(), "迷雾的 RGB 图集与透明度图集尺寸必须一致。")
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			color.a = alpha_image.get_pixel(x, y).b
			image.set_pixel(x, y, color)
	_composed_fog_texture = ImageTexture.create_from_image(image)
	return _composed_fog_texture
