@abstract class_name LawnBattleRule extends RefCounted
## 仅适用于 LawnBattleLevel 的可组合规则

var rule_id: StringName

## 装配后由规则直接读取；需要局内修改的规则可传入独立副本。
var rule_config: LawnBattleRuleConfig
var _level_ref: WeakRef
var level: LawnBattleLevel:
	get:
		return _level_ref.get_ref() as LawnBattleLevel if _level_ref != null else null

## 仅检查依赖与配置，不创建实体、不登记输入、进程或信号。
func validate(battle: LawnBattleLevel, settings: LawnBattleRuleConfig) -> PackedStringArray:
	var errors := PackedStringArray()
	if settings == null:
		errors.append("缺少草坪规则配置。")
	if battle == null or not is_instance_valid(battle.board):
		errors.append("需要已绑定的 Board。")
	elif battle.board.get_grid_rows() <= 0 or battle.board.get_grid_columns() <= 0:
		errors.append("需要非空战场网格。")
	return errors

func setup(p_level: LawnBattleLevel, p_config: LawnBattleRuleConfig) -> void:
	_level_ref = weakref(p_level)
	rule_config = p_config

func initialize() -> void:
	pass

func start() -> void:
	pass

## 暂停运行
func stop() -> void:
	pass

func save() -> Dictionary:
	return {}

func restore(_data: Dictionary) -> void:
	pass

## 取消规则
func dispose() -> void:
	pass
