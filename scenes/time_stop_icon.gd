extends Button

var recovering = false
var recovery_progress = 0.0
var active = false

func set_implant_state(time_left, cooldown_left, cooldown_duration):
    var next_active = time_left > 0.0
    var next_recovering = cooldown_left > 0.0
    var next_progress = 1.0 - clamp(cooldown_left / cooldown_duration, 0.0, 1.0)
    if active == next_active and recovering == next_recovering and recovery_progress == next_progress:
        return
    active = next_active
    recovering = next_recovering
    recovery_progress = next_progress
    update()

func _draw():
    var center = rect_size * 0.5
    var color = Color("65f3c9")
    if recovering:
        color = Color("89969f")
    elif active:
        color = Color("f6d478")

    if recovering:
        var start_angle = -PI * 0.5
        draw_arc(center, 23, start_angle, start_angle + TAU, 48, Color("42535e"), 2.0, true)
        if recovery_progress > 0.0:
            draw_arc(center, 23, start_angle, start_angle + TAU * recovery_progress, 48,
                    Color("d6e0e6"), 2.0, true)

    draw_arc(center, 15, deg2rad(10), deg2rad(257), 32, color, 2.5, true)
    draw_polyline(PoolVector2Array([
        center + Vector2(0, -8), center, center + Vector2(6, 4)
    ]), color, 2.5, true)

    # Вспышка занимает разрыв в циферблате.
    draw_set_transform(center + Vector2(10, -10), 0.0, Vector2.ONE)
    draw_colored_polygon(PoolVector2Array([
        Vector2(0, -10), Vector2(2.5, -2.5), Vector2(10, 0), Vector2(2.5, 2.5),
        Vector2(0, 10), Vector2(-2.5, 2.5), Vector2(-10, 0), Vector2(-2.5, -2.5)
    ]), color)
