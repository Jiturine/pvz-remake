class_name TrophySparkle extends SaveableParticle
## 向日葵奖杯闪光

@export var top_emitter: GPUParticles2D

@export var bottom_emitter: GPUParticles2D

func _ready() -> void:
	super._ready()
	for particles in [top_emitter, bottom_emitter]:
		_start_particle(particles)

## 切换玩家时重置播放进度，隐藏奖杯时停止并清空粒子
func reset() -> void:
	age = 0.0
	for particles in [top_emitter, bottom_emitter]:
		if is_visible_in_tree():
			_start_particle(particles)
		else:
			particles.restart(true)
			particles.emitting = false
