class_name CoinBank extends BasePanel
## 钱币栏

@export var body: CanvasItem
@export var amount_label: Label
@export var collect_target: Node2D

const FADE_DURATION := 0.15

## 是否常驻显示。
var persistent := true

## 非常驻时，更新金额后的显示秒数
var display_duration := 10.0

var _visible_time := 0.0
var _initial_amount := 0

func setup(data: Dictionary) -> void:
	persistent = data.get("persistent", true)
	if not persistent:
		display_duration = data.get("display_duration", 10.0)
	_initial_amount = data.get("amount", 0)

func _ready() -> void:
	set_process(not persistent)
	if not persistent:
		body.modulate.a = 0.0
		body.hide()
	else:
		show_amount(_initial_amount)

func _process(delta: float) -> void:
	if persistent or not body.visible:
		return
	_visible_time = maxf(_visible_time - delta, 0.0)
	if _visible_time <= FADE_DURATION:
		body.modulate.a = _visible_time / FADE_DURATION
	if _visible_time <= 0.0:
		body.hide()

## 更新金额并重新开始显示计时
func show_amount(value: int) -> void:
	amount_label.text = "$%d" % value
	if not persistent:
		_visible_time = display_duration
	body.modulate.a = 1.0
	body.show()
