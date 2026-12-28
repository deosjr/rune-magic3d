extends RefCounted
## Speaks spells aloud with the operating system's text-to-speech voices.
##
## A spell is said one rune at a time, at the voice's own pace, and the
## voice sets the pace of the cast: a rune takes as long as its name takes
## to say. A long name makes a rune slow, a short one makes it quick. How
## long a name takes cannot be told from its letters, so each is learned by
## having the voice say it once, silently, when a spell that uses it is
## written or a rune is renamed. Until a name has been learned its length is
## guessed from its letters.
##
## Everything handed to the voice has a number of its own, and the voice
## reports by that number when it starts on it, finishes it or is cut off.
## A name's length is taken from those reports for its own silent saying
## and no other, and no name is learned while a word said out loud is still
## sounding. Asking the voice whether it is speaking is not enough: it says
## no while the last word of a spell is still dying away, and a name begun
## then used to be timed by that word's end.
##
## This is a prototype. The voices are whatever the machine has installed, so
## a spell sounds different, and takes a different time, on every computer.
## On one with no voices (or in a headless run) nothing is heard and every
## length is the guess.
##
## Needs audio/general/text_to_speech switched on in the project settings.

const VOLUME := 80  ## 0 to 100.
const PITCH := 0.8  ## 0 to 2; 1 is the voice's own pitch.
const RATE := 1.0   ## 1 is the voice's own pace. Names are learned and said at this one rate.
const LANGUAGE := "en"
const FIRST_CHOICE := "Daniel"  ## Used if the machine has it; else its first voice.

const TAIL := 0.15  ## Silence the voice leaves after a word (s), measured. The next word cuts it short.
const SHORTEST := 0.2  ## No name is over sooner than this (s).
const GIVE_UP := 4.0  ## How long to wait on a word being learned before letting it go (s).
const FORGET := 5.0   ## How long a word said out loud is waited for, if the voice never reports its end (s).

static var muted := false  ## Whether what is said out loud is said at no volume: for timing it without the noise.

static var _voices: Array[Dictionary] = []  ## Voices that speak LANGUAGE.
static var _choice := 0
static var _looked := false

static var _lengths := {}  ## Voice and word -> seconds the word takes, tail and all.
static var _seen := {}     ## Every word asked about, so a new voice can learn them too.
static var _waiting: Array[String] = []  ## Words still to learn.
static var _learning := ""  ## The word being said silently right now, or "".
static var _learning_id := -1  ## The number that saying of it was handed to the voice under.
static var _asked := 0      ## When it was asked for (ms).
static var _started := -1   ## When the voice began on it (ms), or -1.
static var _last_id := 0    ## The number of the last thing handed to the voice.
static var _aloud := {}     ## Words said out loud that the voice has not reported the end of: number -> when asked (ms).
static var _hooked := false  ## Whether the voice has been told where to report.
static var _cold := true    ## Whether the voice has yet to say anything: its first word comes out slow.


## The names of a spell's runes as they are handed to the voice. Lower case,
## because a voice tends to spell out a short word in capitals letter by
## letter.
static func phrase(names: PackedStringArray) -> String:
	return " ".join(names).to_lower()


## Says [param text], cutting off whatever was still being said.
static func speak(text: String, volume := VOLUME) -> void:
	if text.is_empty() or not _has_voice():
		return
	_set_aside()
	_aloud[_hand_over(text, 0 if muted else volume, true)] = Time.get_ticks_msec()


## Says one [param word], cutting off whatever was still being said.
static func say(word: String, volume := VOLUME) -> void:
	if word.is_empty() or not _has_voice():
		return
	_set_aside()
	_aloud[_hand_over(word, 0 if muted else volume, true)] = Time.get_ticks_msec()


## Hands something to the voice and returns the number it goes under.
static func _hand_over(text: String, volume: int, cutting_off: bool) -> int:
	if not _hooked:
		_hooked = true
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_STARTED, _on_started)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _on_ended)
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _on_cut_off)
	_last_id += 1
	DisplayServer.tts_speak(text, _voices[_choice]["id"], volume, PITCH, RATE, _last_id, cutting_off)
	return _last_id


static func _on_started(id: int) -> void:
	if id == _learning_id:
		_started = Time.get_ticks_msec()


static func _on_ended(id: int) -> void:
	_aloud.erase(id)
	if id != _learning_id:
		return
	if _started >= 0:
		if _cold:
			_cold = false
			_waiting.push_front(_learning)  # that one did not count: once more
		else:
			_lengths[_key(_learning)] = (Time.get_ticks_msec() - _started) / 1000.0
	else:
		_waiting.push_front(_learning)  # it was never seen to start
	_learning = ""
	_learning_id = -1


static func _on_cut_off(id: int) -> void:
	_aloud.erase(id)
	if id == _learning_id:
		_set_aside()


## How long [param word] takes to say (s), up to where the voice falls
## silent after it. This is how long a rune by that name takes to cast.
static func time_of(word: String) -> float:
	return maxf(length_of(word) - TAIL, SHORTEST)


## How long the voice takes over [param word] (s), the silence after it
## included: as learned, or else a guess from its letters.
static func length_of(word: String) -> float:
	return _lengths.get(_key(word), 0.42 + 0.065 * word.length())


## Whether the length of [param word] has been learned from the voice.
static func knows(word: String) -> bool:
	return _lengths.has(_key(word))


## Asks for these words to be learned. They are said silently, one at a
## time, as [method tick] is called.
static func learn(words: PackedStringArray) -> void:
	for word in words:
		_seen[word] = true
		if not knows(word) and not word in _waiting and word != _learning:
			_waiting.append(word)


## Goes on learning words, a step at a time. Call it every frame;
## [param busy] while something is being said out loud.
static func tick(busy: bool) -> void:
	if not _has_voice():
		_waiting.clear()
		return
	var now := Time.get_ticks_msec()
	for id: int in _aloud.keys():
		if now - _aloud[id] > FORGET * 1000.0:
			_aloud.erase(id)  # the voice never said it was done with that one
	if _learning != "":
		if now - _asked > GIVE_UP * 1000.0:
			_learning = ""  # the voice never took it up, or never let go
			_learning_id = -1
		return
	if busy or _waiting.is_empty() or not _aloud.is_empty():
		return  # a word said out loud is still sounding: its end must not be taken for this one's
	_learning = _waiting.pop_front()
	_asked = now
	_started = -1
	_learning_id = _hand_over(_learning, 0, false)


## Falls silent.
static func stop() -> void:
	if _has_voice():
		_set_aside()
		_aloud.clear()
		DisplayServer.tts_stop()


## The name of the voice in use, or "" if the machine has none.
static func voice_name() -> String:
	return _voices[_choice]["name"] if _has_voice() else ""


## Switches to the machine's next voice and returns its name.
static func next_voice() -> String:
	if not _has_voice():
		return ""
	_set_aside()
	_cold = true
	_choice = (_choice + 1) % _voices.size()
	learn(PackedStringArray(_seen.keys()))  # this voice has its own lengths
	return voice_name()


## Puts the word being learned back in line: it is about to be cut off.
static func _set_aside() -> void:
	if _learning != "":
		_waiting.push_front(_learning)
		_learning = ""
		_learning_id = -1


static func _key(word: String) -> String:
	return ("%s|%s" % [_voices[_choice]["id"], word]) if _has_voice() else word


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
