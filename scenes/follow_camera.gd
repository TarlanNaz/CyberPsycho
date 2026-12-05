extends Spatial

var opponent = null
var follow_bounds = Rect2()
var minimum_duel_size = 20.0

func _ready():
    set_as_toplevel(true)
    global_transform.origin = get_parent().global_transform.origin + Vector3.UP

func _physics_process(delta):
    var target = follow_target()
    if is_instance_valid(opponent):
        var offset = opponent.global_transform.origin - get_parent().global_transform.origin
        var basis = $Camera.global_transform.basis
        var viewport_size = get_viewport().get_visible_rect().size
        var span = max(abs(offset.dot(basis.y)), abs(offset.dot(basis.x)) * viewport_size.y / viewport_size.x)
        var size_target = clamp(span * 1.35 + 5.0, minimum_duel_size, 44.0)
        $Camera.size = lerp($Camera.size, size_target, 1.0 - exp(-4.0 * delta))
        target += offset * 0.5
    global_transform.origin = global_transform.origin.linear_interpolate(target, 1.0 - exp(-10.0 * delta))

func follow_target():
    var target = get_parent().global_transform.origin + Vector3.UP
    if follow_bounds.size != Vector2.ZERO:
        target.x = clamp(target.x, follow_bounds.position.x, follow_bounds.end.x)
        target.z = clamp(target.z, follow_bounds.position.y, follow_bounds.end.y)
    return target
