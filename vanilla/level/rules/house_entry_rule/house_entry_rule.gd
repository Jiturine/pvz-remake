class_name HouseEntryRule extends LawnBattleRule
## 敌对僵尸越过进家线时触发关卡失败的规则

func start() -> void:
	level.add_battle_process_handler(_update)

func stop() -> void:
	level.remove_battle_process_handler(_update)

func _update(_delta: float) -> void:
	var zombie := find_failure(level.board)
	if zombie != null:
		level.lose(zombie)

func find_failure(board: Board) -> Zombie:
	for entity in board.get_entities(&"zombie"):
		var zombie := entity as Zombie
		if zombie == null or not _can_enter_house(zombie):
			continue
		var position_comp := Component.get_comp(zombie, Position3DComponent) as Position3DComponent
		if position_comp != null and position_comp.position_3d.x <= -1.0:
			return zombie
	return null

func _can_enter_house(zombie: Zombie) -> bool:
	return zombie.placed and not zombie.is_idle and GameplayQuery.is_alive(zombie) \
		and not GameplayQuery.is_dying(zombie) and not zombie.is_queued_for_deletion() \
		and zombie.faction == Character.Faction.Zombie and not zombie.has_tag(&"underground")
