class_name HammerCursor extends BasePanel
## 锤子光标表现层

const CURSOR_DRAW_OFFSET := Vector2(-25.0, 16.0)

## 跟随鼠标绘制的锤子视觉。
@export var hammer: Hammer

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

func _process(_delta: float) -> void:
	hammer.position = get_viewport().get_mouse_position() + CURSOR_DRAW_OFFSET

## 播放一次挥击动画
func strike() -> void:
	hammer.play_whack()

## 在锤击位置显示 POW 提示
func show_pow(viewport_position: Vector2) -> void:
	var pow_particle := Global.entity_registry.create(&"whack_pow") as WhackPow
	pow_particle.position = viewport_position + Vector2(-3.0, 9.0)
	add_child(pow_particle)

func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
