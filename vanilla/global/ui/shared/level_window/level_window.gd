class_name LevelWindow extends Control
## 选关的关卡缩略图

## 用户点击窗口时发出
signal selected

## 图集裁切后的关卡缩略图。
@export var thumbnail: TextureRect

## 窗口点击与高亮按钮。
@export var button: TextureButton

## 关卡名称。
@export var title: Label

## 解锁要求、奖杯或无尽最高纪录。
@export var status: Label

## 已完成关卡的奖杯标记。
@export var trophy: TextureRect

@export var lock_icon: Sprite2D
@export var lock_texture: Texture2D
@export var animation_player: AnimationPlayer

var _locked := false
var _unlocking := false
var _title_text := ""
var _shake_time := 0.0

func _ready() -> void:
	animation_player.animation_finished.connect(_on_animation_finished)
	set_process(false)
	LawnAudio.button(button, &"buttonclick")

func _process(delta: float) -> void:
	if animation_player.current_animation_position >= 1.0:
		return
	_shake_time += delta
	if _shake_time >= 0.01:
		_shake_time = fmod(_shake_time, 0.01)
		lock_icon.position = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))

## 更新窗口呈现，禁用状态由调用者根据玩家进度计算。
func configure(texture: Texture2D, title_text: String, status_text: String, locked: bool, completed: bool = false) -> void:
	thumbnail.texture = texture
	animation_player.stop()
	_locked = locked
	_unlocking = false
	_title_text = title_text
	set_process(false)
	title.text = "?" if locked else title_text
	status.text = status_text
	button.disabled = locked
	trophy.visible = completed and not locked
	thumbnail.modulate = Color(92.0 / 255.0, 92.0 / 255.0, 92.0 / 255.0) if locked else Color.WHITE
	lock_icon.visible = locked
	lock_icon.texture = lock_texture
	lock_icon.position = Vector2.ZERO
	lock_icon.modulate = Color.WHITE

## 先摇晃闭锁，再展开开锁和缩略图恢复动画。
func play_unlock() -> void:
	if not _locked or _unlocking:
		return
	_locked = false
	_unlocking = true
	_shake_time = 0.0
	button.disabled = true
	set_process(true)
	animation_player.play(&"unlock")
	animation_player.advance(0.0)

func _reveal_title() -> void:
	lock_icon.position = Vector2.ZERO
	title.text = _title_text
	Global.audio_manager.play_sfx(&"paper")

func _on_animation_finished(animation: StringName) -> void:
	if animation != &"unlock":
		return
	_unlocking = false
	set_process(false)
	lock_icon.hide()
	lock_icon.position = Vector2.ZERO
	thumbnail.modulate = Color.WHITE
	title.text = _title_text
	button.disabled = _locked

func _on_button_pressed():
	if _locked or _unlocking:
		return
	selected.emit()
