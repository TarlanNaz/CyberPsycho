extends Reference

const UI = preload("res://scenes/interface_style.gd")
const GRAPHITE = Color("10181c")
const SURFACE = Color("16252a")
const TEAL = Color("78cbc5")
const FRAME = Color("436e70")
const PAPER = Color("f6ead6")

static func box(fill, border = FRAME):
    var style = UI.box(fill, border)
    style.set_corner_radius_all(2)
    style.content_margin_top = 8
    style.content_margin_bottom = 8
    return style

static func frame(parent):
    var panel = PanelContainer.new()
    panel.add_stylebox_override("panel", box(GRAPHITE))
    parent.add_child(panel)
    return panel

static func button(parent, caption, target, method, primary = false, arguments = []):
    var control = UI.button(parent, caption, target, method, primary, arguments)
    control.align = Button.ALIGN_LEFT
    control.add_stylebox_override("normal", box(UI.GOLD if primary else SURFACE, UI.GOLD if primary else FRAME))
    control.add_stylebox_override("hover", box(Color("f8d497") if primary else Color("263f43"), UI.GOLD))
    control.add_stylebox_override("pressed", box(Color("cda151") if primary else GRAPHITE, UI.GOLD))
    var focus = box(Color.transparent, Color("fff0bf"))
    focus.set_border_width_all(3)
    control.add_stylebox_override("focus", focus)
    return control

static func exit_button(parent, target, method):
    var control = UI.danger_button(parent, "Выход", target, method)
    control.name = "ExitButton"
    control.align = Button.ALIGN_LEFT
    control.add_stylebox_override("normal", box(Color("752b36"), Color("c85562")))
    control.add_stylebox_override("hover", box(Color("9a3644"), Color("f38a94")))
    control.add_stylebox_override("pressed", box(Color("60212a"), Color("c85562")))
    var focus = box(Color.transparent, Color("f38a94"))
    focus.set_border_width_all(3)
    control.add_stylebox_override("focus", focus)
    return control
