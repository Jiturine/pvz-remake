class_name ChoiceSetting extends BaseSetting

## 非法选项回退到此值，应包含在 choices 中。
@export var default_value: String

## 选项值同时作为显示文本，数组顺序决定显示顺序。
@export var choices: Array[String]

func get_default_value() -> Variant: return default_value

func normalize(value: Variant) -> Variant:
	var choice := str(value)
	return choice if choices.has(choice) else default_value
