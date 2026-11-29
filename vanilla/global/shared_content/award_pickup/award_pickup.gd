class_name AwardPickup extends SaveableParticle
## 关卡奖励光芒效果。

@export var emitters: Array[GPUParticles2D]

const DURATION := 15.0

func _ready() -> void:
	super._ready()
	for particles in emitters:
		var material := particles.process_material as ShaderMaterial
		material.set_shader_parameter("effect_seed", float(seed % 65536))
		material.set_shader_parameter("effect_age", age)
		_start_particle(particles)


func _process(delta: float) -> void:
	super._process(delta)
	if age >= DURATION:
		queue_free()
		return
	for particles in emitters:
		(particles.process_material as ShaderMaterial).set_shader_parameter("effect_age", age)
