@abstract class_name BaseSetting extends Resource
## 单个设置条目的数据基类

enum Category {
	Gameplay, ## 游戏设置
	Video,    ## 视频设置
	Audio,    ## 音频设置
	Control,  ## 控制设置
}
## 设置条目的四个功能分类
@export var category: Category = Category.Gameplay

## 唯一标识符
@export var id: StringName

## 该条目提供者 (包括mod) 的唯一标识符
@export var provider: StringName

## 显示的设置条目名称
@export var label: String

## 设置条目的具体描述
@export_multiline var description: String

## 同一分类内的显示顺序
@export var order: int

## 为 true 时，表示该设置条目更改后需要重启游戏才能更新
@export var requires_restart: bool

## 当前值
var value: Variant

## 设置条目的值更新的回调
var apply_callback: Callable

## 设置条目注销时的回调
var unregister_callback: Callable

## 返回首次注册没有存档值或执行“恢复默认”时使用的值。
@abstract func get_default_value() -> Variant

## 将输入值规范化
func normalize(value: Variant) -> Variant:
	return value

## 将规范化后的值应用到实际系统
func apply(value: Variant) -> void:
	if apply_callback.is_valid():
		apply_callback.call(value)

## 注销该设置条目
func unregister() -> void:
	if unregister_callback.is_valid():
		unregister_callback.call()
