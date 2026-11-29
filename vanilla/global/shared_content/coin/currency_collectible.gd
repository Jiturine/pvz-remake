class_name CurrencyCollectible extends Entity
## 可点击收集的钱币基类

## 钱币实际金额
@export var coin_value: int = 10

@export var animation_tree: AnimationTree

## 钱币的点击区域
@export var collect_button: Button

## 钱币进入收集流程时触发
signal collection_started(coin: CurrencyCollectible)

## 未被收集的钱币自然过期时发出；普通移除不触发。
signal expired

## 场景提供的结算入口；未设置时沿用战斗结算。
## 运行时绑定，不写入战场快照。
var collection_handler: Callable

## 是否已经进入收集流程。
var is_collected := false

func _ready() -> void:
	if animation_tree:
		animation_tree.set(&"parameters/TimeScale/scale", randf_range(0.6, 1.0))

# 响应钱币点击，并进入统一的收集流程。
func _on_button_pressed() -> void:
	collect()

## 开始收集
func collect() -> void:
	if is_collected or is_queued_for_deletion():
		return
	is_collected = true
	Global.audio_manager.play_sfx(&"diamond" if entity_id == &"diamond" else &"coin_collect")
	if collection_handler.is_valid():
		collection_handler.call(self)
	else:
		Global.game.battle.collect_money(self)
	if collect_button:
		collect_button.queue_free()
	collection_started.emit(self)

## 自然淡出结束
func expire() -> void:
	if is_collected or is_queued_for_deletion():
		return
	queue_free()
	expired.emit()

func save() -> Dictionary:
	var data := super.save()
	data["coin_value"] = coin_value
	data["is_collected"] = is_collected
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	coin_value = int(data["coin_value"])
	is_collected = data.get("is_collected", false)
	if is_collected and collect_button:
		collect_button.queue_free()
