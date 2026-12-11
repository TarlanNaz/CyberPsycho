extends SceneTree

var failures = 0
var melee_attacks = 0
var player
var hud
var partner

func _init():
    call_deferred("run")

func check(condition, message):
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        print("FAIL: ", message)
    return condition

func frame():
    yield(self, "idle_frame")
    yield(self, "idle_frame")

func screenshot(name):
    yield(VisualServer, "frame_post_draw")
    var image = get_root().get_texture().get_data()
    image.flip_y()
    var path = "user://training-check-%d-%s.png" % [int(OS.window_size.x), name]
    check(image.save_png(path) == OK, "Снимок «%s»" % name)

func press(container, caption):
    for child in container.get_children():
        if child is Button and child.text == caption:
            child.emit_signal("pressed")
            return true
        if press(child, caption):
            return true
    return false

func current_hud(path):
    hud = current_scene.get_node(path)
    player = hud.player
    partner = hud.opponent

func window_position(position):
    var viewport = get_root()
    var stretch = viewport.get_final_transform()
    var scaled_size = stretch.basis_xform(viewport.get_visible_rect().size)
    var letterbox = (OS.window_size - scaled_size) * 0.5
    return stretch.xform(position) + letterbox

func touch(index, position, pressed):
    var event = InputEventScreenTouch.new()
    event.index = index
    event.pressed = pressed
    event.position = window_position(position)
    Input.parse_input_event(event)

func drag(index, position):
    var event = InputEventScreenDrag.new()
    event.index = index
    event.position = window_position(position)
    Input.parse_input_event(event)

func press_q():
    var event = InputEventKey.new()
    event.physical_scancode = KEY_Q
    event.pressed = true
    Input.parse_input_event(event)
    event = InputEventKey.new()
    event.physical_scancode = KEY_Q
    Input.parse_input_event(event)

func check_battle_layout(controls):
    var camera = player.camera
    var basis = camera.global_transform.basis
    var point = camera.global_transform.origin - basis.z * 10.0
    var center = window_position(camera.unproject_position(point))
    var right = window_position(camera.unproject_position(point + basis.x))
    var up = window_position(camera.unproject_position(point + basis.y))
    check(abs(center.distance_to(right) - center.distance_to(up)) < 0.1,
            "Одинаковый масштаб 3D по горизонтали и вертикали")

    var area = get_root().get_visible_rect()
    if OS.has_feature("Sailfish"):
        check(window_position(area.position).distance_to(Vector2.ZERO) < 1.0
                and window_position(area.end).distance_to(OS.window_size) < 1.0,
                "Игровой кадр на Sailfish заполняет окно без полей")
    var pause_rect = hud.pause_button.get_global_rect()
    var stick_extent = Vector2.ONE * controls.RADIUS
    var move_rect = Rect2(controls.stick_center() - stick_extent, stick_extent * 2.0)
    var look_rect = Rect2(controls.aim_center() - stick_extent, stick_extent * 2.0)
    check(area.encloses(pause_rect) and area.encloses(move_rect) and area.encloses(look_rect)
            and abs(pause_rect.get_center().x - area.get_center().x) < 1.0,
            "Пауза по центру, оба стика целиком в видимом кадре")

    var outside = Vector2(pause_rect.position.x - 3.0, pause_rect.get_center().y)
    touch(0, outside, true)
    touch(0, outside, false)
    yield(frame(), "completed")
    check(hud.mode == "play", "Касание рядом с кнопкой не открывает паузу")
    var inside = pause_rect.position + Vector2(3.0, pause_rect.size.y * 0.5)
    touch(0, inside, true)
    touch(0, inside, false)
    yield(frame(), "completed")
    check(paused and hud.mode == "pause", "Касание внутри видимой кнопки открывает паузу")
    if paused:
        press(hud.content, "Продолжить")
    yield(frame(), "completed")

func count_melee_attack(_kind):
    melee_attacks += 1

func check_held_attack(controls):
    player.connect("attack_started", self, "count_melee_attack")
    var aim = controls.aim_center()
    var edge = aim + Vector2.UP * controls.RADIUS
    touch(0, controls.stick_center() + Vector2.LEFT * controls.RADIUS, true)
    touch(1, aim, true)
    drag(1, aim.linear_interpolate(edge, 0.6))
    yield(create_timer(0.35), "timeout")
    check(melee_attacks == 0, "Отклонение внутри кольца только прицеливается")
    var start = player.global_transform.origin
    drag(1, edge)
    yield(frame(), "completed")
    check(melee_attacks == 1, "У края удар начинается сразу")
    yield(create_timer(1.05), "timeout")
    check(melee_attacks == 2 and player.global_transform.origin.distance_to(start) > 0.5,
            "Удержание повторяет удар после восстановления, а левый стик продолжает движение")
    drag(1, aim)
    yield(create_timer(1.05), "timeout")
    touch(1, aim, false)
    touch(0, controls.stick_center(), false)
    check(melee_attacks == 2, "Возврат к центру и отпускание после серии не добавляют удар")

    for kind in [player.FIREARM.Kind.PISTOL, player.FIREARM.Kind.SMG, player.FIREARM.Kind.SHOTGUN]:
        player.equip_firearm(kind)
        var profile = player.firearm.profile
        touch(1, aim, true)
        drag(1, edge)
        yield(create_timer(profile.cooldown * 0.8), "timeout")
        check(player.firearm.rounds == profile.capacity - profile.burst,
                "Оружие %d сохраняет первый цикл и паузу" % kind)
        yield(create_timer(profile.cooldown * 0.2 + 0.27), "timeout")
        check(player.firearm.rounds == profile.capacity - profile.burst * 2,
                "Оружие %d повторяет цикл при удержании" % kind)
        hud.pause_battle()
        check(not controls.holding_attack, "Пауза сбрасывает удержание оружия %d" % kind)
        press(hud.content, "Продолжить")
        touch(1, edge, false)
        yield(create_timer(profile.cooldown + 0.1), "timeout")
        check(player.firearm.rounds == profile.capacity - profile.burst * 2,
                "Оружие %d не стреляет после паузы и отпускания" % kind)

    player.equip_firearm(player.FIREARM.Kind.SMG)
    touch(1, aim, true)
    drag(1, edge)
    yield(create_timer(0.06), "timeout")
    check(player.firearm.rounds == 11 and player.shots_left == 2, "Пауза проверяется посреди очереди ПП")
    hud.pause_battle()
    press(hud.content, "Продолжить")
    touch(1, edge, false)
    yield(create_timer(0.5), "timeout")
    check(player.firearm.rounds == 11, "Зажатая очередь не продолжается после паузы")
    player.unequip_firearm()

func walk(action):
    Input.action_press(action)
    yield(create_timer(0.42), "timeout")
    Input.action_release(action)
    yield(frame(), "completed")

func run():
    change_scene(ProjectSettings.get_setting("application/run/main_scene"))
    yield(frame(), "completed")
    current_hud("PlayerStart/Player/HUD")
    check(paused and hud.mode == "menu", "Стартовое меню останавливает уровень")
    press(hud.content, "Начать")
    press(hud.content, "Тренировка")
    check(press(hud.content, "Обучение"), "Обучение доступно из меню тренировки")
    yield(frame(), "completed")
    current_hud("Player/HUD")
    check(not paused and partner == hud.training.opponent and partner.is_physics_processing() and partner.target == null
            and not is_instance_valid(hud.boss), "На отдельной арене партнёр ждёт до урока блока")
    press_q()
    yield(frame(), "completed")
    check(not hud.implant_button.visible and player.time_stop_owner() == null,
            "До урока кнопка импланта скрыта и Q не останавливает время")

    yield(self, "physics_frame")
    yield(self, "physics_frame")
    check(is_equal_approx(partner.get_node("Pilot").left_elbow_joint.rotation.x, 1.7), "Партнёр держит боевую стойку во время ожидания")
    partner.receive_hit(player, 1.0, false)
    yield(create_timer(0.10), "timeout")
    check(partner.hit_time > 0.0 and partner.get_node("Pilot").rotation.x > 0.0,
            "Партнёр показывает отдачу от учебного удара")
    yield(walk("walk_right"), "completed")
    check(hud.step == 0 and hud.movement_step == 0, "Неверное направление не засчитывается")
    var actions = ["walk_left", "walk_right", "walk_forward", "walk_back"]
    for index in range(actions.size()):
        yield(walk(actions[index]), "completed")
        if index < 3:
            check(hud.step == 0 and hud.movement_step == index + 1, "Отдельный шаг направления " + str(index + 1))
    check(hud.step == 1, "Четыре направления завершены до поворота")

    var controls = player.get_node("HUD/TouchControls")
    var aim = Vector2(700, 500)
    touch(1, aim, true)
    drag(1, aim + Vector2.UP * 60)
    yield(create_timer(0.3), "timeout")
    check(controls.look_finger == 1 and hud.step == 2, "Правый стик поворачивает бойца")
    touch(1, aim, false)
    yield(frame(), "completed")
    check(hud.step == 3 and player.attack_time >= 0.0, "Отпускание правого стика запускает удар")
    yield(create_timer(0.68), "timeout")

    var dash_position = controls.stick_center() + Vector2.RIGHT * controls.RADIUS
    touch(0, dash_position, true)
    touch(0, dash_position, false)
    yield(create_timer(0.08), "timeout")
    touch(0, dash_position, true)
    touch(0, dash_position, false)
    yield(frame(), "completed")
    if not check(hud.step == 4 and partner.target == player, "Двойное отклонение запускает рывок и включает партнёра"):
        quit(failures)
        return
    yield(create_timer(0.25), "timeout")

    player.global_transform.origin = Vector3(0, 0, 0)
    partner.global_transform.origin = Vector3(0, 0, -1.9)
    player.face_point(partner.global_transform.origin)
    partner.face_point(player.global_transform.origin)
    for _tick in range(120):
        if player.can_counter():
            break
        yield(self, "physics_frame")
    check(hud.step == 5 and player.can_counter(), "Удар партнёра принят в блок в живой симуляции")
    aim = controls.aim_center()
    touch(1, aim, true)
    touch(1, aim, false)
    yield(frame(), "completed")
    check(hud.step == 6 and player.attack_kind == 3, "После блока правый стик запускает контратаку")
    yield(create_timer(0.7), "timeout")
    check(hud.step == hud.TIME_STOP_STEP and hud.implant_button.visible and partner.target == null
            and "круга атаки" in hud.lesson_hint.text, "После контратаки урок указывает кнопку рядом с кругом атаки")
    yield(screenshot("implant-lesson"), "completed")
    yield(create_timer(0.35), "timeout")
    check(hud.step == hud.TIME_STOP_STEP and player.time_stop_owner() == null,
            "Урок ждёт активации игроком")
    var implant_position = hud.implant_button.get_global_rect().get_center()
    touch(0, controls.stick_center() + Vector2.UP * 30, true)
    touch(1, implant_position, true)
    touch(1, implant_position, false)
    yield(frame(), "completed")
    check(hud.step == hud.TIME_STOP_ACTIVE_STEP and player.time_stop_owner() == player
            and hud.time_stop_filter.visible, "Касание кнопки включает остановку времени")
    check(controls.move_finger == 0 and controls.look_finger == -1 and player.attack_time < 0.0,
            "Касание импланта оставляет левый стик активным и не вызывает удар")
    touch(0, controls.stick_center(), false)
    yield(create_timer(player.time_stop_duration + 0.1), "timeout")
    check(hud.step == hud.SPARRING_STEP and not paused and partner.health == 24.0,
            "После остановки времени начинается короткий бой с тем же партнёром")
    check(partner.target == player and player.recovery_left > 0.0 and hud.implant_button.recovering,
            "Партнёр возвращается в бой, пока имплант восстанавливается")
    for _tick in range(900):
        if hud.finished:
            break
        if partner.is_winding_up() or player.can_counter():
            player.start_attack()
        yield(self, "physics_frame")
    check(hud.mode == "finishing", "Победа в спарринге запускает анимацию падения")
    yield(create_timer(1.6), "timeout")
    check(hud.mode == "training_complete" and paused and not controls.visible
            and not hud.lesson_panel.visible, "Экран завершения останавливает тренировку")
    yield(screenshot("complete"), "completed")
    var next_level = hud.content.get_focus_owner()
    if not check(next_level is Button and next_level.text == "Перейти на парковку", "После обучения доступен переход на парковку"):
        quit(failures)
        return
    var next_position = next_level.get_global_rect().get_center()
    touch(0, next_position, true)
    touch(0, next_position, false)
    yield(frame(), "completed")
    current_hud("PlayerStart/Player/HUD")
    check(paused and hud.mode == "briefing" and not is_instance_valid(hud.training), "Переход открывает вступление первого уровня")
    press(hud.content, "Начать")
    check(hud.mode == "play" and hud.step == -1 and not paused and partner.is_physics_processing()
            and player.health == player.max_health and partner.health == partner.max_health
            and partner.full_hits == 0 and not partner.throws_enabled, "На парковке начинается свежий бой без уроков")

    player.receive_hit(partner, 10000, false)
    check(hud.finished and hud.mode == "finishing", "Результат ждёт анимацию поражения")
    yield(create_timer(2.2), "timeout")
    check(hud.mode == "result" and hud.overlay.visible, "Экран поражения после анимации")
    press(hud.content, "Повторить бой")
    yield(frame(), "completed")
    current_hud("PlayerStart/Player/HUD")
    press(hud.content, "Начать")
    check(hud.mode == "play" and hud.step == -1 and player.health == player.max_health
            and partner.health == partner.max_health, "Повтор первого уровня открывает свежий бой")
    partner.receive_hit(player, 10000)
    yield(create_timer(2.2), "timeout")
    check(hud.mode == "result" and hud.content.get_child(1).text == "Босс побеждён", "Победа над боссом сохраняет сюжетный итог")
    var received_note = false
    for child in hud.content.get_children():
        if child is Label and child.text == hud.HOUSE_NOTE:
            received_note = true
    check(received_note, "После победы Лера сообщает, как открыть дверь")
    press(hud.content, "Продолжить · Жилой дом")
    yield(frame(), "completed")
    current_hud("Player/HUD")
    check(hud.mode == "briefing" and hud.house != null, "Победа ведёт к заданию в жилом доме")
    press(hud.content, "Начать")
    hud.pause_battle()
    press(hud.content, "В главное меню")
    yield(frame(), "completed")
    current_hud("PlayerStart/Player/HUD")
    check(paused and hud.mode == "menu", "Из дома можно вернуться в главное меню")

    press(hud.content, "Начать")
    press(hud.content, "1  /  Парковка")
    press(hud.content, "Начать с обучения")
    yield(frame(), "completed")
    current_hud("Player/HUD")
    controls = player.get_node("HUD/TouchControls")
    check(hud.training.is_guided() and hud.step == 0, "С карточки парковки открывается та же тренировка")
    yield(check_battle_layout(controls), "completed")
    yield(screenshot("lesson"), "completed")
    for direction in hud.MOVE_DIRECTIONS:
        var target = controls.stick_center() + direction * 60
        touch(0, target, true)
        yield(create_timer(0.42), "timeout")
        touch(0, target, false)
        yield(frame(), "completed")
    check(hud.step == 1, "Левый стик проходит все четыре направления")
    touch(0, controls.stick_center() + Vector2.RIGHT * 52, true)
    touch(1, controls.aim_center(), true)
    yield(frame(), "completed")
    check(controls.move_finger == 0 and controls.look_finger == 1,
            "Стики принимают два пальца одновременно (%d, %d)" % [controls.move_finger, controls.look_finger])
    yield(screenshot("both-sticks"), "completed")
    hud.pause_button.emit_signal("pressed")
    check(paused and hud.mode == "pause" and controls.direction == Vector2.ZERO
            and controls.look_finger == -1 and player.attack_time < 0, "Пауза сбрасывает оба пальца без удара")
    press(hud.content, "Продолжить")
    touch(0, controls.stick_center(), false)
    touch(1, controls.aim_center(), false)
    check(not paused and player.touch_aim == Vector2.ZERO and player.attack_time < 0,
            "Отпускание после паузы не вызывает удар")
    yield(check_held_attack(controls), "completed")
    hud.pause_button.emit_signal("pressed")
    press(hud.content, "Начать заново")
    yield(frame(), "completed")
    current_hud("Player/HUD")
    check(hud.mode == "play" and hud.step == 0 and hud.movement_step == 0
            and partner.target == null, "Перезапуск сохраняет режим и возвращает первый урок")
    hud.pause_button.emit_signal("pressed")
    check(press(hud.content, "Пропустить обучение"), "В паузе доступен пропуск обучения")
    yield(frame(), "completed")
    current_hud("PlayerStart/Player/HUD")
    check(paused and hud.mode == "briefing", "Пропуск ведёт ко вступлению парковки")
    hud.return_to_menu()
    yield(frame(), "completed")
    current_hud("PlayerStart/Player/HUD")
    press(hud.content, "Начать")
    press(hud.content, "Тренировка")
    press(hud.content, "Человек с имплантом")
    yield(frame(), "completed")
    current_hud("Player/HUD")
    check(hud.step == -1 and hud.training.opponent_index == 2, "Свободный поединок запускается с выбранным соперником")
    press_q()
    yield(frame(), "completed")
    check(hud.implant_button.visible and player.time_stop_owner() == player, "В свободном поединке Q активирует имплант")
    hud.pause_button.emit_signal("pressed")
    press(hud.content, "Начать заново")
    yield(frame(), "completed")
    current_hud("Player/HUD")
    check(hud.step == -1 and hud.training.opponent_index == 2, "Повтор свободного поединка сохраняет соперника")
    print("UI_CHECK_FAILURES=", failures)
    quit(failures)
