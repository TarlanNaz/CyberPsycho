extends SceneTree

const TRAINING = preload("res://scenes/enemy_training.tscn")
const HOUSE = preload("res://scenes/tenement.tscn")
const PROFILES = preload("res://scenes/implant_profiles.gd")

var failures = 0
var scene
var player
var enemy
var hud
var enemy_attacks = 0

func _init():
    call_deferred("run")

func check(condition, message):
    if condition:
        print("PASS ", message)
    else:
        printerr("FAIL ", message)
        failures += 1

func frames(count):
    for _i in range(count):
        yield(self, "physics_frame")

func setup_duel(opponent_index):
    if is_instance_valid(scene):
        scene.free()
    paused = false
    set_meta("training_opponent", opponent_index)
    set_meta(PROFILES.SELECTION, 1)
    scene = TRAINING.instance()
    get_root().add_child(scene)
    current_scene = scene
    player = scene.get_node("Player")
    enemy = scene.opponent
    hud = player.get_node("HUD")
    player.translation = Vector3(0, 0.02, 1.8)
    enemy.translation = Vector3(0, 0.02, 0)
    player.face_point(enemy.translation)
    yield(self, "idle_frame")

func press_implant():
    for pressed in [true, false]:
        var event = InputEventKey.new()
        event.physical_scancode = KEY_Q
        event.pressed = pressed
        Input.parse_input_event(event)

func count_enemy_attack(_kind):
    enemy_attacks += 1

func run():
    yield(setup_duel(0), "completed")
    yield(frames(65), "completed")
    check(enemy.time_stop_duration == 0.0 and player.time_stop_owner() == null, "Обычный соперник не останавливает время")

    yield(setup_duel(2), "completed")
    yield(frames(5), "completed")
    check(enemy.implant_windup_left > 0.0 and hud.implant_status.visible, "Враг предупреждает о подготовке")
    check(player.start_attack(), "Игрок может атаковать во время подготовки")
    yield(frames(46), "completed")
    check(enemy.implant_windup_left == 0.0 and enemy.recovery_left > 0.0 and player.time_stop_owner() == null,
            "Попадание сбивает подготовку и откладывает повтор")

    yield(setup_duel(2), "completed")
    enemy_attacks = 0
    enemy.connect("attack_started", self, "count_enemy_attack")
    yield(frames(47), "completed")
    check(player.time_stop_owner() == enemy and hud.time_stop_filter.visible, "Враг сам включает четырёхсекундную остановку")
    var player_origin = player.translation
    Input.action_press("walk_right")
    yield(frames(5), "completed")
    Input.action_release("walk_right")
    check(player.translation == player_origin and not player.start_attack(), "Без ответа игрок не ходит и не атакует")
    # Экранная кнопка подключена к тому же действию, что и Q.
    hud.implant_button.emit_signal("pressed")
    yield(frames(15), "completed")
    var idle_travel = player.translation - player_origin
    check(player.time_stop_waiting and is_equal_approx(player.time_stop_left, 2.0) and Vector2(idle_travel.x, idle_travel.z).length() < 0.01,
            "После активации впустую личные две секунды не расходуются")
    Input.action_press("walk_right")
    yield(frames(12), "completed")
    Input.action_release("walk_right")
    check(player.translation.distance_to(player_origin) > 0.4 and player.time_stop_left < 1.96 and not player.time_stop_waiting,
            "Движение запускает личный отсчёт")
    hud.pause_battle()
    var remaining = Vector2(player.time_stop_left, enemy.time_stop_left)
    yield(frames(8), "completed")
    check(remaining == Vector2(player.time_stop_left, enemy.time_stop_left) and not hud.time_stop_filter.visible,
            "Пауза сохраняет оба таймера")
    hud.continue_battle()
    yield(frames(119), "completed")
    check(player.time_stop_left == 0.0 and player.time_stop_owner() == enemy and not player.can_act_in_stopped_time(),
            "По истечении двух секунд игрок снова замирает")
    yield(frames(90), "completed")
    check(player.time_stop_owner() == null and enemy.recovery_left > 13.0 and enemy_attacks == 1 and enemy.attack_decision_in > 0.3,
            "После одного удара во время остановки враг даёт окно и восстанавливает имплант")

    yield(setup_duel(2), "completed")
    press_implant()
    yield(frames(28), "completed")
    check(player.time_stop_owner() == player and not enemy.can_act_in_stopped_time(),
            "Если игрок начинает первым, у него есть фора")
    yield(frames(20), "completed")
    check(enemy.time_stop_source == player and enemy.can_act_in_stopped_time() and player.can_act_in_stopped_time(),
            "После форы ИИ отвечает и могут действовать оба бойца")
    yield(frames(78), "completed")
    check(player.time_stop_owner() == null and enemy.time_stop_left == 0.0 and enemy.recovery_left > 13.0,
            "Четырёхсекундный ответ врага заканчивается вместе с двухсекундной остановкой игрока")

    yield(setup_duel(2), "completed")
    yield(frames(47), "completed")
    press_implant()
    yield(frames(2), "completed")
    var started = player.start_attack()
    check(started and not player.time_stop_waiting, "Первый удар тоже запускает личный отсчёт")
    enemy.disable_combat()
    yield(frames(3), "completed")
    check(player.time_stop_owner() == null and player.time_stop_left == 0.0 and player.can_act_in_stopped_time(),
            "Выбывание инициатора завершает остановку и ответ")

    scene.free()
    scene = HOUSE.instance()
    get_root().add_child(scene)
    current_scene = scene
    player = scene.player
    hud = player.get_node("HUD")
    yield(self, "idle_frame")
    hud.start_battle()
    for fighter in get_nodes_in_group("fighters"):
        if fighter != player and fighter.time_stop_duration > 0.0:
            enemy = fighter
            break
    player.translation = enemy.global_transform.origin + Vector3(0, 0, -1.6)
    yield(frames(55), "completed")
    check(enemy.implant_windup_left == 0.0 and player.time_stop_owner() == null, "В доме враг пассивен до получения рамы")
    player.equip_exosuit()
    yield(frames(47), "completed")
    check(player.time_stop_owner() == enemy and enemy.time_stop_left > 1.8, "Боец с имплантом в доме останавливает время после получения рамы")
    print("ENEMY_IMPLANT_FAILURES=", failures)
    quit(0 if failures == 0 else 1)
