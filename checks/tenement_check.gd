extends SceneTree

var player
var house
var failures = 0

func check(condition, message):
    if condition:
        print("PASS ", message)
    else:
        printerr("FAIL ", message)
        failures += 1

func wait_frames(count):
    for _i in range(count):
        yield(self, "physics_frame")

func find_button(container, caption):
    for child in container.get_children():
        if child is Button and child.text == caption:
            return child
        var found = find_button(child, caption)
        if found != null:
            return found
    return null

func tap_button(button):
    var center = button.get_global_rect().get_center()
    for pressed in [true, false]:
        var event = InputEventScreenTouch.new()
        event.index = 3
        event.pressed = pressed
        event.position = get_root().get_final_transform().xform(center)
        Input.parse_input_event(event)

func interaction_position():
    var center = house.hud.interaction_button.get_global_rect().get_center()
    return get_root().get_final_transform().xform(center)

func press_interaction(touch = false):
    if touch:
        tap_button(house.hud.interaction_button)
        return
    for pressed in [true, false]:
        var event = InputEventKey.new()
        event.pressed = pressed
        event.physical_scancode = KEY_E
        Input.parse_input_event(event)

func click_interaction():
    for pressed in [true, false]:
        var event = InputEventMouseButton.new()
        event.button_index = BUTTON_LEFT
        event.pressed = pressed
        event.position = interaction_position()
        event.global_position = event.position
        Input.parse_input_event(event)
        yield(wait_frames(4), "completed")

func screenshot(name):
    yield(VisualServer, "frame_post_draw")
    var image = get_root().get_texture().get_data()
    image.flip_y()
    image.save_png("user://house-check-" + name + ".png")

func _init():
    call_deferred("run")

func walk(axis, target):
    for _i in range(30):
        yield(self, "physics_frame")
    if abs(target - player.translation[axis]) < 0.12:
        return
    var positive = "walk_right" if axis == "x" else "walk_back"
    var negative = "walk_left" if axis == "x" else "walk_forward"
    var direction = sign(target - player.translation[axis])
    var action = positive if direction > 0 else negative
    Input.action_press(action)
    for _i in range(300):
        yield(self, "physics_frame")
        var head = player.camera.unproject_position(player.translation + Vector3.UP * 2.28)
        if head.y <= house.hud.pause_button.get_global_rect().end.y + 8:
            printerr("Недостаточный зазор над персонажем: ", head)
            quit(1)
            return
        if direction * (target - player.translation[axis]) <= 0.08:
            break
    Input.action_release(action)
    if abs(player.translation[axis] - target) > 0.22:
        printerr("Не пройден участок ", axis, " ", target, " позиция ", player.translation)

        quit(1)
    for _i in range(4):
        yield(self, "physics_frame")

func check_stair_wall(side):
    yield(walk("z", -5.15), "completed")
    var action = "walk_left" if side < 0 else "walk_right"
    Input.action_press(action)
    var reached_apartment = false
    for _i in range(60):
        yield(self, "physics_frame")
        reached_apartment = reached_apartment or side * player.translation.x >= 3.0
    Input.action_release(action)
    var apartment = house.doors[2 if side < 0 else 3]
    check(not reached_apartment and apartment.locked and not apartment.open and apartment.cover.visible,
            "Боковой проход с лестницы в квартиру № %d закрыт" % (3 if side < 0 else 4))
    if reached_apartment:
        quit(1)
        return
    yield(walk("x", side * 1.5), "completed")

func run():
    change_scene(ProjectSettings.get_setting("application/run/main_scene"))
    yield(wait_frames(6), "completed")
    var menu_hud = current_scene.get_node("PlayerStart/Player/HUD")
    for caption in ["Начать", "2  /  Жилой дом", "Начать уровень"]:
        var button = find_button(menu_hud.content, caption)
        if button == null:
            printerr("Не найдена кнопка входа в дом: ", caption)
            quit(1)
            return
        tap_button(button)
        yield(wait_frames(6), "completed")
    house = current_scene
    if house.filename != "res://scenes/tenement.tscn" or not paused or house.hud.mode != "briefing":
        printerr("Главное меню не открыло вступление второго уровня")
        quit(1)
        return
    check(true, "Из главного меню открывается жилой дом")
    var begin = find_button(house.hud.content, "Начать")
    if begin == null:
        quit(1)
        return
    tap_button(begin)
    yield(wait_frames(6), "completed")
    player = house.get_node("Player")
    if player.has_node("BasicExosuit") or house.exosuit_pickup.is_visible_in_tree():
        printerr("Экзокостюм доступен до подъёма на третий этаж")
        quit(1)
        return
    var enemies = get_nodes_in_group("fighters")
    enemies.erase(player)
    if enemies.size() != 9:
        printerr("Ожидалось девять врагов, найдено ", enemies.size())
        quit(1)
        return
    var ordinary = enemies[0]
    var ambusher = enemies[1]
    var runner = enemies[2]
    var guard = enemies[5]
    var backup = enemies[6]
    var armored = enemies[8]
    check(runner.dash_speed > 0.0 and guard.breach_guard
            and armored.has_node("BasicExosuit"), "Девять врагов, включая бойцов с имплантом и костюмом")
    # Остальные враги остаются на стартовых местах для проверки маршрута и подбора.
    for enemy in [runner, enemies[3], enemies[4], enemies[7]]:
        enemy.set_physics_process(false)
    var outfits = {}
    var proportions = {}
    for enemy in [ordinary, runner, guard, armored]:
        var rig = enemy.get_node("Pilot").rig
        var body = rig.get_node("BodyMesh").mesh
        var arrays = body.surface_get_arrays(0)
        var vertices = arrays[Mesh.ARRAY_VERTEX]
        var colors = arrays[Mesh.ARRAY_COLOR]
        for i in range(vertices.size()):
            if vertices[i].y < 1.4:
                outfits[colors[i]] = true
                break
        proportions[rig.scale] = true
    check(outfits.size() == 4 and proportions.size() == 4, "У четырёх врагов разная одежда и пропорции")
    var player_body = player.get_node("Pilot").rig.get_node("BodyMesh").mesh
    var original = preload("res://scenes/human.tscn").instance()
    check(player_body == original.get_node("Pilot/BodyMesh").mesh, "Покраска врагов сохраняет исходную модель игрока")
    original.free()
    check(house.props.size() == 5, "На трёх этажах есть пять метательных предметов")
    var light = house.props[0]
    var mark = ordinary.global_transform.origin + Vector3.UP
    check(ordinary.is_visible_in_tree() and not player.camera.is_position_behind(mark)
            and get_root().get_visible_rect().has_point(player.camera.unproject_position(mark)),
            "Первый противник виден сразу после входа в подъезд")
    yield(screenshot("entry"), "completed")
    var lookout_start = ordinary.translation
    var closed_room_start = ambusher.translation
    var health_before = player.health
    yield(wait_frames(110), "completed")
    check(not player.has_node("BasicExosuit") and player.health < health_before
            and ordinary.translation.distance_to(lookout_start) > 0.4,
            "Враг в подъезде сам сближается и наносит урон пилоту без костюма")
    check(not ambusher.can_engage() and ambusher.translation == closed_room_start and ambusher.attack_time < 0,
            "Враг за закрытой дверью ждёт в квартире")
    yield(walk("x", -1.85), "completed")
    press_interaction()
    yield(wait_frames(5), "completed")
    check(house.held_prop == light and light.holder == player and light.collision_layer == 0, "Канистра поднимается клавишей E пешком")
    ordinary.stun_time = 2.0
    var target = ordinary.translation - player.translation
    var origin = player.touch_controls.aim_center()
    var aim = Vector2(target.x, target.z).normalized()
    var release_point = origin + aim * player.touch_controls.RADIUS
    var down = InputEventScreenTouch.new()
    down.index = 1
    down.pressed = true
    down.position = get_root().get_final_transform().xform(origin)
    Input.parse_input_event(down)
    var drag = InputEventScreenDrag.new()
    drag.index = 1
    drag.position = get_root().get_final_transform().xform(release_point)
    Input.parse_input_event(drag)
    yield(wait_frames(24), "completed")
    check(not house.hud.interaction_button.visible and not light.in_flight and player.attack_time < 0.0,
            "У края стика канистра остаётся в руке без автоатаки")
    var up = InputEventScreenTouch.new()
    up.index = 1
    up.position = drag.position
    Input.parse_input_event(up)
    yield(wait_frames(10), "completed")
    check(light.in_flight and house.held_prop == null and player.attack_time < 0.0, "Отпускание стика бросает канистру без удара рукой")
    yield(wait_frames(70), "completed")
    check(ordinary.health < ordinary.max_health and not light.in_flight, "Канистра попадает, наносит урон и падает")
    ordinary.receive_hit(player, ordinary.health, false)
    player.touch_aim = Vector2.ZERO
    yield(walk("x", 1.4), "completed")
    yield(walk("z", 0), "completed")
    yield(walk("x", 0), "completed")
    for level in range(3):
        yield(walk("z", 0), "completed")
        for i in range(house.floors.size()):
            if house.floors[i].visible != (i == level):
                printerr("Ошибка отображения этажа ", level + 1)
                quit(1)
                return
        for x in [-7, 7]:
            var side = sign(x)
            var door = house.doors[level*2 + (1 if side > 0 else 0)]
            if door.open or door.interior.visible or not door.cover.visible:
                quit(1)
                return
            if level == 1:
                var action = "walk_left" if side < 0 else "walk_right"
                Input.action_press(action)
                for _i in range(120):
                    yield(self, "physics_frame")
                Input.action_release(action)
                if abs(player.translation.x) > 2.6 or abs(player.translation.x) < 2.3 or door.open or door.interior.visible:
                    quit(1)
                    return
            else:
                if level == 0 and side < 0:
                    yield(walk("x", -2.30), "completed")
                    yield(wait_frames(45), "completed")
                    check(door.open and not door.cover.visible and not ambusher.can_engage()
                            and ambusher.translation == closed_room_start and ambusher.attack_time < 0,
                            "Открытая дверь не активирует врага, пока пилот в подъезде")
                    health_before = player.health
                    yield(walk("x", -5), "completed")
                    yield(wait_frames(125), "completed")
                    check(ambusher.can_engage() and ambusher.translation.distance_to(closed_room_start) > 0.4
                            and player.health < health_before,
                            "Враг сближается и наносит урон после пересечения порога квартиры")
                else:
                    yield(walk("x", x), "completed")
                if abs(door.hinge.rotation.y - door.angle) > 0.01 or not door.open or not door.interior.is_visible_in_tree() or door.cover.visible or house.floor_index != level:
                    quit(1)
                    return
                if level == 2 and side > 0:
                    yield(walk("z", -1.05), "completed")
                    if not house.hud.interaction_button.visible:
                        printerr("У экзокостюма не появилась кнопка")
                        quit(1)
                        return
                    for pickup in [house.exosuit_pickup, house.weapon_pickup, house.implant_pickup]:
                        var point = pickup.global_transform.origin
                        var space = house.get_world().direct_space_state
                        var pedestal_hit = space.intersect_ray(point + Vector3(-0.9, -0.06, 0),
                                point + Vector3(0.9, -0.06, 0))
                        var item_hit = space.intersect_ray(point + Vector3.UP * 2.5,
                                point - Vector3.UP * 0.2)
                        check(pedestal_hit.empty() and item_hit.get("collider") == pickup,
                                "Столкновение есть только у предмета над подставкой")
                    yield(screenshot("workshop"), "completed")
                    var rack_suit = house.exosuit_pickup.get_node("BasicExosuit")
                    var rack_model = rack_suit.filename
                    var rack_frame = rack_suit.frame
                    var rack_color = rack_suit.rig.get_node("FrameMesh").material_override.albedo_color
                    press_interaction()
                    yield(wait_frames(5), "completed")
                    check(player.has_node("BasicExosuit") and player.strength == 3.0 and not house.hud.interaction_button.visible,
                            "Костюм надевается ровно один раз штатной кнопкой")
                    var armor = player.get_node("BasicExosuit")
                    check(armor.filename == rack_model and armor.frame == rack_frame and armor.frame == armor.Frame.STANDARD
                            and armor.rig.get_node("FrameMesh").material_override.albedo_color == rack_color,
                            "Базовая рама и её окраска совпадают на стойке и на игроке")
                    check(house.hud.mission_tasks() == ["Выбей дверь квартиры № 4 на втором этаже."], "Цель обновляется после получения костюма")
                    yield(walk("x", 5.15), "completed")
                    yield(walk("z", -3.0), "completed")
                    press_interaction()
                    yield(wait_frames(5), "completed")
                    check(house.weapon_pickup == null and player.attack_damage == 16.0 and player.attack_reach > 2.5
                            and player.attack_speed < 1.0, "Ударник устанавливается на руку, увеличивает дальность и урон, замедляет удар")
                    check(armor.right_elbow_joint.has_node("RangeWeapon"), "На руке установлена модель ударника с полигона")
                    yield(walk("z", 0), "completed")
                    yield(walk("x", 8.85), "completed")
                    yield(walk("z", -3.0), "completed")
                    press_interaction(true)
                    yield(wait_frames(5), "completed")
                    check(house.implant_pickup == null and player.time_stop_duration == 2.0 and player.neural_recovery == 8.0,
                            "Касание устанавливает профиль импланта с коротким восстановлением")
                    player.activate_time_stop()
                    check(player.is_in_group("active_time_stop"), "Новый профиль активируется штатной способностью")
                    yield(walk("z", 0), "completed")
            yield(walk("x", 0), "completed")
            if level == 0 and side < 0:
                var room_exit_health = player.health
                var room_exit_position = ambusher.translation
                yield(wait_frames(75), "completed")
                check(not ambusher.can_engage() and ambusher.attack_time < 0 and player.health == room_exit_health
                        and ambusher.translation == room_exit_position, "После выхода враг остаётся в квартире и прекращает атаки")
        if level == 1:
            yield(walk("z", 4.25), "completed")
            yield(walk("x", 1.85), "completed")
            check(house.interaction().empty(), "Тяжёлый контейнер недоступен без экзокостюма")
            yield(walk("x", 0), "completed")
            yield(walk("z", 0), "completed")
        if level < 2:
            yield(walk("x", -1.5), "completed")
            if level == 1:
                yield(check_stair_wall(-1), "completed")
            yield(walk("z", -7.2), "completed")
            yield(walk("x", 1.5), "completed")
            if level == 1:
                yield(check_stair_wall(1), "completed")
            yield(walk("z", 0), "completed")
    health_before = player.health
    yield(walk("x", -5), "completed")
    yield(wait_frames(140), "completed")
    check(player.health < health_before and armored.health == armored.max_health,
            "После получения костюма вооружённый враг наносит урон в обычном цикле боя")
    yield(walk("z", 0), "completed")
    yield(walk("x", 0), "completed")
    for level in range(2):
        yield(walk("x", 1.5), "completed")
        yield(walk("z", -7.2), "completed")
        yield(walk("x", -1.5), "completed")
        yield(walk("z", 0), "completed")
        if level == 0:
            yield(walk("z", 4.25), "completed")
            yield(walk("x", 1.85), "completed")
            yield(click_interaction(), "completed")
            check(house.held_prop == house.props[2], "В костюме тяжёлый контейнер поднимается кнопкой мышью")
            player.set_touch_aim(Vector2.DOWN)
            yield(wait_frames(24), "completed")
            press_interaction()
            yield(wait_frames(65), "completed")
            check(house.held_prop == null and house.props[2].translation.z > 5.0 and not house.props[2].in_flight,
                    "Тяжёлый предмет бросается и остаётся на полу")
            player.touch_aim = Vector2.ZERO
            yield(walk("z", 0), "completed")
            yield(walk("x", 1.85), "completed")
            check(house.hud.interaction_button.text.begins_with("Выбить дверь"), "У двери на втором этаже появился пролом после получения костюма")
            check(guard.health > 0 and not house.breach_door.open, "Охранник жив за закрытой дверью")
            var guard_x = guard.translation.x
            var backup_start = backup.translation
            press_interaction(true)
            yield(wait_frames(8), "completed")
            check(house.breach_door.open and house.breach_door.interior.is_visible_in_tree()
                    and house.floors[1].has_node("BreachedDoor"), "Касание открывает квартиру и запускает физический полёт двери")
            yield(wait_frames(14), "completed")
            yield(screenshot("breach"), "completed")
            yield(wait_frames(66), "completed")
            check(guard.health == 0.0 and not guard.combat_enabled and guard.translation.x - guard_x > 2.0
                    and guard.landed and house.breach_complete, "Летящая дверь убивает охранника, отбрасывает его и обновляет цель")
            check(house.doors[2].locked and not house.doors[2].open, "Левая дверь второго этажа остаётся закрытой")
            check(backup.translation == backup_start and backup.attack_time < 0 and not backup.can_engage(),
                    "Пролом сам по себе не активирует второго врага")
            health_before = player.health
            yield(walk("x", 6.2), "completed")
            yield(wait_frames(110), "completed")
            check(backup.can_engage() and backup.health == backup.max_health and player.health < health_before,
                    "Второй враг за выбитой дверью атакует после входа")
            yield(walk("x", 0), "completed")
    check(house.floor_index == 0 and house.hud.mode == "play" and player.has_node("BasicExosuit"), "Можно пройти в квартиру и вернуться на первый этаж")
    player.receive_hit(armored, 500.0, false)
    player.receive_hit(armored, 500.0, false)
    check(player.health == 1.0 and player.combat_enabled and house.hud.mode == "play", "Смертельный урон на втором уровне оставляет одно здоровье")
    house.hud.pause_battle()
    house.hud.restart_level()
    yield(wait_frames(10), "completed")
    house = current_scene
    player = house.get_node("Player")
    check(house.hud.mode == "briefing" and not house.breach_door.open and not house.breach_complete and house.exosuit_pickup != null
            and player.health == player.max_health and not player.has_node("BasicExosuit")
            and get_nodes_in_group("fighters").size() == 10, "Повтор восстанавливает дверь, врагов, игрока и предметы")
    print("TENEMENT_FAILURES=", failures)
    quit(1 if failures else 0)
