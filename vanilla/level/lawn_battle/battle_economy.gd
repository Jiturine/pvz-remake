class_name BattleEconomy extends RefCounted
## 管理本局阳光与钱币

signal sun_changed(current_sun: int)

signal sun_collection_started(sun: Sun)

## 长期档案余额变化后发出
signal money_changed(value: int)

## 钱币计入余额后发出
signal money_collection_started(coin: CurrencyCollectible)

## 玩家余额（从档案中获取）
var current_money: int:
	get:
		return Global.game.player_manager.current_profile.coins

var current_sun: int = 0

## 同一报价供 UI 和提交种植使用。按实体计数，多格植物只加价一次。
func quote_card(card: Card, board: Board, upgrade_increment: int) -> int:
	if not card.costs_sun:
		return 0
	var result := card.base_cost
	if upgrade_increment == 0 or not card is UpgradeCard:
		return result
	for node in board.plants_node.get_children():
		if node is Plant and node.entity_id == card.card_entity and not node.is_queued_for_deletion():
			result += upgrade_increment
	return result

func collect_sun(sun: Sun) -> void:
	Global.audio_manager.play_sfx(&"sun_collect")
	sun_collection_started.emit(sun)
	add_sun(sun.sun_value)

func set_sun(value: int):
	current_sun = maxi(value, 0)
	sun_changed.emit(current_sun)

func add_sun(amount: int):
	set_sun(current_sun + amount)
	if current_sun >= 8000:
		Global.game.achievement_manager.unlock(&"vanilla:sunny_days")

func spend_sun(amount: int):
	set_sun(maxi(0, current_sun - amount))

func save() -> Dictionary:
	return {"current_sun": current_sun}

func restore(data: Dictionary):
	current_sun = data["current_sun"]

func collect_money(coin: CurrencyCollectible) -> void:
	var manager := Global.game.player_manager
	var profile := manager.current_profile
	profile.coins += coin.coin_value
	var error := manager.save_current_profile()
	if error != OK:
		push_error("钱币余额保存失败：%s" % error_string(error))
	money_collection_started.emit(coin)
	money_changed.emit(current_money)

func refresh_money() -> void:
	money_changed.emit(current_money)
