class_name GroundTrackMotion extends RefCounted
## 对原始二维根位移轨道积分，不读取经过 AnimationTree 混合的节点位置。
## 调用方提供动画叶节点的 current_position、current_delta
## 适用于原长正向播放的 LOOP_NONE / LOOP_LINEAR 动画，不用于自定义时间轴或乒乓播放。

## path 从 tree_root 开始，指向实际 AnimationNodeAnimation 叶节点。
static func read_leaf(tree: AnimationTree, path: String) -> Dictionary:
	var node: AnimationNode = tree.tree_root
	for part in path.split("/"):
		if node is AnimationNodeBlendTree:
			node = node.get_node(part)
		else:
			node = (node as AnimationNodeStateMachine).get_node(part)
	var parameter := "parameters/" + path
	return {
		"anim_name": (node as AnimationNodeAnimation).animation,
		"pos": tree.get(parameter + "/current_position"),
		"delta": tree.get(parameter + "/current_delta") if tree.active else 0.0,
	}


## 返回指定目标叶节点原始轨道的局部位移，不受视觉交叉淡入影响。
static func sample_leaf(tree: AnimationTree, player: AnimationPlayer, path: String,
		track_path: NodePath) -> float:
	if not tree.active:
		return 0.0
	var info := read_leaf(tree, path)
	var animation := player.get_animation(info.anim_name)
	var track := animation.find_track(track_path, Animation.TYPE_VALUE)
	assert(track >= 0, "移动动画缺少根位移轨道：%s" % info.anim_name)
	return sample(animation, track, info.pos, info.delta)


static func sample(animation: Animation, track: int, position: float, elapsed: float) -> float:
	assert(animation.loop_mode != Animation.LOOP_PINGPONG, "根位移采样不支持乒乓播放")
	# TimeSeek 恢复播放位置时可能报告负 delta；定位不是反向移动。
	if elapsed <= 0.0:
		return 0.0
	return _distance(animation, track, position) - _distance(animation, track, position - elapsed)


# 将循环轨道展开成连续路程。整轮位移独立累计，因此一次跨越多轮也不会丢失位移。
# 首尾关键帧之外保持端点值，避免 loop_wrap 把末尾向起点回插成倒退。
static func _distance(animation: Animation, track: int, time: float) -> float:
	var first: Vector2 = animation.track_get_key_value(track, 0)
	var last_key := animation.track_get_key_count(track) - 1
	var last: Vector2 = animation.track_get_key_value(track, last_key)
	var cycles := 0.0
	if animation.loop_mode == Animation.LOOP_LINEAR:
		cycles = floor(time / animation.length)
		time = fposmod(time, animation.length)
	time = clampf(time, animation.track_get_key_time(track, 0), animation.track_get_key_time(track, last_key))
	var value: Vector2 = animation.value_track_interpolate(track, time)
	return cycles * (last.x - first.x) + value.x
