class_name Starburst extends SaveableParticle
## 点击最终奖励时爆发的星芒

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
