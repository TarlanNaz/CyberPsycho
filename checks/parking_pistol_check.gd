extends SceneTree

const HUD_PATH = "PlayerStart/Player/HUD"
var failures = 0

func _init():
    call_deferred("run")

func check(condition, message):
    if condition:
        print("PASS: ", message)
    else:
        failures += 1
        printerr("FAIL: ", message)

func frames(count):
    for _i in range(count):
        yield(self, "physics_frame")

func input_position(point):
    var viewport = get_root()
    var stretch = viewport.get_final_transform()
    var scaled_size = stretch.basis_xform(viewport.get_visible_rect().size)
    return stretch.xform(point) + (OS.window_size - scaled_size) * 0.5

func click_at(player, target):
    for pressed in [true, false]:
        var event = InputEventMouseButton.new()
        event.button_index = BUTTON_LEFT
        event.pressed = pressed
        event.position = input_position(player.camera.unproject_position(target + Vector3.UP * 1.2))
        Input.parse_input_event(event)

func touch_shot():
    var start = Vector2(740, 410)
    var event = InputEventScreenTouch.new()
    event.index = 1
    event.pressed = true
    event.position = input_position(start)
    Input.parse_input_event(event)
    var drag = InputEventScreenDrag.new()
    drag.index = 1
    drag.position = input_position(start + Vector2.UP * 65)
    Input.parse_input_event(drag)
    event = InputEventScreenTouch.new()
    event.index = 1
    event.position = drag.position
    Input.parse_input_event(event)

func run():
    set_meta("parking_start", true)
    change_scene("res://scenes/arena.tscn")
    yield(self, "idle_frame")
    yield(self, "idle_frame")
    var hud = current_scene.get_node(HUD_PATH)
    check(hud.mode == "briefing" and paused, "Новый бой начинается со вступления")
    hud.start_battle()
    var player = hud.player
    var boss = hud.boss
    boss.set_physics_process(false)
    yield(frames(5), "completed")
    check(player.firearm.rounds == 7 and hud.firearm_status.is_visible_in_tree()
            and hud.firearm_status.text == "ПАТРОНЫ  7 / 7", "Пистолет в руке и семь патронов в интерфейсе")
    var key = InputEventKey.new()
    key.scancode = KEY_Q
    key.pressed = true
    Input.parse_input_event(key)
    hud.implant_button.emit_signal("pressed")
    yield(frames(2), "completed")
    check(not hud.implant_button.visible and player.time_stop_left == 0.0
            and not player.is_in_group("active_time_stop"), "На парковке остановка времени недоступна")

    var start = player.global_transform.origin
    var boss_start = boss.global_transform.origin
    click_at(player, boss_start)
    click_at(player, boss_start)
    yield(frames(4), "completed")
    check(player.firearm.rounds == 6 and boss.health == 270.0, "Один дальний выстрел мышью при двух нажатиях за кадр")
    yield(frames(20), "completed")
    touch_shot()
    yield(frames(20), "completed")
    check(player.firearm.rounds == 5 and boss.health == 240.0, "Правое касание стреляет в выбранном направлении")

    boss.face_point(start)
    for shot in range(3, 8):
        touch_shot()
        yield(frames(24), "completed")
        check(is_equal_approx(boss.health, boss.max_health * (1.0 - shot * 0.1)),
                "После %d попаданий здоровье босса %.0f" % [shot, boss.health])
    check(boss.throws_enabled, "Три попадания пуль включают активную фазу босса")
    var discarded = player.get_parent().get_node_or_null("DiscardedPistol")
    check(not player.firearm and discarded and discarded.linear_velocity.length() > 0.1
            and hud.firearm_status.text == "КУЛАКИ", "После последнего выстрела пистолет летит в сторону")
    boss.global_transform.origin = start + Vector3.FORWARD * 1.8
    boss.face_point(boss.global_transform.origin + Vector3.FORWARD)
    player.set_touch_aim(Vector2.UP)
    check(player.start_attack(), "Следующая атака начинает удар рукой")
    yield(frames(25), "completed")
    check(boss.health == 80.0, "Кулаки наносят обычный урон")

    hud.restart_level()
    yield(self, "idle_frame")
    yield(self, "idle_frame")
    hud = current_scene.get_node(HUD_PATH)
    hud.start_battle()
    player = hud.player
    boss = hud.boss
    boss.set_physics_process(false)
    check(player.firearm.rounds == 7 and boss.health == boss.max_health
            and not player.get_parent().has_node("DiscardedPistol"), "Повтор восстанавливает оружие, патроны и здоровье")
    var car_position = current_scene.get_node("Row1/Car0").global_transform.origin
    player.global_transform.origin = car_position + Vector3.BACK * 4.0
    boss.global_transform.origin = car_position + Vector3.FORWARD * 4.0
    yield(frames(5), "completed")
    click_at(player, boss.global_transform.origin)
    yield(frames(24), "completed")
    check(player.firearm.rounds == 6 and boss.health == boss.max_health, "Машина останавливает выстрел и тратится патрон")
    for _i in range(6):
        click_at(player, player.global_transform.origin + Vector3.LEFT * 5.0)
        yield(frames(24), "completed")
    check(not player.firearm and boss.health == boss.max_health
            and hud.firearm_status.text == "КУЛАКИ", "Последний промах тоже приводит к броску пистолета")
    print("PARKING_PISTOL_FAILURES=", failures)
    quit(failures)
