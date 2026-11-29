class_name BossIceballTrail extends SaveableParticle
## 僵王冰球的冰屑轨迹。


## 场景内实际发射器。
@export var emitters: Array[GPUParticles2D]
## 每个发射器的发射窗口；零表示一次性爆发。
@export var emission_times: Array[float]
## 每个原版发射器的系统持续时间，用于系统透明度曲线。
@export var system_durations: Array[float]
## 系统透明度独立于单粒子透明度。
@export var system_alpha_curves: Array[Curve]
## 最后一个粒子消失后的清理时刻。
@export var duration := 1.0
## 所属冰火球实例标识；消除球体时据此清理轨迹。
var owner_ball_id := 0

func _ready() -> void:
	super._ready()
	for index in emitters.size():
		_start_particle(emitters[index], emission_times[index] if emission_times[index] > 0.0 else -1.0)

func _process(delta: float) -> void:
	super._process(delta)
	for index in emitters.size():
		emitters[index].modulate.a = system_alpha_curves[index].sample(clampf(age / system_durations[index], 0.0, 1.0))
	if age >= duration:
		queue_free()

## 粒子所属实例与随机播放进度一起保存。
func save() -> Dictionary:
	var data := super.save()
	data["owner_ball_id"] = owner_ball_id
	return data

## 恢复所属实例，不需要重新生成轨迹。
func restore(data: Dictionary) -> void:
	super.restore(data)
	owner_ball_id = data.get("owner_ball_id", 0)
