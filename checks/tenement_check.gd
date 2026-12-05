extends SceneTree

var player
var house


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

func run():
    change_scene("res://scenes/tenement.tscn")
    for _i in range(6):
        yield(self, "physics_frame")
    house = current_scene
    if not paused or house.hud.mode != "briefing":
        quit(1)
        return
    house.hud.content.get_children().back().emit_signal("pressed")
    player = house.get_node("Player")
    if player.has_node("BasicExosuit") or house.exosuit_pickup.is_visible_in_tree() or house.equip_exosuit():
        printerr("Экзокостюм доступен до подъёма на третий этаж")
        quit(1)
        return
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
                yield(walk("x", x), "completed")
                if abs(door.hinge.rotation.y - door.angle) > 0.01 or not door.open or not door.interior.is_visible_in_tree() or door.cover.visible or house.floor_index != level:
                    quit(1)
                    return
                if level == 2 and side > 0:
                    yield(walk("z", -1.05), "completed")
                    if not house.hud.equip_button.visible:
                        printerr("У экзокостюма не появилась кнопка")
                        quit(1)
                        return
                    var equip = InputEventKey.new()
                    equip.physical_scancode = KEY_E
                    equip.pressed = true
                    Input.parse_input_event(equip)
                    for _frame in range(3):
                        yield(self, "physics_frame")
                    var release = InputEventKey.new()
                    release.physical_scancode = KEY_E
                    Input.parse_input_event(release)
                    if not player.has_node("BasicExosuit") or player.strength != 3.0 or house.equip_exosuit() \
                            or house.hud.equip_button.visible or house.hud.mission_tasks() != ["Экзокостюм надет."]:
                        printerr("Экзокостюм не наделся через E или подобрался повторно")
                        quit(1)
                        return
                    yield(walk("z", 0), "completed")
            yield(walk("x", 0), "completed")
        if level < 2:
            yield(walk("x", -1.5), "completed")
            yield(walk("z", -7.2), "completed")
            yield(walk("x", 1.5), "completed")
            yield(walk("z", 0), "completed")
    for _level in range(2):
        yield(walk("x", 1.5), "completed")
        yield(walk("z", -7.2), "completed")
        yield(walk("x", -1.5), "completed")
        yield(walk("z", 0), "completed")
    if house.floor_index != 0 or house.hud.mode != "play" or get_nodes_in_group("fighters").size() != 1 \
            or not player.has_node("BasicExosuit"):
        quit(1)
        return
    print("TENEMENT_WALK_OK")
    quit()
