class_name RestoreContext extends RefCounted
## 第二阶段恢复使用的实体上下文，按稳定实例标识解析跨实体关联。

var root: Node
var entities: Array[Entity] = []
var _entities_by_id: Dictionary[int, Entity] = {}

func _init(context_root: Node, restored_entities: Array[Entity]) -> void:
	root = context_root
	entities.assign(restored_entities)
	for entity in entities:
		if entity.persistent_id > 0:
			_entities_by_id[entity.persistent_id] = entity

## 返回原实例；目标缺失或已被安排释放时返回空，不用位置猜测替代目标。
func find_entity(persistent_id: int) -> Entity:
	var entity: Variant = _entities_by_id.get(persistent_id)
	if not is_instance_valid(entity):
		return null
	return entity if not entity.is_queued_for_deletion() else null
