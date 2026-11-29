class_name PresentPickup extends SaveableParticle
## 点击奖励时播放的彩色星芒

@export var emitters: Array[GPUParticles2D] = []

func _ready() -> void:
	super._ready()
	for emitter in emitters:
		_start_particle(emitter)


func _process(delta: float) -> void:
	super._process(delta)
	for emitter in emitters:
		if not is_particle_effect_finished(emitter):
			return
	queue_free()
