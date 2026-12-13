extends Control

signal aim_changed(direction)
signal attack_requested
signal throw_requested(direction)
signal dash_requested(direction)

const RADIUS = 86.0
const INSET = 34.0
const DEAD_ZONE = 0.12
const ATTACK_EDGE = 0.9
const ATTACK_EDGE_RELEASE = 0.8

var direction = Vector2.ZERO
var move_finger = -1
var move_origin = Vector2.ZERO
var aimed = false
var carrying_canister = false
var throw_direction = Vector2.ZERO
var throw_origin = Vector2.ZERO
var throw_screen_axis = Vector2.ZERO
var look_finger = -1
var stick_engaged = false
var last_tap_direction = Vector2.ZERO
var last_tap_ms = -1000
var aim_origin = Vector2.ZERO
var aim_direction = Vector2.ZERO
var holding_attack = false
var reached_attack_edge = false

func track_direction(value):
    if value.length() < 0.25:
        stick_engaged = false
    elif value.length() >= 0.65 and not stick_engaged:
        stick_engaged = true
        var now = OS.get_ticks_msec()
        var same_direction = last_tap_direction.dot(value.normalized()) > 0.85
        if now - last_tap_ms <= 320 and same_direction:
            emit_signal("dash_requested", value.normalized())
            last_tap_ms = -1000
        else:
            last_tap_ms = now
            last_tap_direction = value.normalized()

func _ready():
    visible = OS.has_touchscreen_ui_hint() or OS.has_feature("mobile") or OS.get_name().to_lower() == "sailfish"

func stick_center():
    return Vector2(INSET + RADIUS, rect_size.y - INSET - RADIUS)

func aim_center():
    return Vector2(rect_size.x - INSET - RADIUS, rect_size.y - INSET - RADIUS)

func _draw():
    var center = move_origin if move_finger != -1 else stick_center()
    draw_circle(center, RADIUS, Color(0.08, 0.11, 0.14, 0.42))
    draw_arc(center, RADIUS, 0, TAU, 64, Color(1, 1, 1, 0.52), 2.0, true)
    for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        var tip = center + axis * RADIUS * 0.82
        var base = tip - axis * 8
        var side = axis.tangent() * 8
        draw_polyline(PoolVector2Array([base + side, tip, base - side]), Color(0.52, 1, 0.88, 0.86), 3.0, true)
    draw_circle(center + direction * RADIUS * 0.65, RADIUS * 0.35, Color(0.63, 1, 0.87, 0.82))
    var right_center = aim_origin if look_finger != -1 else aim_center()
    draw_circle(right_center, RADIUS, Color(0.08, 0.11, 0.14, 0.42))
    if carrying_canister and throw_direction != Vector2.ZERO:
        var axis = throw_screen_axis
        var start = throw_origin + axis * 34
        var tip = throw_origin + axis * 112
        var base = tip - axis * 18
        var side = axis.tangent() * 11
        draw_line(start, base, Color("19242a"), 8, true)
        draw_line(start, base, Color("ffdb68"), 4, true)
        draw_colored_polygon(PoolVector2Array([tip, base + side, base - side]), Color("ffdb68"))
    var aim_ring = Color(1, 0.55, 0.28, 1.0) if holding_attack else Color(1, 0.65, 0.45, 0.7)
    if carrying_canister:
        aim_ring = Color("ffdb68")
    draw_arc(right_center, RADIUS, 0, TAU, 64, aim_ring, 4.0 if holding_attack else 2.0, true)
    var knob = right_center + aim_direction * RADIUS * 0.65
    draw_circle(knob, RADIUS * 0.3, Color(1, 0.7, 0.5, 0.88))
    draw_arc(knob, 12, 0, TAU, 24, Color("542e21"), 2.0, true)
    for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
        draw_line(knob + axis * 8, knob + axis * 17, Color("542e21"), 2.0, true)

func set_canister_mode(value):
    carrying_canister = value
    holding_attack = false
    reached_attack_edge = false
    throw_direction = Vector2.ZERO
    look_finger = -1
    aim_direction = Vector2.ZERO
    emit_signal("aim_changed", Vector2.ZERO)
    update()

func update_stick(position):
    direction = ((position - move_origin) / RADIUS).limit_length(1.0)
    if direction.length() < DEAD_ZONE:
        direction = Vector2.ZERO
    track_direction(direction)
    update()

# Если палец перешёл на кнопку, отпускание всё равно принадлежит стику.
func _input(event):
    if event is InputEventScreenDrag or (event is InputEventScreenTouch and not event.pressed):
        if event.index == move_finger or event.index == look_finger:
            handle_stick(event)

func _unhandled_input(event):
    if event is InputEventScreenTouch and event.pressed:
        handle_stick(event)

func handle_stick(event):
    if event is InputEventScreenTouch:
        if event.pressed:
            show()
            var on_stick = event.position.distance_to(stick_center()) <= RADIUS * 1.25
            var left_area = event.position.x < rect_size.x * 0.5 and event.position.y >= rect_size.y * 0.5
            if move_finger == -1 and (on_stick or left_area):
                move_origin = stick_center() if on_stick else event.position
                move_finger = event.index
                update_stick(event.position)
            elif look_finger == -1 and event.position.x >= rect_size.x * 0.5:
                look_finger = event.index
                aimed = false
                aim_origin = event.position
                aim_direction = Vector2.ZERO
                update()
            else:
                return
        elif event.index == move_finger:
            move_finger = -1
            direction = Vector2.ZERO
            track_direction(direction)
            update()
        elif event.index == look_finger:
            look_finger = -1
            aim_direction = Vector2.ZERO
            holding_attack = false
            if carrying_canister and throw_direction != Vector2.ZERO:
                emit_signal("throw_requested", throw_direction)
                throw_direction = Vector2.ZERO
            elif not reached_attack_edge:
                emit_signal("attack_requested")
            emit_signal("aim_changed", Vector2.ZERO)
            reached_attack_edge = false
            update()
        else:
            return
    elif event is InputEventScreenDrag:
        if event.index == move_finger:
            update_stick(event.position)
        elif event.index == look_finger:
            aim_direction = ((event.position - aim_origin) / RADIUS).limit_length(1.0)
            var was_holding_attack = holding_attack
            var aim_strength = aim_direction.length()
            if aim_strength > 0.2:
                aimed = true
            if carrying_canister:
                if aim_strength > 0.2:
                    throw_direction = aim_direction.normalized()
            elif aim_strength >= ATTACK_EDGE:
                holding_attack = true
                reached_attack_edge = true
            elif aim_strength < ATTACK_EDGE_RELEASE:
                holding_attack = false
            emit_signal("aim_changed", aim_direction)
            if holding_attack and not was_holding_attack:
                emit_signal("attack_requested")
            update()
        else:
            return
    else:
        return
    get_tree().set_input_as_handled()

func _notification(what):
    if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT or what == NOTIFICATION_PAUSED:
        move_finger = -1
        look_finger = -1
        direction = Vector2.ZERO
        stick_engaged = false
        last_tap_ms = -1000
        aimed = false
        throw_direction = Vector2.ZERO
        aim_direction = Vector2.ZERO
        holding_attack = false
        reached_attack_edge = false
        emit_signal("aim_changed", Vector2.ZERO)
        update()
