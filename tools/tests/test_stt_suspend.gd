extends Node2D
## The mic must be released when the page is hidden or closed (web) or the app
## goes to the background (Android/iOS), and a session that is still wanted must
## come back on return. Covers the provider state machines; the browser calls
## themselves are counted by overriding the JavaScriptBridge wrappers.
## Run headless on a scratch copy:
##   Godot --headless --path <copy> res://tools/tests/test_stt_suspend.tscn

var passes := 0
var failures := 0


class CountingWebProvider extends WebSTTProvider:
	var starts := 0
	var releases := 0
	var capture_releases := 0

	func _web_runtime() -> bool:
		return true

	func _apply_language() -> void:
		pass

	func _eval_start() -> String:
		starts += 1
		return "ok"

	func _eval_stop() -> void:
		releases += 1

	func _release_capture() -> void:
		capture_releases += 1


class FakePlugin extends RefCounted:
	var listens := 0
	var stops := 0

	func listen() -> void:
		listens += 1

	func stop() -> void:
		stops += 1


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _ready() -> void:
	await _web_provider()
	_native_provider("android", AndroidSTTProvider.new())
	_native_provider("ios", IosSTTProvider.new())
	_manager_forwards_app_lifecycle()
	await _web_end_releases_capture()
	_manager_holds()
	_native_hold()
	_pause_menu_holds()
	_dev_readout()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _web_provider() -> void:
	var web := CountingWebProvider.new()
	add_child(web)
	web._recognition = RefCounted.new()

	web.listen()
	_check("web: listen starts recognition", web.starts == 1)
	web.suspend()
	_check("web: hiding the page releases the mic", web.releases == 1)
	web._on_js_end([])
	await get_tree().process_frame
	await get_tree().process_frame
	_check("web: the end event after release does not restart", web.starts == 1, "starts=%d" % web.starts)

	var started := [0]
	web.listening_started.connect(func(): started[0] += 1)
	web.listen()
	_check("web: listen while hidden does not grab the mic", web.starts == 1, "starts=%d" % web.starts)
	_check("web: listen while hidden still reports listening", started[0] == 1)
	web._on_js_end([])
	await get_tree().process_frame
	_check("web: a late end event while hidden does not restart", web.starts == 1, "starts=%d" % web.starts)

	web.resume()
	_check("web: visible again resumes the wanted session", web.starts == 2, "starts=%d" % web.starts)
	web.resume()
	_check("web: a second visible event does not double-start", web.starts == 2, "starts=%d" % web.starts)

	web.stop()
	web.suspend()
	web.resume()
	_check("web: no session wanted, nothing resumes", web.starts == 2, "starts=%d" % web.starts)
	_check("web: stop releases with abort path", web.releases == 3, "releases=%d" % web.releases)
	web.queue_free()


func _native_provider(label: String, provider: SttProvider) -> void:
	var plugin := FakePlugin.new()
	provider.set("_plugin", plugin)
	var stopped := [0]
	provider.listening_stopped.connect(func(): stopped[0] += 1)

	provider.suspend()
	_check(label + ": background with no listen touches nothing", plugin.stops == 0)

	provider.listen()
	var stopped_before: int = stopped[0]
	provider.suspend()
	_check(label + ": background stops the plugin", plugin.stops == 1)
	_check(label + ": background does not report the listen as ended", stopped[0] == stopped_before)
	provider.resume()
	_check(label + ": return restarts the listen", plugin.listens == 2, "listens=%d" % plugin.listens)
	provider.resume()
	_check(label + ": a second return does not double-start", plugin.listens == 2)

	provider.call("_on_plugin_listening_completed", "hello")
	provider.suspend()
	provider.resume()
	_check(label + ": a finished listen is not restarted", plugin.listens == 2 and plugin.stops == 1)

	provider.listen()
	provider.stop()
	provider.suspend()
	provider.resume()
	_check(label + ": a stopped listen is not restarted", plugin.listens == 3, "listens=%d" % plugin.listens)
	provider.free()


func _manager_forwards_app_lifecycle() -> void:
	var fake := CountingWebProvider.new()
	fake._recognition = RefCounted.new()
	var saved = STTManager.provider
	STTManager.provider = fake
	fake.listen()
	STTManager.notification(NOTIFICATION_APPLICATION_PAUSED)
	_check("manager: app paused suspends the provider", fake._suspended and fake.releases == 1)
	STTManager.notification(NOTIFICATION_APPLICATION_RESUMED)
	_check("manager: app resumed resumes the provider", not fake._suspended and fake.starts == 2)
	STTManager.provider = saved
	fake.free()



func _web_end_releases_capture() -> void:
	var web := CountingWebProvider.new()
	add_child(web)
	web._recognition = RefCounted.new()
	web.listen()
	web._session_active = false
	web._on_js_end([])
	_check("web: recognition ending by itself hands the audio back", web.capture_releases == 1,
			"capture_releases=%d" % web.capture_releases)
	web.listen()
	web._on_js_end([])
	await get_tree().process_frame
	await get_tree().process_frame
	_check("web: a restarted listen keeps the audio", web.capture_releases == 1 and web.starts == 3,
			"capture_releases=%d starts=%d" % [web.capture_releases, web.starts])
	web.queue_free()


func _manager_holds() -> void:
	var fake := CountingWebProvider.new()
	fake._recognition = RefCounted.new()
	var saved = STTManager.provider
	STTManager.provider = fake
	fake.listen()
	STTManager.hold_mic(&"a")
	_check("hold: releases the mic", fake._suspended and fake.releases == 1 and STTManager.mic_held())
	fake.resume()
	_check("hold: page visible again does not take the mic back", fake._suspended and fake.starts == 1)
	STTManager.hold_mic(&"b")
	STTManager.release_hold(&"a")
	_check("hold: one of two holds released keeps it off", fake._suspended and fake.starts == 1)
	STTManager.release_hold(&"a")
	_check("hold: releasing twice is harmless", fake._suspended and fake.starts == 1)
	STTManager.release_hold(&"b")
	_check("hold: last release resumes the wanted listen", not fake._suspended and fake.starts == 2
			and not STTManager.mic_held(), "starts=%d" % fake.starts)

	fake.stop()
	STTManager.hold_mic(&"a")
	STTManager.release_hold(&"a")
	_check("hold: nothing wanted, nothing starts", fake.starts == 2, "starts=%d" % fake.starts)
	STTManager.provider = saved
	fake.free()


func _native_hold() -> void:
	var provider := AndroidSTTProvider.new()
	var plugin := FakePlugin.new()
	provider.set("_plugin", plugin)
	var saved = STTManager.provider
	STTManager.provider = provider
	provider.listen()
	STTManager.hold_mic(&"pause")
	_check("native hold: stops the plugin", plugin.stops == 1)
	STTManager.notification(NOTIFICATION_APPLICATION_RESUMED)
	_check("native hold: app return while held stays off", plugin.listens == 1)
	STTManager.release_hold(&"pause")
	_check("native hold: release restarts the listen", plugin.listens == 2, "listens=%d" % plugin.listens)
	STTManager.provider = saved
	provider.free()


func _pause_menu_holds() -> void:
	var fake := CountingWebProvider.new()
	fake._recognition = RefCounted.new()
	var saved = STTManager.provider
	STTManager.provider = fake
	fake.listen()
	PauseMenu.show_pause_menu()
	_check("pause: opening the menu releases the mic", fake._suspended and STTManager.mic_held())
	PauseMenu.hide_pause_menu()
	_check("pause: closing it resumes the Mic toggle's listen", not fake._suspended and fake.starts == 2
			and not STTManager.mic_held(), "starts=%d" % fake.starts)
	PauseMenu.hide_pause_menu()
	_check("pause: closing again changes nothing", fake.starts == 2)
	STTManager.provider = saved
	fake.free()



func _dev_readout() -> void:
	var idle := PlayerHud.mic_debug_text('{"capturing":false,"tracks":0,"session":"ambient"}', false)
	_check("readout: released mic", idle == "mic ○ ambient", idle)
	var live := PlayerHud.mic_debug_text('{"capturing":true,"tracks":1,"session":"play-and-record"}', false)
	_check("readout: live mic", live == "mic ● 1 track play-and-record", live)
	var stray := PlayerHud.mic_debug_text('{"capturing":false,"tracks":2,"session":"auto"}', true)
	_check("readout: a leftover track still shows ●", stray == "mic ● 2 tracks auto (paused)", stray)
	_check("readout: no shell guard", PlayerHud.mic_debug_text("", false) == "mic ? (no focus guard)")
