class_name BloverComponent extends Component
## 三叶草在吹风动画触发点清雾、吹走飞行气球，两秒后消失。

## 存活时间
var lifetime := 2.0

# 是否已经触发一次清雾与吹走，防止读档后重复执行。
var _activated := false

# 自触发以来的玩法时间，不依赖动画播放倍率。
var _elapsed := 0.0

func _ready() -> void:
	(get_parent() as Blover).placement_finished.connect(_on_placement_finished)
	(get_parent() as Blover).on_blow_trigger.connect(_on_blow_trigger)

func _process(delta: float) -> void:
	var board := (get_parent() as Entity).context as Board
	var plant := get_parent() as Blover
	if not enabled or not plant.placed or not _activated:
		return
	_elapsed += delta
	if _elapsed >= lifetime:
		board.remove_plant_entity(plant)
		plant.queue_free()

func initialize(data: Dictionary) -> void:
	lifetime = data.get("lifetime", lifetime)

func save() -> Dictionary:
	return {
		"activated": _activated, 
		"elapsed": _elapsed,
		"lifetime": lifetime
	}

func restore(data: Dictionary) -> void:
	_activated = data.get("activated", _activated)
	_elapsed = data.get("elapsed", _elapsed)
	lifetime = data.get("lifetime", lifetime)

func _on_placement_finished() -> void:
	(get_parent() as Blover).play_blow_animation()

func _on_blow_trigger() -> void:
	var board := (get_parent() as Entity).context as Board
	if not enabled or not (get_parent() as Blover).placed or _activated:
		return
	_activated = true
	var battle := Global.game.get_battle_for(board)
	if battle != null:
		for rule in battle.rules:
			if rule is FogRule:
				rule.blow_away()
	for entity in board.get_entities(&"zombie"):
		var balloon_comp := Component.get_comp(entity, BalloonZombieMovementComponent) as BalloonZombieMovementComponent
		if balloon_comp:
			balloon_comp.blow_away()
	Global.audio_manager.play_sfx(&"blover")
