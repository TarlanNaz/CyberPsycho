extends KinematicBody

const GRAVITY = 18.0
const BREACH_TARGET_LAYER = 2

var caption = ""
var is_canister = false
var required_strength = 1.0
var impact_damage = 23.0
var holder = null
var thrower = null
var struck_fighter = null
var in_flight = false
var breach_panel = false
var velocity = Vector3.ZERO

func _ready():
    set_physics_process(false)

func pick_up(player):
    holder = player
    collision_layer = 0
    collision_mask = 0
    set_physics_process(true)
    follow_holder()

func follow_holder():
    if is_canister:
        var pilot = holder.get_node("Pilot")
        global_transform.origin = pilot.hand_anchor(pilot.right_elbow_joint) - Vector3.UP * 0.36
        return
    var facing = holder.facing_forward()
    global_transform.origin = holder.global_transform.origin + Vector3.UP * 1.35 \
            + facing * 0.72 + facing.cross(Vector3.UP) * 0.43

func launch(player, direction, is_door = false):
    breach_panel = is_door
    holder = null
    thrower = player
    if not breach_panel:
        # Начинаем бросок от корпуса, чтобы предмет в руках не мог пройти через стену.
        global_transform.origin = player.global_transform.origin + Vector3.UP * 1.35
    collision_layer = 1
    collision_mask = BREACH_TARGET_LAYER if breach_panel else 1
    add_collision_exception_with(player)
    velocity = direction * (10.5 if breach_panel else 11.0) + Vector3.UP * (1.25 if breach_panel else 2.6)
    in_flight = true
    set_physics_process(true)

func _physics_process(delta):
    if holder != null:
        follow_holder()
        return
    if not in_flight or not get_tree().get_nodes_in_group("active_time_stop").empty():
        return
    velocity.y -= GRAVITY * delta
    var contact = move_and_collide(velocity * delta)
    if contact == null:
        return
    var other = contact.collider
    if other.has_method("receive_hit"):
        if struck_fighter == null:
            struck_fighter = other
            add_collision_exception_with(other)
            if breach_panel and other.has_method("receive_door_hit"):
                var horizontal = Vector3(velocity.x, 0, velocity.z).normalized()
                other.receive_door_hit(thrower, horizontal)
                collision_mask = 1
            else:
                other.receive_hit(thrower, impact_damage, false)
        velocity = Vector3.DOWN
    elif contact.normal.y > 0.5:
        settle()
    else:
        velocity = velocity.slide(contact.normal)

func settle():
    in_flight = false
    set_physics_process(false)
    remove_collision_exception_with(thrower)
    if is_instance_valid(struck_fighter):
        remove_collision_exception_with(struck_fighter)
    struck_fighter = null
    thrower = null
    if breach_panel:
        collision_layer = 0
        collision_mask = 0
        $MeshInstance.rotation.z = PI / 2.0
        translation.y -= 1.03
