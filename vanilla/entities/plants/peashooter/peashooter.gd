class_name PeaShooter extends Plant
## 豌豆射手类，管理该单位的动画

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

## 生成子弹的标记点
@export var projectile_marker: Marker2D

## 待机动画的播放速率
var idle_time_scale: float

func _ready() -> void:
	if idle_time_scale <= 0.0:
		idle_time_scale = randf_range(15.0, 20.0) / 12.0
	_apply_idle_time_scale()

## 播放射击动画
func play_shoot_animation() -> void:
	animation_tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func save() -> Dictionary:
	var result := super.save()
	result["idle_time_scale"] = idle_time_scale

	if animation_tree and animation_tree.active:
		result["idle_position"] = animation_tree.get("parameters/Idle/current_position")
		result["head_idle_position"] = animation_tree.get("parameters/HeadIdle/current_position")
		var is_shooting: bool = animation_tree.get("parameters/OneShot/active")
		result["is_shooting"] = is_shooting
		if is_shooting:
			result["shooting_position"] = animation_tree.get("parameters/Shooting/current_position")

	return result

func restore(data: Dictionary):
	super.restore(data)
	idle_time_scale = data.get("idle_time_scale", idle_time_scale)
	_apply_idle_time_scale()

	# 恢复持续播放的动画位置
	var idle_pos: float = data.get("idle_position", 0.0)
	var head_idle_pos: float = data.get("head_idle_position", 0.0)
	animation_tree.set("parameters/IdleTimeSeek/seek_request", idle_pos)
	animation_tree.set("parameters/HeadIdleTimeSeek/seek_request", head_idle_pos)

	# 恢复 shooting 状态
	var is_shooting: bool = data.get("is_shooting", false)
	if is_shooting:
		var shooting_pos: float = data.get("shooting_position", 0.0)
		animation_tree.set("parameters/ShootingTimeSeek/seek_request", shooting_pos)
		# 重新触发 OneShot — TimeSeek 会从 shooting_pos 开始播放
		play_shoot_animation()

func _apply_idle_time_scale() -> void:
	animation_tree.set("parameters/HeadIdleTimeScale/scale", idle_time_scale)
	animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)

func _on_animation_shoot():
	animation_shoot.emit()
