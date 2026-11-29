class_name CreditsWipes extends Node2D
## 原版MV转场：从XML提取参数，按100Hz更新顺序预计算，音乐时间只负责采样。
## Away和Circle为直接位移场；贴图自身旋转由SpinSpeed/SpinAngle决定。

const HEAD := preload("res://vanilla/scenes/credits/images/ZombieHead.png")
const RAY1 := preload("res://vanilla/global/shared_content/award_pickup/AwardRays1.png")
const RAY2 := preload("res://vanilla/global/shared_content/award_pickup/AwardRays2.png")
const GLOW := preload("res://vanilla/global/shared_content/award_pickup/AwardGlow.png")
const MELON := preload("res://vanilla/entities/projectiles/melon/melon_impact/Melonpult_particles.png")

# 已烘焙的逐tick画面；固定转场只需在入场时计算一次。
var _head_frames: Array[Array] = []
var _ray_frames: Array[Array] = []
# 每个光芒发射器按原XML顺序绘制，Glow普通混合，其他指定发射器加法混合。
var _ray_layers: Array[Node2D] = []
var _segment := 0
var _seconds := 0.0


func configure(definition: Dictionary) -> void:
	z_index = 140
	_head_frames = _bake(definition.heads)
	_ray_frames = _bake(definition.rays)
	for index in definition.rays.size():
		var layer := Node2D.new()
		if _track(definition.rays[index], "Additive", 0.0, 0.0) > 0.0:
			var additive_material := CanvasItemMaterial.new()
			additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			layer.material = additive_material
		add_child(layer)
		layer.draw.connect(_draw_ray_emitter.bind(layer, index))
		_ray_layers.append(layer)


## 同步原版指定的转场帧，暂停、重播、跳转不改变粒子结果。
func sample(segment: int, seconds: float) -> void:
	_segment = segment
	_seconds = seconds
	queue_redraw()
	for layer in _ray_layers: layer.queue_redraw()


func _track(definition: Dictionary, name: String, time: float, fallback: float) -> float:
	if not definition.has(name): return fallback
	var nodes: Array = definition[name]
	if nodes.is_empty(): return fallback
	if time < float(nodes[0][0]): return float(nodes[0][1])
	for index in range(1, nodes.size()):
		var before: Array = nodes[index - 1]
		var after: Array = nodes[index]
		if time > float(after[0]): continue
		var width := float(after[0]) - float(before[0])
		if width <= 0.0: continue
		var fraction := clampf((time - float(before[0])) / width, 0.0, 1.0)
		if before[2] == "EaseIn": fraction *= fraction
		elif before[2] == "EaseOut": fraction = 2.0 * fraction - fraction * fraction
		return lerpf(float(before[1]), float(after[1]), fraction)
	return float(nodes.back()[1])


func _bake(definitions: Array) -> Array[Array]:
	var result: Array[Array] = []
	var emitters: Array[Dictionary] = []
	var ticks := 0
	for definition: Dictionary in definitions:
		var duration := int(_track(definition, "SystemDuration", 0.0, _track(definition, "ParticleDuration", 0.0, 100.0)))
		emitters.append({"definition": definition, "duration": duration, "particles": [], "launched": 0, "index": emitters.size()})
		ticks = maxi(ticks, duration)
	for tick in range(ticks):
		var frame: Array = []
		for emitter in emitters:
			if tick >= int(emitter.duration) - 1: continue
			var definition: Dictionary = emitter.definition
			var system_time := float(tick) / float(int(emitter.duration) - 1)
			var particles: Array = emitter.particles
			# 原版先更新现存粒子，再补齐SpawnMinActive，出生帧立即更新一次。
			for index in range(particles.size() - 1, -1, -1):
				var particle: Dictionary = particles[index]
				if int(particle.age) >= int(particle.duration): particles.remove_at(index)
				else: _step(particle, definition)
			var desired := int(_track(definition, "SpawnMinActive", system_time, 0.0))
			var remaining := int(_track(definition, "SpawnMaxLaunched", system_time, 1000.0)) - int(emitter.launched)
			var spawn_count := mini(maxi(desired - particles.size(), 0), remaining)
			for index in range(spawn_count):
				# CircleEvenSpacing按本次发射批次分布，不能按总发射数分配角度。
				var angle := TAU * float(index) / float(spawn_count)
				var radius := _track(definition, "EmitterRadius", system_time, 0.0)
				var particle := {"position": Vector2(sin(angle), cos(angle)) * radius,
					"age": 0, "duration": int(_track(definition, "ParticleDuration", system_time, 100.0)), "spin": 0.0}
				_step(particle, definition)
				# 原版粒子链表AddHead，最新出生者先绘制，旧粒子随后覆盖。
				particles.push_front(particle)
				emitter.launched += 1
			for particle: Dictionary in particles:
				var time := float(int(particle.age) - 1) / float(int(particle.duration) - 1)
				var brightness := _track(definition, "ParticleBrightness", time, 1.0)
				var alpha := _track(definition, "ParticleAlpha", time, 1.0) * _track(definition, "SystemAlpha", system_time, 1.0)
				var color := Color(_track(definition, "ParticleRed", time, 1.0), _track(definition, "ParticleGreen", time, 1.0), _track(definition, "ParticleBlue", time, 1.0), alpha) * brightness
				frame.append({"position": particle.position, "spin": particle.spin,
					"scale": _track(definition, "ParticleScale", time, 1.0), "color": color, "image": definition.image,
					"emitter": emitter.index})
		result.append(frame)
	return result


func _step(particle: Dictionary, definition: Dictionary) -> void:
	var time := float(particle.age) / float(int(particle.duration) - 1)
	var point: Vector2 = particle.position
	for board: Dictionary in definition.fields:
		var strength := _track(board, "x", time, 0.0) * 0.01
		if board.type == "Away": point += point.normalized() * strength
		elif board.type == "Circle": point += Vector2(-point.y, point.x).normalized() * strength
	particle.position = point
	var previous := float(int(particle.age) - 1) / float(int(particle.duration) - 1)
	var last_angle := _track(definition, "ParticleSpinAngle", previous, 0.0) if previous >= 0.0 else 0.0
	particle.spin += deg_to_rad(_track(definition, "ParticleSpinSpeed", time, 0.0) * 0.01 + _track(definition, "ParticleSpinAngle", time, 0.0) - last_angle)
	particle.age += 1


func _draw() -> void:
	if _segment > 0: _draw_frame(self, _head_frames, _seconds - 120.0 / 7.0)
	if _segment == 1 and _seconds < 336.0 / 7.0: _draw_melon(_seconds - 332.75 / 7.0)


func _draw_ray_emitter(canvas: Node2D, index: int) -> void:
	if _segment == 0: _draw_frame(canvas, _ray_frames, _seconds - 136.5 / 7.0, index)


func _draw_frame(canvas: Node2D, frames: Array[Array], age: float, emitter := -1) -> void:
	var tick := int(floor(age * 100.0))
	if age < 0.0 or tick >= frames.size(): return
	for particle: Dictionary in frames[tick]:
		if emitter >= 0 and particle.emitter != emitter: continue
		var texture: Texture2D
		match particle.image:
			"IMAGE_ZombieHead": texture = HEAD
			"IMAGE_AWARDRAYS1": texture = RAY1
			"IMAGE_AWARDRAYS2": texture = RAY2
			"IMAGE_AWARDGLOW": texture = GLOW
			_: continue
		canvas.draw_set_transform(Vector2(400, 300) + particle.position, particle.spin, Vector2.ONE * float(particle.scale))
		canvas.draw_texture(texture, -texture.get_size() / 2.0, particle.color)
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_melon(age: float) -> void:
	if age < 0.0 or age > 1.0: return
	var cell := Vector2(MELON.get_width() / 9.0, MELON.get_height())
	for index in range(18):
		var speed := 100.0 + float(index % 5) * 25.0
		var point := Vector2(678, 352) + Vector2.from_angle(TAU * float(index) / 18.0) * speed * age + Vector2(0, 250.0 * age * age)
		draw_set_transform(point, age * float(index - 9), Vector2.ONE)
		draw_texture_rect_region(MELON, Rect2(-cell / 2.0, cell), Rect2((index % 9) * cell.x, 0, cell.x, cell.y))
	draw_set_transform(Vector2.ZERO)
