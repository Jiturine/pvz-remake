class_name ZombieDeathEffects extends RefCounted
## 无状态的死亡表现辅助接口

## 在棋盘生成灰烬替身；水中及尚未完全离水的僵尸不留下灰烬。
static func spawn_charred(zombie: Zombie, entity_id: StringName) -> Entity:
	var board := zombie.context as Board
	var source_comp := Component.require_comp(zombie, Position3DComponent) as Position3DComponent
	var point := source_comp.position_3d
	if board.is_in_water(point) or (board.is_water_row(board.get_nearest_row(point)) \
			and point.z < board.get_ground_z(point)):
		return null
	var charred := Global.entity_registry.create(entity_id, &"classic")
	var target_comp := Component.require_comp(charred, Position3DComponent) as Position3DComponent
	target_comp.position_3d = source_comp.position_3d
	if zombie.direction == Character.RIGHT:
		charred.scale.x *= -1.0
	charred.scale *= zombie.get_charred_visual_scale()
	board.add_entity(charred)
	return charred

## 推进已启动的尸体倒计时，末段淡出并在结束时移除，返回剩余时间
static func update_corpse(zombie: Zombie, time_left: float, delta: float, fade_time: float) -> float:
	if time_left < 0.0:
		return time_left
	time_left -= delta
	if time_left <= 0.0:
		zombie.queue_free()
	elif time_left <= fade_time:
		zombie.modulate.a = time_left / fade_time
	return time_left
