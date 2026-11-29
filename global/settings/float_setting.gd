class_name FloatSetting extends BaseSetting

@export var default_value: float

@export var minimum: float

@export var maximum: float = 1.0

## 滑块步长，仅约束 UI；normalize() 只转换类型并裁剪范围。
@export var step: float = 0.01

func get_default_value() -> Variant: return default_value

func normalize(value: Variant) -> Variant: return clampf(float(value), minimum, maximum)
