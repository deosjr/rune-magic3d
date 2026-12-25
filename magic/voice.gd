extends RefCounted
## Speaks spells aloud with the operating system's text-to-speech voices.
##
## A spell is spoken as one utterance, not rune by rune, so the voice shapes
## each name by its neighbours the way it would the words of a sentence.
##
## This is a prototype. The voices are whatever the machine has installed, so
## a spell sounds different on every computer, and on one with no voices (or
## in a headless run) nothing is heard. The system voice cannot be rendered
## to a clip ahead of time either: what is prepared in advance is the phrase,
## and the speaking happens at the cast.
##
## Needs audio/general/text_to_speech switched on in the project settings.

const VOLUME := 80  ## 0 to 100.
const PITCH := 0.8  ## 0 to 2; 1 is the voice's own pitch.
const RATE := 0.85  ## 1 is the voice's own pace.
const LANGUAGE := "en"
const FIRST_CHOICE := "Daniel"  ## Used if the machine has it; else its first voice.

static var _voices: Array[Dictionary] = []  ## Voices that speak LANGUAGE.
static var _choice := 0
static var _looked := false


## The names of a spell's runes as they are handed to the voice. Lower case,
## because a voice tends to spell out a short word in capitals letter by
## letter.
static func phrase(names: PackedStringArray) -> String:
	return " ".join(names).to_lower()


## Says [param text], cutting off whatever was still being said.
static func speak(text: String, volume := VOLUME) -> void:
	if text.is_empty() or not _has_voice():
		return
	DisplayServer.tts_speak(text, _voices[_choice]["id"], volume, PITCH, RATE, 0, true)


## The name of the voice in use, or "" if the machine has none.
static func voice_name() -> String:
	return _voices[_choice]["name"] if _has_voice() else ""


## Switches to the machine's next voice and returns its name.
static func next_voice() -> String:
	if not _has_voice():
		return ""
	_choice = (_choice + 1) % _voices.size()
	return voice_name()


static func _has_voice() -> bool:
	if not _looked:
		_looked = true
		if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
			for voice in DisplayServer.tts_get_voices():
				if str(voice["language"]).begins_with(LANGUAGE):
					_voices.append(voice)
		for i in _voices.size():
			if _voices[i]["name"] == FIRST_CHOICE:
				_choice = i
				break
	return not _voices.is_empty()
