extends SceneTree

var failures = 0
var host

func _init():
    call_deferred("_run")

func _check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        printerr("FAIL: ", message)

func _settle():
    yield(self, "idle_frame")
    yield(self, "idle_frame")
    yield(self, "idle_frame")

func _button(container: Node, caption: String) -> Button:
    for child in container.get_children():
        if child is Button and child.text == caption:
            return child
        var nested = _button(child, caption)
        if nested != null:
            return nested
    return null

func _touch(index: int, position: Vector2, pressed: bool) -> void:
    var event = InputEventScreenTouch.new()
    event.index = index
    event.position = host.game_surface.get_global_transform_with_canvas().xform(position)
    event.pressed = pressed
    Input.parse_input_event(event)

func _tap(control: Control) -> void:
    _check(control != null and control.is_visible_in_tree(), "Кнопка доступна для касания")
    if control != null:
        var center = control.get_global_transform_with_canvas().xform(control.rect_size * 0.5)
        _touch(0, center, true)
        _touch(0, center, false)

func _run():
    set_screen_stretch(STRETCH_MODE_DISABLED, STRETCH_ASPECT_EXPAND, Vector2(960, 600), 1.0)
    change_scene("res://scenes/aurora_viewport.tscn")
    yield(_settle(), "completed")
    host = current_scene
    var surface = host.game_surface
    var viewport = host.game_viewport
    var screen = get_root().get_visible_rect().size
    var base_rotation = 90.0 if screen.y > screen.x else 0.0
    var transform = surface.get_global_transform_with_canvas()
    _check(viewport.size.x >= viewport.size.y, "Меню и мир рисуются в альбомном вьюпорте")
    _check(is_equal_approx(surface.rect_rotation, base_rotation), "Кадр ориентирован по форме окна")
    _check(is_equal_approx(transform.x.length(), transform.y.length()), "У обеих осей одинаковый масштаб")
    _check(transform.xform(viewport.size * 0.5).distance_to(screen * 0.5) < 1.0, "Кадр центрирован")
    var displayed_frame = transform.xform(Rect2(Vector2.ZERO, viewport.size))
    _check(Rect2(Vector2.ZERO, screen).grow(1.0).encloses(displayed_frame),
            "Кадр целиком помещается в доступной области")
    _check(displayed_frame.grow(1.0).encloses(Rect2(Vector2.ZERO, screen)),
            "Альбомный кадр заполняет окно с точностью до одного пикселя")

    var hud = host.level.get_node("PlayerStart/Player/HUD")
    _tap(_button(hud.content, "Повернуть экран на 180°"))
    yield(_settle(), "completed")
    _check(is_equal_approx(surface.rect_rotation, base_rotation + 180.0), "Касание меняет ориентацию на 180°")
    _tap(_button(hud.content, "Начать"))
    yield(_settle(), "completed")
    _check(hud.mode == "levels" and paused, "Касание после разворота открывает список уровней")
    _tap(_button(hud.content, "Тренировка"))
    yield(_settle(), "completed")
    _tap(_button(hud.content, "Тренировочный полигон"))
    yield(_settle(), "completed")
    _check(host.level.filename.ends_with("training_range.tscn") and current_scene == host,
            "Полигон загружается в тот же вьюпорт")
    _check(is_equal_approx(surface.rect_rotation, base_rotation + 180.0), "Уровень сохраняет ориентацию")

    if host.level.has_node("Player/HUD"):
        hud = host.level.get_node("Player/HUD")
        var controls = hud.get_node("TouchControls")
        _touch(0, controls.stick_center(), true)
        _touch(1, controls.aim_center(), true)
        yield(_settle(), "completed")
        _check(controls.move_finger == 0 and controls.look_finger == 1, "После разворота работают два стика")
        _touch(0, controls.stick_center(), false)
        _touch(1, controls.aim_center(), false)
        _tap(hud.pause_button)
        yield(_settle(), "completed")
        _check(hud.mode == "pause" and paused, "Касание открывает паузу в игре")
        _tap(_button(hud.content, "Повернуть экран на 180°"))
        yield(_settle(), "completed")
        _check(is_equal_approx(surface.rect_rotation, base_rotation), "Поворот из паузы возвращает исходную сторону")
        var previous_level = host.level
        _tap(_button(hud.content, "Начать заново"))
        yield(_settle(), "completed")
        _check(not is_instance_valid(previous_level) and host.level.filename.ends_with("training_range.tscn"),
                "Повтор пересоздаёт только игровой уровень")

    print("AURORA_VIEWPORT_FAILURES=", failures)
    quit(failures)
