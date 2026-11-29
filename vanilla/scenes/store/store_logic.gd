class_name StoreLogic extends RefCounted
## 商店的购买规则与玩家档案适配层

## 发生购买事件、玩家档案更改时触发
signal changed

enum PurchaseResult {
	Success,
	UnknownItem,
	Unavailable,
	SoldOut,
	NotEnoughMoney,
	SaveFailed,
}

var store_manager: StoreManager

var _player_manager: PlayerManager

func _init(player_manager: PlayerManager, store_manager: StoreManager) -> void:
	_player_manager = player_manager
	self.store_manager = store_manager

## 返回当前玩家持有的钱币，存储金额即显示金额。
func get_balance() -> int:
	return _profile().coins

## 返回发放目标的当前持有量（永久权益次数或消耗品库存）。
func get_owned_count(item_id: StringName) -> int:
	var item := store_manager.get_item(item_id)
	if item == null:
		return 0
	if item.owned_count_getter.is_valid():
		return int(item.owned_count_getter.call(_profile()))
	return int(_profile().store_item_states.get(item.id, {}).get("amount", 0))

## 页面中存在可见商品时即可浏览，包括尚未开放购买的商品。
func get_visible_pages() -> Array[int]:
	var pages: Array[int] = []
	for page in store_manager.get_page_count():
		for item in store_manager.get_page_items(page):
			if is_visible(item):
				pages.append(page)
				break
	return pages


## 页面与商品各自的显示条件都满足时才显示。
func is_visible(item: StoreManager.Item) -> bool:
	if item == null:
		return false
	var profile := _profile()
	var page := store_manager.get_item_page(item.id)
	return (page < 0 or store_manager.is_page_unlocked(page, profile)) and (
		not item.visibility_condition.is_valid() or bool(item.visibility_condition.call(profile)))


## 隐藏商品不可购买；可见但未开放购买的商品显示“即将出现”。
func is_available(item: StoreManager.Item) -> bool:
	return is_visible(item) and (not item.unlock_condition.is_valid() \
		or bool(item.unlock_condition.call(_profile())))


## 不拆分礼包；剩余容量不足以容纳整包时不可购买。
func is_sold_out(item: StoreManager.Item) -> bool:
	return item != null and ((item.max_owned >= 0 \
		and get_owned_count(item.id) + item.purchase_amount > item.max_owned) \
		or (item.sold_out_condition.is_valid() and bool(item.sold_out_condition.call(_profile()))))


## 返回商品当前应显示的价格。
func get_cost(item: StoreManager.Item) -> int:
	return int(item.price_resolver.call(_profile())) if item.price_resolver.is_valid() else item.cost


## 执行一次购买并立即保存长期档案。
func purchase(item_id: StringName) -> PurchaseResult:
	var item := store_manager.get_item(item_id)
	if item == null:
		return PurchaseResult.UnknownItem
	if not is_available(item):
		return PurchaseResult.Unavailable
	if is_sold_out(item):
		return PurchaseResult.SoldOut
	var cost := get_cost(item)
	if cost < 0:
		push_warning("商店价格回调返回了负数：%s" % item.id)
		return PurchaseResult.Unavailable
	var profile := _profile()
	if profile.coins < cost:
		return PurchaseResult.NotEnoughMoney

	var previous_coins := profile.coins
	var previous_count := get_owned_count(item.id)
	var previous_states := profile.store_item_states.duplicate(true)
	var previous_unlocks := profile.unlocks.duplicate(true)
	profile.coins -= cost
	# 特殊发放自行更新商品状态，避免盆栽产生无意义的累计数量。
	if not item.purchase_effect.is_valid():
		profile.store_item_states.get_or_add(item.id, {})["amount"] = maxi(0, previous_count + item.purchase_amount)
	var rollback := Callable()
	if item.purchase_effect.is_valid():
		rollback = item.purchase_effect.call(profile)
	var error := _player_manager.save_current_profile()
	if error != OK:
		if rollback.is_valid():
			rollback.call()
		profile.coins = previous_coins
		profile.store_item_states = previous_states
		profile.unlocks = previous_unlocks
		return PurchaseResult.SaveFailed

	# 购买事务成功后检查原版植物收集，失败回滚不能解锁成就。
	Global.game.check_profile_achievements(profile)
	_player_manager.profile_changed.emit()
	changed.emit()
	return PurchaseResult.Success


func _profile() -> PlayerProfile:
	assert(_player_manager != null and _player_manager.current_profile != null)
	return _player_manager.current_profile
