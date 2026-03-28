extends Control

@onready var label = $DialogBubble/MarginContainer/RichTextLabel
@onready var timer = $TypeTimer
@onready var bubble = $DialogBubble

var full_text: String = ""
var current_index: int = 0

func _ready():
	bubble.hide()
	timer.timeout.connect(_on_type_timer)

func show_dialog(text: String):
	if text == "": return
	
	full_text = text
	current_index = 0
	label.text = ""
	bubble.show()
	timer.start()

func _on_type_timer():
	if current_index < full_text.length():
		label.text += full_text[current_index]
		current_index += 1
	else:
		timer.stop()
