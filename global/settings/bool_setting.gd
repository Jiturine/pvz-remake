class_name BoolSetting extends BaseSetting

@export var default_value: bool

func get_default_value() -> Variant: 
	return default_value

func normalize(value: Variant) -> Variant: 
	return bool(value)
