class_name IntSetting extends BaseSetting

@export var default_value: int

@export var minimum: int

@export var maximum: int = 100

## 滑块步长，仅约束 UI；normalize() 只转换类型并裁剪范围。
@export var step: int = 1

func get_default_value() -> Variant: return default_value

func normalize(value: Variant) -> Variant: return clampi(int(value), minimum, maximum)
