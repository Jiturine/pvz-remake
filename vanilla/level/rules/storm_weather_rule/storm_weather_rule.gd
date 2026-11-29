class_name StormWeatherRule extends LawnBattleRule
## 暴风雨表现的规则

const WEATHER_SCENE := preload("res://vanilla/global/shared_content/rain/rain_storm.tscn")

# 三种雷电模式: 双闪、慢闪和单闪
var _flash_mode := 1
var _flash_time_left := 4.0
var _rain_time_left := 0.0
var _elapsed := 0.0
var _rng := RandomNumberGenerator.new()
var _storm: RainStorm
var _lighting_rng := RandomNumberGenerator.new()
var _rain_playback_id := -1
var _intro_flash_tween: Tween

func initialize() -> void:
	_rng.seed = randi()
	_flash_mode = 1
	_flash_time_left = 4.0

func save() -> Dictionary:
	return {
		"flash_mode": _flash_mode,
		"flash_time_left": _flash_time_left,
		"rain_time_left": _rain_time_left,
		"elapsed": _elapsed,
		"rng_seed": _rng.seed,
		"rng_state": _rng.state,
	}

func restore(data: Dictionary) -> void:
	_flash_mode = data.get("flash_mode", 1)
	_flash_time_left = data.get("flash_time_left", 4.0)
	_rain_time_left = data.get("rain_time_left", 0.0)
	_elapsed = data.get("elapsed", 0.0)
	_rng.seed = data.get("rng_seed", 0)
	_rng.state = data.get("rng_state", _rng.state)

func start() -> void:
	_stop_intro()
	if _flash_mode == 0:
		_flash_mode = 1
		_flash_time_left = 4.0
	_create_storm()
	if _rain_playback_id < 0:
		_rain_playback_id = Global.audio_manager.play_sfx(&"rain")
	level.add_battle_process_handler(_update)

func stop() -> void:
	_stop_intro()
	level.remove_battle_process_handler(_update)
	Global.audio_manager.stop_sfx(&"rain", _rain_playback_id)
	_rain_playback_id = -1
	if is_instance_valid(_storm):
		_storm.queue_free()
		# 同一帧重启天气前先离场，立即恢复战场画布层级。
		_storm.get_parent().remove_child(_storm)
	_storm = null

## 对话阶段保持暗场；雨幕先运行，雷电由镜头演出触发。
func show_intro() -> void:
	_flash_mode = 0
	_flash_time_left = 4.0
	_create_storm()
	if _rain_playback_id < 0:
		_rain_playback_id = Global.audio_manager.play_sfx(&"rain")
	level.add_process_handler(_update_intro)
	if not level.phase_changed.is_connected(_on_intro_phase_changed):
		level.phase_changed.connect(_on_intro_phase_changed)

func flash_intro() -> void:
	_flash_mode = 2
	_flash_time_left = 3.1
	_sync_storm()

func _on_intro_phase_changed(phase: LawnBattleLevel.Phase) -> void:
	if phase != LawnBattleLevel.Phase.Preview:
		return
	# 预览先等待 1.5 秒，再右移 2 秒；原版在右移结束前 1 秒触发。
	_intro_flash_tween = level.board.create_tween()
	_intro_flash_tween.tween_interval(2.5)
	_intro_flash_tween.tween_callback(flash_intro)

func _update_intro(delta: float) -> void:
	_update(delta, false)

func _stop_intro() -> void:
	level.remove_process_handler(_update_intro)
	if level.phase_changed.is_connected(_on_intro_phase_changed):
		level.phase_changed.disconnect(_on_intro_phase_changed)
	if _intro_flash_tween:
		_intro_flash_tween.kill()
		_intro_flash_tween = null

func _create_storm() -> void:
	if is_instance_valid(_storm):
		return
	_storm = WEATHER_SCENE.instantiate() as RainStorm
	level.board.add_child(_storm)
	_sync_storm()

func _update(delta: float, repeat_flashes := true) -> void:
	_elapsed += delta
	var remaining := delta
	while remaining > 0.0:
		var step := minf(remaining, minf(_flash_time_left, maxf(_rain_time_left, 0.0)))
		var previous := _flash_time_left
		_flash_time_left = maxf(0.0, _flash_time_left - step)
		_rain_time_left -= step
		remaining -= step
		if previous > 3.0 and _flash_time_left <= 3.0 and _flash_mode in [1, 2]:
			_play_thunder()
		if previous > 1.5 and _flash_time_left <= 1.5 and _flash_mode in [1, 3]:
			_play_thunder()
		if _flash_time_left <= 0.0:
			if repeat_flashes:
				_flash_time_left = _rng.randf_range(4.5, 5.5 if _rng.randi_range(0, 1) == 0 else 9.0)
				_flash_mode = _rng.randi_range(1, 3)
			else:
				_flash_time_left = 4.0
				_flash_mode = 0
		if _rain_time_left <= 0.0:
			_spawn_rain()
			_rain_time_left = _rng.randf_range(0.1, 0.2)
	_sync_storm()

func _play_thunder() -> void:
	Global.audio_manager.play_sfx(&"thunder")

func _spawn_rain() -> void:
	_spawn_water_effect(&"rain_splash", 90.0, 240.0, 100, 200, 0.7, 1.2)
	_spawn_water_effect(&"rain_circle", 290.0, 410.0, 50, 150, 0.7, 1.1)
	_spawn_water_effect(&"rain_splash", 450.0, 580.0, 100, 200, 0.7, 1.2)

func _spawn_water_effect(id: StringName, min_y: float, max_y: float,
		min_alpha: int, max_alpha: int, min_scale: float, max_scale: float) -> void:
	var origin := level.board.coord_3d_to_2d(Vector3.ZERO)
	var cell_x := level.board.coord_3d_to_2d(Vector3.RIGHT).x - origin.x
	var cell_y := level.board.coord_3d_to_2d(Vector3(0.0, 1.0, 0.0)).y - origin.y
	var effect := Global.entity_registry.create(id, &"classic") as Entity
	var location := Vector2(
		origin.x + _rng.randf_range(0.0, 700.0) * cell_x / 80.0,
		origin.y + (_rng.randf_range(min_y, max_y) - 80.0) * cell_y / 85.0,
	)
	effect.modulate.a = _rng.randi_range(min_alpha, max_alpha) / 255.0
	effect.scale = Vector2.ONE * _rng.randf_range(min_scale, max_scale)
	level.board.add_effect(effect, location)

func _sync_storm() -> void:
	if not is_instance_valid(_storm):
		return
	var time := -1.0
	var max_amount := 255.0
	if _flash_mode == 1 and _flash_time_left < 3.0:
		time = _flash_time_left - 1.5 if _flash_time_left > 1.5 else float(_flash_time_left)
		max_amount = 255.0 if _flash_time_left > 1.5 else 92.0
	elif _flash_mode == 2 and _flash_time_left < 3.0:
		time = _flash_time_left / 2.0
	elif _flash_mode == 3 and _flash_time_left < 1.5:
		time = float(_flash_time_left)
	var darkness := 1.0
	var whiteness := 0.0
	if time >= 0.0:
		# 每 0.06 秒抖动一次亮度，不消耗水花与雷暴周期的随机序列。
		_lighting_rng.seed = floori(_elapsed / 0.06)
		var amount := lerpf(255.0 - max_amount, 255.0, (1.5 - time) / 1.5)
		darkness = clampf(amount + _lighting_rng.randi_range(-32, 31), 0.0, 255.0) / 255.0
		whiteness = max_amount * clampf((time - 0.75) / 0.75, 0.0, 1.0) / 255.0
	_storm.sync_weather(_elapsed, darkness, whiteness)
