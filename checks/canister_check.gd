extends SceneTree

var failures = 0

func _init():
    call_deferred("run")

func check(condition, message):
    if condition:
        print("PASS ", message)
    else:
        printerr("FAIL ", message)
        failures += 1

func frames(count):
    for i in range(count):
        yield(self, "physics_frame")

func touch(index, point, pressed):
    var event = InputEventScreenTouch.new()
    event.index = index
    event.pressed = pressed
    event.position = get_root().get_final_transform().xform(point)
    Input.parse_input_event(event)

func drag(point):
    var event = InputEventScreenDrag.new()
    event.index = 1
    event.position = get_root().get_final_transform().xform(point)
    Input.parse_input_event(event)

func run():
    set_screen_stretch(STRETCH_MODE_2D, STRETCH_ASPECT_EXPAND, Vector2(960, 600), 1.0)
    change_scene("res://scenes/tenement.tscn")
    yield(frames(8), "completed")
    var house = current_scene
    var player = house.player
    var hud = house.hud
    var controls = player.touch_controls
    var canister = house.props[0]
    for fighter in get_nodes_in_group("fighters"):
        if fighter != player:
            fighter.set_physics_process(false)
    hud.start_battle()
    player.translation = canister.translation + Vector3(0, -0.3, 0.9)
    yield(frames(8), "completed")
    var button = hud.interaction_button.get_global_rect().get_center()
    touch(0, button, true)
    touch(0, button, false)
    yield(frames(6), "completed")
    check(canister.holder == player and not hud.interaction_button.visible, "Кнопка только для подбора")
    check(hud.mission_objective_label.visible and hud.mission_objective_label.text == "Освободи Леру.",
            "Канистра в руках не заменяет цель инструкцией")
    var right = controls.aim_center()
    var pilot = player.get_node("Pilot")
    player.next_attack = 1
    touch(1, right, true)
    touch(1, right, false)
    yield(frames(15), "completed")
    check(player.attack_time > 0 and player.attack_kind == 0 and canister.holder == player,
            "Вместо удара правой касание даёт удар левой")
    var grip = pilot.hand_anchor(pilot.right_elbow_joint)
    check((grip - canister.global_transform.origin).distance_to(Vector3.UP * 0.36) < 0.01,
            "Во время удара ручка остаётся в правой кисти")
    yield(frames(50), "completed")
    player.counter_time = 0.3
    player.start_attack()
    check(player.attack_kind == 0, "Контратака не задействует занятую руку")
    yield(frames(65), "completed")
    touch(1, right, true)
    drag(right + Vector2.UP * controls.RADIUS)
    yield(frames(10), "completed")
    hud.pause_battle()
    hud.continue_battle()
    touch(1, right, false)
    yield(frames(4), "completed")
    check(canister.holder == player and controls.throw_direction == Vector2.ZERO, "Пауза отменяет наведение")
    touch(0, controls.stick_center() + Vector2.UP * 25, true)
    touch(1, right, true)
    drag(right + Vector2.RIGHT * controls.RADIUS)
    yield(frames(30), "completed")
    drag(right + Vector2.UP * 45)
    yield(frames(4), "completed")
    check(not controls.holding_attack and player.attack_time < 0 and canister.holder == player,
            "Можно менять направление на ходу без автоатаки")
    yield(VisualServer, "frame_post_draw")
    var image = get_root().get_texture().get_data()
    image.flip_y()
    image.save_png("user://canister-aim.png")
    touch(1, right + Vector2.UP * 45, false)
    yield(frames(3), "completed")
    check(canister.in_flight and canister.velocity.z < -10 and abs(canister.velocity.x) < 0.01
            and controls.move_finger == 0 and house.held_prop == null, "Бросок по последнему направлению без потери движения")
    touch(0, controls.stick_center(), false)
    player.next_attack = 1
    touch(1, right, true)
    drag(right + Vector2.UP * controls.RADIUS)
    yield(frames(5), "completed")
    check(controls.holding_attack and player.attack_time > 0 and player.attack_kind == 1, "После броска возвращаются правая рука и серия")
    print("CANISTER_FAILURES=", failures)
    quit(1 if failures else 0)
