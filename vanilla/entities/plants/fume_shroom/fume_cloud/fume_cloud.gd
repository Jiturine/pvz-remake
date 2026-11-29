class_name FumeCloud extends SaveableParticle
## 大喷菇烟雾粒子

# 一次性发射 40 颗；0.6 s 的发射周期以 1/3 explosiveness 压缩到 0.4 s。
# 单个粒子的寿命是 0.5~0.6 s，因此整个效果会在约 1 s 时自然结束。
const EMISSION_DURATION := 0.4
const SYSTEM_DURATION := 1.0
const FADE_START := 0.8
const SYSTEM_ALPHA := 0.9
const DEFAULT_ATTACK_DISTANCE_PX := 340.0
const MIN_ATTACK_DISTANCE_PX := 60.0

@export var particles: GPUParticles2D
var attack_distance_px := DEFAULT_ATTACK_DISTANCE_PX
var _particle_material: ShaderMaterial

func _ready() -> void:
    super._ready()
    _particle_material = particles.process_material as ShaderMaterial
    _particle_material.set_shader_parameter(&"attack_distance_px", attack_distance_px)
    particles.explosiveness = 1.0 - EMISSION_DURATION / particles.lifetime
    _start_particle(particles)
    _apply_system_alpha()

func _process(delta: float) -> void:
    super._process(delta)
    _apply_system_alpha()
    if age >= SYSTEM_DURATION:
        queue_free()

func _apply_system_alpha() -> void:
    var progress := clampf(age / SYSTEM_DURATION, 0.0, 1.0)
    var fade := 1.0 - clampf(inverse_lerp(FADE_START, 1.0, progress), 0.0, 1.0)
    particles.modulate.a = SYSTEM_ALPHA * fade

func save() -> Dictionary:
    var data := super.save()
    data["attack_distance_px"] = attack_distance_px
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    set_attack_distance_px(data.get("attack_distance_px", DEFAULT_ATTACK_DISTANCE_PX))

func set_attack_distance_px(value: float) -> void:
    attack_distance_px = maxf(value, MIN_ATTACK_DISTANCE_PX)
    particles.visibility_rect.size.x = maxf(370.0, attack_distance_px + 30.0)
    if _particle_material:
        _particle_material.set_shader_parameter(&"attack_distance_px", attack_distance_px)
