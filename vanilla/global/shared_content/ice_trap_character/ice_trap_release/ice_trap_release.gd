class_name IceTrapRelease extends SaveableParticle
## 僵尸的冰冻效果破碎粒子

@export var particles: GPUParticles2D

var particle_count := 0

func _ready() -> void:
	super()
	if particle_count <= 0:
		particle_count = rng.randi_range(5, 10)
	particles.amount = particle_count
	_start_particle(particles)

func _process(delta: float) -> void:
	super(delta)
	if is_particle_effect_finished(particles):
		queue_free()

func save() -> Dictionary:
	var data := super.save()
	data["particle_count"] = particle_count
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	particle_count = data.get("particle_count", particle_count)
