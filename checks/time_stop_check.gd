extends SceneTree

func _init():
    call_deferred("run")

func run():
    var arena = load("res://scenes/enemy_training.tscn").instance()
    get_root().add_child(arena)
    current_scene = arena
    yield(self, "idle_frame")
    yield(self, "idle_frame")
    var player = arena.get_node("Player")
    var hud = player.get_node("HUD")
    yield(self, "physics_frame")
    yield(self, "physics_frame")
    var point_on_right = player.global_transform.origin + Vector3(5, 1.2, 0)
    player.aim_at_screen(player.camera.unproject_position(point_on_right))
    player.animate_combat()
    var aim_survives_stance = player.get_node("Pilot").global_transform.basis.z.normalized().dot(Vector3.LEFT) > 0.99
    var icon = hud.implant_button
    var controls = player.touch_controls
    var icon_rect = icon.get_global_rect()
    var icon_by_attack = get_root().get_visible_rect().encloses(icon_rect) \
            and is_equal_approx(icon_rect.get_center().y, controls.aim_center().y) \
            and icon_rect.end.x < controls.aim_center().x - controls.RADIUS
    var starts_ready = not icon.recovering and not icon.active
    icon.emit_signal("pressed")
    var opponent_origin = hud.opponent.global_transform.origin
    Input.action_press("walk_right")
    var origin = player.global_transform.origin
    for _i in range(25):
        yield(self, "physics_frame")
    Input.action_release("walk_right")
    var ok = aim_survives_stance and icon_by_attack and starts_ready and icon.active and player.time_stop_left > 0 and hud.opponent.global_transform.origin == opponent_origin and player.global_transform.origin.distance_to(origin) > 0.2
    ok = ok and hud.time_stop_filter.visible
    hud.pause_battle()
    var remaining = player.time_stop_left
    for _i in range(5):
        yield(self, "physics_frame")
    ok = ok and remaining == player.time_stop_left
    ok = ok and not hud.time_stop_filter.visible
    hud.continue_battle()
    for _i in range(180):
        yield(self, "physics_frame")
    player.activate_time_stop()
    ok = ok and player.time_stop_left == 0 and player.recovery_left > 0 and not player.is_in_group("active_time_stop")
    ok = ok and not hud.time_stop_filter.visible
    var recovery_progress = icon.recovery_progress
    for _i in range(12):
        yield(self, "physics_frame")
    ok = ok and icon.recovering and not icon.active and icon.recovery_progress > recovery_progress
    player.recovery_left = 0.025
    for _i in range(5):
        yield(self, "physics_frame")
    ok = ok and not icon.recovering and not icon.active
    print("TIME_STOP ", ok)
    quit(0 if ok else 1)
