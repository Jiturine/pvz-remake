class_name PotatoMine extends Plant
## 土豆地雷

enum AnimationState { NOT_READY, RISE, ARMED }

## 结束出土动画时触发
signal rise_finished

## 当前动画阶段
var animation_state := AnimationState.NOT_READY

## 武装待机动画的随机播放倍率。
var armed_time_scale := 0.0

## 武装状态的闪烁间隔（秒），由玩法组件提供。
var glow_interval := 1.0

var _glow_time_left := 0.0

func _ready() -> void:
    if armed_time_scale <= 0.0:
        armed_time_scale = randf_range(1.0, 15.0 / 12.0)
    _apply_animation_timing()

func _process(delta: float):
    if animation_state == AnimationState.ARMED and animation_tree.active:
        _update_armed_glow(delta)

## 根据玩法组件提供的出土时长配置动画速度。
func configure_rise_animation(rise_duration: float) -> void:
    animation_tree.set("parameters/StateMachine/Rise/TimeScale/scale", 1.5 / rise_duration)

## 切换动画阶段；初始化和读档时可直接从目标状态开始播放。
func set_animation_state(state: AnimationState, use_transition := true) -> void:
    animation_state = state
    if use_transition:
        return
    var playback := animation_tree.get(
        "parameters/StateMachine/playback",
    ) as AnimationNodeStateMachinePlayback
    var state_name: StringName = [&"NotReady", &"Rise", &"Armed"][animation_state]
    playback.start(state_name)

## 保存土豆雷自身的动画状态、速度与播放位置。
func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["armed_time_scale"] = armed_time_scale
    data["glow_time_left"] = _glow_time_left
    data["glow_interval"] = glow_interval
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    data["animation_position"] = playback.get_current_play_position()
    return data

## 恢复土豆雷动画；入树后由关卡统一定位到保存帧。
func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", animation_state)
    armed_time_scale = data.get("armed_time_scale", armed_time_scale)
    _glow_time_left = data.get("glow_time_left", _glow_time_left)
    glow_interval = data.get("glow_interval", glow_interval)
    _apply_animation_timing()
    set_animation_state(animation_state, false)
    var animation_position: float = data.get("animation_position", 0.0)
    if animation_state == AnimationState.RISE:
        animation_tree.set("parameters/StateMachine/Rise/TimeSeek/seek_request", animation_position)
    elif animation_state == AnimationState.ARMED:
        animation_tree.set("parameters/StateMachine/Armed/TimeSeek/seek_request", animation_position)

func setup_preview() -> void:
    super.setup_preview()
    _apply_armed_preview_pose.call_deferred()

func setup_almanac_preview() -> void:
    super.setup_almanac_preview()
    _apply_armed_preview_pose()

func _apply_animation_timing() -> void:
    animation_tree.set(
        "parameters/StateMachine/Armed/ArmedTimeScale/scale",
        armed_time_scale,
    )

func _apply_armed_preview_pose() -> void:
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    if playback: playback.start(&"Armed")
    animation_tree.set("parameters/StateMachine/Armed/TimeSeek/seek_request", 0.0)
    animation_tree.advance(0.0)

func _on_animation_rise_finished() -> void:
    rise_finished.emit()

## 更新闪烁动画。
func _update_armed_glow(delta: float) -> void:
    _glow_time_left -= delta
    if _glow_time_left > 0.0:
        return
    _glow_time_left = glow_interval
    animation_tree.set(
        "parameters/StateMachine/Armed/OneShot/request",
        AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE,
    )
