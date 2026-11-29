class_name ZomboniExplosion extends SaveableParticle
## 冰车僵尸的爆炸粒子效果

enum Variant {
	NORMAL,
	WHEELIE_2
}

@export var variant: Variant = Variant.NORMAL
@export var clouds: Array[GPUParticles2D]
@export var parts: GPUParticles2D
@export var wheels: GPUParticles2D
@export var hood: GPUParticles2D
@export var brush: GPUParticles2D

func _ready() -> void:
	super._ready()
	_apply_variant()
	for particles in clouds:
		_start_particle(particles)
	for particles in [parts, wheels, hood, brush]:
		_start_particle(particles)

func _process(delta: float) -> void:
	super._process(delta)
	for particles in clouds + [parts, wheels, hood, brush]:
		if not is_particle_effect_finished(particles):
			return
	queue_free()

func _apply_variant() -> void:
	if variant != Variant.WHEELIE_2:
		return
	position.x += 100.0

	hood.process_material.angle_min = 270.0
	hood.process_material.angle_max = 270.0
	hood.process_material.angular_velocity_min = -720.0
	hood.process_material.angular_velocity_max = -300.0

func save() -> Dictionary:
	var data := super.save()
	data["variant"] = variant
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	variant = data.get("variant", Variant.NORMAL)
