extends SceneTree

var failures = 0
var hud

func _init():
    call_deferred("run")

func check(condition, message):
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        printerr("FAIL: ", message)

func button(container, caption):
    for child in container.get_children():
        if child is Button and child.text == caption:
            return child
        var nested_button = button(child, caption)
        if nested_button:
            return nested_button
    return null

func direct_labels(container):
    var lines = []
    for child in container.get_children():
        if child is Label:
            lines.append(child.text)
    return lines

func key(scancode):
    for pressed in [true, false]:
        var event = InputEventKey.new()
        event.scancode = scancode
        event.pressed = pressed
        Input.parse_input_event(event)

func tap(caption):
    var control = button(hud.content, caption)
    check(control != null and control.is_visible_in_tree(), "Доступна кнопка «%s»" % caption)
    if not control:
        return
    var viewport = get_root()
    var stretch = viewport.get_final_transform()
    var scaled_size = stretch.basis_xform(viewport.get_visible_rect().size)
    var letterbox = (OS.window_size - scaled_size) * 0.5
    for pressed in [true, false]:
        var event = InputEventScreenTouch.new()
        event.index = 0
        event.pressed = pressed
        event.position = stretch.xform(control.get_global_rect().get_center()) + letterbox
        Input.parse_input_event(event)

func screen(mode, caption):
    yield(self, "idle_frame")
    yield(self, "idle_frame")
    var focused = button(hud.content, caption)
    check(paused and hud.mode == mode and focused and focused.has_focus(), "Экран %s, фокус «%s», мир на паузе" % [mode, caption])
    var area = get_root().get_visible_rect().grow(0.5)
    check(area.encloses(hud.content.get_global_rect()), "Экран %s целиком в видимой области" % mode)

func screenshot(name):
    yield(VisualServer, "frame_post_draw")
    var image = get_root().get_texture().get_data()
    image.flip_y()
    var filename = "user://menu-check-%d-%s.png" % [int(OS.window_size.x), name]
    check(image.save_png(filename) == OK, "Снимок %s" % ProjectSettings.globalize_path(filename))

func run():
    change_scene(ProjectSettings.get_setting("application/run/main_scene"))
    yield(self, "idle_frame")
    yield(self, "idle_frame")
    hud = current_scene.get_node("PlayerStart/Player/HUD")
    var player_start = hud.player.global_transform.origin
    var boss_start = hud.boss.global_transform.origin
    print("Окно: ", OS.window_size, ", область: ", get_root().get_visible_rect().size)

    yield(screen("menu", "Начать"), "completed")
    check(hud.content.find_node("LevelPhoto", true, false) == null, "Афиша уровня отсутствует на главном экране")
    yield(screenshot("start"), "completed")
    key(KEY_ENTER)
    yield(screen("levels", "1  /  Парковка"), "completed")
    key(KEY_ENTER)
    yield(screen("level", "Начать с обучения"), "completed")
    var photo = hud.content.find_node("LevelPhoto", true, false)
    check(photo and photo.texture.resource_path == "res://assets/menu/arena.png", "Снимок парковки на карточке")
    yield(screenshot("parking"), "completed")
    key(KEY_ESCAPE)
    yield(screen("levels", "1  /  Парковка"), "completed")
    key(KEY_DOWN)
    key(KEY_ENTER)
    yield(screen("level", "Начать уровень"), "completed")
    photo = hud.content.find_node("LevelPhoto", true, false)
    check(photo and photo.texture.resource_path == "res://assets/menu/tenement.png", "Снимок жилого дома на карточке")
    yield(screenshot("house"), "completed")
    tap("Назад")
    yield(screen("levels", "2  /  Жилой дом"), "completed")
    tap("Тренировка")
    yield(screen("training_select", "Тренировочный полигон"), "completed")
    yield(screenshot("training"), "completed")
    key(KEY_ESCAPE)
    yield(screen("levels", "Тренировка"), "completed")
    key(KEY_ESCAPE)
    yield(screen("menu", "Начать"), "completed")
    tap("Управление")
    yield(screen("menu_help", "Назад"), "completed")
    yield(screenshot("help"), "completed")
    tap("Назад")
    yield(screen("menu", "Управление"), "completed")

    var standard = "Стандартный   ·   3 с действия / 12 с восстановления"
    var quick = "Быстрый   ·   2 с действия / 8 с восстановления"
    tap("Кастомизация")
    yield(screen("customization", standard), "completed")
    tap(quick)
    yield(screen("customization", quick), "completed")
    key(KEY_ESCAPE)
    yield(screen("menu", "Кастомизация"), "completed")
    key(KEY_ENTER)
    yield(screen("customization", standard), "completed")
    check(hud.IMPLANTS.current(self) == 0, "Возврат без подтверждения сохраняет стандартный профиль")
    tap(quick)
    yield(screen("customization", quick), "completed")
    yield(screenshot("customization"), "completed")
    tap("Подтвердить")
    yield(screen("menu", "Кастомизация"), "completed")
    check(hud.IMPLANTS.current(self) == 1, "Установлен быстрый профиль")

    check(hud.player.global_transform.origin == player_start and hud.boss.global_transform.origin == boss_start
            and hud.player.health == hud.player.max_health and hud.boss.health == hud.boss.max_health,
            "Позиции и здоровье бойцов не меняются при навигации")

    tap("Начать")
    yield(screen("levels", "1  /  Парковка"), "completed")
    tap("Тренировка")
    yield(screen("training_select", "Тренировочный полигон"), "completed")
    tap(hud.TRAINING.OPPONENTS[0].name)
    yield(self, "idle_frame")
    yield(self, "idle_frame")
    var training_hud = current_scene.get_node_or_null("Player/HUD")
    check(training_hud and not paused and training_hud.mode == "play" and training_hud.training.opponent_index == 0,
            "Касание запускает выбранного тренировочного соперника")
    if training_hud:
        key(KEY_Q)
        yield(self, "idle_frame")
        var training_player = training_hud.player
        check(training_player.time_stop_left > 1.8 and training_player.time_stop_left <= 2.0,
                "Быстрый профиль останавливает время на две секунды")
        yield(create_timer(2.1), "timeout")
        check(training_player.time_stop_left == 0.0 and training_player.recovery_left > 7.6 and training_player.recovery_left <= 8.0,
                "Восстановление быстрого профиля занимает восемь секунд")
    key(KEY_ESCAPE)
    if training_hud:
        hud = training_hud
        yield(screen("pause", "Продолжить"), "completed")
        if paused:
            tap("В главное меню")
            yield(self, "idle_frame")
            yield(self, "idle_frame")
    hud = current_scene.get_node_or_null("PlayerStart/Player/HUD")
    if hud:
        yield(screen("menu", "Начать"), "completed")
        tap("Начать")
        yield(screen("levels", "1  /  Парковка"), "completed")
        tap("1  /  Парковка")
        yield(screen("level", "Начать с обучения"), "completed")
        tap("Сразу в бой")
        yield(screen("briefing", "Начать"), "completed")
        var parking_goal = "Победи Артёма на парковке."
        check(direct_labels(hud.content) == ["МИССИЯ 01", "Парковка", parking_goal],
                "Во вступлении парковки показана только цель")
        tap("Разговор с Артёмом")
        yield(screen("dialogue", "Далее"), "completed")
        var dialogue = button(hud.content, "Далее").get_parent().get_parent()
        check(dialogue.quotes[0].text != "" and dialogue.quotes[1].text == "",
                "Первая реплика Артёма показана слева")
        tap("Далее")
        yield(self, "idle_frame")
        check(dialogue.quotes[0].text == "" and dialogue.quotes[1].text != "",
                "Реплика пилота показана справа")
        tap("Пропустить разговор")
        yield(self, "idle_frame")
        yield(self, "idle_frame")
        check(not paused and hud.mode == "play" and hud.step == -1, "Прямой вход запускает парковку без уроков")
        check(not hud.player.has_implant and not hud.implant_button.visible and hud.player.firearm.rounds == 7,
                "Подтверждённый профиль остаётся в тренировке, на парковке выдано семь патронов")
        check(hud.mission_objective_label.visible and hud.mission_objective_label.text == parking_goal,
                "Цель видна в бою на парковке")
        hud.pause_battle()
        yield(screen("pause", "Продолжить"), "completed")
        check(direct_labels(hud.content) == ["ПАРКОВКА  /  ПАУЗА", "Цель миссии", parking_goal],
                "В паузе парковки показана только цель")
        tap("Продолжить")
        hud.player.receive_hit(hud.boss, 10000, false)
        yield(create_timer(2.2), "timeout")
        check(direct_labels(hud.content) == ["ПАРКОВКА  /  ИТОГ БОЯ", "Ты повержен"],
                "Поражение на парковке без советов")
        tap("Повторить бой")
        yield(self, "idle_frame")
        yield(self, "idle_frame")
        hud = current_scene.get_node("PlayerStart/Player/HUD")
        yield(screen("briefing", "Начать"), "completed")
        tap("Начать")
        hud.boss.receive_hit(hud.player, 10000)
        yield(create_timer(2.2), "timeout")
        check(direct_labels(hud.content) == ["ПАРКОВКА  /  ИТОГ БОЯ", "Босс побеждён"],
                "Победа на парковке без подсказки к дому")
        tap("Продолжить · Жилой дом")
        yield(self, "idle_frame")
        yield(self, "idle_frame")
        hud = current_scene.get_node("Player/HUD")
        yield(screen("briefing", "Начать"), "completed")
        var house_goal = "Освободи Леру."
        check(direct_labels(hud.content) == ["МИССИЯ 02", "Жилой дом", house_goal],
                "Во вступлении в жилой дом показана только цель")
        tap("Начать")
        yield(self, "idle_frame")
        yield(self, "idle_frame")
        check(hud.mission_objective_label.visible and hud.mission_objective_label.text == house_goal,
                "Цель видна во время игры в жилом доме")
        hud.pause_battle()
        yield(screen("pause", "Продолжить"), "completed")
        check(direct_labels(hud.content) == ["ЖИЛОЙ ДОМ  /  ПАУЗА", "Цель миссии", house_goal],
                "В паузе дома показана только цель")
        tap("В главное меню")
        yield(self, "idle_frame")
        yield(self, "idle_frame")
        hud = current_scene.get_node("PlayerStart/Player/HUD")
        tap("Начать")
        yield(screen("levels", "1  /  Парковка"), "completed")
        tap("1  /  Парковка")
        yield(screen("level", "Начать с обучения"), "completed")
        tap("Начать с обучения")
        yield(self, "idle_frame")
        yield(self, "idle_frame")
        hud = current_scene.get_node_or_null("Player/HUD")
        check(hud and not paused and hud.mode == "play" and hud.step == 0, "Карточка парковки запускает обучение на отдельной арене")
        if hud and hud.mode == "play":
            hud.step = 5
            hud.update_lesson()
            yield(self, "idle_frame")
            check(hud.lesson_panel.is_visible_in_tree() and get_root().get_visible_rect().encloses(hud.lesson_panel.get_global_rect()),
                    "Панель с длинной репликой помещается в видимой области")
            yield(screenshot("lesson"), "completed")
    else:
        check(false, "Из тренировки можно вернуться к афише")
    print("MENU_POSTER_FAILURES=", failures)
    quit(failures)
