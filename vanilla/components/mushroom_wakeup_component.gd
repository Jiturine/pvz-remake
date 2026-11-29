class_name MushroomWakeupComponent extends Component
## 可唤醒的蘑菇的功能组件

## 共1秒的唤醒时间
const WAKEUP_DURATION := 1.0

## 0.3秒时播放唤醒动画
const ANIMATION_DELAY := 0.3

## 0.4秒时播放唤醒音效
const SOUND_DELAY := 0.4

var _elapsed := 0.0

var _waking := false

func _ready() -> void:
	(get_parent() as Plant).sleeping_changed.connect(_on_sleeping_changed)

func _process(delta: float) -> void:
	if not enabled or not _waking:
		return
	var plant := get_parent() as Plant
	if not plant.is_sleeping:
		_on_sleeping_changed(false)
		return
	var previous := _elapsed
	_elapsed += delta
	if previous < ANIMATION_DELAY and _elapsed >= ANIMATION_DELAY:
		plant.start_wakeup_animation()
	if previous < SOUND_DELAY and _elapsed >= SOUND_DELAY:
		Global.audio_manager.play_sfx(&"wakeup")
	if _elapsed >= WAKEUP_DURATION:
		_waking = false
		_elapsed = 0.0
		plant.is_sleeping = false

func save() -> Dictionary:
	var data := {
		"waking": _waking, 
		"elapsed": _elapsed
	}
	if _waking and _elapsed >= ANIMATION_DELAY and _elapsed < WAKEUP_DURATION:
		data["animation_position"] = (get_parent() as Plant).get_wakeup_animation_position()
	return data

func restore(data: Dictionary) -> void:
	_elapsed = data.get("elapsed", 0.0)
	_waking = data.get("waking", false)
	if _waking and _elapsed >= ANIMATION_DELAY and _elapsed < WAKEUP_DURATION:
		# 必须等蘑菇恢复自己的 Sleep/Idle 动画状态后，再叠加尚未结束的 Wakeup。
		add_post_restore(func(_context: RestoreContext) -> void:
			var plant := get_parent() as Plant
			if not _waking or not plant.is_sleeping:
				return
			plant.start_wakeup_animation()
			plant.seek_wakeup_animation(data.get("animation_position", 0.0))
		)
		
## 已在唤醒或宿主已经清醒时忽略请求，不重置当前进度。
func begin_wakeup() -> bool:
	if not enabled or _waking or not (get_parent() as Plant).is_sleeping:
		return false
	_elapsed = 0.0
	_waking = true
	return true

func _on_sleeping_changed(sleeping: bool) -> void:
	if not sleeping:
		_waking = false
		_elapsed = 0.0
