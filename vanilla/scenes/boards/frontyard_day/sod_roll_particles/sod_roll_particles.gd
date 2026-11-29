class_name SodRollParticles extends SaveableParticle
## 草皮卷移动时沿展开边界喷出的泥土碎屑

const EMISSION_DURATION := 2.0
const TRAVEL_DISTANCE := Vector2(740.0, -30.0)

@export var particles: GPUParticles2D

var _emitter_start_position: Vector2

func _ready() -> void:
	_emitter_start_position = particles.position
	super._ready()
	_start_particle(particles, EMISSION_DURATION)
	_update_emitter_position()


func _process(delta: float) -> void:
	super._process(delta)
	_update_emitter_position()
	if is_particle_effect_finished(particles):
		queue_free()

func _update_emitter_position() -> void:
	particles.position = _emitter_start_position \
		+ TRAVEL_DISTANCE * clampf(age / EMISSION_DURATION, 0.0, 1.0)
	modulate.a = 1.0 - clampf((age / EMISSION_DURATION - 0.8) / 0.2, 0.0, 1.0)
