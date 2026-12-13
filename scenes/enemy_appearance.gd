extends Reference

const GEOMETRY = preload("res://scenes/scene_geometry.gd")

enum Profile { SPARRING, FRAME, IMPLANT, LOOKOUT, RUNNER, GUARD, MECHANIC, PARKING_BOSS, LERA }
enum Hair { CROP, SWEEP, MOHAWK, CURLS, BUN, SHAVED }
enum Outfit { TANK, JACKET, TRACKSUIT, VEST, FLIGHT_SUIT }

const LOOKS = [
    # Спарринг: бордовая майка и бинты.
    {skin = Color("c48c65"), hair = Color("432b25"), shirt = Color("aa424b"), pants = Color("373649"),
        accent = Color("e4cbb0"), body = Vector3(1.02, 0.99, 0.98), cut = Hair.CROP, outfit = Outfit.TANK},
    # Спарринг в раме: синий комбинезон и рыжая чёлка.
    {skin = Color("edba96"), hair = Color("a64e29"), shirt = Color("396582"), pants = Color("263844"),
        accent = Color("75a6db"), body = Vector3(0.98, 1.0, 0.98), cut = Hair.SWEEP, outfit = Outfit.FLIGHT_SUIT},
    # Спарринг с имплантом: сливовый спортивный костюм и светлые волосы.
    {skin = Color("ac734e"), hair = Color("d7b16d"), shirt = Color("784788"), pants = Color("3c355a"),
        accent = Color("e5a5bd"), body = Vector3(0.92, 1.01, 0.90), cut = Hair.MOHAWK, outfit = Outfit.TRACKSUIT},
    # Подъезд: бирюзовый бомбер, короткие кудри, невысокий силуэт.
    {skin = Color("8c563d"), hair = Color("382822"), shirt = Color("277c71"), pants = Color("344751"),
        accent = Color("c3ce82"), body = Vector3(0.94, 0.94, 0.96), cut = Hair.CURLS, outfit = Outfit.JACKET},
    # Квартира № 2: светлая спортивная куртка и окрашенные волосы.
    {skin = Color("e5b085"), hair = Color("a44b55"), shirt = Color("a9bac5"), pants = Color("544139"),
        accent = Color("805268"), body = Vector3(0.87, 1.02, 0.86), cut = Hair.SWEEP, outfit = Outfit.TRACKSUIT},
    # Квартира № 4: плотный силуэт, рабочий жилет и бритая голова.
    {skin = Color("aa765d"), hair = Color("51403a"), shirt = Color("827d4a"), pants = Color("4a4b3b"),
        accent = Color("30392f"), body = Vector3(1.16, 0.96, 1.15), cut = Hair.SHAVED, outfit = Outfit.VEST},
    # Квартира № 5: светлый комбинезон под рамой и тёмный пучок.
    {skin = Color("79513f"), hair = Color("26222b"), shirt = Color("9b876a"), pants = Color("51413b"),
        accent = Color("b5ab65"), body = Vector3(1.02, 1.0, 1.02), cut = Hair.BUN, outfit = Outfit.FLIGHT_SUIT},
    # Парковка: бордовый комбинезон под тяжёлой рамой и короткая седина.
    {skin = Color("c59476"), hair = Color("a5a9a7"), shirt = Color("6b353e"), pants = Color("403039"),
        accent = Color("e98a65"), body = Vector3(1.04, 1.0, 1.06), cut = Hair.CROP, outfit = Outfit.FLIGHT_SUIT},
    # Лера в куртке мастерской.
    {skin = Color("d99470"), hair = Color("472729"), shirt = Color("24bbac"), pants = Color("233445"),
        accent = Color("ffcd69"), body = Vector3(0.9, 1.0, 0.9), cut = Hair.BUN, outfit = Outfit.JACKET}
]

# Цвета вершин из pilot.glb задают зоны покраски исходной модели.
const SHIRT_COLOR = "cd6003"
const SKIN_COLOR = "be5a27"
const HAIR_COLOR = "030201"
const PANTS_COLOR = "03070b"
const BOOTS_COLOR = "010203"

func apply(fighter, profile):
    var look = LOOKS[profile]
    var pilot = fighter.get_node("Pilot")
    var rig = pilot.rig
    rig.scale = look.body

    var colors = {
        SHIRT_COLOR: look.shirt,
        SKIN_COLOR: look.skin,
        HAIR_COLOR: look.hair if look.cut != Hair.SHAVED else look.skin.darkened(0.07),
        PANTS_COLOR: look.pants,
        BOOTS_COLOR: look.pants.darkened(0.44)
    }
    var material = rig.get_node("BodyMesh").mesh.surface_get_material(0).duplicate()
    material.vertex_color_is_srgb = true
    paint_rig(rig, look, colors, material)

    var geometry = GEOMETRY.new()
    add_hair_detail(geometry, rig, look)
    add_clothing_details(geometry, pilot, look)

    var implant = pilot.get_node_or_null("NeuralImplant")
    if implant:
        implant.translation *= look.body
        implant.scale *= look.body

    var suit = fighter.get_node_or_null("BasicExosuit")
    if suit:
        suit.set_accent_color(look.accent)

func paint_rig(node, look, colors, material):
    if node is MeshInstance:
        var source = node.mesh
        var arrays = source.surface_get_arrays(0)
        var vertices = arrays[Mesh.ARRAY_VERTEX]
        var vertex_colors = arrays[Mesh.ARRAY_COLOR]
        var bare_shoulder = look.outfit == Outfit.TANK and node.name.ends_with("UpperArmMesh")
        var long_sleeve = look.outfit in [Outfit.JACKET, Outfit.TRACKSUIT, Outfit.FLIGHT_SUIT]
        var forearm = node.name.ends_with("ForearmMesh")
        for i in range(vertices.size()):
            var zone = vertex_colors[i].to_html(false)
            var point = vertices[i]
            if zone == HAIR_COLOR:
                vertices[i] = shape_hair(point, look.cut)
            elif bare_shoulder:
                zone = SKIN_COLOR
            elif long_sleeve and forearm and point.y > -0.24:
                zone = SHIRT_COLOR
            elif look.outfit == Outfit.JACKET and zone == SHIRT_COLOR:
                point.z *= 1.10
                vertices[i] = point
            vertex_colors[i] = colors.get(zone, vertex_colors[i])
        arrays[Mesh.ARRAY_VERTEX] = vertices
        arrays[Mesh.ARRAY_COLOR] = vertex_colors

        # У каждого бойца своя сетка и материал. Импортная модель пилота общая с игроком.
        var model = ArrayMesh.new()
        model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        model.surface_set_material(0, material)
        node.mesh = model
    for child in node.get_children():
        paint_rig(child, look, colors, material)

func shape_hair(point, cut):
    var crown = clamp((point.y - 1.69) / 0.13, 0.0, 1.0)
    match cut:
        Hair.CROP, Hair.SHAVED:
            point.y -= 0.018 * clamp((point.y - 1.78) / 0.04, 0.0, 1.0)
        Hair.SWEEP:
            point.x += 0.067 * crown
            point.y += 0.062 * crown
            point.z -= 0.024 * crown
        Hair.MOHAWK:
            point.x *= 1.0 - 0.62 * crown
            point.y += 0.077 * crown
    return point

func add_hair_detail(geometry, rig, look):
    var points
    match look.cut:
        Hair.CURLS:
            points = [Vector3(-0.078, 1.795, -0.025), Vector3(0, 1.824, -0.044),
                    Vector3(0.071, 1.807, -0.015), Vector3(-0.040, 1.815, 0.052),
                    Vector3(0.045, 1.820, 0.057)]
        Hair.BUN:
            points = [Vector3(0, 1.771, 0.154)]
        _:
            return
    var tuft = SphereMesh.new()
    tuft.radius = 0.061
    tuft.height = 0.102
    tuft.radial_segments = 8
    tuft.rings = 4
    for point in points:
        geometry.mesh_at(rig, tuft, point, look.hair, true)

func add_clothing_details(geometry, pilot, look):
    var rig = pilot.rig
    match look.outfit:
        Outfit.TANK:
            for elbow in [pilot.left_elbow_joint, pilot.right_elbow_joint]:
                var wrap = geometry.drum(elbow, Vector3(0, -0.208, -0.009), 0.080, 0.074, look.accent, 8)
                wrap.scale.z = 1.10
        Outfit.JACKET:
            geometry.box(rig, Vector3(0, 1.23, -0.145), Vector3(0.025, 0.31, 0.023), look.accent)
            geometry.box(rig, Vector3(0, 1.45, 0.075), Vector3(0.23, 0.076, 0.10), look.shirt.darkened(0.30))
        Outfit.TRACKSUIT:
            for shoulder in [pilot.left_shoulder, pilot.right_shoulder]:
                geometry.box(shoulder, Vector3(0, -0.085, -0.071), Vector3(0.071, 0.23, 0.038), look.accent)
        Outfit.VEST:
            for x in [-0.108, 0.108]:
                geometry.box(rig, Vector3(x, 1.16, -0.119), Vector3(0.122, 0.165, 0.094), look.accent)
            geometry.box(rig, Vector3(0, 1.12, 0.115), Vector3(0.28, 0.17, 0.08), look.accent)
