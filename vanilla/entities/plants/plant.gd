class_name Plant extends Character

## 装配可提供特有的种植反馈，战场在提交成功后传入实际落地的植物。
var planting_feedback: Callable
## 所有植物的基类

signal sleeping_changed(value: bool)

## 是否由模仿者复制生成，决定主体的褪色滤镜
var is_imitated := false

## 当前是否睡眠
var is_sleeping := false:
	set(value):
		if is_sleeping == value:
			return
		is_sleeping = value
		_sync_sleeping_zzz()
		sleeping_changed.emit(value)

var _sleeping_zzz: SleepingZzz

var _restored_sleeping_zzz_data: Dictionary = {}

var _wakeup_animation_root := ""

func save() -> Dictionary:
	var data := super.save()
	data["is_imitated"] = is_imitated
	data["is_sleeping"] = is_sleeping
	if is_instance_valid(_sleeping_zzz):
		data["sleeping_zzz"] = _sleeping_zzz.save()
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	_restored_sleeping_zzz_data = data.get("sleeping_zzz", {}).duplicate()
	set_imitated(data.get("is_imitated", false))
	is_sleeping = data["is_sleeping"]

## 设置展示尺寸
func setup_almanac_preview() -> void:
	var show_shadow := shadow != null and shadow.visible and shadow.texture != null
	super.setup_almanac_preview()
	if shadow:
		shadow.visible = show_shadow

func set_display_scale(value: float) -> void:
	body.scale = Vector2(value, value)

## 设置模仿者视觉
func set_imitated(value: bool) -> void:
	is_imitated = value
	if body:
		body.set_washed_out(1.0 if value else 0.0,
			value and Imitater.uses_less_washed_out(entity_id))

## 立即解除睡眠并播放唤醒动画；咖啡豆的分阶段唤醒由玩法组件单独调度。
func wakeup() -> void:
	if not is_sleeping:
		return
	is_sleeping = false
	start_wakeup_animation()

## 播放唤醒动画
func start_wakeup_animation() -> void:
	assert(false, "%s 不支持 wakeup()。" % name)

## 场地在植物入场时告知昼夜环境
func set_environment_sleeping(value: bool) -> void:
	if not value and is_sleeping:
		wakeup()
	_sync_sleeping_zzz()

## 返回睡眠 ZZZ 相对植物脚底原点的位置
func get_sleeping_zzz_offset() -> Vector2:
	return Vector2(10.0, -40.0)


## 蘑菇先切回 Idle，再将 Wakeup OneShot 叠在切换过程上。
func play_wakeup_animation(transition_path: String, oneshot_path: String) -> void:
	_wakeup_animation_root = oneshot_path.get_base_dir().get_base_dir()
	animation_tree.set(transition_path, "idle")
	animation_tree.set(oneshot_path, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## 供唤醒玩法组件保存当前叶动画的位置，不从玩法计时反推动画进度。
func get_wakeup_animation_position() -> float:
	return animation_tree.get(_wakeup_animation_root + "/Wakeup/current_position")


## 已请求唤醒动画后，恢复其保存的位置。
func seek_wakeup_animation(animation_position: float) -> void:
	animation_tree.set(_wakeup_animation_root + "/WakeupTimeSeek/seek_request", animation_position)


## 根据本体保存的睡眠状态维护 ZZZ 附属视觉。
func _sync_sleeping_zzz() -> void:
	if not is_sleeping:
		_remove_sleeping_zzz()
		return
	if is_instance_valid(_sleeping_zzz):
		return
	_sleeping_zzz = Global.entity_registry.create(&"sleeping_zzz") as SleepingZzz
	if _restored_sleeping_zzz_data.is_empty():
		_sleeping_zzz.setup()
	else:
		_sleeping_zzz.restore(_restored_sleeping_zzz_data)
	add_child(_sleeping_zzz)
	_sleeping_zzz.position = get_sleeping_zzz_offset()
	_restored_sleeping_zzz_data = {}


func _remove_sleeping_zzz() -> void:
	if not is_instance_valid(_sleeping_zzz):
		_sleeping_zzz = null
		return
	if _sleeping_zzz.is_inside_tree():
		_sleeping_zzz.queue_free()
	else:
		_sleeping_zzz.free()
	_sleeping_zzz = null
