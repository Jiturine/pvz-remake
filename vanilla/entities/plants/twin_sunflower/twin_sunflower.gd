class_name TwinSunflower extends Plant
## 双子向日葵

## 生产阳光动画播放时，应该生成阳光实体时触发
signal animation_produce_sun

## 左侧花头生产阳光的位置
@export var sun_produce_marker_1: Marker2D

## 右侧花头生产阳光的位置
@export var sun_produce_marker_2: Marker2D

## 发光强度，生产阳光时会动态变化
var glow_intensity: float = 1.0:
    set(value):
        glow_intensity = value
        _apply_intensity()

## 待机动画的播放速率
var idle_time_scale: float

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()

func save() -> Dictionary:
    var result := super.save()
    result["glow_intensity"] = glow_intensity
    result["idle_time_scale"] = idle_time_scale

    if animation_tree and animation_tree.active:
        result["idle_position"] = animation_tree.get("parameters/Idle/current_position")
        var is_glowing: bool = animation_tree.get("parameters/GlowOneShot/active")
        result["is_glowing"] = is_glowing
        if is_glowing:
            result["glow_position"] = animation_tree.get("parameters/Glow/current_position")

    return result

func restore(data: Dictionary) -> void:
    super.restore(data)
    glow_intensity = data.get("glow_intensity", glow_intensity)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    _apply_intensity()

    if not animation_tree:
        return

    var idle_pos: float = data.get("idle_position", 0.0)
    animation_tree.set("parameters/IdleTimeSeek/seek_request", idle_pos)

    var is_glowing: bool = data.get("is_glowing", false)
    if is_glowing:
        var glow_pos: float = data.get("glow_position", 0.0)
        animation_tree.set("parameters/GlowTimeSeek/seek_request", glow_pos)
        # 重新触发 OneShot — TimeSeek 会从 glow_pos 开始播放
        animation_tree.set("parameters/GlowOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _apply_intensity() -> void:
    body.set_blend_multiply(&"sun_produce", Color(glow_intensity, glow_intensity, glow_intensity, 1.0))

func _on_animation_produce_sun() -> void:
    animation_produce_sun.emit()

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/IdleTimeScale/scale", idle_time_scale)
