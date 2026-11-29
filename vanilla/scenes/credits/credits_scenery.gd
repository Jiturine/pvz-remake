class_name CreditsScenery extends Node2D
## 原版CreditScreen额外绘制的分屏背景、动态泳池和旋转舞台灯光。
## 编排坐标属于800×600的MV舞台，不参与战场的三维坐标换算。

const DAY_POOL := preload("res://vanilla/scenes/boards/backyard_day/pool_surface.tscn")
const NIGHT_POOL := preload("res://vanilla/scenes/boards/backyard_night/pool_surface_night.tscn")
const DAY_BACKGROUND := preload("res://vanilla/scenes/credits/images/background1.jpg")
const NIGHT_BACKGROUND := preload("res://vanilla/scenes/credits/images/background2.jpg")
const POOL_BACKGROUND := preload("res://vanilla/scenes/credits/images/background3.jpg")
const POOL_TEXTURE := preload("res://vanilla/scenes/boards/backyard_day/pool.jpg")
const DISCO_TEXTURE := preload("res://vanilla/scenes/credits/images/Credits_DiscoLights.png")
const DOOR_INTERIOR := preload("res://vanilla/scenes/credits/images/background3_gameover_interior_overlay.png")
const DOOR_MASK := preload("res://vanilla/scenes/credits/images/background3_gameover_mask.png")
const CHIMNEY_MASK := preload("res://vanilla/scenes/credits/images/background5_gameover_mask.png")
const FOG_MACHINE := preload("res://vanilla/scenes/credits/images/Credits_fogmachine.png")

# 本帧需要绘制的背景区域，已按原版矩形窗口裁切。
var _panels: Array[Dictionary] = []
# 泳池复用关卡中的水面渲染，只有原版指定片段可见。
var _day_pool: Node2D
var _night_pool: Node2D
# 四边形灯光以原版椭圆轨迹旋转。
var _lights: Array[Polygon2D] = []
# 门口、烟囱和雾机在原版的前后绘制组之间出现。
var _door_interior: Sprite2D
var _door_mask: Sprite2D
var _chimney: Sprite2D
var _fog_machine: Sprite2D
# 原版加速渲染的八列210×190图集，按14×7区域渐入并改变色调。
var _fog_texture: Texture2D
var _fog_tiles: Array[Sprite2D] = []
# Credits_fog的持续雾机喷出粒子，按出生时间循环复用。
var _smoke: Array[Sprite2D] = []


func _ready() -> void:
	z_index = -5
	_day_pool = DAY_POOL.instantiate()
	_night_pool = NIGHT_POOL.instantiate()
	# 原版 MV 只绘制水面，战场的独立闪光粒子不参与歌曲采样。
	var pool_sparkly := _day_pool.get_node_or_null("PoolSparkly")
	if pool_sparkly != null:
		pool_sparkly.free()
	add_child(_day_pool)
	add_child(_night_pool)
	_door_interior = _make_sprite(DOOR_INTERIOR)
	_door_mask = _make_sprite(DOOR_MASK, 20)
	_chimney = _make_sprite(CHIMNEY_MASK, 20)
	_fog_machine = _make_sprite(FOG_MACHINE)
	_fog_texture = FogRenderer.get_accelerated_fog_texture()
	for x in range(14):
		for y in range(7):
			var atlas := AtlasTexture.new()
			atlas.atlas = _fog_texture
			atlas.region = Rect2(((x + (x + 17) * y) % 8) * 210, 0, 210, 190)
			var tile := _make_sprite(atlas, 20)
			tile.position = Vector2(x * 80 - 15, y * 85 + 200)
			_fog_tiles.append(tile)
	for index in range(30):
		var atlas := AtlasTexture.new()
		atlas.atlas = _fog_texture
		atlas.region = Rect2((index % 8) * 210, 0, 210, 190)
		var cloud := _make_sprite(atlas, 20)
		cloud.centered = true
		_smoke.append(cloud)
	for center in [Vector2(200, 450), Vector2(600, 450)]:
		var light := Polygon2D.new()
		light.texture = DISCO_TEXTURE
		light.position = center
		light.color.a = 0.5
		light.z_index = 10
		light.uv = PackedVector2Array([Vector2.ZERO, Vector2(DISCO_TEXTURE.get_width(), 0), DISCO_TEXTURE.get_size(), Vector2(0, DISCO_TEXTURE.get_height())])
		add_child(light)
		_lights.append(light)


## 依据主片段的原始背景轨道同步附加画面。
func sample(clip: CreditsReanimation, segment: int, local_seconds: float, frame: float, movie_seconds: float) -> void:
	_panels.clear()
	var background := clip.get_anchor("Background") as Sprite2D
	var background2 := clip.get_anchor("Background2") as Sprite2D
	if segment > 0 and frame < 125.0:
		for name in (["Background2", "Background3", "Background4"] if segment == 1 else ["Background", "Background3", "Background4"]):
			var anchor := clip.get_anchor(name) as Sprite2D
			if anchor == null or not anchor.visible or anchor.texture == null: continue
			var texture := NIGHT_BACKGROUND if name == "Background4" else DAY_BACKGROUND
			var offset := Vector2(-400, -300)
			if segment == 2 and name == "Background": offset = Vector2(-80, -360)
			if segment == 2 and name == "Background3":
				texture = POOL_BACKGROUND
				offset = Vector2(-240, -260)
			var bounds := Rect2(anchor.position, anchor.texture.get_size() - Vector2.ONE)
			_add_panel(texture, anchor.position + offset, bounds)
			if segment == 2 and name == "Background3":
				# 原版在(-20,-260)的窗口平移后，于(34,278)额外绘制静态水图。
				_add_panel(POOL_TEXTURE, anchor.position + Vector2(14, 18), bounds)
			# Credits_box中心透明，保留动画驱动的边框，并置于裁切背景之上。
			anchor.z_index = z_index + 1
	var pool_visible := (segment == 0 and ((frame > 203 and frame < 268) or (frame > 305 and frame < 339))) or (segment == 1 and frame > 187 and frame < 249)
	_day_pool.visible = pool_visible and segment == 0 and background2 != null and background2.visible
	_night_pool.visible = pool_visible and segment == 1 and background2 != null and background2.visible
	if _day_pool.visible:
		(_day_pool.get_node("Water") as Sprite2D).set_instance_shader_parameter(&"sample_time", movie_seconds)
	if _night_pool.visible:
		(_night_pool.get_node("Water") as Sprite2D).set_instance_shader_parameter(&"sample_time", movie_seconds)
	if background2:
		_day_pool.position = background2.position + Vector2(254, 278)
		_night_pool.position = _day_pool.position
	var background2_visible := background2 != null and background2.visible
	var door_visible := segment == 0 and frame > 305 and frame < 339 and background2_visible
	_door_interior.visible = door_visible
	_door_mask.visible = door_visible
	_chimney.visible = segment == 2 and frame > 123 and frame < 218 and background2_visible
	_fog_machine.visible = segment == 1 and frame > 189 and frame < 249 and background2_visible
	if background2:
		_door_interior.position = Vector2(background2.position.x + 49, 241)
		_door_mask.position = Vector2(background2.position.x + 48, 234)
		_chimney.position = Vector2(background2.position.x, 81)
		_fog_machine.position = Vector2(background2.position.x + 820, 200)
	for index in _fog_tiles.size():
		var tile := _fog_tiles[index]
		tile.visible = _fog_machine.visible
		if tile.visible:
			var x := index / 7
			var y := index % 7
			var look := x + (x + 17) * y
			var time := local_seconds * 100.0 * TAU
			var motion := 13.0 + 4.0 * sin(time / 900.0 + 6.0 * PI * y / 7.0) + 8.0 * sin(time / 500.0 + 6.0 * PI * x / 14.0)
			var color := floorf(255.0 - (look % 20) * 1.5 - motion * 1.5) / 255.0
			var lightness := floorf(255.0 - (look % 20) - motion) / 255.0
			tile.position.x = background2.position.x + 220 + x * 80 - 15
			tile.modulate = Color(color, color, lightness, clampf((frame - 189.0) / 60.0, 0.0, 1.0))
	var fog_seconds := (frame - 188.0) / 7.0
	for index in _smoke.size():
		var cloud := _smoke[index]
		var born := floorf((fog_seconds * 15.0 - float(index)) / 30.0) * 2.0 + float(index) / 15.0
		var age := fog_seconds - born
		cloud.visible = segment == 1 and frame < 248 and background2_visible and born >= 0.0 and age >= 0.0 and age < 1.0
		if not cloud.visible: continue
		var variation := float((index * 17) % 31) / 31.0
		cloud.position = Vector2(background2.position.x + 856, 230) + Vector2((variation * 200.0 - 20.0) * age, (140.0 + variation * 10.0) * (2.0 * age - age * age))
		cloud.scale = Vector2.ONE * lerpf(0.2, 0.35 + variation * 0.1, age)
		cloud.rotation = variation * TAU + deg_to_rad(-100.0 + variation * 200.0) * age
		cloud.modulate.a = minf(age / 0.2, 1.0) * clampf((1.0 - age) / 0.3, 0.0, 1.0) * (0.4 + variation * 0.3)
	var disco := (segment == 1 and frame > 123 and frame < 249) or (segment == 2 and frame > 217)
	for light in _lights:
		light.visible = disco
		var points := PackedVector2Array()
		for index in range(4):
			var angle := local_seconds + index * PI / 2.0
			points.append(Vector2(cos(angle) * 600, sin(angle) * 200))
		light.polygon = points
	queue_redraw()


func _make_sprite(texture: Texture2D, layer := 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.z_index = layer
	add_child(sprite)
	return sprite


# 背景与静态泳池共用同一窗口，源纹理坐标由实际交集反推。
func _add_panel(texture: Texture2D, origin: Vector2, bounds: Rect2) -> void:
	var image_rect := Rect2(origin, texture.get_size())
	var visible_rect := bounds.intersection(image_rect)
	if not visible_rect.has_area(): return
	_panels.append({"texture": texture, "rect": visible_rect, "region": Rect2(visible_rect.position - origin, visible_rect.size)})


func _draw() -> void:
	for panel in _panels:
		draw_texture_rect_region(panel.texture, panel.rect, panel.region)
