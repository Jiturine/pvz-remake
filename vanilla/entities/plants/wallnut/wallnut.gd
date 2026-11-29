class_name Wallnut extends Plant

var is_idle: bool = true

@export var cracked_1_texture: Texture2D

@export var cracked_2_texture: Texture2D

@export var face_sprite: Sprite2D

@export var eat_large_particle_position: Marker2D

## Roll 动画提供根位移的 `_ground` 节点。
@export var ground_node: Node2D

var idle_time_scale: float


func _ready() -> void:
    animation_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()

func save() -> Dictionary:
    var data := super.save()
    data["is_idle"] = is_idle
    data["idle_time_scale"] = idle_time_scale
    if animation_tree and animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        var animation_state := playback.get_current_node() if playback else &"Idle"
        data["animation_state"] = animation_state
        data["idle_position"] = animation_tree.get("parameters/StateMachine/Idle/Idle/current_position")
        data["face_position"] = animation_tree.get("parameters/StateMachine/Face/Face/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    is_idle = data.get("is_idle", is_idle)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    animation_tree.set(
        "parameters/StateMachine/Idle/TimeSeek/seek_request",
        data.get("idle_position", 0.0),
    )
    animation_tree.set(
        "parameters/StateMachine/Face/TimeSeek/seek_request",
        data.get("face_position", 0.0),
    )
    var animation_state := data.get("animation_state", &"Idle") as StringName
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    if playback and animation_state in [&"Idle", &"Face"]:
        playback.travel(animation_state, false)

func stop_idle_animation():
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", 0.0)

func recover_idle_animation():
    _apply_idle_time_scale()

func crack_1():
    face_sprite.texture = cracked_1_texture

func crack_2():
    face_sprite.texture = cracked_2_texture
    
func sample_ground_motion() -> float:
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    if playback.get_current_node() != &"Face":
        return 0.0
    return GroundTrackMotion.sample_leaf(animation_tree, animation_player,
        "StateMachine/Face/Face", NodePath("Body/BodyCorrect/_ground:position"))

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
