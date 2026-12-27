class_name VoiceScreen
extends MenuModal
## Asked once in the first lobby of somebody who was not asked at the first start.


func _ready() -> void:
	name = "VoiceScreen"
	frame("VOICE_ASK_TITLE", 980.0)
	add_text("VOICE_ASK_TEXT")
	var ask: VoiceAsk = VoiceAsk.new()
	column.add_child(ask)
	add_text("WELCOME_LATER")
	var go: Button = add_button("COMMON_DONE", true)
	go.name = "Go"
	go.pressed.connect(close)
	finish(true)
	UiOverlay.focus(ask.cycle)


func close() -> void:
	Settings.set_voice_asked()
	Settings.save()
	super()
