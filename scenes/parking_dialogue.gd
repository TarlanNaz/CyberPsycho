extends VBoxContainer

signal closed

const UI = preload("res://scenes/interface_style.gd")
const MENU = preload("res://scenes/menu_style.gd")
# Временные реплики из рабочего сценария первой главы.
const OPENING = [
    ["Артём", true, "«Я распорядился перевязать ей руку. Она посидит, придёт в себя»."],
    ["Пилот", false, "«Тогда открой подъезд. Я сам с ней поговорю»."],
    ["Артём", true, "«Потом. Ты мне ещё спасибо скажешь, что я тебя сюда не пустил»."],
    ["Пилот", false, "«Если ты за неё переживаешь, зачем запер дверь?»"]
]

var line_index = 0
var panels = []
var names = []
var quotes = []
var next_button

func _ready():
    add_constant_override("separation", 14)
    var speakers = HBoxContainer.new()
    speakers.add_constant_override("separation", 16)
    add_child(speakers)
    for side in ["Артём", "Пилот"]:
        var panel = MENU.frame(speakers)
        panel.rect_min_size.x = 320
        panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        panels.append(panel)
        var column = VBoxContainer.new()
        column.add_constant_override("separation", 8)
        panel.add_child(column)
        names.append(UI.label(column, side, 17, UI.MUTED))
        var quote = UI.label(column, "", 21, MENU.PAPER)
        quote.rect_min_size.y = 112
        quote.autowrap = true
        quotes.append(quote)

    var actions = HBoxContainer.new()
    actions.add_constant_override("separation", 16)
    actions.alignment = BoxContainer.ALIGN_END
    add_child(actions)
    MENU.button(actions, "Пропустить разговор", self, "close")
    next_button = MENU.button(actions, "Далее", self, "advance", true)
    next_button.rect_min_size.x = 164
    render_line()
    next_button.grab_focus()

func render_line():
    var line = OPENING[line_index]
    var speaker = 0 if line[1] else 1
    names[speaker].text = line[0]
    for index in range(panels.size()):
        var active = index == speaker
        panels[index].add_stylebox_override("panel", MENU.box(MENU.SURFACE if active else MENU.GRAPHITE,
                UI.GOLD if active else MENU.FRAME))
        names[index].add_color_override("font_color", UI.GOLD if active else UI.MUTED)
        quotes[index].text = line[2] if active else ""
    next_button.text = "Далее" if line_index < OPENING.size() - 1 else "Продолжить"

func advance():
    if line_index == OPENING.size() - 1:
        close()
        return
    line_index += 1
    render_line()

func close():
    emit_signal("closed")
