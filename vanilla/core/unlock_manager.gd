class_name UnlockManager extends RefCounted
## 可解锁内容目录；实际拥有状态保存在 PlayerProfile 中。

class UnlockItem extends RefCounted:
	var id: StringName
	var full_value: Variant
	var provider_id: StringName
	## 可选附加发放，签名 func(profile: PlayerProfile) -> Callable，返回回退回调。
	var unlock_effect: Callable

var _items: Dictionary[StringName, UnlockItem] = {}

## 注册完全解锁值，只接受 true 或正整数；Mod 条目使用提供者命名空间。
func register_unlock_item(id: StringName, full_value: Variant = true,
		provider_id: StringName = &"vanilla", unlock_effect := Callable()) -> bool:
	if id.is_empty() or id == &"all" or provider_id.is_empty() or _items.has(id) \
			or (provider_id != &"vanilla" and not String(id).begins_with(String(provider_id) + ":")) \
			or not ((full_value is bool and full_value) or (full_value is int and full_value > 0)):
		push_error("解锁目录：条目无效、重复或命名空间不匹配：%s。" % id)
		return false
	var item := UnlockItem.new()
	item.id = id
	item.full_value = full_value
	item.provider_id = provider_id
	item.unlock_effect = unlock_effect
	_items[id] = item
	return true


func get_item(id: StringName) -> UnlockItem:
	return _items.get(id)


func get_item_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_items.keys())
	ids.sort()
	return ids


## 卸载目录定义不删除档案中已取得的权益。
func unregister_provider(provider_id: StringName) -> void:
	for id in _items.keys():
		if _items[id].provider_id == provider_id:
			_items.erase(id)


## 批量应用完全解锁值，不写盘；调用方保存失败时调用返回的回退回调。
func apply_unlock_items(profile: PlayerProfile, ids: Array[StringName]) -> Callable:
	for id in ids:
		if not _items.has(id):
			return Callable()
	var previous := profile.unlocks.duplicate(true)
	var rollbacks: Array[Callable] = []
	var applied: Dictionary[StringName, bool] = {}
	for id in ids:
		if applied.has(id):
			continue
		applied[id] = true
		var item := _items[id]
		if item.full_value is int:
			profile.unlocks[id] = maxi(int(profile.unlocks.get(id, 0)), item.full_value)
		else:
			profile.unlocks[id] = true
		if item.unlock_effect.is_valid():
			var rollback: Callable = item.unlock_effect.call(profile)
			if rollback.is_valid():
				rollbacks.append(rollback)
	return func() -> void:
		for index in range(rollbacks.size() - 1, -1, -1):
			rollbacks[index].call()
		profile.unlocks = previous
