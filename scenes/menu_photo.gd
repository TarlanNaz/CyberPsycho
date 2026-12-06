extends MarginContainer

const UI = preload("res://scenes/interface_style.gd")

func mount(photo, stamp, photo_height):
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_constant_override("margin_left", 12)
    add_constant_override("margin_right", 12)
    add_constant_override("margin_top", 22)
    add_constant_override("margin_bottom", 8)
    var print_layout = VBoxContainer.new()
    print_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
    print_layout.add_constant_override("separation", 5)
    add_child(print_layout)

    var picture = TextureRect.new()
    picture.name = "LevelPhoto"
    picture.texture = photo
    picture.expand = true
    picture.rect_min_size.y = photo_height
    picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
    print_layout.add_child(picture)

    var mark = UI.label(print_layout, stamp, 13, Color("23413e"))
    mark.align = Label.ALIGN_RIGHT

func _draw():
    draw_rect(Rect2(Vector2.ZERO, rect_size), Color("c1b399"))
    var random = RandomNumberGenerator.new()
    random.seed = 713
    # Штрихи остаются на бумаге вокруг снимка.
    for index in range(120):
        var point = Vector2(random.randf_range(0, rect_size.x - 6), random.randf_range(0, rect_size.y))
        var scratch = Color(0.26, 0.21, 0.16, random.randf_range(0.12, 0.33))
        draw_line(point, point + Vector2(random.randf_range(1, 6), 0), scratch)
    var tape = PoolVector2Array([
        Vector2(17, 7), Vector2(113, 1), Vector2(109, 6), Vector2(115, 10),
        Vector2(110, 14), Vector2(114, 18), Vector2(21, 22), Vector2(24, 17), Vector2(16, 15)
    ])
    draw_colored_polygon(tape, Color("e6cb96"))
