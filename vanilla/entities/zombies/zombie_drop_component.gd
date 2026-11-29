class_name ZombieDropComponent extends Component
## 僵尸部件的公共生成入口；部件属性由调用方约定，状态和玩法自行订阅。

signal item_dropped(drop_item: ZombieDropItem)

func spawn_item(entity_id: StringName, anchor: Node2D, parameters: Dictionary,
		properties: Dictionary = {}) -> ZombieDropItem:
	var drop := ZombieDropItem.spawn_from(get_parent() as Zombie, entity_id, anchor, parameters)
	drop.properties = properties.duplicate(true)
	item_dropped.emit(drop)
	return drop


func spawn_limb(entity_id: StringName, anchor: Node2D, parameters: Dictionary,
		properties: Dictionary = {}) -> ZombieDropItem:
	var drop := spawn_item(entity_id, anchor, parameters, properties)
	Global.audio_manager.play_sfx(&"limbs_pop")
	return drop
