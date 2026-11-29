@abstract class_name GardenLoot extends Entity
## 花园战利品基类

## 自然过期消失时触发
signal expired

@export var button: Button

const FADE_DURATION := 0.15

var is_picked_up := false
var pickup_left := FADE_DURATION

func _ready() -> void:
	if not is_restoring:
		Global.audio_manager.play_sfx(&"chime")
	button.disabled = is_picked_up

func _process(delta: float) -> void:
	if not is_picked_up:
		return
	pickup_left -= delta
	modulate.a = clampf(pickup_left / FADE_DURATION, 0.0, 1.0)
	if pickup_left <= 0.0:
		queue_free()

func save() -> Dictionary:
	var data := super.save()
	data.merge({"is_picked_up": is_picked_up, "pickup_left": pickup_left})
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	is_picked_up = data["is_picked_up"]
	pickup_left = data["pickup_left"]

func collect() -> void:
	var board := context as Board
	if is_picked_up or is_queued_for_deletion() or board == null:
		return
	var battle := Global.game.get_battle_for(board)
	if battle == null or battle.lifecycle != Level.Lifecycle.Active or battle.phase not in [LawnBattleLevel.Phase.Playing, LawnBattleLevel.Phase.RewardPending]:
		return
	var rollback := _grant_reward()
	if not rollback.is_valid():
		return
	# 先标记领取，快照排除此物；成功落盘后再播放拾取表现。
	is_picked_up = true
	var error := Global.game.save_manager.save(battle.definition.id, battle)
	var snapshot_saved := error == OK
	if snapshot_saved:
		error = Global.game.player_manager.save_current_profile()
	if error != OK:
		rollback.call()
		is_picked_up = false
		# 快照保存可能已刷入击杀统计，失败时也把奖励回退写回档案。
		var profile_error := Global.game.player_manager.save_current_profile()
		var snapshot_error := OK
		if snapshot_saved:
			snapshot_error = Global.game.save_manager.save(battle.definition.id, battle)
		push_error("花园奖励保存失败，已取消领取：%s；回退档案：%s，回退快照：%s。" % [
			error_string(error), error_string(profile_error), error_string(snapshot_error)])
		return
	button.disabled = true
	_start_pickup()
	Global.audio_manager.play_sfx(&"prize")
	var effect := Global.entity_registry.create(&"present_pickup")
	board.add_entity(effect)
	effect.global_position = global_position

## 自然消失不发放奖励，也不影响连续拾币。
func expire() -> void:
	if is_picked_up or is_queued_for_deletion():
		return
	queue_free()
	expired.emit()

## 返回有效的回退回调表示已发放；无效回调表示当前无法领取。
@abstract func _grant_reward() -> Callable

func _start_pickup() -> void:
	pickup_left = FADE_DURATION
