class_name BattleAchievements extends RefCounted
## 一次战斗的成就记录

const PEASHOOTERS: Array[StringName] = [&"peashooter", &"snow_pea", &"repeater", &"threepeater", &"split_pea", &"gatling_pea"]
const CATAPULTS: Array[StringName] = [&"cabbage_pult", &"kernel_pult", &"melon_pult", &"winter_melon"]
const MUSHROOMS: Array[StringName] = [&"puff_shroom", &"sun_shroom", &"fume_shroom", &"hypno_shroom", &"scaredy_shroom", &"ice_shroom", &"doom_shroom", &"sea_shroom", &"magnet_shroom", &"gloom_shroom"]

## 记录成功放置的实际植物，包括模仿者的目标；铲除不撤销历史
var planted: Dictionary[StringName, Variant] = {}
var coin_streak := 0
var cob_gargantuar_kills := 0

var _board: Board
var _economy: BattleEconomy
var _coins: Array[CurrencyCollectible] = []

func save() -> Dictionary:
	return {
		"planted": planted.duplicate(), 
		"coin_streak": coin_streak,
		"cob_gargantuar_kills": cob_gargantuar_kills
	}

func restore(data: Dictionary) -> void:
	planted = data.planted.duplicate()
	coin_streak = data.coin_streak
	cob_gargantuar_kills = data.cob_gargantuar_kills

## 订阅当前战场的钱币事件
var _config: LawnBattleConfig

func bind_battle(board: Board, economy: BattleEconomy, config: LawnBattleConfig) -> void:
	unbind_battle()
	_config = config
	_board = board
	_economy = economy
	_board.entity_entered.connect(_on_entity_entered)
	_economy.money_collection_started.connect(_on_money_collected)
	for entity in _board.get_entities(&"collectible"):
		_on_entity_entered(entity)

func unbind_battle() -> void:
	if is_instance_valid(_board):
		_board.entity_entered.disconnect(_on_entity_entered)
	if _economy != null:
		_economy.money_collection_started.disconnect(_on_money_collected)
	for coin in _coins.duplicate():
		_unwatch_coin(coin)
	_board = null
	_economy = null

func _on_entity_entered(entity: Entity) -> void:
	if not entity is CurrencyCollectible:
		return
	var coin := entity as CurrencyCollectible
	if coin in _coins:
		return
	_coins.append(coin)
	coin.expired.connect(_on_coin_expired.bind(coin))
	coin.tree_exiting.connect(_unwatch_coin.bind(coin))

func _unwatch_coin(coin: CurrencyCollectible) -> void:
	coin.expired.disconnect(_on_coin_expired.bind(coin))
	coin.tree_exiting.disconnect(_unwatch_coin.bind(coin))
	_coins.erase(coin)

func _on_coin_expired(coin: CurrencyCollectible) -> void:
	if coin.context == _board and coin.entity_id in [&"coin_silver", &"coin_gold"]:
		coin_streak = 0

## 只有金币和银币计数；钻石不占连续拾币次数。
func _on_money_collected(coin: CurrencyCollectible) -> void:
	if coin.entity_id not in [&"coin_silver", &"coin_gold"]:
		return
	coin_streak += 1
	if coin_streak >= 30:
		Global.game.achievement_manager.unlock(&"vanilla:penny_pincher")

func record_cob_kill() -> void:
	cob_gargantuar_kills += 1
	if cob_gargantuar_kills >= 2:
		Global.game.achievement_manager.unlock(&"vanilla:popcorn_party")

## 由冒险关或生存轮次确认胜利后调用；预览、失败和退出不结算。
## 场地身份只限定原版成就的适用范围，不限制 Mod 自己注册成就。
func check_victory() -> void:
	var field := _config.field_name
	var manager := Global.game.achievement_manager
	match field:
		&"backyard_day":
			if not _used_any(PEASHOOTERS):
				manager.unlock(&"vanilla:dont_pea_in_the_pool")
		&"roof_day":
			if _config.card_supply == LawnBattleConfig.CardSupply.SeedBank and not _used_any(CATAPULTS):
				manager.unlock(&"vanilla:grounded")
		&"frontyard_day":
			var mushrooms_only := true
			for id in planted:
				if id != &"coffee_bean" and id not in MUSHROOMS:
					mushrooms_only = false
					break
			if mushrooms_only:
				manager.unlock(&"vanilla:good_morning")
	if field in [&"frontyard_night", &"backyard_night"] and not _used_any(MUSHROOMS):
		manager.unlock(&"vanilla:no_fungus_among_us")

func _used_any(ids: Array[StringName]) -> bool:
	for id in ids:
		if planted.has(id):
			return true
	return false
