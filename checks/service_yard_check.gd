extends SceneTree

const OBJECTIVE = "Выведи Леру через служебный двор."

var failures = 0

func _init():
    call_deferred("run")

func check(condition, message):
    if condition:
        print("PASS ", message)
    else:
        printerr("FAIL ", message)
        failures += 1

func frames(count = 5):
    for i in range(count):
        yield(self, "idle_frame")

func button(parent, caption):
    for child in parent.get_children():
        if child is Button and child.text == caption:
            return child
        var nested = button(child, caption)
        if nested:
            return nested
    return null

func labels(parent):
    var lines = []
    for child in parent.get_children():
        if child is Label:
            lines.append(child.text)
        lines += labels(child)
    return lines

func touch(position, pressed):
    var event = InputEventScreenTouch.new()
    event.index = 0
    event.position = get_root().get_final_transform().xform(position)
    event.pressed = pressed
    Input.parse_input_event(event)

func tap(control):
    check(control and control.is_visible_in_tree(), "Действие доступно")
    if control:
        var center = control.get_global_rect().get_center()
        touch(center, true)
        touch(center, false)

func run():
    set_screen_stretch(STRETCH_MODE_2D, STRETCH_ASPECT_EXPAND, Vector2(960, 600), 1.0)
    change_scene("res://scenes/tenement.tscn")
    yield(frames(), "completed")
    var house = current_scene
    var player = house.player
    house.hud.start_battle()
    player.translation = Vector3(2, 2 * house.STOREY + 0.03, 0)
    yield(frames(30), "completed")
    for item in [house.exosuit_pickup, house.weapon_pickup, house.implant_pickup]:
        player.translation = item.translation + Vector3(0, -0.1 + 2 * house.STOREY, 1.15)
        yield(frames(), "completed")
        tap(house.hud.interaction_button)
        yield(frames(), "completed")
    player.translation = Vector3(1.95, house.STOREY + 0.03, 0)
    yield(frames(), "completed")
    tap(house.hud.interaction_button)
    yield(frames(85), "completed")
    player.translation = house.lera.global_transform.origin + Vector3.LEFT
    yield(frames(), "completed")
    check(house.breach_complete and house.interaction().empty(), "Охранник в квартире не даёт выйти")
    house.apartment_guard.receive_hit(player, 100, false)
    yield(frames(), "completed")
    tap(house.hud.interaction_button)
    yield(frames(9), "completed")
    var yard = current_scene
    check(yard.is_in_group("service_yard") and yard.hud.mode == "briefing", "Из квартиры во двор")
    if yard == house:
        quit(1)
        return
    check(labels(yard.hud.content) == ["МИССИЯ 03", "Служебный двор", OBJECTIVE],
            "Перед боем показана только цель миссии")
    player = yard.player
    check(player.has_node("BasicExosuit") and player.attack_damage == 16 and player.time_stop_duration == 2,
            "Сохранились рама, ударник и имплант")
    tap(button(yard.hud.content, "Начать"))
    yield(frames(55), "completed")
    check(yard.get_node("Car").holder != null and not yard.hud.interaction_button.visible, "Охранник поднял машину, выход закрыт")
    check(yard.hud.mission_objective_label.visible and yard.hud.mission_objective_label.text == OBJECTIVE,
            "При подъёме машины HUD показывает цель")
    yield(frames(98), "completed")
    check(yard.get_node("Car").flying, "Охранник бросил машину")
    check(yard.hud.mission_objective_label.text == OBJECTIVE, "Бросок машины не меняет цель в HUD")
    player.receive_hit(yard.hud.boss, 200, false)
    yield(frames(95), "completed")
    check(yard.hud.mode == "result", "Поражение показывает итог")
    check(labels(yard.hud.content) == ["СЛУЖЕБНЫЙ ДВОР", "Ты повержен"], "Экран поражения без советов")
    tap(button(yard.hud.content, "Повторить бой"))
    yield(frames(10), "completed")
    yard = current_scene
    check(not yard.cleared and yard.player.attack_damage == 16 and yard.hud.mode == "briefing", "Повтор с той же сборкой")
    yard.hud.start_battle()
    yard.hud.boss.receive_hit(yard.player, 200, false)
    yield(frames(8), "completed")
    check(yard.cleared and not yard.lera_ready() and yard.hud.mode == "play", "Путь открыт, Лера идёт")
    check(yard.hud.mission_objective_label.text == OBJECTIVE, "После победы HUD сохраняет цель")
    tap(yard.hud.pause_button)
    yield(frames(), "completed")
    var pos = yard.get_node("Lera").translation
    yield(frames(20), "completed")
    check(paused and yard.get_node("Lera").translation == pos, "Пауза останавливает эвакуацию")
    check(labels(yard.hud.content) == ["СЛУЖЕБНЫЙ ДВОР  /  ПАУЗА", "Цель миссии", OBJECTIVE],
            "В паузе показана только цель миссии")
    tap(button(yard.hud.content, "Продолжить"))
    yield(frames(), "completed")
    var controls = yard.player.touch_controls
    var direction = (Vector2(-7, -9) - Vector2(0, 6)).normalized()
    var stick = controls.stick_center() + direction * controls.RADIUS
    touch(stick, true)
    yield(frames(250), "completed")
    check(not yard.hud.interaction_button.visible, "Нельзя выйти без Леры")
    yield(frames(32), "completed")
    touch(stick, false)
    check(yard.lera_ready() and yard.hud.interaction_button.visible, "У ворот доступен выход")
    tap(yard.hud.interaction_button)
    yield(frames(), "completed")
    check(paused and yard.hud.mode == "result", "Эвакуация завершена")
    tap(button(yard.hud.content, "В главное меню"))
    yield(frames(10), "completed")
    var hud = current_scene.get_node("PlayerStart/Player/HUD")
    tap(button(hud.content, "Начать"))
    yield(frames(), "completed")
    tap(button(hud.content, "3  /  Служебный двор"))
    yield(frames(), "completed")
    check(hud.content.find_node("LevelPhoto", true, false).texture.resource_path.ends_with("yard.png"), "Карточка двора")
    check(OBJECTIVE in labels(hud.content), "Карточка двора показывает цель миссии")
    tap(button(hud.content, "Начать уровень"))
    yield(frames(10), "completed")
    yard = current_scene
    check(yard.player.attack_damage == 10 and yard.player.has_node("BasicExosuit") and yard.hud.mode == "briefing",
            "Прямой старт без чужой сборки")
    print("YARD_FAILURES=", failures)
    quit(1 if failures else 0)
