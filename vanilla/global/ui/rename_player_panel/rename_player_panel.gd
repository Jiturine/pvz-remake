class_name RenamePlayerPanel extends BasePanel
## 新建与重命名共用的输入面板

signal submitted(player_name: String)


@export var title_label: Label
@export var name_input: LineEdit

var _required := false

func setup(data: Dictionary) -> void:
	_required = bool(data.get("required", false))
	title_label.text = data.get("title", "重设用户名")
	name_input.text = data.get("name", "")

func _ready() -> void:
	LawnAudio.buttons.call_deferred(self, &"gravebutton")
	focus_input()

func focus_input() -> void:
	name_input.grab_focus()
	name_input.select_all()

func _on_confirm_pressed() -> void:
	submitted.emit(name_input.text)

func _on_cancel_button_pressed() -> void:
	if _required:
		submitted.emit("")
		return
	request_close()

func _on_text_submitted(_text: String) -> void:
	submitted.emit(name_input.text)
