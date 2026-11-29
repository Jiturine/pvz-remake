class_name LevelTitle extends BasePanel
## 在战斗界面右下角显示当前关卡名称

const RIGHT_MARGIN_WITHOUT_METER := 20.0
const RIGHT_MARGIN_WITH_METER := 207.0

## 显示关卡名称的文本节点
@export var label: Label

## 设置关卡名称
func set_title(text: String) -> void:
	label.text = text

## 根据波次进度条是否出现，切换位置
func set_progress_meter_visible(visible: bool) -> void:
	label.offset_right = -RIGHT_MARGIN_WITH_METER if visible else -RIGHT_MARGIN_WITHOUT_METER
