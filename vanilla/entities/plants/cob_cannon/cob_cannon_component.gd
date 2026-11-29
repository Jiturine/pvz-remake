class_name CobCannonComponent extends Component
## 管理玉米加农炮的瞄准、装填和发射；飞行与爆炸由 CornCob 独立管理。

## 首次装填等待时间(秒)
var initial_arm_time := 5.0

## 发射后再次装填的等待时间(秒)
var reload_arm_time := 30.0

## 爆炸伤害
var blast_damage := 1800

## 爆炸半径(格)
var blast_radius := 115.0 / 80.0

## 相对本体原点的点击区域(像素)
var click_rect := Rect2(-40.0, -80.0, 140.0, 80.0)

## 瞄准时使用的准星场景，由内容装配传入。
var target_scene: PackedScene

var _reload_remaining := 5.0

# 本轮炮弹的目标屏幕坐标。
var _target_world := Vector2.ZERO

# 瞄准是临时交互状态，读档时不恢复。
var _targeting := false

# 防止同一轮射击动画重复生成炮弹。
var _projectile_launched := false

var _flash_counter := 0.0

var _target_visual: Node2D

func _ready() -> void:
	var cannon := get_parent() as CobCannon
	cannon.projectile_launched.connect(_on_projectile_launched)
	cannon.shooting_finished.connect(_on_shooting_finished)
	cannon.charge_sound_requested.connect(_on_charge_sound_requested)
	cannon.charge_finished.connect(_on_charge_finished)
	cannon.body_clicked.connect(_on_body_clicked)
	set_process_input(true)

func _can_interact() -> bool:
	var cannon := get_parent() as CobCannon
	var board := (get_parent() as Entity).context as Board
	return enabled and cannon.placed and not _targeting \
		and cannon.animation_state == CobCannon.AnimationState.Idle \
		and board != null and Global.game.is_battle_running(board)

func _on_body_clicked() -> void:
	if _can_interact():
		_set_targeting(true)

func _process(delta: float) -> void:
	var cannon := get_parent() as CobCannon
	var button := cannon.get_node("InteractionButton") as Button
	button.position = click_rect.position
	button.size = click_rect.size
	button.visible = _can_interact()
	if not enabled or not cannon.placed:
		_set_targeting(false)
		return
	_update_target_visual()
	_update_ready_flash(delta)
	if cannon.animation_state == CobCannon.AnimationState.UnarmedIdle:
		_reload_remaining -= delta
		if _reload_remaining <= 0.0:
			cannon.animation_state = CobCannon.AnimationState.Charge

func _input(event: InputEvent) -> void:
	var board := (get_parent() as Entity).context as Board
	var cannon := get_parent() as CobCannon
	if not enabled or not cannon.placed or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and _targeting:
		_set_targeting(false)
		cannon.get_viewport().set_input_as_handled()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var mouse: Vector2 = cannon.get_canvas_transform().affine_inverse() * (event as InputEventMouseButton).position
	if _targeting:
		if board.coord_2d_is_in_grid(mouse):
			_set_targeting(false)
			_target_world = mouse
			_projectile_launched = false
			cannon.animation_state = CobCannon.AnimationState.Shooting
			cannon.get_viewport().set_input_as_handled()

func _on_disabled() -> void:
	_set_targeting(false)
	get_parent().get_node("InteractionButton").hide()

func _exit_tree() -> void:
	_clear_target_visual()

func initialize(data: Dictionary) -> void:
	super(data)
	initial_arm_time = data.get("initial_arm_time", initial_arm_time)
	reload_arm_time = data.get("reload_arm_time", reload_arm_time)
	blast_damage = data.get("blast_damage", blast_damage)
	blast_radius = data.get("blast_radius", blast_radius)
	click_rect = data.get("click_rect", click_rect)
	target_scene = data.get("target_scene", target_scene)
	_reload_remaining = initial_arm_time

func save() -> Dictionary:
	return {
		"initial_arm_time": initial_arm_time,
		"reload_arm_time": reload_arm_time,
		"blast_damage": blast_damage,
		"blast_radius": blast_radius,
		"click_rect": click_rect,
		"target_scene": target_scene.resource_path,
		"reload_remaining": _reload_remaining,
		"target_world": _target_world,
		"projectile_launched": _projectile_launched,
		"flash_counter": _flash_counter,
	}

func restore(data: Dictionary) -> void:
	initial_arm_time = data.get("initial_arm_time", initial_arm_time)
	reload_arm_time = data.get("reload_arm_time", reload_arm_time)
	blast_damage = data.get("blast_damage", blast_damage)
	blast_radius = data.get("blast_radius", blast_radius)
	click_rect = data.get("click_rect", click_rect)
	target_scene = load(data["target_scene"]) as PackedScene
	_reload_remaining = data.get("reload_remaining", initial_arm_time)
	_target_world = data.get("target_world", Vector2.ZERO)
	_projectile_launched = data.get("projectile_launched", false)
	_flash_counter = data.get("flash_counter", 0.0)

func exit_context() -> void:
	_set_targeting(false)

func _set_targeting(value: bool) -> void:
	var board := (get_parent() as Entity).context as Board
	if _targeting == value:
		return
	_targeting = value
	get_parent().get_node("InteractionButton").visible = _can_interact()
	if value:
		_target_visual = target_scene.instantiate() as Node2D
		_target_visual.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
		board.effects_node.add_child(_target_visual)
		_update_target_visual()
	else:
		_clear_target_visual()

func _update_target_visual() -> void:
	var board := (get_parent() as Entity).context as Board
	if not _targeting:
		return
	var cannon := get_parent() as CobCannon
	if cannon.animation_state != CobCannon.AnimationState.Idle:
		_set_targeting(false)
		return
	var mouse := cannon.get_global_mouse_position()
	_target_visual.visible = board.coord_2d_is_in_grid(mouse)
	_target_visual.global_position = mouse

func _update_ready_flash(delta: float) -> void:
	var cannon := get_parent() as CobCannon
	if cannon.animation_state != CobCannon.AnimationState.Idle:
		cannon.set_ready_flash(1.0)
		return
	_flash_counter = fmod(_flash_counter + delta * 100.0, 75.0)
	var gray := clampi(200 * absi(37 - int(_flash_counter)) / 37 + 55, 0, 255)
	cannon.set_ready_flash(gray / 255.0)

func _on_projectile_launched() -> void:
	var board := (get_parent() as Entity).context as Board
	var cannon := get_parent() as CobCannon
	if cannon.animation_state != CobCannon.AnimationState.Shooting or _projectile_launched:
		return
	_projectile_launched = true
	var projectile := Global.entity_registry.create(&"corn_cob", &"classic") as CornCob
	projectile.damage = blast_damage
	projectile.faction = cannon.faction
	projectile.blast_radius = blast_radius
	var movement_comp := Component.require_comp(projectile, CornCobMovementComponent) as CornCobMovementComponent
	movement_comp.launch(cannon.get_projectile_launch_position(), _target_world)
	board.add_entity(projectile)
	Global.audio_manager.play_sfx(&"cob_launch")

func _on_shooting_finished() -> void:
	var cannon := get_parent() as CobCannon
	if cannon.animation_state == CobCannon.AnimationState.Shooting:
		cannon.animation_state = CobCannon.AnimationState.UnarmedIdle
		_reload_remaining = reload_arm_time

func _on_charge_sound_requested() -> void:
	if (get_parent() as CobCannon).animation_state == CobCannon.AnimationState.Charge:
		Global.audio_manager.play_sfx(&"cob_charge")

func _on_charge_finished() -> void:
	var cannon := get_parent() as CobCannon
	if cannon.animation_state == CobCannon.AnimationState.Charge:
		cannon.animation_state = CobCannon.AnimationState.Idle

# 准星挂在战场效果层，需在取消瞄准、离场或组件销毁时主动清理。
func _clear_target_visual() -> void:
	if is_instance_valid(_target_visual):
		_target_visual.queue_free()
	_target_visual = null
