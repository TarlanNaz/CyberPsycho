extends SceneTree

const BULLET_TRACER = preload("res://scenes/bullet_tracer.gd")

var failures = 0
var room
var player
var hud

func _init():
    call_deferred("run")

func check(condition, caption):
    print("PASS: " if condition else "FAIL: ", caption)
    if not condition:
        failures += 1

func frames(count = 4):
    for _i in range(count):
        yield(self, "physics_frame")
    yield(self, "idle_frame")
    yield(self, "idle_frame")

func window_point(point):
    var viewport = get_root()
    var stretch = viewport.get_final_transform()
    var letterbox = (OS.window_size - stretch.basis_xform(viewport.get_visible_rect().size)) * 0.5
    return stretch.xform(point) + letterbox

func touch(point, pressed):
    var event = InputEventScreenTouch.new()
    event.position = window_point(point)
    event.pressed = pressed
    Input.parse_input_event(event)

func tap(point):
    touch(point, true)
    touch(point, false)

func key(scancode):
    for pressed in [true, false]:
        var event = InputEventKey.new()
        event.scancode = scancode
        event.physical_scancode = scancode
        event.pressed = pressed
        Input.parse_input_event(event)

func find_button(container, caption):
    for child in container.get_children():
        if child is Button and child.text == caption:
            return child
        var found = find_button(child, caption)
        if found:
            return found
    return null

func sample(slot, index):
    for entry in room.samples:
        if entry.slot == slot and entry.index == index:
            return entry
    return {}

func equip(slot, index, by_touch = false):
    player.translation = sample(slot, index).point
    yield(frames(), "completed")
    check(hud.interaction_button.visible and not hud.interaction_button.disabled, "Действие у образца " + sample(slot, index).name)
    if by_touch:
        tap(hud.interaction_button.get_global_rect().get_center())
    else:
        key(KEY_E)
    yield(frames(), "completed")

func visible_meshes(node):
    var count = int(node is MeshInstance and node.is_visible_in_tree())
    for child in node.get_children():
        count += visible_meshes(child)
    return count

func bullet_tracers():
    var tracers = []
    for child in player.get_parent().get_children():
        if child is BULLET_TRACER:
            tracers.append(child)
    return tracers

func walk_to(action, axis, destination):
    Input.action_press(action)
    for _i in range(240):
        yield(self, "physics_frame")
        if abs(player.translation[axis] - destination) < 0.11:
            break
    Input.action_release(action)
    yield(frames(), "completed")

func strike(distance, by_touch = false, settle_frames = 30):
    player.translation = Vector3(0, 0, distance)
    yield(frames(), "completed")
    player.next_attack = 0
    if by_touch:
        var origin = player.touch_controls.aim_center()
        touch(origin, true)
        var drag = InputEventScreenDrag.new()
        drag.position = window_point(origin + Vector2.UP * 52.0)
        Input.parse_input_event(drag)
        touch(origin, false)
    else:
        var event = InputEventMouseButton.new()
        event.button_index = BUTTON_LEFT
        event.pressed = true
        event.position = window_point(player.camera.unproject_position(Vector3.UP * 1.2))
        Input.parse_input_event(event)
        var release = event.duplicate()
        release.pressed = false
        Input.parse_input_event(release)
    yield(frames(settle_frames), "completed")

func screenshot(caption):
    yield(VisualServer, "frame_post_draw")
    var picture = get_root().get_texture().get_data()
    picture.flip_y()
    var path = "user://training-range-%d-%s.png" % [int(OS.window_size.x), caption]
    check(picture.save_png(path) == OK, "Снимок " + ProjectSettings.globalize_path(path))

func run():
    change_scene(ProjectSettings.get_setting("application/run/main_scene"))
    yield(frames(), "completed")
    hud = current_scene.get_node("PlayerStart/Player/HUD")
    var boss_armor = hud.boss.get_node("BasicExosuit")
    var boss_parts = visible_meshes(boss_armor)
    check(boss_armor.frame == boss_armor.Frame.HEAVY, "На парковке у босса тяжёлая рама")
    for caption in ["Начать", "Тренировка", "Тренировочный полигон"]:
        var button = find_button(hud.content, caption)
        check(button != null, "Пункт меню " + caption)
        if not button:
            quit(1)
            return
        tap(button.get_global_rect().get_center())
        yield(frames(), "completed")
    room = current_scene
    if room.filename != "res://scenes/training_range.tscn":
        quit(1)
        return
    player = room.player
    hud = player.get_node("HUD")
    var slot = room.Slot
    check(not paused and hud.mode == "play" and room.samples.size() == 12, "Полигон готов, двенадцать образцов доступны")
    var layout = room.dummy.translation == Vector3.ZERO
    for i in range(3):
        layout = layout and sample(slot.SUIT, i).point.z < -4.0 \
                and sample(slot.GLOVES, i).point.x < -6.0 and sample(slot.CHIP, i).point.x > 6.0
    var kinds = player.FIREARM.Kind
    var firearm_indices = {}
    for i in range(room.EQUIPMENT.FIREARMS.size()):
        var firearm = room.EQUIPMENT.FIREARMS[i]
        firearm_indices[firearm.firearm] = i
        var model = room.get_node_or_null("Hall/Weapons/FirearmSample%d" % firearm.firearm)
        layout = layout and sample(slot.FIREARM, i).point.x < -6.0 and model != null and visible_meshes(model) > 0
    check(layout, "Перчатки и оружие слева, костюмы сзади, чипы справа, манекен в центре")
    if firearm_indices.size() != 3:
        check(false, "На столе должны лежать пистолет, ПП и дробовик")
        quit(failures)
        return
    yield(screenshot("hall"), "completed")

    var basic_parts = visible_meshes(player.get_node("BasicExosuit"))
    var light_stand = sample(slot.SUIT, 0).point
    yield(walk_to("walk_left", "x", light_stand.x), "completed")
    yield(walk_to("walk_forward", "z", light_stand.z), "completed")
    check(player.translation.distance_to(light_stand) < 0.2 and hud.interaction_button.visible,
            "До стойки из стартовой зоны можно дойти обычным управлением")
    yield(equip(slot.SUIT, 0), "completed")
    var light_parts = visible_meshes(player.get_node("BasicExosuit"))
    check(light_parts < basic_parts and player.exosuit_walk_speed > 4.0 and player.strength == 2.0,
            "Лёгкая рама имеет меньше деталей, больше скорость и меньше силу")
    yield(equip(slot.SUIT, 2, true), "completed")
    var heavy_parts = visible_meshes(player.get_node("BasicExosuit"))
    check(heavy_parts > basic_parts and player.exosuit_walk_speed < 3.5
            and player.strength == 5.0 and player.attack_time < 0.0, "Тяжёлая рама добавляет детали и силу, касание не запускает удар")
    check(heavy_parts == boss_parts, "У тяжёлой рамы на полигоне и у босса одинаковый набор деталей")

    for i in range(3):
        yield(equip(slot.GLOVES, i, i == 1), "completed")
        var suit = player.get_node("BasicExosuit")
        var gloves = room.EQUIPMENT.GLOVES[i]
        check(suit.right_elbow_joint.has_node("RangeWeapon") and suit.left_elbow_joint.has_node("RangeWeapon")
                and player.attack_damage == 13.0 + gloves.damage and player.attack_reach == gloves.reach
                and is_equal_approx(player.attack_speed, gloves.tempo), "Установлен модуль " + gloves.name)
    yield(equip(slot.SUIT, 1), "completed")
    check(player.strength == 3.0 and player.attack_damage == 22.0
            and player.get_node("BasicExosuit").left_elbow_joint.has_node("RangeWeapon"), "Смена рамы сохраняет модуль без накопления характеристик")
    yield(equip(slot.GLOVES, 2), "completed")
    check(player.attack_damage == 10.0 and not player.get_node("BasicExosuit").left_elbow_joint.has_node("RangeWeapon"),
            "Снятие перчаток возвращает исходный удар")
    yield(create_timer(0.55), "timeout")
    yield(strike(2.66), "completed")
    check(room.dummy.hit_count == 0, "Вне дальности урон не засчитан")
    yield(create_timer(0.6), "timeout")
    yield(equip(slot.GLOVES, 1), "completed")
    yield(strike(2.66), "completed")
    check(room.dummy.hit_count == 1 and room.dummy.total_damage == 17.0 and hud.range_popup.visible,
            "Длинный ударник попадает с той же дистанции, число урона появляется над целью")
    yield(create_timer(0.7), "timeout")
    yield(equip(slot.SUIT, 2), "completed")
    yield(equip(slot.GLOVES, 2), "completed")
    yield(strike(1.7, true), "completed")
    check(room.dummy.hit_count == 2 and room.dummy.total_damage == 42.0 and "25" in hud.range_damage.text,
            "Удар касанием добавляет 25 урона и обновляет общий счёт")
    yield(screenshot("hit"), "completed")
    yield(create_timer(1.1), "timeout")

    for index in [0, 2, 1]:
        yield(equip(slot.CHIP, index, index == 2), "completed")
        key(KEY_Q)
        yield(frames(), "completed")
        var profile = room.EQUIPMENT.CHIPS[index].profile
        check(player.time_stop_left > profile.duration - 0.2 and player.neural_recovery == profile.recovery
                and hud.time_stop_filter.visible, "Активирован имплант " + profile.name)
        player.translation = sample(slot.CHIP, (index + 1) % 3).point
        yield(frames(), "completed")
        key(KEY_E)
        yield(frames(), "completed")
        check(hud.interaction_button.disabled and room.selection[slot.CHIP] == index, "Во время действия профиль сохраняется")
        player.tick_implant(profile.duration)
        check(is_equal_approx(player.recovery_left, profile.recovery), "Осталось штатное восстановление")
        player.tick_implant(profile.recovery)

    var pistol_index = firearm_indices[kinds.PISTOL]
    yield(equip(slot.FIREARM, pistol_index, true), "completed")
    var suit = player.get_node("BasicExosuit")
    check(player.firearm and player.firearm.rounds == 7 and hud.firearm_status.is_visible_in_tree()
            and "7 / 7" in hud.firearm_status.text and "Таран" in hud.range_suit_and_gloves.text
            and hud.range_firearm.text == "Пистолет", "Сборка показывает перчатки, пистолет и патроны")
    var left_glove = suit.left_elbow_joint.get_node_or_null("RangeWeapon")
    var right_glove = suit.right_elbow_joint.get_node_or_null("RangeWeapon")
    check(room.selection[slot.GLOVES] == 2 and left_glove and right_glove
            and visible_meshes(left_glove) == 0 and visible_meshes(right_glove) == 0
            and player.attack_damage == 25.0 and player.attack_reach == 2.55
            and is_equal_approx(player.attack_speed, 0.69), "Пистолет скрывает модели обеих перчаток, бонусы сохраняются")
    check(hud.firearm_status.get_global_rect().position.y >= hud.range_loadout_panel.get_global_rect().end.y,
            "Счётчик патронов расположен под панелью сборки")
    yield(screenshot("gloves-hidden"), "completed")
    var damage_before = room.dummy.total_damage
    yield(strike(5.0, true, 3), "completed")
    check(player.firearm and player.firearm.rounds == 6 and room.dummy.total_damage == damage_before + 30.0
            and "30" in hud.range_damage.text, "Выстрел касанием наносит 30 урона вне дистанции кулаков")
    var tracers = bullet_tracers()
    check(tracers.size() == 1 and tracers[0].is_visible_in_tree()
            and tracers[0].global_transform.origin.distance_to(tracers[0].start) > 0.1,
            "Пистолет выпускает один видимый движущийся трассер")
    yield(frames(27), "completed")
    check(bullet_tracers().empty(), "После полёта трассер удаляется")
    for _i in range(6):
        yield(strike(5.0, true), "completed")
    var dropped = player.discarded_firearm
    check(not player.firearm and is_instance_valid(dropped) and room.selection[slot.FIREARM] == -1
            and not hud.firearm_status.visible and room.dummy.total_damage == damage_before + 210.0,
            "Седьмая пуля попадает, герой бросает пистолет, выбор оружия сбрасывается")
    check(room.selection[slot.GLOVES] == 2 and "Таран" in hud.range_suit_and_gloves.text
            and hud.range_firearm.text == "Без оружия" and suit.left_elbow_joint.get_node_or_null("RangeWeapon") == left_glove
            and suit.right_elbow_joint.get_node_or_null("RangeWeapon") == right_glove
            and visible_meshes(left_glove) > 0 and visible_meshes(right_glove) > 0,
            "После выбрасывания пистолета выбранная пара снова видна на обеих руках")
    yield(screenshot("gloves-visible"), "completed")
    yield(strike(2.4, true, 55), "completed")
    check(room.dummy.total_damage == damage_before + 235.0 and "25" in hud.range_damage.text,
            "Первый рукопашный удар после выбрасывания наносит 25 урона с перчатками")
    yield(equip(slot.FIREARM, pistol_index), "completed")
    check(player.firearm and player.firearm.rounds == 7 and not is_instance_valid(dropped),
            "У образца можно взять новый пистолет с семью патронами")
    yield(equip(slot.GLOVES, 0), "completed")
    left_glove = suit.left_elbow_joint.get_node("RangeWeapon")
    right_glove = suit.right_elbow_joint.get_node("RangeWeapon")
    check(player.firearm and player.firearm.rounds == 7 and room.selection[slot.GLOVES] == 0
            and player.attack_damage == 17.0 and visible_meshes(left_glove) == 0 and visible_meshes(right_glove) == 0,
            "Смена перчаток сохраняет пистолет с патронами и скрывает новую пару")
    yield(equip(slot.FIREARM, pistol_index), "completed")
    check(not player.firearm and room.selection[slot.FIREARM] == -1 and not hud.firearm_status.visible
            and room.selection[slot.GLOVES] == 0 and player.attack_damage == 17.0
            and visible_meshes(left_glove) > 0 and visible_meshes(right_glove) > 0,
            "После возврата пистолета на стол новая пара снова видна")

    yield(equip(slot.FIREARM, firearm_indices[kinds.SMG]), "completed")
    check(player.firearm.kind == kinds.SMG and "12 / 12" in hud.firearm_status.text,
            "ПП выбран клавишей E, под сборкой показаны 12 патронов")
    damage_before = room.dummy.total_damage
    var hits_before = room.dummy.hit_count
    yield(strike(5.0, true, 2), "completed")
    check(player.firearm.rounds == 11 and room.dummy.total_damage == damage_before + 12.0,
            "Первый выстрел ПП тратит один патрон")
    check(bullet_tracers().size() == 1, "Первый выстрел ПП создаёт свой трассер")
    yield(strike(5.0, true), "completed")
    check(player.firearm.rounds == 9 and room.dummy.total_damage == damage_before + 36.0
            and room.dummy.hit_count == hits_before + 3 and "9 / 12" in hud.firearm_status.text,
            "ПП завершает одну очередь из трёх, повторный ввод во время очереди отклонён")
    yield(equip(slot.SUIT, 0), "completed")
    suit = player.get_node("BasicExosuit")
    left_glove = suit.left_elbow_joint.get_node("RangeWeapon")
    right_glove = suit.right_elbow_joint.get_node("RangeWeapon")
    check(player.firearm.kind == kinds.SMG and player.firearm.rounds == 9
            and visible_meshes(left_glove) == 0 and visible_meshes(right_glove) == 0,
            "Смена рамы сохраняет ПП, патроны и состояние перчаток")
    yield(strike(5.0, true, 2), "completed")
    yield(equip(slot.FIREARM, firearm_indices[kinds.SHOTGUN], true), "completed")
    check(player.firearm.kind == kinds.SHOTGUN and player.firearm.rounds == 4 and "4 / 4" in hud.firearm_status.text
            and room.selection[slot.GLOVES] == 0 and player.attack_damage == 13.0
            and visible_meshes(left_glove) == 0 and visible_meshes(right_glove) == 0,
            "Дробовик заменяет ПП, перчатки сохраняются")
    yield(create_timer(0.65), "timeout")
    check(player.firearm.rounds == 4 and player.shots_left == 0, "Очередь ПП не расходует патроны дробовика")

    # Защита от эмуляции мыши использует реальные миллисекунды, даже при --fixed-fps.
    while OS.get_ticks_msec() < player.ignore_mouse_until:
        yield(self, "idle_frame")
    damage_before = room.dummy.total_damage
    hits_before = room.dummy.hit_count
    yield(strike(2.0, false, 8), "completed")
    check(player.firearm.rounds == 3 and room.dummy.total_damage == damage_before + 70.0
            and room.dummy.hit_count == hits_before + 1 and "70" in hud.range_damage.text,
            "Вблизи пять дробин считаются одним попаданием на 70 урона за один патрон")
    yield(strike(2.0, false, 45), "completed")
    check(player.firearm.rounds == 3, "Повторный ввод до восстановления дробовика не тратит патрон")
    yield(strike(6.0, false, 5), "completed")
    check(player.firearm.rounds == 2 and room.dummy.total_damage == damage_before + 112.0,
            "С шести метров попадают три дробины и дают 42 урона")
    tracers = bullet_tracers()
    check(tracers.size() == 5 and tracers.front().heading.x - tracers.back().heading.x > 0.2,
            "Дробовик выпускает пять видимых трассеров веером")
    yield(screenshot("shotgun-tracers"), "completed")
    yield(frames(44), "completed")
    yield(strike(7.72, false, 3), "completed")
    check(player.firearm.rounds == 1 and room.dummy.total_damage == damage_before + 112.0,
            "Выстрел за пределами дальности тратит патрон без урона")
    tracers = bullet_tracers()
    var missed = tracers.size() == 5
    var ray_origin = player.global_transform.origin + Vector3.UP * 1.2
    for tracer in tracers:
        var end = tracer.start + tracer.heading * tracer.distance
        missed = missed and abs(end.distance_to(ray_origin) - player.firearm.profile.reach) < 0.01
    check(missed, "При промахе трассеры долетают до предела дальности")
    yield(frames(46), "completed")
    var cover = room.geo.solid(room, Vector3(0, 1, 1), Vector3(2, 2, 0.2), Color(1, 1, 1))
    yield(strike(4.0, false, 3), "completed")
    tracers = bullet_tracers()
    var covered = tracers.size() == 5
    for tracer in tracers:
        var end = tracer.start + tracer.heading * tracer.distance
        covered = covered and abs(end.z - 1.1) < 0.01
    check(covered, "Все трассеры дроби заканчиваются на ближней грани укрытия")
    yield(frames(27), "completed")
    check(not player.firearm and room.selection[slot.FIREARM] == -1 and not hud.firearm_status.visible
            and visible_meshes(left_glove) > 0 and visible_meshes(right_glove) > 0
            and room.dummy.total_damage == damage_before + 112.0,
            "Укрытие останавливает все дробины, после последнего патрона выбор сбрасывается")
    cover.queue_free()
    yield(equip(slot.FIREARM, firearm_indices[kinds.SHOTGUN]), "completed")
    check(player.firearm and player.firearm.rounds == 4, "У стола повторно доступен полный дробовик")

    key(KEY_ESCAPE)
    yield(frames(), "completed")
    check(paused and not hud.interaction_button.visible and not hud.range_panel.visible, "Пауза закрывает действия и счётчик")
    hud.restart_level()
    yield(frames(), "completed")
    room = current_scene
    check(not paused and room.selection == [1, -1, -1, 1] and room.dummy.hit_count == 0 and not room.player.firearm,
            "Повтор сбрасывает сборку, оружие и попадания")
    room.player.get_node("HUD").return_to_menu()
    yield(frames(), "completed")
    hud = current_scene.get_node("PlayerStart/Player/HUD")
    check(paused and hud.mode == "menu", "Пауза возвращает в главное меню")
    for caption in ["Начать", "Тренировка", "Боец в экзокостюме"]:
        var button = find_button(hud.content, caption)
        if not button:
            check(false, "Недоступен пункт меню " + caption)
            quit(failures)
            return
        tap(button.get_global_rect().get_center())
        yield(frames(), "completed")
    var opponent = current_scene.get_node("Player/HUD").opponent
    var sparring_armor = opponent.get_node("BasicExosuit")
    check(sparring_armor.frame == sparring_armor.Frame.STANDARD and visible_meshes(sparring_armor) == basic_parts,
            "В спарринге используется та же базовая рама, что и на полигоне")
    print("TRAINING_RANGE_FAILURES=", failures)
    quit(failures)
