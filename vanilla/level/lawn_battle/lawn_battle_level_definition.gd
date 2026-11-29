class_name LawnBattleLevelDefinition extends LevelDefinition
## 草坪关卡的静态信息

## 关卡机制配置
@export var battle_config: LawnBattleConfig

func validate() -> PackedStringArray:
	var errors := super.validate()
	if battle_config == null:
		errors.append("草坪关卡必须配置 battle_config。")
	return errors
