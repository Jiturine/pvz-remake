class_name FrontyardDay extends Board
## 前院白天场地

## 前院背景节点。
@export var background: Sprite2D

## 没有草皮的前院背景
@export var unsodded_background_texture: Texture2D

## 完整五行草皮的前院背景
@export var sodded_background_texture: Texture2D

## 一行草皮覆盖图
@export var sod_1_row: Sprite2D

## 三行草皮覆盖图
@export var sod_3_row: Sprite2D

## 从三行扩展至五行时承载完整前院背景的渐显节点
@export var full_sod_reveal: Sprite2D

## 五行对应的草皮卷动画
@export var sod_rolls: Array[SodRoll] = []

## 草皮卷沿途生成的泥土粒子场景
@export var sod_roll_particles_scene: PackedScene

## 前四关会使用的草皮布局
enum SodLayout {
	UNSODDED,
	ONE_ROW,
	THREE_ROWS,
	FIVE_ROWS,
}

const GRID_COLS := 9
const GRID_ROWS := 5
const GRID_X_MIN := 300.0
const GRID_X_MAX := 1020.0
const GRID_Y_MIN := 80.0
const GRID_Y_MAX := 580.0

const CELL_WIDTH := (GRID_X_MAX - GRID_X_MIN) / GRID_COLS
const CELL_HEIGHT := (GRID_Y_MAX - GRID_Y_MIN) / GRID_ROWS
const Z_SCALE := 80.0
const GRID_ANCHOR_OFFSET_Y := 17.0

const SOD_ROLL_DURATION := 1.958333

var _full_sod_source_x := 0.0
var _full_sod_reveal_width := 0.0
var _sod_roll_sound_id := -1

func _ready() -> void:
	super._ready()  # 创建 PhysicsServer3D space
	_prepare_sod_sprite(sod_1_row)
	_prepare_sod_sprite(sod_3_row)
	_prepare_full_sod_reveal()
	set_sod_layout(SodLayout.FIVE_ROWS)
	_init_gizmos()
	tree_exiting.connect(_stop_sod_roll_sound)

func _init_gizmos() -> void:
	Global.gizmo_manager.ensure_canvas()
	enter_existing_entities()

func get_grid_columns() -> int:
	return GRID_COLS


func get_grid_rows() -> int:
	return GRID_ROWS


func is_under_ground(pos: Vector3) -> bool:
	return pos.z < 0.0


func is_in_water(_pos: Vector3) -> bool:
	return false


func get_grid_right_boundary() -> float:
	return GRID_COLS + 0.5


func is_water_row(_row: int) -> bool:
	return false


func coord_2d_is_in_grid(pos: Vector2) -> bool:
	return pos.x >= GRID_X_MIN and pos.x < GRID_X_MAX \
		and pos.y >= GRID_Y_MIN and pos.y < GRID_Y_MAX

## 2D 坐标 → 格子坐标 [col, row]，越界返回 null
func coord_2d_to_grid(pos: Vector2) -> Vector2i:
	var col := clampi(int((pos.x - GRID_X_MIN) / CELL_WIDTH), 0, GRID_COLS - 1)
	var row := clampi(int((pos.y - GRID_Y_MIN) / CELL_HEIGHT), 0, GRID_ROWS - 1)
	return Vector2i(col, row)

## 格子坐标 → 格子中心的 2D 坐标
func coord_grid_to_2d(col: int, row: int) -> Vector2:
	return Vector2(
		GRID_X_MIN + (col + 0.5) * CELL_WIDTH,
		GRID_Y_MIN + (row + 0.5) * CELL_HEIGHT,
	)

func coord_2d_y_to_3d_z(y: float) -> float:
	return -y / Z_SCALE

func coord_2d_x_to_3d_x(x: float) -> float:
	return x / CELL_WIDTH

## 3D 坐标 → 2D 屏幕坐标
func coord_3d_to_2d(coord: Vector3) -> Vector2:
	return Vector2(
		GRID_X_MIN + coord.x * CELL_WIDTH,
		GRID_Y_MIN + coord.y * CELL_HEIGHT - coord.z * Z_SCALE,
	)

## 格子坐标 → 3D 坐标（植物种植锚点）
func coord_grid_to_3d(col: int, row: int) -> Vector3:
	return Vector3(
		col + 0.5,
		row + 1.0 - GRID_ANCHOR_OFFSET_Y / CELL_HEIGHT,
		0.0,
	)
	
func is_out_of_field(coord: Vector3) -> bool:
	return coord.x > 10 or coord.x < -1 or coord.z > 10 or coord.z < -10 or coord.y > 6 or coord.y < -1

## 立即显示指定草皮状态，不播放展开动画。
func set_sod_layout(layout: SodLayout) -> void:
	_stop_sod_rolls()
	match layout:
		SodLayout.UNSODDED:
			background.texture = unsodded_background_texture
			_set_sod_reveal(sod_1_row, 0.0)
			_set_sod_reveal(sod_3_row, 0.0)
			_set_full_sod_reveal(0.0)
		SodLayout.ONE_ROW:
			background.texture = unsodded_background_texture
			_set_sod_reveal(sod_1_row, 1.0)
			_set_sod_reveal(sod_3_row, 0.0)
			_set_full_sod_reveal(0.0)
		SodLayout.THREE_ROWS:
			background.texture = unsodded_background_texture
			_set_sod_reveal(sod_1_row, 1.0)
			_set_sod_reveal(sod_3_row, 1.0)
			_set_full_sod_reveal(0.0)
		SodLayout.FIVE_ROWS:
			background.texture = sodded_background_texture
			_set_sod_reveal(sod_1_row, 0.0)
			_set_sod_reveal(sod_3_row, 0.0)
			_set_full_sod_reveal(0.0)


## 从裸地向右展开一行草皮，并在动画完成后保留最终状态。
func roll_out_one_row() -> void:
	set_sod_layout(SodLayout.ONE_ROW)
	_set_sod_reveal(sod_1_row, 0.0)
	_sod_roll_sound_id = Global.audio_manager.play_sfx(&"sod_roll")
	var roll := _get_sod_roll(2)
	if roll:
		roll.play_roll()
		_spawn_sod_roll_particles(roll)
	await _animate_sod_reveal(sod_1_row, SOD_ROLL_DURATION)
	_stop_sod_roll_sound()
	if roll:
		roll.stop_roll()
	_set_sod_reveal(sod_1_row, 1.0)


## 从中间一行向上下各展开一行草皮。
func roll_out_three_rows() -> void:
	set_sod_layout(SodLayout.ONE_ROW)
	_set_sod_reveal(sod_3_row, 0.0)
	_sod_roll_sound_id = Global.audio_manager.play_sfx(&"sod_roll")
	var rolls: Array[SodRoll] = [_get_sod_roll(1), _get_sod_roll(3)]
	_start_sod_rolls(rolls)
	await _animate_sod_reveal(sod_3_row, SOD_ROLL_DURATION)
	_stop_sod_roll_sound()
	_stop_selected_sod_rolls(rolls)
	_set_sod_reveal(sod_3_row, 1.0)


## 从三行草皮向上下边缘展开为完整五行草皮。
func roll_out_five_rows() -> void:
	set_sod_layout(SodLayout.THREE_ROWS)
	_set_full_sod_reveal(0.0)
	_sod_roll_sound_id = Global.audio_manager.play_sfx(&"sod_roll")
	var rolls: Array[SodRoll] = [_get_sod_roll(0), _get_sod_roll(4)]
	_start_sod_rolls(rolls)
	var tween := create_tween()
	tween.tween_method(_set_full_sod_reveal, 0.0, 1.0, SOD_ROLL_DURATION)
	await tween.finished
	_stop_sod_roll_sound()
	_stop_selected_sod_rolls(rolls)
	set_sod_layout(SodLayout.FIVE_ROWS)

func _stop_sod_roll_sound() -> void:
	Global.audio_manager.stop_sfx(&"sod_roll", _sod_roll_sound_id)
	_sod_roll_sound_id = -1


## 返回指定行当前是否具有可种植草皮。
func is_sodded_row(row: int, layout: SodLayout) -> bool:
	match layout:
		SodLayout.ONE_ROW:
			return row == 2
		SodLayout.THREE_ROWS:
			return row >= 1 and row <= 3
		SodLayout.FIVE_ROWS:
			return row >= 0 and row < GRID_ROWS
	return false


func _prepare_sod_sprite(sprite: Sprite2D) -> void:
	if sprite == null or sprite.texture == null:
		return
	var texture_size := sprite.texture.get_size()
	sprite.position -= texture_size * 0.5
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Vector2.ZERO, texture_size)


func _prepare_full_sod_reveal() -> void:
	if full_sod_reveal == null or sodded_background_texture == null or sod_3_row == null:
		return
	full_sod_reveal.texture = sodded_background_texture
	full_sod_reveal.centered = false
	full_sod_reveal.region_enabled = true
	# 直接复用三行草皮已经校准好的横向范围，避免原版背景坐标与本项目扩展背景错位。
	full_sod_reveal.position = Vector2(sod_3_row.position.x, background.position.y)
	_full_sod_source_x = sod_3_row.position.x - background.position.x
	_full_sod_reveal_width = sod_3_row.texture.get_width()


func _set_full_sod_reveal(progress: float) -> void:
	if full_sod_reveal == null or sodded_background_texture == null:
		return
	var texture_size := sodded_background_texture.get_size()
	var width := _full_sod_reveal_width * clampf(progress, 0.0, 1.0)
	full_sod_reveal.visible = width > 0.0
	full_sod_reveal.region_rect = Rect2(_full_sod_source_x, 0.0, width, texture_size.y)


func _animate_sod_reveal(sprite: Sprite2D, duration: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(progress: float) -> void:
		_set_sod_reveal(sprite, progress)
	, 0.0, 1.0, duration)
	await tween.finished


func _set_sod_reveal(sprite: Sprite2D, progress: float) -> void:
	if sprite == null or sprite.texture == null:
		return
	var texture_size := sprite.texture.get_size()
	sprite.visible = progress > 0.0
	sprite.region_rect = Rect2(0.0, 0.0, texture_size.x * clampf(progress, 0.0, 1.0), texture_size.y)


func _get_sod_roll(row: int) -> SodRoll:
	if row < 0 or row >= sod_rolls.size():
		return null
	return sod_rolls[row]


func _stop_sod_rolls() -> void:
	for roll in sod_rolls:
		if roll:
			roll.stop_roll()


func _start_sod_rolls(rolls: Array[SodRoll]) -> void:
	for roll in rolls:
		if roll:
			roll.play_roll()
			_spawn_sod_roll_particles(roll)


func _stop_selected_sod_rolls(rolls: Array[SodRoll]) -> void:
	for roll in rolls:
		if roll:
			roll.stop_roll()


func _spawn_sod_roll_particles(roll: SodRoll) -> void:
	if sod_roll_particles_scene == null or roll == null:
		return
	var particles := sod_roll_particles_scene.instantiate() as Node2D
	if particles == null:
		return
	roll.get_parent().add_child(particles)
	particles.position = roll.position
	
