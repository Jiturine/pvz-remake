class_name Tombstone extends Entity
## 墓碑

signal rise_started

const RISE_DURATION := 1.0

const MAX_RANDOM_DELAY := 0.49

const MOUND_CLIP_OFFSET_Y := 14.0

@export var tombstone: Sprite2D

@export var mound: Sprite2D

@export var animation_player: AnimationPlayer

@export var effect_layer: EffectLayer

@export var mound_effect_layer: EffectLayer

var grid_coord := Vector2i.ZERO
var is_special := false
var look_seed := -1
var rise_delay := -1.0
var rise_elapsed := 0.0
var rise_started_emitted := false
var rise_enabled := false

func _ready() -> void:
	if not is_restoring:
		if look_seed < 0:
			look_seed = randi_range(0, 19)
		if rise_delay < 0.0:
			rise_delay = randf_range(0.0, MAX_RANDOM_DELAY)
	_apply_appearance()
	_sync_rise_animation()
	_apply_ground_clip()

func configure(p_grid_coord: Vector2i, p_is_special := false, p_look_seed := -1, p_rise_delay := -1.0) -> void:
	grid_coord = p_grid_coord
	is_special = p_is_special
	look_seed = p_look_seed
	rise_delay = p_rise_delay
	if is_inside_tree():
		_apply_appearance()
		_sync_rise_animation()

func _process(delta: float) -> void:
	if not rise_enabled:
		return
	if rise_elapsed >= rise_delay + RISE_DURATION:
		return
	var was_waiting := rise_elapsed < rise_delay
	rise_elapsed = minf(rise_elapsed + delta, rise_delay + RISE_DURATION)
	if rise_elapsed >= rise_delay and not rise_started_emitted:
		rise_started_emitted = true
		rise_started.emit()
	if was_waiting and rise_elapsed >= rise_delay:
		animation_player.play(&"rise")
		animation_player.seek(rise_elapsed - rise_delay, true)

func save() -> Dictionary:
	var data := super.save()
	data["grid_coord"] = grid_coord
	data["is_special"] = is_special
	data["look_seed"] = look_seed
	data["rise_delay"] = rise_delay
	data["rise_elapsed"] = rise_elapsed
	data["rise_started_emitted"] = rise_started_emitted
	data["rise_enabled"] = rise_enabled
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	grid_coord = data.get("grid_coord", grid_coord)
	is_special = data.get("is_special", is_special)
	look_seed = data.get("look_seed", look_seed)
	rise_delay = data.get("rise_delay", rise_delay)
	rise_elapsed = data.get("rise_elapsed", rise_elapsed)
	rise_started_emitted = data.get("rise_started_emitted", rise_started_emitted)
	rise_enabled = data.get("rise_enabled", rise_enabled)
	_apply_appearance()
	_sync_rise_animation()
	_apply_ground_clip()

## 开始墓碑升起
func begin_rise() -> void:
	if rise_enabled:
		return
	rise_enabled = true
	_apply_ground_clip()

func _apply_appearance() -> void:
	if tombstone == null or mound == null or look_seed < 0:
		return
	var column := posmod(look_seed, 5)
	var row: int
	if grid_coord.y == 0:
		row = 1
	elif is_special:
		row = 0
	else:
		row = 2 + posmod(look_seed, 2)
	var frame_index := row * 5 + column
	tombstone.frame = frame_index
	mound.frame = frame_index

func _sync_rise_animation() -> void:
	var animation_position := clampf(rise_elapsed - maxf(rise_delay, 0.0), 0.0, RISE_DURATION)
	animation_player.play(&"rise")
	animation_player.seek(animation_position, true)
	if not rise_enabled or rise_elapsed < rise_delay or animation_position >= RISE_DURATION:
		animation_player.pause()

# 分别计算墓碑与土堆的可见高度。
func _apply_ground_clip() -> void:
	if effect_layer:
		effect_layer.set_bottom_clip(global_position.y)
	if mound_effect_layer:
		mound_effect_layer.set_bottom_clip(global_position.y + MOUND_CLIP_OFFSET_Y)
