class_name StoreManager extends RefCounted
## 游戏共享的商品目录。保存定义和提供者归属，不保存余额或玩家库存。

signal changed

const ITEMS_PER_PAGE := 8

class Item extends Resource:
	## 商品唯一标识符
	var id: StringName
	## 签名 func(profile: PlayerProfile) -> int；空回调读取该商品的库存数量。
	var owned_count_getter: Callable
	
	## 展示在商店界面的名字
	var display_name: String
	
	## 商品描述
	var description: String
	
	## 实际购买金额
	var cost := 0
	
	## 商品展示场景，原点对齐槽位。
	var scene: PackedScene
	
	## 单次发放数量
	var purchase_amount := 1
	
	## 库存上限，-1 表示不限量
	var max_owned := 1
	
	## 可选动态价格：func(profile: PlayerProfile) -> int，空回调使用 cost。
	var price_resolver: Callable
	
	## 签名 func(profile: PlayerProfile) -> bool；空回调默认显示，隐藏时保留空槽位。
	var visibility_condition: Callable

	## 签名 func(profile: PlayerProfile) -> bool；不满足时显示“即将出现”，空回调默认开放购买。
	var unlock_condition: Callable
	
	## 额外售罄规则，只读取档案，例如每日限购和花园容量。
	var sold_out_condition: Callable
	
	## 购买的额外档案变更，返回本次变更的回退回调；不保存、不操作场景。
	var purchase_effect: Callable
	
	## 由管理器在注册时写入，注册后不要修改定义。
	var provider_id: StringName

var _items: Dictionary[StringName, Item] = {}

class PageDefinition extends RefCounted:
	var id: StringName
	var provider_id: StringName
	var item_ids: Array[StringName] = []
	var unlock_condition: Callable

var _pages: Dictionary[StringName, PageDefinition] = {}

## 原版保留已有 ID，Mod 商品必须使用 provider_id:商品名，避免覆盖其他商品。
## 商品定义独立注册，随后由提供者明确分配到页面；失败不修改目录。
func register_item(item: Item, provider_id: StringName) -> void:
	if item == null or provider_id.is_empty() or item.id.is_empty():
		push_error("商店注册失败：商品和提供者 ID 不能为空。")
		return
	if provider_id != &"vanilla" and not String(item.id).begins_with(String(provider_id) + ":"):
		push_error("商店注册失败：Mod 商品 ID 必须使用提供者命名空间。")
		return
	if _items.has(item.id) or item.cost < 0 \
			or item.purchase_amount <= 0 or item.max_owned < -1 \
			or (item.max_owned >= 0 and item.purchase_amount > item.max_owned):
		push_error("商店注册失败：ID 冲突或商品参数无效：%s" % item.id)
		return
	item.provider_id = provider_id
	_items[item.id] = item
	changed.emit()


## 页面按注册顺序追加，允许不足八件，不填入其它页面留下的空位。
## 每件商品只能属于一个页面，页面不能引用其它提供者的商品。
func register_page(page_id: StringName, item_ids: Array, provider_id: StringName, unlock_condition := Callable()) -> void:
	if provider_id.is_empty() or page_id.is_empty() or _pages.has(page_id) \
			or item_ids.is_empty() or item_ids.size() > ITEMS_PER_PAGE:
		push_error("商店注册失败：页面 '%s' 的 ID、提供者或商品数量无效，或者页面已注册。" % page_id)
		return
	if provider_id != &"vanilla" and not String(page_id).begins_with(String(provider_id) + ":"):
		push_error("商店注册失败：Mod 页面 '%s' 必须使用提供者命名空间。" % page_id)
		return
	var page := PageDefinition.new()
	page.id = page_id
	page.provider_id = provider_id
	page.unlock_condition = unlock_condition
	for value in item_ids:
		var item_id := StringName(value)
		var item := get_item(item_id)
		if item == null or item.provider_id != provider_id or item_id in page.item_ids \
				or get_item_page(item_id) >= 0:
			push_error("商店注册失败：页面 '%s' 无法使用商品 '%s'。" % [page_id, item_id])
			return
		page.item_ids.append(item_id)
	_pages[page_id] = page
	changed.emit()


## 卸载只移除商品定义，不删除玩家已经购买的权益和库存。
func unregister_provider(provider_id: StringName) -> void:
	var removed := false
	for id in _pages.keys():
		if _pages[id].provider_id == provider_id:
			_pages.erase(id)
			removed = true
	for id in _items.keys():
		if _items[id].provider_id == provider_id:
			_items.erase(id)
			removed = true
	if removed:
		changed.emit()


func get_item(item_id: StringName) -> Item:
	return _items.get(item_id) as Item

func get_page_count() -> int:
	return _pages.size()

func is_page_unlocked(page: int, profile: PlayerProfile) -> bool:
	var definition: PageDefinition = _pages.get(get_page_id(page))
	return definition != null and (not definition.unlock_condition.is_valid() or bool(definition.unlock_condition.call(profile)))

## 稳定页面标识与界面页号分开，页号由当前注册顺序决定。
func get_page_id(page: int) -> StringName:
	return _pages.keys()[page] if page >= 0 and page < _pages.size() else &""

## 页号从零开始；不存在的商品返回 -1。
func get_item_page(item_id: StringName) -> int:
	for index in _pages.size():
		if item_id in _pages.values()[index].item_ids:
			return index
	return -1

func get_page_items(page: int) -> Array[Item]:
	var result: Array[Item] = []
	if page < 0 or page >= get_page_count():
		return result
	for item_id in _pages.values()[page].item_ids:
		result.append(_items[item_id])
	return result
