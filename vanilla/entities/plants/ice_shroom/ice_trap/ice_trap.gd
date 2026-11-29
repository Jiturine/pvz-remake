class_name IceTrap extends SaveableParticle
## 寒冰菇爆炸粒子

@export var snowflakes: GPUParticles2D

func _ready() -> void:
	super()
	_start_particle(snowflakes)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(snowflakes):
		queue_free()
