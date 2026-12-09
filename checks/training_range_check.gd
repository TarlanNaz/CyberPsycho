extends SceneTree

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

func walk_to(action, axis, destination):
    Input.action_press(action)
    for _i in range(240):
        yield(self, "physics_frame")
        if abs(player.translation[axis] - destination) < 0.11:
            break
    Input.action_release(action)
    yield(frames(), "completed")

func strike(distance, by_touch = false):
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
    yield(frames(30), "completed")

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
    check(not paused and hud.mode == "play" and room.samples.size() == 10, "Полигон готов, десять образцов доступны")
    var layout = room.dummy.translation == Vector3.ZERO
    for i in range(3):
        layout = layout and sample(slot.SUIT, i).point.z < -4.0 \
                and sample(slot.WEAPON, i).point.x < -6.0 and sample(slot.CHIP, i).point.x > 6.0
    var pistol_index = room.EQUIPMENT.PISTOL_INDEX
    layout = layout and sample(slot.WEAPON, pistol_index).point.x < -6.0 \
            and visible_meshes(room.get_node("Hall/Weapons/PistolSample")) > 0
    check(layout, "Оружие слева, костюмы сзади, чипы справа, манекен в центре")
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
        yield(equip(slot.WEAPON, i, i == 1), "completed")
        var suit = player.get_node("BasicExosuit")
        var weapon = room.EQUIPMENT.WEAPONS[i]
        check(suit.right_elbow_joint.has_node("RangeWeapon") and suit.left_elbow_joint.has_node("RangeWeapon")
                and player.attack_damage == 13.0 + weapon.damage and player.attack_reach == weapon.reach
                and is_equal_approx(player.attack_speed, weapon.tempo), "Установлен модуль " + weapon.name)
    yield(equip(slot.SUIT, 1), "completed")
    check(player.strength == 3.0 and player.attack_damage == 22.0
            and player.get_node("BasicExosuit").left_elbow_joint.has_node("RangeWeapon"), "Смена рамы сохраняет модуль без накопления характеристик")
    yield(equip(slot.WEAPON, 2), "completed")
    check(player.attack_damage == 10.0 and not player.get_node("BasicExosuit").left_elbow_joint.has_node("RangeWeapon"),
            "Снятие оружия возвращает исходный удар")
    yield(create_timer(0.55), "timeout")
    yield(strike(2.66), "completed")
    check(room.dummy.hit_count == 0, "Вне дальности урон не засчитан")
    yield(create_timer(0.6), "timeout")
    yield(equip(slot.WEAPON, 1), "completed")
    yield(strike(2.66), "completed")
    check(room.dummy.hit_count == 1 and room.dummy.total_damage == 17.0 and hud.range_popup.visible,
            "Длинный ударник попадает с той же дистанции, число урона появляется над целью")
    yield(create_timer(0.7), "timeout")
    yield(equip(slot.SUIT, 2), "completed")
    yield(equip(slot.WEAPON, 2), "completed")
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

    yield(equip(slot.WEAPON, pistol_index, true), "completed")
    var suit = player.get_node("BasicExosuit")
    check(player.pistol and player.pistol.rounds == 7 and hud.pistol_status.is_visible_in_tree()
            and "7 / 7" in hud.pistol_status.text and not suit.right_elbow_joint.has_node("RangeWeapon"),
            "На месте наручного модуля выбран пистолет, под сборкой показаны патроны")
    var damage_before = room.dummy.total_damage
    yield(strike(5.0, true), "completed")
    check(player.pistol and player.pistol.rounds == 6 and room.dummy.total_damage == damage_before + 30.0
            and "30" in hud.range_damage.text, "Выстрел касанием наносит 30 урона вне дистанции кулаков")
    for _i in range(6):
        yield(strike(5.0, true), "completed")
    var dropped = player.discarded_pistol
    check(not player.pistol and is_instance_valid(dropped) and room.selection[slot.WEAPON] == -1
            and not hud.pistol_status.visible and room.dummy.total_damage == damage_before + 210.0,
            "Седьмая пуля попадает, герой бросает пистолет, выбор оружия сбрасывается")
    yield(equip(slot.WEAPON, pistol_index), "completed")
    check(player.pistol and player.pistol.rounds == 7 and not is_instance_valid(dropped),
            "У образца можно взять новый пистолет с семью патронами")
    yield(equip(slot.WEAPON, pistol_index), "completed")
    check(not player.pistol and room.selection[slot.WEAPON] == -1 and not hud.pistol_status.visible,
            "Пистолет можно вернуть на стол до окончания патронов")

    key(KEY_ESCAPE)
    yield(frames(), "completed")
    check(paused and not hud.interaction_button.visible and not hud.range_panel.visible, "Пауза закрывает действия и счётчик")
    hud.restart_level()
    yield(frames(), "completed")
    room = current_scene
    check(not paused and room.selection == [1, -1, 1] and room.dummy.hit_count == 0, "Повтор сбрасывает сборку и попадания")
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
