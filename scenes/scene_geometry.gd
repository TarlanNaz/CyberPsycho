extends Reference

var materials = {}
var sign_font = preload("res://assets/fonts/interface.tres")

func material(color, lit = true):
    var key = [color, lit]
    if not materials.has(key):
        var result = SpatialMaterial.new()
        result.albedo_color = color
        result.roughness = 0.8
        result.flags_unshaded = not lit
        materials[key] = result
    return materials[key]

func mesh_at(parent, shape, point, color, lit):
    var model = MeshInstance.new()
    model.mesh = shape
    model.material_override = material(color, lit)
    model.translation = point
    model.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
    parent.add_child(model)
    return model

func box(parent, point, size, color, lit = true):
    var shape = CubeMesh.new()
    shape.size = size
    return mesh_at(parent, shape, point, color, lit)

func drum(parent, point, radius, height, color, sides = 12):
    var shape = CylinderMesh.new()
    shape.top_radius = radius
    shape.bottom_radius = radius
    shape.height = height
    shape.radial_segments = sides
    shape.rings = 0
    return mesh_at(parent, shape, point, color, true)

func collider(body, point, size):
    var collision = CollisionShape.new()
    var shape = BoxShape.new()
    shape.extents = size * 0.5
    collision.shape = shape
    collision.translation = point
    body.add_child(collision)

func solid(parent, point, size, color):
    var body = StaticBody.new()
    parent.add_child(body)
    collider(body, point, size)
    box(body, point, size, color)
    return body

func sign(parent, point, caption, color, pixel_size):
    var label = Label3D.new()
    label.text = caption
    label.font = sign_font
    label.modulate = color
    label.outline_modulate = Color("10171c")
    label.pixel_size = pixel_size
    label.translation = point
    label.billboard = SpatialMaterial.BILLBOARD_ENABLED
    parent.add_child(label)
    return label
