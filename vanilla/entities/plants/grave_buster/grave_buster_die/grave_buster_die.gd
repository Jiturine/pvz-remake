class_name GraveBusterDie extends SaveableParticle
## 墓碑吞噬者啃咬完成，消失时的粒子

@export var particles: GPUParticles2D

func _ready() -> void:
	super._ready()
	_start_particle(particles)


func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(particles):
		queue_free()
