class_name BossFireballDeath extends SaveableParticle
## 僵王火球消散效果。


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
