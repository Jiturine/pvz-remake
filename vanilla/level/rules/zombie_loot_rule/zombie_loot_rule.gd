class_name ZombieLootRule extends LawnBattleRule
## 僵尸死亡掉落规则

var config: ZombieLootRuleConfig:
	get:
		return rule_config as ZombieLootRuleConfig
var _checked: Dictionary[int, bool] = {}
var _watched: Dictionary[int, WeakRef] = {}

func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := super.validate(battle, settings)
	var loot_config := settings as ZombieLootRuleConfig
	if loot_config == null:
		return errors
	for chance in [loot_config.plant_chance, loot_config.chocolate_chance, loot_config.diamond_chance,
			loot_config.gold_coin_chance, loot_config.silver_coin_chance]:
		if not is_finite(chance) or chance < 0.0 or chance > 1.0:
			errors.append("掉落概率必须在 0 到 1 之间。")
			break
	for id in loot_config.plant_pool:
		var definition := Global.entity_registry.get_definition(id)
		if definition == null or definition.category != &"plant":
			errors.append("盆栽掉落池包含未注册的植物：%s。" % id)
	return errors

func setup(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> void:
	if settings is ZombieLootRuleConfig:
		super.setup(battle, settings)
	else:
		var default_config := ZombieLootRuleConfig.new()
		if settings != null:
			default_config.rule_id = settings.rule_id
		super.setup(battle, default_config)

func start() -> void:
	var container := level.board.zombies_node
	if container.child_entered_tree.is_connected(_watch_zombie):
		return
	container.child_entered_tree.connect(_watch_zombie)
	for node in container.get_children():
		_watch_zombie(node)

func stop() -> void:
	if level != null and is_instance_valid(level.board):
		var container := level.board.zombies_node
		if container.child_entered_tree.is_connected(_watch_zombie):
			container.child_entered_tree.disconnect(_watch_zombie)
	for reference in _watched.values():
		var health_comp := reference.get_ref() as HealthComponent
		if health_comp != null:
			_unwatch_health(health_comp)
	_watched.clear()

func save() -> Dictionary:
	return {"checked": _checked.duplicate()}

func restore(data: Dictionary) -> void:
	stop()
	_checked.assign(data.get("checked", {}))

func _watch_zombie(node: Node) -> void:
	if not node is Zombie or node.is_queued_for_deletion():
		return
	var health_comp := Component.get_comp(node, HealthComponent) as HealthComponent
	if health_comp == null:
		return
	var callback := _on_health_changed.bind(node, health_comp)
	if not health_comp.health_changed.is_connected(callback):
		# 接管既有实体时不补结算死亡，读档后的死者也不例外。
		if not GameplayQuery.is_alive(node):
			_checked[node.ensure_persistent_id()] = true
		health_comp.health_changed.connect(callback)
		_watched[health_comp.get_instance_id()] = weakref(health_comp)
		health_comp.tree_exiting.connect(_unwatch_health.bind(health_comp, true), CONNECT_ONE_SHOT)

func _unwatch_health(health_comp: HealthComponent, leaving_tree: bool = false) -> void:
	var zombie := health_comp.get_parent() as Zombie
	var callback := _on_health_changed.bind(zombie, health_comp)
	if health_comp.health_changed.is_connected(callback):
		health_comp.health_changed.disconnect(callback)
	var exit_callback := _unwatch_health.bind(health_comp, true)
	if health_comp.tree_exiting.is_connected(exit_callback):
		health_comp.tree_exiting.disconnect(exit_callback)
	_watched.erase(health_comp.get_instance_id())
	if leaving_tree and zombie != null:
		_checked.erase(zombie.persistent_id)

func _on_health_changed(zombie: Zombie, health_comp: HealthComponent) -> void:
	if not zombie.placed or zombie.is_restoring or GameplayQuery.is_alive(zombie):
		return
	if _claim_death(zombie):
		_drop_loot(zombie, health_comp)

func _claim_death(zombie: Zombie) -> bool:
	var id := zombie.ensure_persistent_id()
	if _checked.has(id):
		return false
	_checked[id] = true
	return true

func _drop_loot(zombie: Zombie, health_comp: HealthComponent) -> void:
	var coin_id := _select_coin(zombie, health_comp)
	if coin_id.is_empty():
		return
	if coin_id in [&"present_plant", &"chocolate"]:
		var loot := Global.entity_registry.create(coin_id, &"classic") as GardenLoot
		if loot is GardenPlantLoot:
			(loot as GardenPlantLoot).setup(config.plant_pool.pick_random())
		level.board.add_entity(loot)
		(Component.require_comp(loot, GardenLootMovementComponent) as GardenLootMovementComponent).create_from_drop(
			zombie.global_position + Vector2(-20.0, -45.0)
		)
		return
	var coin := Global.entity_registry.create(coin_id, &"classic") as CurrencyCollectible
	if coin == null:
		return
	level.board.add_entity(coin)
	(Component.require_comp(coin, CurrencyMovementComponent) as CurrencyMovementComponent).create_from_drop(
		zombie.global_position + Vector2(-20.0, -45.0)
	)

func _select_coin(zombie: Zombie, health_comp: HealthComponent) -> StringName:
	return _select_drop(randi_range(0, 29999), _get_drop_factor(zombie, health_comp))

## 固定随机值入口便于验证门槛和概率边界，所有区间共享一次随机抽样。
func _select_drop(hit: int, factor: int) -> StringName:
	var profile := Global.game.player_manager.current_profile
	if not config.enabled:
		return &""
	# 使用原版抽样区间的中点，避免归一化后的舍入改变概率边界。
	var roll := (hit + 0.5) / 30000.0
	var threshold := 0.0
	if config.plant_chance > 0.0 and not config.plant_pool.is_empty():
		var pending := 0
		for entity in level.board.get_entities(&"collectible"):
			if entity is GardenPlantLoot and not entity.is_picked_up and not entity.is_queued_for_deletion():
				pending += 1
		if GardenLootRewards.can_drop_plant(profile, pending):
			threshold += config.plant_chance
			if roll < threshold * factor:
				return &"present_plant"
	if GardenLootRewards.can_drop_chocolate(profile):
		threshold += config.chocolate_chance
		if roll < threshold * factor:
			return &"chocolate"
	threshold += config.diamond_chance
	if roll < threshold * factor:
		return &"diamond" if int(profile.unlocks.get(&"packet_upgrade", 0)) > 0 else &"coin_gold"
	threshold += config.gold_coin_chance
	if roll < threshold * factor:
		return &"coin_gold"
	threshold += config.silver_coin_chance
	if roll < threshold * factor:
		return &"coin_silver"
	return &""

func _get_drop_factor(_zombie: Zombie, health_comp: HealthComponent) -> int:
	return maxi(1, roundi(float(health_comp.max_health) / 270.0))
