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

static var _voices: Array[Dictionary] = []  ## Voices that speak LANGUAGE.
static var _choice := 0
static var _looked := false

static var _lengths := {}  ## Voice and word -> seconds the word takes, tail and all.
static var _seen := {}     ## Every word asked about, so a new voice can learn them too.
static var _waiting: Array[String] = []  ## Words still to learn.
static var _learning := ""  ## The word being said silently right now, or "".
static var _asked := 0      ## When it was asked for (ms).
static var _started := -1   ## When the voice began on it (ms), or -1.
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
	DisplayServer.tts_speak(text, _voices[_choice]["id"], volume, PITCH, RATE, 0, true)


## Says one [param word], cutting off whatever was still being said.
static func say(word: String, volume := VOLUME) -> void:
	if word.is_empty() or not _has_voice():
		return
	_set_aside()
	DisplayServer.tts_speak(word, _voices[_choice]["id"], volume, PITCH, RATE, 0, true)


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
	if _learning != "":
		var speaking := DisplayServer.tts_is_speaking()
		if _started < 0 and speaking:
			_started = now
		elif _started >= 0 and not speaking:
			if _cold:
				_cold = false
				_waiting.push_front(_learning)  # that one did not count: once more
			else:
				_lengths[_key(_learning)] = (now - _started) / 1000.0
			_learning = ""
		elif now - _asked > GIVE_UP * 1000.0:
			_learning = ""  # the voice never took it up, or never let go
		return
	if busy or _waiting.is_empty() or DisplayServer.tts_is_speaking():
		return
	_learning = _waiting.pop_front()
	_asked = now
	_started = -1
	DisplayServer.tts_speak(_learning, _voices[_choice]["id"], 0, PITCH, RATE, 0, false)


## Falls silent.
static func stop() -> void:
	if _has_voice():
		_set_aside()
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
