class_name SunMovementComponent extends DroppedItemMovementComponent
## 支持阳光从天上落下/从植物处产生，并进行移动的组件

## 停留在地面的时间
var ground_lifetime := 7.5

# 收集
var _collect_target := Vector2.ZERO
var _base_scale := Vector2.ONE

var _fade_out_started: bool = false
var _ground_lifetime_left := 7.5
var _fade_time_left := 0.15

# 淡出的动画时间
const FADE_DURATION := 0.15

# 收集飞行指数衰减时间常数（秒）
const COLLECT_TAU := 0.21

func _ready():
	var sun := get_parent() as Sun
	if not sun.collected.is_connected(_on_sun_collected):
		sun.collected.connect(_on_sun_collected)

func save() -> Dictionary:
	var data := super.save()
	data.merge({
		"ground_lifetime": ground_lifetime,
		"_fade_out_started": _fade_out_started,
		"ground_lifetime_left": _ground_lifetime_left,
		"fade_time_left": _fade_time_left,
		"collect_target": _collect_target,
		"base_scale": _base_scale,
	})
	return data

func restore(data: Dictionary):
	super.restore(data)
	ground_lifetime = data["ground_lifetime"]
	_fade_out_started = data["_fade_out_started"]
	_ground_lifetime_left = data["ground_lifetime_left"]
	_fade_time_left = data["fade_time_left"]
	_collect_target = data["collect_target"]
	_base_scale = data["base_scale"]

func create_from_sky():
	var sun := get_parent() as Sun
	sun.global_position = Vector2(randf_range(100, 649), 60)
	touch_ground = false
	velocity = Vector2(0, 67)
	gravity = 0.0
	ground_y = 300 + randf_range(0, 250)
	if Global.settings.get_value(&"vanilla:gameplay/auto_collect_sun"):
		sun.is_collected = true
		_on_sun_collected()

func create_from_plant(position: Vector2):
	var sun := get_parent() as Sun
	sun.global_position = position
	touch_ground = false
	velocity = Vector2(randf_range(-40, 40), randf_range(-170, -340))
	gravity = 900.0
	ground_y = sun.global_position.y + 15 + randf_range(0, 20)
	var original_scale := sun.scale
	sun.scale *= 0.4
	var tween := create_tween()
	tween.tween_property(sun, "scale", original_scale, 0.3)

func _process(delta: float):
	var sun := get_parent() as Sun
	if sun.is_collected:
		var to_target := _collect_target - sun.global_position
		var dist := to_target.length()
		if dist < 8.0:
			sun.queue_free()
		else:
			sun.global_position += to_target * delta / COLLECT_TAU
			sun.scale = _base_scale * clampf(dist * 0.05, 0.5, 1.0)
			sun.modulate.a = clampf(dist * 0.035, 0.35, 1.0)
	elif not touch_ground:
		super._process(delta)
		if touch_ground:
			_ground_lifetime_left = ground_lifetime
			if Global.settings.get_value(&"vanilla:gameplay/auto_collect_sun"):
				sun.is_collected = true
				_on_sun_collected()
	elif not _fade_out_started:
		_ground_lifetime_left = maxf(_ground_lifetime_left - delta, 0.0)
		if _ground_lifetime_left <= 0.0:
			_fade_out_started = true
			_fade_time_left = FADE_DURATION
	else:
		_fade_time_left = maxf(_fade_time_left - delta, 0.0)
		sun.modulate.a = _fade_time_left / FADE_DURATION
		if _fade_time_left <= 0.0:
			sun.expire()

func _on_sun_collected():
	var sun := get_parent() as Sun
	var value_scale := sun.sun_value / 25.0
	_base_scale = Vector2(value_scale, value_scale)
	Global.game.battle.collect_sun(sun)
