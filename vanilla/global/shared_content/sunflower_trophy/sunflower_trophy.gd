class_name SunflowerTrophy extends Node2D
## 菜单奖杯

const SILVER_TOOLTIP := "收集齐所有迷你游戏, 解谜模式和生存模式里的战利品, 将获得金色向日葵!"
const GOLD_TOOLTIP := "你已经完成1次冒险咯!"
const GOLD_TOOLTIP_PLURAL := "你已经完成{COUNT} 次冒险！"

enum Award {
	None,
	Silver,
	Gold,
}

@export var trophy_sprite: Sprite2D

@export var sparkle: TrophySparkle

@export var hover_target: Control
@export var hover_tooltip: HoverTooltip

func _ready() -> void:
	hover_target.mouse_entered.connect(_on_mouse_entered)
	hover_target.mouse_exited.connect(hover_tooltip.hide_tooltip)
	hover_target.gui_input.connect(_on_gui_input)
	visibility_changed.connect(hover_tooltip.hide_tooltip)
	hover_tooltip.hide_tooltip()

func show_award(award: Award, adventure_count: int) -> void:
	hover_tooltip.hide_tooltip()
	visible = award != Award.None
	trophy_sprite.frame = 1 if award == Award.Gold else 0
	match award:
		Award.None:
			hover_tooltip.set_text("")
		Award.Silver:
			hover_tooltip.set_text(SILVER_TOOLTIP)
		Award.Gold:
			hover_tooltip.set_text(GOLD_TOOLTIP if adventure_count == 1 else \
				GOLD_TOOLTIP_PLURAL.replace("{COUNT}", str(adventure_count)))
	sparkle.reset()


func _on_mouse_entered() -> void:
	if is_visible_in_tree():
		hover_tooltip.show_tooltip()

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		hover_tooltip.hide_tooltip()
