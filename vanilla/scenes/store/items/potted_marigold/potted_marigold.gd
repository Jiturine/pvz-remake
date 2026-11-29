class_name PottedMarigold extends Node2D
## 金盏花幼苗商品

const MARIGOLD_COLORS := [
	Color8(255, 255, 255), Color8(230, 30, 195), Color8(250, 125, 5),
	Color8(255, 145, 215), Color8(160, 255, 245), Color8(230, 30, 30),
	Color8(5, 130, 255), Color8(195, 55, 235), Color8(235, 210, 255),
	Color8(255, 245, 55), Color8(180, 255, 105),
]


func _ready() -> void:
	_show_static_icon($Visual/Pot)
	_show_static_icon($Visual/Sprout)
	$Visual/Pot/Shadow.hide()


static func is_sold_out(profile: PlayerProfile, item_id: StringName) -> bool:
	var last_purchase_day: String = profile.store_item_states.get(item_id, {}).get("last_purchase_day", "")
	return last_purchase_day == _today() or GreenHouse.free_slots(profile).is_empty()


static func grant(profile: PlayerProfile, item_id: StringName) -> Callable:
	var slots := GreenHouse.free_slots(profile)
	var record := profile.zen_garden.create_plant(&"marigold", &"vanilla:greenhouse", slots.pick_random(),
		ZenGardenData.GrowthStage.Sprout, randi_range(3, 5), MARIGOLD_COLORS.pick_random())
	profile.store_item_states.get_or_add(item_id, {})["last_purchase_day"] = _today()
	# 购买失败时，商店会恢复商品状态，回调只需删除新建的盆栽。
	return func() -> void: profile.zen_garden.remove_plant(record.id)


static func _today() -> String:
	var local_time: int = int(Time.get_unix_time_from_system()) + Time.get_time_zone_from_system().bias * 60
	return Time.get_date_string_from_unix_time(local_time)


func _show_static_icon(visual: Node2D) -> void:
	# 商店按原版动画原点绘制缓存帧，去掉花园实例的脚底坐标修正。
	(visual.get_node("Body/BodyCorrect") as Node2D).position = Vector2.ZERO
	(visual.get_node("AnimationTree") as AnimationTree).active = false
	var player := visual.get_node("AnimationPlayer") as AnimationPlayer
	player.play(&"Idle")
	player.advance(0.0)
	player.pause()
