class_name StringSetting extends BaseSetting

@export var default_value: String

func get_default_value() -> Variant: return default_value

func normalize(value: Variant) -> Variant: return str(value)
