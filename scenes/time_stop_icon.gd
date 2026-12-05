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

    draw_arc(center, 14, -PI * 0.5, PI * 1.5, 32, color, 2.0, true)
    for x in [-3, 3]:
        draw_line(center + Vector2(x, -5), center + Vector2(x, 5), color, 2.5, true)

    if recovering:
        var y = lerp(4.0, rect_size.y - 4.0, recovery_progress)
        draw_line(Vector2(4, y), Vector2(rect_size.x - 4, y), Color("d6e0e6"), 2.0, true)
