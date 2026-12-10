extends "res://scenes/enemy.gd"

var breach_guard = false
var combat_area = Rect2()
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

func can_engage():
    if breach_guard or not is_visible_in_tree() or not is_instance_valid(target) or not target.combat_enabled:
        return false
    var point = get_parent().to_local(target.global_transform.origin)
    return abs(point.y - translation.y) < 0.6 and combat_area.has_point(Vector2(point.x, point.z))

func attack_targets():
    return [target] if can_engage() else []

func enemy_tick(delta):
    if not combat_enabled:
        update_fall(delta)
        return
    var engaged = can_engage()
    if not engaged:
        attack_time = -1.0
        dash_time = 0.0
    combat_tick(delta)
    dash_cooldown = max(0.0, dash_cooldown - delta)
    attack_decision_in = max(0.0, attack_decision_in - delta)
    var distance = 0.0
    if engaged:
        distance = approach_and_attack(delta)
    animate_walk(distance, delta)
    animate_combat()

func approach_and_attack(delta):
    if stun_time > 0.0 or hit_time > 0.0:
        dash_time = 0.0
        return 0.0
    var goal = target.global_transform.origin
    var separation = goal - global_transform.origin
    separation.y = 0.0
    var remaining = separation.length()
    face_point(goal)
    if dash_time <= 0.0:
        if remaining > 4.0:
            request_dash(goal)
        elif remaining <= attack_reach and attack_decision_in <= 0.0 and obstacle_toward_target() == target and start_attack():
            attack_decision_in = 1.4
    var travel = min(walk_speed * delta, max(0.0, remaining - stopping_distance))
    var motion = separation.normalized() * travel * combat_movement_scale()
    if dash_time > 0.0:
        motion = dash_direction * dash_speed * min(delta, dash_time)
        dash_time = max(0.0, dash_time - delta)
    var start = translation
    var next = start + motion
    next.x = clamp(next.x, combat_area.position.x, combat_area.end.x)
    next.z = clamp(next.z, combat_area.position.y, combat_area.end.y)
    move_and_slide((next - start) / delta, Vector3.UP)
    return translation.distance_to(start)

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
