class_name GardenLootMovementComponent extends DroppedItemMovementComponent
## 花园战利品复用高抛与落地运动，落地后停留15秒再淡出。

const FADE_DURATION := 0.15

var lifetime_left := 15.0
var fade_left := FADE_DURATION


func _init() -> void:
	gravity = 1500.0


func _process(delta: float) -> void:
	var loot := get_parent() as GardenLoot
	if loot.is_picked_up or loot.is_queued_for_deletion():
		return
	if not touch_ground:
		super._process(delta)
		return
	# 同帧跨过停留终点时，只把超出的时间用于淡出。
	var fade_delta := delta
	if lifetime_left > 0.0:
		lifetime_left -= delta
		if lifetime_left > 0.0:
			return
		fade_delta = -lifetime_left
		lifetime_left = 0.0
	fade_left = maxf(fade_left - fade_delta, 0.0)
	loot.modulate.a = fade_left / FADE_DURATION
	if fade_left <= 0.0:
		loot.expire()


func save() -> Dictionary:
	var data := super.save()
	data["lifetime_left"] = lifetime_left
	data["fade_left"] = fade_left
	return data


func restore(data: Dictionary) -> void:
	super.restore(data)
	lifetime_left = data["lifetime_left"]
	fade_left = data["fade_left"]
