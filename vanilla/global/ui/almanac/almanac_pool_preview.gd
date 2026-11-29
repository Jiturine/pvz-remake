class_name AlmanacPoolPreview extends Control
## 图鉴中的动态泳池背景。

enum PoolEnvironment {
	DAY,
	NIGHT,
}

const DAY_SURFACE := preload("res://vanilla/scenes/boards/backyard_day/pool_surface.tscn")
const NIGHT_SURFACE := preload("res://vanilla/scenes/boards/backyard_night/pool_surface_night.tscn")
const DAY_BACKGROUND := preload("res://vanilla/global/ui/almanac/images/Almanac_GroundPool.jpg")
const NIGHT_BACKGROUND := preload("res://vanilla/global/ui/almanac/images/Almanac_GroundNightPool.jpg")

const SURFACE_OFFSET := Vector2(-486.0, 27.0)

@export var environment := PoolEnvironment.DAY:
	set(value):
		environment = value
		if is_node_ready():
			_refresh()

@export var background: TextureRect
@export var surface_root: Node2D

var _surface: Node2D

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh()

func _refresh() -> void:
	if background == null or surface_root == null:
		push_error("图鉴背景：场景必须绑定 background 和 surface_root 节点。")
		return
	background.texture = NIGHT_BACKGROUND if environment == PoolEnvironment.NIGHT else DAY_BACKGROUND
	if is_instance_valid(_surface):
		_surface.queue_free()
		_surface = null
	_surface = (NIGHT_SURFACE if environment == PoolEnvironment.NIGHT else DAY_SURFACE).instantiate()
	_surface.position = SURFACE_OFFSET
	_surface.process_mode = Node.PROCESS_MODE_ALWAYS
	surface_root.add_child(_surface)
