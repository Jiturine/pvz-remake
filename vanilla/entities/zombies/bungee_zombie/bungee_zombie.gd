class_name BungeeZombie extends Zombie
## 蹦极僵尸

enum AnimationState {
	Idle,
	Drop,
	Grab,
	Hold,
	Raise
}

## 抓取动画结束时触发。
signal animation_grab_end

## 当前动画状态。
@export var animation_state := AnimationState.Idle

## 绳索底端的附着位置。
@export var cord_attach_marker: Marker2D

## 被偷植物跟随僵尸上升时的挂点。
@export var carry_marker: Marker2D
## 独立于身体合成组的携带物容器。
@export var carry_container: Node2D

## 绳索和落点标记由场景配置。
@export var cord_scene: PackedScene
@export var target_scene: PackedScene

## 素材原点，供特殊出场位置换算使用。
@export var body_correct: Node2D

# 预览高度在 0～40px 间作两秒一次的正弦浮动。
var _preview_time := 0.0
# 是否播放开场阵容的悬挂外观。
var _previewing := false
var _preview_cord: BungeeCord
# 正式入场时恢复的身体基准位置。
var _body_rest_position := Vector2.ZERO

func _ready() -> void:
	_body_rest_position = body.position
	if not is_restoring:
		is_idle = false

func _process(delta: float) -> void:
	sync_carried_visual()
	if _previewing:
		_preview_time = fmod(_preview_time + delta, 2.0)
		body.position.y = _body_rest_position.y - 20.0 * (1.0 - cos(_preview_time * PI))
		_update_preview_cord()

func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	var state := playback.get_current_node()
	data["full_animation_state"] = state
	if state not in [&"", &"Start", &"End"]:
		data["anim_position"] = animation_tree.get("parameters/StateMachine/%s/%s/current_position" % [state, state])
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	animation_state = data.get("animation_state", animation_state)
	var state: StringName = data.get("full_animation_state", &"")
	if state in [&"", &"Start", &"End"]:
		return
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state, true)
	animation_tree.set("parameters/StateMachine/%s/TimeSeek/seek_request" % state, data.get("anim_position", 0.0))

## 静止预览不保留开场阵容的悬挂浮动。
func setup_preview() -> void:
	_clear_preview_cord()
	_previewing = false
	body.position = _body_rest_position
	super.setup_preview()

func setup_almanac_preview() -> void:
	_clear_preview_cord()
	_previewing = false
	body.position = _body_rest_position
	body.z_index = 0
	super.setup_almanac_preview()
	show_street_preview()

## 开场阵容使用循环下落姿势和悬挂浮动，由 ZombiePreview 单独调用。
func show_street_preview() -> void:
	shadow.hide()
	_previewing = true
	_preview_time = 0.0
	animation_state = AnimationState.Drop
	if not is_instance_valid(_preview_cord):
		_preview_cord = cord_scene.instantiate() as BungeeCord
		cord_attach_marker.add_child(_preview_cord)
	_update_preview_cord()

## 正式入场时清除预览浮动，三维下落交由 gameplay 组件管理。
func place() -> void:
	_clear_preview_cord()
	_previewing = false
	body.position = _body_rest_position
	super.place()

func start_drop() -> void:
	animation_state = AnimationState.Drop

func sync_carried_visual() -> void:
	carry_container.global_transform = carry_marker.global_transform

func start_waiting() -> void:
	animation_state = AnimationState.Idle
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"Idle", true)
	var animation := animation_player.get_animation(&"Idle")
	animation_tree.set("parameters/StateMachine/Idle/TimeSeek/seek_request", animation.length * 0.5)

func set_drop_shadow(altitude: float) -> void:
	var progress := clampf((2000.0 - altitude * 80.0) / 1900.0, 0.0, 1.0)
	shadow.scale = Vector2.ONE * lerpf(0.1, 1.5, progress)

func start_grab() -> void:
	animation_state = AnimationState.Grab
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"Grab", true)

## 切换升起姿态；空投下降期间也可由玩法组件选择此姿态。
func start_raise() -> void:
	animation_state = AnimationState.Raise
	var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"Raise", true)

func _on_animation_grab_end() -> void:
	animation_grab_end.emit()

## 绳底跟随身体挂点，长度换算到绳索本地坐标以适应镜头和预览缩放。
func _update_preview_cord() -> void:
	if not is_instance_valid(_preview_cord):
		return
	_preview_cord.extend_to_viewport_top()

func _clear_preview_cord() -> void:
	if is_instance_valid(_preview_cord):
		_preview_cord.hide()
		_preview_cord.queue_free()
	_preview_cord = null
