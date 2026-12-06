extends Reference

const SELECTION = "training_implant_profile"
const OPTIONS = [
    {"name": "Стандартный", "duration": 3.0, "recovery": 12.0},
    {"name": "Быстрый", "duration": 2.0, "recovery": 8.0}
]

static func current(tree):
    return int(tree.get_meta(SELECTION)) if tree.has_meta(SELECTION) else 0
