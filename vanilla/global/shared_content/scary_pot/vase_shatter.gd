class_name VaseShatter extends SaveableParticle
## 罐子碎片粒子

@export var particles: GPUParticles2D
@export var row_textures: Array[Texture2D] = []
var image_row := 0
## 战场地面投影相对发射点的纵向距离（像素）
var ground_y := 40.0

func _ready() -> void:
	super._ready()
	particles.texture = row_textures[clampi(image_row, 0, row_textures.size() - 1)]
	(particles.process_material as ShaderMaterial).set_shader_parameter("ground_y", ground_y)
	_start_particle(particles)

func _process(delta: float) -> void:
	super._process(delta)
	if is_particle_effect_finished(particles):
		queue_free()

func save() -> Dictionary:
	var data := super.save()
	data["image_row"] = image_row
	data["ground_y"] = ground_y
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	image_row = data.get("image_row", image_row)
	ground_y = data["ground_y"]
