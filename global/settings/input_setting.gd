class_name InputSetting extends BaseSetting
## 输入类设置条目，控制某个行为可由哪些按键触发

## 触发该行为的所有按键组合的列表
@export var default_events: Array[InputEvent]

func get_default_value() -> Variant:
	return encode_events(default_events)

func normalize(value: Variant) -> Variant:
	if not value is Array:
		return get_default_value()
	var events: Array[InputEvent]
	for item: Variant in value:
		if item is InputEvent:
			events.append(item)
		elif item is Dictionary:
			events.append_array(decode_events([item]))
	return encode_events(events)

## 将输入事件编码为基础数据，不支持的事件类型会被忽略。
static func encode_events(events: Array) -> Array:
	var encoded: Array
	for event: InputEvent in events:
		if event is InputEventKey:
			encoded.append({
				"type": "key", "keycode": event.keycode,
				"physical_keycode": event.physical_keycode,
				"ctrl": event.ctrl_pressed, "alt": event.alt_pressed,
				"shift": event.shift_pressed, "meta": event.meta_pressed,
			})
		elif event is InputEventMouseButton:
			encoded.append({"type": "mouse_button", "button_index": event.button_index})
		elif event is InputEventJoypadButton:
			encoded.append({"type": "joypad_button", "button_index": event.button_index})
	return encoded

## 从基础数据还原输入事件。
static func decode_events(values: Array) -> Array[InputEvent]:
	var events: Array[InputEvent]
	for value: Variant in values:
		if not value is Dictionary:
			continue
		var data: Dictionary = value
		var event: InputEvent
		match data.get("type", ""):
			"key":
				var key := InputEventKey.new()
				key.keycode = data.get("keycode", 0)
				key.physical_keycode = data.get("physical_keycode", 0)
				key.ctrl_pressed = data.get("ctrl", false)
				key.alt_pressed = data.get("alt", false)
				key.shift_pressed = data.get("shift", false)
				key.meta_pressed = data.get("meta", false)
				event = key
			"mouse_button":
				var mouse := InputEventMouseButton.new()
				mouse.button_index = data.get("button_index", 0)
				event = mouse
			"joypad_button":
				var joypad := InputEventJoypadButton.new()
				joypad.button_index = data.get("button_index", 0)
				event = joypad
		if event != null:
			events.append(event)
	return events
