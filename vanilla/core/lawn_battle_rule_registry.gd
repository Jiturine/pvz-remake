class_name LawnBattleRuleRegistry extends RefCounted
## 规则工厂

var _factories: Dictionary[StringName, Callable] = {}

## 需要在构造时选择实现的工厂可接收规则配置；默认仍调用无参工厂。
func register_rule(rule_id: StringName, factory: Callable, with_config := false) -> void:
	if rule_id.is_empty() or not factory.is_valid():
		push_error("LawnBattleRuleRegistry: 必须提供 ID 和工厂方法。")
		return
	if _factories.has(rule_id):
		push_error("LawnBattleRuleRegistry: 规则 '%s' 已注册。" % rule_id)
		return
	if with_config:
		_factories[rule_id] = factory
	else:
		_factories[rule_id] = func(_settings: LawnBattleRuleConfig): return factory.call()

func unregister_rule(rule_id: StringName) -> void:
	_factories.erase(rule_id)

func unregister_provider(provider_id: StringName) -> void:
	var prefix := String(provider_id) + ":"
	for rule_id in _factories.keys():
		if String(rule_id).begins_with(prefix):
			unregister_rule(rule_id)

func create(rule_id: StringName, settings: LawnBattleRuleConfig = null) -> LawnBattleRule:
	var factory: Callable = _factories.get(rule_id, Callable())
	if not factory.is_valid():
		push_error("LawnBattleRuleRegistry: 未注册规则 '%s'。" % rule_id)
		return null
	var rule := factory.call(settings) as LawnBattleRule
	if rule == null:
		push_error("规则工厂 %s 必须返回 LawnBattleRule。" % rule_id)
		return null
	rule.rule_id = rule_id
	return rule
