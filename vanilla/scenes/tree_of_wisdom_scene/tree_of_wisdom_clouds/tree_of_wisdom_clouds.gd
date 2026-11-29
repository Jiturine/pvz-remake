class_name TreeOfWisdomClouds extends Node2D
## 智慧树场景的云层动画

@export var animation_player: AnimationPlayer

const DRIFT_DURATION := 60.0


func play() -> void:
	var source := animation_player.get_animation(&"Play")
	var clouds: Array[Sprite2D] = []
	for cloud in get_children():
		if cloud is Sprite2D:
			clouds.append(cloud)
	clouds.shuffle()
	# 把初始进度分散到不同区间，避免云朵同时入场或离场。
	for index in clouds.size():
		var phase := (index + randf()) / clouds.size()
		_start_cloud(clouds[index], source, lerpf(-60.0, 20.0, phase))


func _start_cloud(cloud: Sprite2D, source: Animation, delay: float) -> void:
	# 转换工具把六朵云排在同一条时间轴，按节点提取各自的播放片段。
	var clip := Animation.new()
	var start := -1.0
	var end := source.length
	for track in source.get_track_count():
		var path := source.track_get_path(track)
		if path.get_name(0) != cloud.name:
			continue
		source.copy_track(track, clip)
		if path.get_subname(0) == &"visible":
			for key in source.track_get_key_count(track):
				if source.track_get_key_value(track, key):
					if start < 0.0:
						start = source.track_get_key_time(track, key)
				elif start >= 0.0:
					end = source.track_get_key_time(track, key)
					break
	start = maxf(start, 0.0)
	clip.length = end
	var library := AnimationLibrary.new()
	library.add_animation(&"Drift", clip)
	var player := AnimationPlayer.new()
	player.speed_scale = (end - start) / DRIFT_DURATION
	player.add_animation_library(&"", library)
	add_child(player)
	player.animation_finished.connect(func(_name: StringName) -> void:
		_wait_for_cloud(cloud, player, start, randf_range(20.0, 40.0)))
	if delay < 0.0:
		_play_cloud(player, lerpf(start, end, -delay / DRIFT_DURATION))
	else:
		_wait_for_cloud(cloud, player, start, delay)


func _wait_for_cloud(cloud: Sprite2D, player: AnimationPlayer, start: float, delay: float) -> void:
	cloud.hide()
	var wait := create_tween()
	wait.tween_interval(delay)
	wait.tween_callback(_play_cloud.bind(player, start))


func _play_cloud(player: AnimationPlayer, time: float) -> void:
	player.play(&"Drift")
	player.seek(time, true)
