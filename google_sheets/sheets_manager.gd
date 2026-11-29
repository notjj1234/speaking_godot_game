# sheets_manager.gd

extends Node

const API_URL = "YOUR APP SCRIPT URL"

signal sentences_loaded(sentences)
signal words_loaded(words)

var _warned_unconfigured := false


## False until API_URL is a real Apps Script address. Requesting the placeholder
## only logged "Invalid URL scheme" engine errors on every launch and word save;
## WordTracker already falls back to the local sentence list.
func _is_configured() -> bool:
	if API_URL.begins_with("https://"):
		return true
	if not _warned_unconfigured:
		_warned_unconfigured = true
		print("[INFO] Google Sheets URL not set — using local sentences, not syncing progress.")
	return false

# ✅ Fetch both sentences and words from Google Sheets
func fetch_sentences_and_words():
	if not _is_configured():
		return
	var http = HTTPRequest.new()
	add_child(http)

	var request_url = API_URL + "?action=get_sentences_and_words"

	# ✅ Prevent duplicate listeners
	if http.request_completed.is_connected(_on_sentences_and_words_received):
		http.request_completed.disconnect(_on_sentences_and_words_received)
	
	http.request_completed.connect(_on_sentences_and_words_received.bind(http))
	var error = http.request(request_url)

	if error != OK:
		print("[ERROR] Failed to request sentences and words:", error)
		http.queue_free()  # no request_completed will come to free it
	else:
		print("[INFO] Requesting sentences and words from Google Sheets...")

# ✅ Handle response for sentences & words fetch
func _on_sentences_and_words_received(result, response_code, headers, body, http):
	print("[DEBUG] Sentences & Words Response Code:", response_code)

	if response_code == 200:
		var response = JSON.parse_string(body.get_string_from_utf8())
		if response:
			if response.has("sentences"):
				emit_signal("sentences_loaded", response["sentences"])
				print("[INFO] Loaded sentences from Google Sheets:", response["sentences"])
			if response.has("words"):
				emit_signal("words_loaded", response["words"])
				print("[INFO] Loaded words from Google Sheets:", response["words"])
		else:
			print("[ERROR] Invalid response format:", response)
	else:
		print("[ERROR] Failed to fetch sentences and words! Response code:", response_code)

	# ✅ Free HTTPRequest node
	http.queue_free()


# ✅ Save a sentence to Google Sheets
func save_sentence_entry(sentence: String, count: int, device_id: String = "Unknown", device_name: String = "Unknown Device"):
	if not _is_configured():
		return
	var http = HTTPRequest.new()
	add_child(http)

	var data = {
		"action": "save_sentence_entry",
		"sentence": sentence,
		"count": count,  
		"device_id": device_id,
		"device_name": device_name
	}
	
	var json = JSON.stringify(data)
	var headers = ["Content-Type: application/json"]

	# ✅ Prevent duplicate listeners
	if http.request_completed.is_connected(_on_request_completed):
		http.request_completed.disconnect(_on_request_completed)
	
	http.request_completed.connect(_on_request_completed.bind(http))
	var error = http.request(API_URL, headers, HTTPClient.METHOD_POST, json)

	if error != OK:
		print("[ERROR] Failed to send sentence request:", error)
		http.queue_free()  # no request_completed will come to free it
	else:
		print("[INFO] Sent sentence to Google Sheets:", sentence)

# ✅ Save a word to Google Sheets
func save_word_entry(word: String, count: int, device_id: String = "Unknown", device_name: String = "Unknown Device"):
	if not _is_configured():
		return
	var http = HTTPRequest.new()
	add_child(http)

	var data = {
		"action": "save_word_entry",
		"word": word,
		"count": count,  
		"device_id": device_id,
		"device_name": device_name
	}
	
	var json = JSON.stringify(data)
	var headers = ["Content-Type: application/json"]

	# ✅ Prevent duplicate listeners
	if http.request_completed.is_connected(_on_request_completed):
		http.request_completed.disconnect(_on_request_completed)
	
	http.request_completed.connect(_on_request_completed.bind(http))
	var error = http.request(API_URL, headers, HTTPClient.METHOD_POST, json)

	if error != OK:
		print("[ERROR] Failed to send word request:", error)
		http.queue_free()  # no request_completed will come to free it
	else:
		print("[INFO] Sent word to Google Sheets:", word)

# ✅ Handle response and free request node
## Logs only the outcome: the request and response carry the device id and name.
func _on_request_completed(result, response_code, headers, body, http):
	var parsed_response = JSON.parse_string(body.get_string_from_utf8())
	if response_code == 200 and parsed_response != null:
		print("[INFO] Google Sheets saved the entry.")
	else:
		print("[ERROR] Google Sheets save failed. Response code:", response_code)

	# ✅ Free HTTPRequest node
	http.queue_free()
