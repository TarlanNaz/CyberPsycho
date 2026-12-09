extends "res://scenes/enemy.gd"

var breach_guard = false
var fall_velocity = Vector3.ZERO
var fall_elapsed = 0.0
var landed = false

func _ready():
    connect("defeated", self, "begin_fall")

func can_prepare_implant():
    return is_instance_valid(target) and target.has_node("BasicExosuit") and .can_prepare_implant()

func receive_hit(attacker, amount, _allow_block = true):
    if not breach_guard:
        return .receive_hit(attacker, amount, false)
    return false

func receive_door_hit(attacker, direction):
    fall_velocity = direction * 8.5 + Vector3.UP * 4.1
    .receive_hit(attacker, health, false)

func enemy_tick(delta):
    if not combat_enabled:
        update_fall(delta)
        return
    combat_tick(delta)
    dash_cooldown = max(0.0, dash_cooldown - delta)
    attack_decision_in = max(0.0, attack_decision_in - delta)
    if not breach_guard and target.has_node("BasicExosuit"):
        var separation = target.global_transform.origin - global_transform.origin
        if abs(separation.y) < 0.6 and separation.length() <= 5.4 and obstacle_toward_target() == target:
            if attack_time < 0.0 and stun_time <= 0.0 and hit_time <= 0.0 and dash_time <= 0.0:
                face_point(target.global_transform.origin)
                if separation.length() > 4.0:
                    request_dash(target.global_transform.origin)
                elif separation.length() <= attack_reach and attack_decision_in <= 0.0 and start_attack():
                    attack_decision_in = 1.8
    if stun_time > 0.0 or hit_time > 0.0:
        dash_time = 0.0
    var distance = 0.0
    if dash_time > 0.0:
        dash_time = max(0.0, dash_time - delta)
        var start = translation
        if move_and_collide(dash_direction * dash_speed * delta) != null:
            dash_time = 0.0
        distance = translation.distance_to(start)
    animate_walk(distance, delta)
    animate_combat()

func begin_fall(attacker):
    face_point(attacker.global_transform.origin)
    # Тело продолжает сталкиваться с полом и стенами во время полёта.
    collision_layer = 0
    landed = fall_velocity == Vector3.ZERO
    set_physics_process(true)

func update_fall(delta):
    fall_elapsed += delta
    if not landed:
        fall_velocity.y -= 18.0 * delta
        var contact = move_and_collide(fall_velocity * delta)
        if contact != null:
            landed = contact.normal.y > 0.5
            fall_velocity = fall_velocity.slide(contact.normal)
    var progress = clamp(fall_elapsed / 0.62, 0.0, 1.0)
    $Pilot.fall_pose(progress)
    if has_node("BasicExosuit"):
        $BasicExosuit.fall_pose(progress)
    if landed and progress >= 1.0:
        set_physics_process(false)
