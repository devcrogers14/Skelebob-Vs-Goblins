extends Control

const firstLevel = preload("res://assets/sounds/scenes/level01.tscn")
const settingsPath = "user://menuSettings.cfg"

var settings := ConfigFile.new()
var menuWindow: Window
var previousScaleSize: Vector2i
var previousScaleMode: Window.ContentScaleMode

@onready var buttonManager: VBoxContainer = %buttonManager
@onready var optionsPanel: VBoxContainer = %optionsPanel
@onready var startButton: Button = %start
@onready var optionsButton: Button = %options
@onready var musicSlider: HSlider = %musicSlider
@onready var soundSlider: HSlider = %soundSlider


func _ready() -> void:
	menuWindow = get_window()
	previousScaleSize = menuWindow.content_scale_size
	previousScaleMode = menuWindow.content_scale_mode
	menuWindow.content_scale_size = Vector2i(640, 360)
	menuWindow.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS

	var loadResult := settings.load(settingsPath)
	if loadResult != OK and loadResult != ERR_FILE_NOT_FOUND:
		push_warning("Could not read menu settings: %s" % error_string(loadResult))
	setupVolume(musicSlider, &"Music")
	setupVolume(soundSlider, &"SFX")
	startButton.grab_focus.call_deferred()


func _exit_tree() -> void:
	if is_instance_valid(menuWindow):
		menuWindow.content_scale_size = previousScaleSize
		menuWindow.content_scale_mode = previousScaleMode


func _unhandled_key_input(event: InputEvent) -> void:
	if optionsPanel.visible and event.is_action_pressed("ui_cancel"):
		closeOptions()
		get_viewport().set_input_as_handled()


func startGame() -> void:
	var result := get_tree().change_scene_to_packed(firstLevel)
	if result != OK:
		push_error("Could not open Level 1: %s" % error_string(result))


func openOptions() -> void:
	buttonManager.hide()
	optionsPanel.show()
	musicSlider.grab_focus()


func closeOptions() -> void:
	var result := settings.save(settingsPath)
	if result != OK:
		push_warning("Could not save menu settings: %s" % error_string(result))
	optionsPanel.hide()
	buttonManager.show()
	optionsButton.grab_focus()


func quitGame() -> void:
	get_tree().quit()


func setupVolume(slider: HSlider, busName: StringName) -> void:
	var busIndex := AudioServer.get_bus_index(busName)
	var defaultVolume := 0.0
	if not AudioServer.is_bus_mute(busIndex):
		defaultVolume = db_to_linear(AudioServer.get_bus_volume_db(busIndex)) * 100.0
	slider.set_value_no_signal(settings.get_value("audio", busName, defaultVolume))
	setVolume(slider.value, busName, busIndex)
	slider.value_changed.connect(setVolume.bind(busName, busIndex))


func setVolume(value: float, busName: StringName, busIndex: int) -> void:
	AudioServer.set_bus_mute(busIndex, is_zero_approx(value))
	AudioServer.set_bus_volume_db(busIndex, linear_to_db(maxf(value / 100.0, 0.001)))
	settings.set_value("audio", busName, value)
