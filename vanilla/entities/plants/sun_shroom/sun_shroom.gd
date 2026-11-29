class_name SunShroom extends Plant
## 阳光菇

enum AnimationState {
    SmallIdle,
    Grow,
    BigIdle
}

const GROW_ANIMATION_DURATION := 0.916667

@export var animation_state: AnimationState = AnimationState.SmallIdle

@export var sun_produce_marker: Marker2D

@export var glow_intensity: float = 1.0:
    set(value):
        glow_intensity = value
        _apply_intensity()

func _apply_intensity() -> void:
    body.set_blend_multiply(&"sun_produce", Color(glow_intensity, glow_intensity, glow_intensity, 1.0))

## 生产阳光动画播放时，应该生成阳光实体时触发
signal animation_produce_sun

## 长大动画结束时触发
signal grow_animation_end

var small_idle_time_scale := 0.0

var big_idle_time_scale := 0.0

var visual_offset := Vector2.ZERO

func _ready() -> void:
    if small_idle_time_scale <= 0.0:
        small_idle_time_scale = randf_range(10.0, 15.0) / 12.0
    if big_idle_time_scale <= 0.0:
        big_idle_time_scale = randf_range(1.0, 15.0 / 12.0)
    if not is_restoring and visual_offset == Vector2.ZERO:
        visual_offset = Vector2(randi_range(-5, 4), randi_range(-5, 4))
    _apply_visual_offset()
    _apply_time_scales()
    _apply_sleep_animation()
    _apply_intensity()
    _update_shadow_scale()


func _process(_delta: float) -> void:
    _update_shadow_scale()

func save() -> Dictionary:
    var data := super.save()
    data.merge({"animation_state": animation_state, "glow_intensity": glow_intensity,
        "small_idle_time_scale": small_idle_time_scale, "big_idle_time_scale": big_idle_time_scale,
        "visual_offset": visual_offset})
    if animation_tree.active:
        var tree_state := &"Grow" if animation_state == AnimationState.Grow \
            else (&"BigIdle" if animation_state == AnimationState.BigIdle else &"SmallIdle")
        if tree_state == &"Grow":
            data["animation_position"] = animation_tree.get(
                "parameters/StateMachine/Grow/Grow/current_position")
        else:
            var animation_node := &"BigSleep" if is_sleeping and tree_state == &"BigIdle" \
                else (&"Sleep" if is_sleeping else \
                (&"BigIdle" if tree_state == &"BigIdle" else &"SmallIdle"))
            data["animation_position"] = animation_tree.get(
                "parameters/StateMachine/%s/%s/current_position" % [tree_state, animation_node])
        if animation_state in [AnimationState.SmallIdle, AnimationState.BigIdle]:
            var glowing: bool = animation_tree.get("parameters/StateMachine/%s/GlowOneShot/active" % tree_state)
            data["is_glowing"] = glowing
            if glowing:
                data["glow_position"] = animation_tree.get("parameters/StateMachine/%s/Glow/current_position" % tree_state)
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data["animation_state"]
    glow_intensity = data.get("glow_intensity", glow_intensity)
    small_idle_time_scale = data.get("small_idle_time_scale", small_idle_time_scale)
    big_idle_time_scale = data.get("big_idle_time_scale", big_idle_time_scale)
    visual_offset = data.get("visual_offset", visual_offset)
    _apply_visual_offset()
    _apply_time_scales()
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    var tree_state := &"Grow" if animation_state == AnimationState.Grow \
        else (&"BigIdle" if animation_state == AnimationState.BigIdle else &"SmallIdle")
    _apply_sleep_animation()
    playback.start(tree_state, true)
    if tree_state == &"Grow":
        animation_tree.set("parameters/StateMachine/Grow/TimeSeek/seek_request",
            data.get("animation_position", 0.0))
    else:
        var seek_node := &"BigSleepTimeSeek" if is_sleeping and tree_state == &"BigIdle" \
            else (&"SleepTimeSeek" if is_sleeping else \
            (&"BigIdleTimeSeek" if tree_state == &"BigIdle" else &"SmallIdleTimeSeek"))
        animation_tree.set("parameters/StateMachine/%s/%s/seek_request" % [tree_state, seek_node],
            data.get("animation_position", 0.0))
    if data.get("is_glowing", false) and animation_state in [AnimationState.SmallIdle, AnimationState.BigIdle]:
        animation_tree.set("parameters/StateMachine/%s/GlowTimeSeek/seek_request" % tree_state,
            data.get("glow_position", 0.0))
        play_glow(animation_state == AnimationState.BigIdle)

func setup_almanac_preview() -> void:
    visual_offset = Vector2.ZERO
    _apply_visual_offset()
    super.setup_almanac_preview()


func _apply_visual_offset() -> void:
    body.position = visual_offset
    var position_comp := Component.get_comp(self, Position3DComponent) as Position3DComponent
    if position_comp != null:
        position_comp.shadow_offset_2d = visual_offset
    elif shadow != null:
        shadow.position = visual_offset


# 小阳光菇使用半尺寸影子，成长动画中同步放大，成熟后恢复完整尺寸。
func _update_shadow_scale() -> void:
    if shadow == null:
        return
    var shadow_scale := 1.0
    if animation_state == AnimationState.SmallIdle:
        shadow_scale = 0.5
    elif animation_state == AnimationState.Grow and animation_tree != null and animation_tree.active:
        var position: float = animation_tree.get("parameters/StateMachine/Grow/current_position")
        shadow_scale = lerpf(0.5, 1.0, clampf(position / GROW_ANIMATION_DURATION, 0.0, 1.0))
    shadow.scale = Vector2.ONE * shadow_scale


func _apply_time_scales() -> void:
    animation_tree.set("parameters/StateMachine/SmallIdle/SmallIdleTimeScale/scale", small_idle_time_scale)
    animation_tree.set("parameters/StateMachine/BigIdle/BigIdleTimeScale/scale", big_idle_time_scale)


func _apply_sleep_animation() -> void:
    var big := animation_state == AnimationState.BigIdle
    var state := &"BigIdle" if big else &"SmallIdle"
    animation_tree.set("parameters/StateMachine/%s/Transition/transition_request" % state,
        "sleep" if is_sleeping else "idle")


func play_glow(big: bool) -> void:
    var state := "BigIdle" if big else "SmallIdle"
    animation_tree.set("parameters/StateMachine/%s/GlowOneShot/request" % state,
        AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func start_wakeup_animation() -> void:
    var is_big := animation_state == AnimationState.BigIdle
    var state := "BigIdle" if is_big else "SmallIdle"
    play_wakeup_animation("parameters/StateMachine/%s/Transition/transition_request" % state,
        "parameters/StateMachine/%s/WakeupOneShot/request" % state)

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_sleep_animation()

func _on_animation_produce_sun() -> void: animation_produce_sun.emit()

func _on_grow_animation_end() -> void: grow_animation_end.emit()
