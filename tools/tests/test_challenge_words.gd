extends Node
## The speech card's word highlighting: PhoneticMatcher.match_words and the
## PlayerHud card (target big and bold, heard words with the match highlighted).

var passes := 0
var failures := 0


func _check(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS ", name)
	else:
		failures += 1
		print("FAIL ", name, (" — " + detail) if detail != "" else "")


func _words(text: String) -> PackedStringArray:
	return text.split(" ", false)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	_test_matcher()
	_test_card()
	print("RESULT passes=%d failures=%d" % [passes, failures])
	get_tree().quit(1 if failures else 0)


func _test_matcher() -> void:
	var m := PhoneticMatcher.match_words(_words("um the Garden, is nice"), _words("garden"))
	_check("match: the target inside noise", m["span"] == Vector2i(2, 1), str(m["span"]))
	_check("match: only that word is a hit", m["heard_hits"] == [false, false, true, false, false], str(m["heard_hits"]))
	m = PhoneticMatcher.match_words(_words("blue gardn dog"), _words("garden"))
	_check("match: a near miss still counts (fuzzy)", m["span"] == Vector2i(1, 1), str(m["span"]))
	m = PhoneticMatcher.match_words(_words("cat dog"), _words("garden"))
	_check("match: no match, no span", m["span"] == Vector2i(-1, 0) and m["target_hits"] == [false])
	m = PhoneticMatcher.match_words(_words("uh big red apple yes"), _words("big red apple"))
	_check("match: a sentence in noise", m["span"] == Vector2i(1, 3), str(m["span"]))
	m = PhoneticMatcher.match_words(_words("big apple"), _words("big red apple"))
	_check("match: which target words were heard", m["target_hits"] == [true, false, true] and m["span"].x == -1,
		"%s %s" % [m["target_hits"], m["span"]])
	m = PhoneticMatcher.match_words(_words("big ! red apple"), _words("big red apple"))
	_check("match: punctuation words are skipped, the span covers them", m["span"] == Vector2i(0, 4), str(m["span"]))
	_check("match: the same bar as acceptance",
		PhoneticMatcher.transcript_contains_fuzzy("um the garden is nice", "garden"))


func _test_card() -> void:
	PlayerHud.show_speech_challenge("garden")
	var target: RichTextLabel = PlayerHud.speech_challenge_label
	var heard: RichTextLabel = PlayerHud.live_transcript_label
	_check("card: the target is shown big and bold", target.get_parsed_text().contains("garden")
		and target.text.contains("[b]") and target.text.contains("font_size=34"), target.text)
	_check("card: nothing heard yet, no heard line", not heard.visible)
	PlayerHud.update_live_transcript("um the garden is nice")
	_check("card: the heard line shows", heard.visible and heard.get_parsed_text().contains("um the"), heard.get_parsed_text())
	_check("card: the match is highlighted", heard.text.contains("[bgcolor=%s]" % PlayerHud.SPAN_BG)
		and heard.text.contains(" garden "), heard.text)
	_check("card: the target word turns green once heard", target.text.contains("[color=%s]garden" % PlayerHud.WORD_HIT), target.text)
	_check("card: still coming in", heard.get_parsed_text().begins_with("Hearing:"), heard.get_parsed_text())
	PlayerHud.update_live_transcript("cat [b]dog")
	_check("card: no match, no highlight", not heard.text.contains("bgcolor"))
	_check("card: player text can't inject tags", heard.get_parsed_text().contains("[b]dog"), heard.get_parsed_text())
	PlayerHud.show_feedback(false)
	_check("card: after a miss it says what it heard", heard.get_parsed_text().begins_with("I heard:"), heard.get_parsed_text())
	PlayerHud.show_speech_challenge("the big red apple is here")
	_check("card: a sentence uses a smaller size", target.text.contains("font_size=22"), target.text)
	_check("card: a new challenge clears the heard line", not heard.visible)
	PlayerHud.hide_speech_challenge()
