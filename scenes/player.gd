extends "res://scenes/fighter.gd"

signal dashed
signal firearm_ammo_changed
signal firearm_discarded

const WALK_SPEED = 4.0
const EXOSUIT_WALK_SPEED = 3.5
const GRAVITY = 18.0
const BASIC_EXOSUIT = preload("res://scenes/basic_exosuit.tscn")
const IMPLANT_PROFILES = preload("res://scenes/implant_profiles.gd")
const FIREARM = preload("res://scenes/firearm.gd")

export(bool) var has_implant = true
export(bool) var starts_with_pistol = false

onready var view_pivot = $ViewPivot
onready var camera = $ViewPivot/Camera
onready var touch_controls = $HUD/TouchControls

var vertical_speed = 0.0
var dash_time = 0.0
var dash_cooldown = 0.0
var dash_direction = Vector3.ZERO
var touch_aim = Vector2.ZERO
var mouse_throw_origin = null
var mouse_aim = false
var ignore_mouse_until = 0
var waiting_for_neutral = false
var car_recoil_time = 0.0
var car_recoil_direction = Vector3.ZERO
var car_recoil_distance = 0.0
var car_recoil_remaining = 0.0
var recoil_car = null
const CAR_RECOIL_DURATION = 0.6
const GUARD_KICK_RECOIL_DURATION = 0.35
var recoil_duration = CAR_RECOIL_DURATION
var exosuit_strength_bonus = 0.0
var exosuit_walk_speed = EXOSUIT_WALK_SPEED
var firearm = null
var discarded_firearm = null
var shot_direction = Vector3.ZERO
var shots_left = 0
var shot_delay = 0.0

func apply_implant_profile(profile):
    time_stop_duration = profile.duration
    neural_recovery = profile.recovery

func activate_time_stop():
    if not has_implant or get_tree().paused or $HUD.mode != "play":
        return false
    if not begin_time_stop(true):
        return false
    if attack_time >= 0.0 or dash_time > 0.0:
        time_stop_waiting = false
    return true

func _ready():
    ._ready()
    apply_implant_profile(IMPLANT_PROFILES.OPTIONS[0])
    Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    if starts_with_pistol:
        equip_firearm(FIREARM.Kind.PISTOL)

func equip_firearm(kind):
    remove_firearm()
    if is_instance_valid(discarded_firearm):
        discarded_firearm.queue_free()
    firearm = FIREARM.new(kind)
    firearm.translation.y = -0.30
    firearm.rotation.x = -PI * 0.5
    $Pilot.right_elbow_joint.add_child(firearm)
    animate_combat()
    emit_signal("firearm_ammo_changed")

func unequip_firearm():
    if not firearm:
        return
    remove_firearm()
    emit_signal("firearm_ammo_changed")

func remove_firearm():
    if firearm:
        firearm.hide()
        firearm.queue_free()
        firearm = null
    shots_left = 0

func equip_exosuit():
    if has_node("BasicExosuit") or not combat_enabled:
        return false
    mount_exosuit(BASIC_EXOSUIT.instance(), 2.0, EXOSUIT_WALK_SPEED)
    return true

func mount_exosuit(suit, strength_bonus, walk_speed):
    var previous = get_node_or_null("BasicExosuit")
    if previous:
        previous.queue_free()
        remove_child(previous)
    suit.scale = $Pilot.scale
    suit.facing_yaw = $Pilot.facing_yaw
    suit.phase = $Pilot.phase
    suit.weight = $Pilot.weight
    add_child(suit)
    strength += strength_bonus - exosuit_strength_bonus
    exosuit_strength_bonus = strength_bonus
    exosuit_walk_speed = walk_speed
    animate_combat()

func _unhandled_input(event):
    if event is InputEventMouse and (event.device == -1 or OS.get_ticks_msec() < ignore_mouse_until):
        return
    if event.is_action_pressed("ui_cancel"):
        mouse_aim = false
    elif event is InputEventMouseButton and event.button_index == BUTTON_LEFT:
        mouse_aim = true
        if touch_controls.carrying_canister:
            if event.pressed:
                mouse_throw_origin = event.position
            elif mouse_throw_origin != null:
                var drag = event.position - mouse_throw_origin
                mouse_throw_origin = null
                if drag.length() > 12:
                    touch_controls.emit_signal("throw_requested", drag.normalized())
                else:
                    aim_at_screen(event.position)
                    start_attack()
        elif event.pressed:
            aim_at_screen(event.position)
            start_attack()
    elif event is InputEventMouseMotion:
        mouse_aim = true
    elif event is InputEventScreenTouch or event is InputEventScreenDrag:
        mouse_aim = false

func _input(event):
    if event is InputEventScreenTouch or event is InputEventScreenDrag:
        mouse_aim = false
        ignore_mouse_until = OS.get_ticks_msec() + 500

func set_touch_aim(direction):
    mouse_aim = false
    if direction.length() > 0.2 or direction == Vector2.ZERO:
        touch_aim = direction

func touch_attack():
    # Только касание без направления. Жест для ручного прицела всегда имеет приоритет.
    if not touch_controls.aimed:
        touch_aim = nearest_touch_target()
    start_attack()

func nearest_touch_target():
    var reach = firearm.profile.reach if firearm else attack_reach
    var best = Vector2.ZERO
    var eye = Vector3.UP * 1.2
    for other in attack_targets():
        if other == self or not other.combat_enabled or not other.is_visible_in_tree():
            continue
        var offset = other.global_transform.origin - global_transform.origin
        if abs(offset.y) > 0.65 or offset.length() > reach:
            continue
        var hit = get_world().direct_space_state.intersect_ray(
                global_transform.origin + eye, other.global_transform.origin + eye, [self])
        if hit.get("collider") == other:
            reach = offset.length()
            best = Vector2(offset.x, offset.z).normalized()
    return best

func aim_at_screen(position):
    if not can_act_in_stopped_time():
        return
    var plane = Plane(Vector3.UP, global_transform.origin.y + 1.2)
    var point = plane.intersects_ray(camera.project_ray_origin(position), camera.project_ray_normal(position))
    if point != null and car_recoil_time <= 0.0 and combat_enabled and stun_time <= 0.0 and attack_time < 0.0 and hit_time <= 0.0:
        var offset = point - global_transform.origin
        if Vector2(offset.x, offset.z).length() > 0.2:
            $Pilot.facing_yaw = atan2(-offset.x, -offset.z)

func _physics_process(delta):
    tick_implant(delta)
    if not can_act_in_stopped_time():
        return
    combat_tick(delta)
    if not combat_enabled:
        return
    if firearm:
        update_firearm(delta)
    if car_recoil_time > 0.0:
        var progress = 1.0 - car_recoil_time / recoil_duration
        vertical_speed -= GRAVITY * delta
        var speed = car_recoil_distance * 2.0 * (1.0 - progress) / recoil_duration
        var step = min(speed * delta, car_recoil_remaining)
        var safe_step = recoil_safe_distance(car_recoil_direction, step, recoil_car)
        var recoil_velocity = car_recoil_direction * safe_step / delta
        recoil_velocity.y = vertical_speed
        var recoil_start = global_transform.origin
        vertical_speed = move_and_slide(recoil_velocity, Vector3.UP).y
        var travel = global_transform.origin - recoil_start
        car_recoil_remaining = max(0.0, car_recoil_remaining - Vector2(travel.x, travel.z).length())
        animate_walk(0.0, delta)
        car_recoil_time = max(0.0, car_recoil_time - delta)
        var tilt_progress = 1.0 - car_recoil_time / recoil_duration
        $Pilot.car_knockback_pose(tilt_progress)
        if has_node("BasicExosuit"):
            $BasicExosuit.car_knockback_pose(tilt_progress)
        return
    dash_time = max(0.0, dash_time - delta)
    dash_cooldown = max(0.0, dash_cooldown - delta)
    if touch_controls.holding_attack:
        start_attack()
    var keyboard_direction = Vector2(
        Input.get_action_strength("walk_right") - Input.get_action_strength("walk_left"),
        Input.get_action_strength("walk_back") - Input.get_action_strength("walk_forward")
    )
    if waiting_for_neutral:
        if keyboard_direction == Vector2.ZERO:
            waiting_for_neutral = false
        keyboard_direction = Vector2.ZERO
    var direction = (keyboard_direction + touch_controls.direction).limit_length(1.0)
    if touch_controls.move_finger == -1:
        touch_controls.track_direction(keyboard_direction.limit_length(1.0))
    var movement = view_pivot.transform.basis.xform(Vector3(direction.x, 0, direction.y))
    var facing = direction
    if touch_aim.length() > 0.2:
        facing = touch_aim
    if mouse_aim:
        var viewport = get_viewport()
        var surface = viewport.get_parent()
        var cursor = surface.get_local_mouse_position() if surface is ViewportContainer else viewport.get_mouse_position()
        aim_at_screen(cursor)
    elif facing != Vector2.ZERO and attack_time < 0.0 and hit_time <= 0.0 and stun_time <= 0.0:
        $Pilot.facing_yaw = lerp_angle($Pilot.facing_yaw, atan2(-facing.x, -facing.y),
                min(12.0 * delta, 1.0))

    vertical_speed -= GRAVITY * delta
    var walk_speed = exosuit_walk_speed if has_node("BasicExosuit") else WALK_SPEED
    var velocity = movement * walk_speed * combat_movement_scale()
    if dash_time > 0.0:
        velocity = dash_direction * 10.0
    if stun_time > 0.0:
        velocity = Vector3.ZERO
        dash_time = 0.0
    velocity.y = vertical_speed
    var start = global_transform.origin
    vertical_speed = move_and_slide(velocity, Vector3.UP).y
    push_contacted_car(velocity, delta)
    var travel = global_transform.origin - start
    var distance = Vector2(travel.x, travel.z).length()
    if direction != Vector2.ZERO and distance > 0.001:
        time_stop_waiting = false
    animate_walk(distance, delta)
    animate_combat()

func request_dash(direction):
    if not can_act_in_stopped_time() or car_recoil_time > 0.0 or not combat_enabled or stun_time > 0.0 or dash_cooldown > 0.0 or attack_time >= 0.0 or hit_time > 0.0:
        return
    dash_direction = view_pivot.transform.basis.xform(Vector3(direction.x, 0, direction.y)).normalized()
    dash_time = 0.18
    dash_cooldown = 0.65
    time_stop_waiting = false
    emit_signal("dashed")

func available_attack(kind):
    # Удар 0 — прямой левой. Правую кисть занимает ручка канистры.
    return 0 if touch_controls.carrying_canister else kind

func start_attack():
    if not can_act_in_stopped_time() or dash_time > 0.0 or car_recoil_time > 0.0:
        return false
    if firearm:
        if get_tree().paused or shots_left > 0 or attack_cooldown > 0.0 or not can_fire():
            return false
        apply_touch_facing()
        shot_direction = facing_forward()
        shots_left = firearm.profile.burst
        shot_delay = 0.0
        time_stop_waiting = false
        return true
    var started = .start_attack()
    if started:
        time_stop_waiting = false
        apply_touch_facing()
    return started

func apply_touch_facing():
    if not mouse_aim and touch_aim.length() > 0.2:
        $Pilot.facing_yaw = atan2(-touch_aim.x, -touch_aim.y)
        if has_node("BasicExosuit"):
            $BasicExosuit.facing_yaw = $Pilot.facing_yaw

func can_fire():
    return firearm.rounds > 0 and combat_enabled and health > 0.0 and stun_time <= 0.0 \
            and hit_time <= 0.0 and block_time <= 0.24 and dash_time <= 0.0 and car_recoil_time <= 0.0

func update_firearm(delta):
    firearm.advance(delta)
    if firearm.rounds == 0 and firearm.flash_time == 0.0:
        discarded_firearm = firearm.discard(self)
        firearm = null
        emit_signal("firearm_discarded")
        return
    if shots_left == 0:
        return
    if not can_fire():
        shots_left = 0
        return
    shot_delay -= delta
    if shot_delay > 0.0:
        return
    if shots_left == firearm.profile.burst:
        attack_cooldown = firearm.profile.cooldown
        counter_time = 0.0
        block_time = 0.0
    shots_left -= 1
    shot_delay = FIREARM.BURST_INTERVAL
    firearm.fire(self, shot_direction)
    if firearm.rounds == 0:
        shots_left = 0
    emit_signal("firearm_ammo_changed")

func animate_combat():
    .animate_combat()
    if touch_controls.carrying_canister:
        $Pilot.carry_canister_pose()
        if has_node("BasicExosuit"):
            $BasicExosuit.carry_canister_pose()
    if firearm and combat_enabled and hit_time <= 0.0 and stun_time <= 0.0 and block_time <= 0.0:
        var recoil = firearm.flash_time / FIREARM.FLASH_DURATION
        var support = firearm.kind != FIREARM.Kind.PISTOL
        $Pilot.firearm_pose(recoil, support)
        if has_node("BasicExosuit"):
            $BasicExosuit.firearm_pose(recoil, support)

func receive_car_hit(car, attacker, amount, direction):
    var before = health
    receive_hit(attacker, amount, false)
    if health >= before or not combat_enabled:
        return
    direction.y = 0.0
    if direction.length_squared() < 0.01:
        direction = global_transform.origin - car.global_transform.origin
        direction.y = 0.0
    direction = direction.normalized()
    if direction.length_squared() < 0.01:
        direction = Vector3.FORWARD
    var side = direction.cross(Vector3.UP)
    car_recoil_direction = side
    car_recoil_distance = 0.0
    for candidate in [side, -side]:
        var free_distance = recoil_safe_distance(candidate, 4.2, car)
        if free_distance > car_recoil_distance:
            car_recoil_direction = candidate
            car_recoil_distance = free_distance
    start_recoil(car, CAR_RECOIL_DURATION)
    touch_controls.notification(NOTIFICATION_PAUSED)
    notification(NOTIFICATION_PAUSED)

func receive_guard_kick(boss):
    var outward = global_transform.origin - boss.global_transform.origin
    outward.y = 0.0
    car_recoil_direction = outward.normalized() if outward.length_squared() > 0.001 else boss.facing_forward()
    attack_time = -1.0
    car_recoil_distance = recoil_safe_distance(car_recoil_direction, 4.2, null)
    stun_time = min(stun_time, GUARD_KICK_RECOIL_DURATION)
    hit_time = min(hit_time, GUARD_KICK_RECOIL_DURATION)
    start_recoil(null, GUARD_KICK_RECOIL_DURATION)

func start_recoil(car, duration):
    car_recoil_remaining = car_recoil_distance
    recoil_car = car
    face_point(global_transform.origin - car_recoil_direction)
    recoil_duration = duration
    car_recoil_time = duration
    dash_time = 0.0

func recoil_safe_distance(direction, distance, car):
    if distance <= 0.001:
        return 0.0
    var query = PhysicsShapeQueryParameters.new()
    query.set_shape($Collider.shape)
    query.transform = global_transform * $Collider.transform
    query.transform.origin.y += 0.06
    query.collision_mask = collision_mask
    query.margin = 0.04
    query.exclude = [self]
    if is_instance_valid(car):
        query.exclude = [self, car]
    var motion = direction * distance
    var fractions = get_world().direct_space_state.cast_motion(query, motion)
    if fractions.empty():
        return 0.0
    var safe = distance * fractions[0]
    if fractions[0] < 1.0:
        safe = max(0.0, safe - 0.06)
    return safe

func _notification(what):
    if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT or what == NOTIFICATION_PAUSED:
        dash_time = 0.0
        shot_direction = Vector3.ZERO
        shots_left = 0
        mouse_aim = false
        touch_aim = Vector2.ZERO
        mouse_throw_origin = null
        waiting_for_neutral = true
