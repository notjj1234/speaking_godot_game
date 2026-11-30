class_name SttProvider
extends Node

signal listening_completed(result: String)
signal partial_transcript(result: String)
signal error(error_code)
signal listening_started
signal listening_stopped

## Set by STTManager.hold_mic: while true, resume() leaves the mic released.
var held := false


func is_available() -> bool:
	return false


func listen() -> void:
	pass


func stop() -> void:
	pass


func set_language(_lang: String) -> void:
	pass


## The app went to the background or the page was hidden: release the mic.
## Callers' sessions stay as they are; resume() picks a wanted one back up.
func suspend() -> void:
	pass


func resume() -> void:
	pass
