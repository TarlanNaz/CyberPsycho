extends MeshInstance

const SPEED = 80.0
const MIN_FLIGHT_TIME = 0.15
const TRAIL_LENGTH = 1.4

var start
var heading
var distance
var duration
var elapsed = 0.0
var orientation

func launch(from, to):
    start = from
    distance = from.distance_to(to)
    heading = (to - from) / distance
    duration = max(distance / SPEED, MIN_FLIGHT_TIME)
    var up = Vector3.RIGHT if abs(heading.y) > 0.99 else Vector3.UP
    var right = up.cross(heading).normalized()
    orientation = Basis(right, heading.cross(right), heading)
    hide()

func _process(delta):
    if elapsed >= duration:
        queue_free()
        return
    elapsed += delta
    var tip = distance * min(elapsed / duration, 1.0)
    var tail = max(0.0, tip - TRAIL_LENGTH)
    var basis = orientation
    basis.z *= tip - tail
    global_transform = Transform(basis, start + heading * ((tip + tail) * 0.5))
    show()
