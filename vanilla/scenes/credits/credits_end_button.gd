extends Button
## 使用原版贴图和石质按钮的中段平铺规则，保留场景中的点击范围。
@export var replay_style := false
const PLAY := preload("res://vanilla/scenes/credits/images/Credits_PlayButton.png")
const NORMAL := [preload("res://vanilla/scenes/credits/images/button_left.png"), preload("res://vanilla/scenes/credits/images/button_middle.png"), preload("res://vanilla/scenes/credits/images/button_right.png")]
const DOWN := [preload("res://vanilla/scenes/credits/images/button_down_left.png"), preload("res://vanilla/scenes/credits/images/button_down_middle.png"), preload("res://vanilla/scenes/credits/images/button_down_right.png")]

func _ready() -> void:
    focus_mode = Control.FOCUS_NONE
    for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
        var style := StyleBoxEmpty.new()
        if replay_style:
            style.content_margin_left = 66.0
            style.content_margin_bottom = 10.0
        add_theme_stylebox_override(state, style)
    add_theme_font_override("font", preload("res://vanilla/fonts/方正少儿.TTF"))
    add_theme_font_size_override("font_size", 16 if replay_style else 18)
    var normal := Color.WHITE if replay_style else Color(0.35, 0.55, 0.18)
    var hover := Color(213.0 / 255.0, 159.0 / 255.0, 43.0 / 255.0) if replay_style else Color(0.55, 0.85, 0.25)
    add_theme_color_override("font_color", normal)
    add_theme_color_override("font_hover_color", hover)
    add_theme_color_override("font_pressed_color", hover)
    mouse_entered.connect(queue_redraw)
    mouse_exited.connect(queue_redraw)
    button_down.connect(queue_redraw)
    button_up.connect(queue_redraw)

func _draw() -> void:
    var down := is_pressed() and is_hovered()
    var offset := Vector2.ONE if down else Vector2.ZERO
    if replay_style:
        draw_texture(PLAY, offset)
        _draw_caption(offset)
        return
    var textures: Array = DOWN if down else NORMAL
    var x := offset.x
    draw_texture(textures[0], Vector2(x, 0))
    x += textures[0].get_width()
    var repeats := int((size.x - textures[0].get_width() - textures[2].get_width()) / textures[1].get_width())
    for index in repeats:
        draw_texture(textures[1], Vector2(x, 0))
        x += textures[1].get_width()
    draw_texture(textures[2], Vector2(x, 0))
    _draw_caption(offset)

## 自定义贴图在原生Button文字之后绘制，文字须最后绘制以免被背景覆盖。
func _draw_caption(offset: Vector2) -> void:
    var font := get_theme_font("font")
    var font_size := get_theme_font_size("font_size")
    var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
    var origin := Vector2((size.x - width) / 2.0, (size.y - font.get_height(font_size)) / 2.0 + font.get_ascent(font_size))
    if replay_style:
        origin += Vector2(33.0, -5.0)
    var color := get_theme_color("font_hover_color" if is_hovered() else "font_color")
    draw_string(font, origin + offset, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
