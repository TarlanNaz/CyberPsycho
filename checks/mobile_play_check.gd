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

func drag(index, point):
    var event = InputEventScreenDrag.new()
    event.index = index
    event.position = get_root().get_final_transform().xform(point)
    Input.parse_input_event(event)

func tap(index, point):
    touch(index, point, true)
    touch(index, point, false)

func run():
    set_screen_stretch(STRETCH_MODE_2D, STRETCH_ASPECT_EXPAND, Vector2(960, 600), 1.0)
    change_scene("res://scenes/service_yard.tscn")
    yield(frames(8), "completed")
    var yard = current_scene
    var hud = yard.hud
    var player = yard.player
    var boss = hud.boss
    boss.combat_random.seed = 55
    var controls = player.touch_controls
    var start = hud.content.get_children().back()
    tap(0, start.get_global_rect().get_center())
    yield(frames(3), "completed")
    var left = Vector2(300, 410)
    var right = controls.aim_center()
    var extent = Vector2.ONE * controls.RADIUS
    var ring = Rect2(right - extent, extent * 2)
    var icon = hud.implant_button.get_global_rect()
    var action = hud.interaction_button.get_global_rect()
    var screen = get_root().get_visible_rect()
    check(screen.encloses(icon) and screen.encloses(action) and not ring.intersects(icon)
            and not ring.intersects(action) and not icon.intersects(action), "Кнопки разделены и доступны")
    touch(0, left, true)
    yield(frames(3), "completed")
    check(controls.move_finger == 0 and controls.direction == Vector2.ZERO, "Вне кольца палец задаёт новый центр")
    drag(0, left + Vector2.LEFT * 80)
    touch(1, right, true)
    drag(1, right + Vector2.LEFT * 60)
    yield(frames(6), "completed")
    check(player.translation.x < -0.1 and controls.look_finger == 1, "Движение с ручным прицелом")
    touch(1, right, false)
    yield(frames(3), "completed")
    check(player.facing_forward().x < -0.95 and player.attack_time >= 0, "Ручной удар в указанную сторону")
    touch(0, hud.pause_button.get_global_rect().get_center(), false)
    yield(frames(2), "completed")
    check(controls.move_finger == -1 and not paused, "Отпускание поверх кнопки без залипания и паузы")
    yield(frames(40), "completed")
    yield(VisualServer, "frame_post_draw")
    var img = get_root().get_texture().get_data()
    img.flip_y()
    img.save_png("user://mobile-yard-%d.png" % int(OS.window_size.x))
    for i in range(140):
        if yard.get_node("Car").flying:
            break
        yield(self, "physics_frame")
    touch(0, left, true)
    drag(0, left + Vector2.LEFT * 85)
    yield(frames(3), "completed")
    drag(0, left)
    yield(frames(2), "completed")
    drag(0, left + Vector2.LEFT * 85)
    yield(frames(72), "completed")
    touch(0, left, false)
    yield(frames(6), "completed")
    check(player.health == player.max_health, "Уход в сторону от первого броска")
    var used_implant = false
    var attacked = false
    var walking = false
    for tick in range(2400):
        if yard.cleared or not player.combat_enabled:
            break
        var offset = boss.translation - player.translation
        if offset.length() > 1.8:
            if not walking:
                touch(0, left, true)
                walking = true
            drag(0, left + Vector2(offset.x, offset.z).normalized() * 85)
        elif walking:
            touch(0, left, false)
            walking = false
        if offset.length() < 2.3:
            if player.recovery_left <= 0.0 and player.time_stop_left <= 0.0:
                tap(1, icon.get_center())
                yield(self, "physics_frame")
                used_implant = used_implant or player.time_stop_left > 0
            if tick % 8 == 0:
                tap(1, right)
            if boss.health < boss.max_health:
                attacked = true
        yield(self, "physics_frame")
    check(used_implant and attacked, "Касание импланта и попадание без ручного прицела")
    check(yard.cleared and player.health > 0, "Бой пройден касаниями при работающем ИИ")
    touch(0, left, true)
    drag(0, left + Vector2.UP * 85)
    yield(frames(2), "completed")
    tap(1, hud.pause_button.get_global_rect().get_center())
    yield(frames(3), "completed")
    check(paused and hud.mode == "pause" and controls.move_finger == -1, "Пауза вторым пальцем сбрасывает движение")
    touch(0, left, false)
    print("MOBILE_FAILURES=", failures, " HP=", player.health, " GUARD=", boss.health)
    quit(1 if failures else 0)
