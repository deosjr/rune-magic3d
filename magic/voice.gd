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
## A voice does not only say a word: it leaves a silence before and after
## it, and how much differs a great deal from one voice and one operating
## system to the next. A rune should take as long as its name sounds, not as
## long as the voice is busy with it, so that silence is measured for each
## voice too: it says one word once and then twice in a row, silently. The
## second saying is longer by one word and nothing else, so what the first
## has over that is the silence round a word. See [method tail].
##
## Rune names are said by an English voice. A few names it would say wrong
## as they are written are handed to it spelled another way: "beh" and "leh"
## as "bay" and "lay". See SAID_AS. A German voice was tried in place of
## this (it reads those two right as they are): to try it again, put "de"
## first in LANGUAGES.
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
const LANGUAGES: Array[String] = ["en"]  ## The languages a voice may speak, the one wanted most first.
const FIRST_CHOICE := {"de": "Anna", "en": "Daniel"}  ## The voice used for each, if the machine has it; else its first of that language.
## How a name is spelled for a voice of a language that would not say it
## right as it is written: language -> name -> what the voice is handed.
const SAID_AS := {"en": {"beh": "bay", "leh": "lay"}}

const TAIL := 0.15  ## Silence a voice is taken to leave after a word (s), until its own has been measured.
const PROBE := "abracadabra"  ## The word a voice says once and twice over to show the silence it leaves.
const TWICE := PROBE + " " + PROBE
const STRETCH := 0.1  ## How much longer a voice draws out a long word that ends what it says (s), about.
const LONGEST_TAIL := 1.5  ## No voice is believed to leave more silence than this (s).
const LONGEST_LEAD := 0.5  ## Nor to wait longer than this before it begins (s).
const SHORTEST := 0.2  ## No name is over sooner than this (s).
const GIVE_UP := 4.0  ## How long to wait on a word being learned before letting it go (s).
const FORGET := 5.0   ## How long a word said out loud is waited for, if the voice never reports its end (s).

static var muted := false  ## Whether what is said out loud is said at no volume: for timing it without the noise.

static var _voices: Array[Dictionary] = []  ## Voices that speak the language in use.
static var _language := ""  ## The language in use: the first of LANGUAGES the machine has a voice for.
static var _choice := 0
static var _looked := false

static var _lengths := {}  ## Voice and word -> seconds the voice is busy with the word, silence and all.
static var _leads := {}    ## Voice and word -> seconds before the voice began on the word itself, where it said.
static var _seen := {}     ## Every word asked about, so a new voice can learn them too.
static var _waiting: Array[String] = []  ## Words still to learn.
static var _learning := ""  ## The word being said silently right now, or "".
static var _learning_id := -1  ## The number that saying of it was handed to the voice under.
static var _asked := 0      ## When it was asked for (ms).
static var _started := -1   ## When the voice began on it (ms), or -1.
static var _begun := -1     ## When the voice came to its first word (ms), or -1 if it has not said.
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
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_BOUNDARY, _on_word)
	_last_id += 1
	DisplayServer.tts_speak(as_said(text), _voices[_choice]["id"], volume, PITCH, RATE, _last_id, cutting_off)
	return _last_id


## What the voice in use is handed to say [param text]: the same, but for
## the names its language would say wrong as they are written.
static func as_said(text: String) -> String:
	var spelled: Dictionary = SAID_AS.get(_language, {})
	if spelled.is_empty():
		return text
	var words := text.split(" ")
	for i in words.size():
		words[i] = spelled.get(words[i], words[i])
	return " ".join(words)


static func _on_started(id: int) -> void:
	if id == _learning_id:
		_started = Time.get_ticks_msec()


## The voice has come to a word of what it is saying. Not every voice says.
static func _on_word(_at: int, id: int) -> void:
	if id == _learning_id and _started >= 0 and _begun < 0:
		_begun = Time.get_ticks_msec()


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
			if _begun >= 0:
				_leads[_key(_learning)] = (_begun - _started) / 1000.0
			if _learning in [PROBE, TWICE] and knows(PROBE) and knows(TWICE):
				print("Voice: %s leaves %.2f s of silence after a word (the probe once %.2f s, twice %.2f s, begun after %.2f s)" % [
						voice_name(), tail(), _lengths[_key(PROBE)], _lengths[_key(TWICE)], _lead()])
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
	return maxf(length_of(word) - (tail() if knows(word) else TAIL), SHORTEST)


## The silence this voice leaves after a word (s): what is taken off the
## time it is busy with a name to find how long the name sounds. The next
## word cuts it short.
##
## Measured from the probe word. Said once, the voice is busy for the wait
## before it, the word, and the silence after. Said twice in a row it is
## busy for one more word and nothing else. So once, less the difference,
## is the wait and the silence together, and a little over: a voice draws
## out the word that ends what it says, and that stretch is the word's own.
## The wait before is taken off where the voice says when it comes to its
## first word; where it does not, it counts as silence after, and a name is
## cut that much short. Until the probe has been said, a fixed guess.
static func tail() -> float:
	if not (knows(PROBE) and knows(TWICE)):
		return TAIL
	var once: float = _lengths[_key(PROBE)]
	var one_word: float = _lengths[_key(TWICE)] - once
	return clampf(once - one_word - _lead() - STRETCH, 0.0, LONGEST_TAIL)


## How long this voice waits before it begins on a word (s), if it says.
static func _lead() -> float:
	return clampf(_leads.get(_key(PROBE), 0.0), 0.0, LONGEST_LEAD)


## How long the voice takes over [param word] (s), the silence after it
## included: as learned, or else a guess from its letters.
static func length_of(word: String) -> float:
	return _lengths.get(_key(word), 0.42 + 0.065 * word.length())


## Whether the length of [param word] has been learned from the voice.
static func knows(word: String) -> bool:
	return _lengths.has(_key(word))


## Asks for these words to be learned. They are said silently, one at a
## time, as [method tick] is called: the probe first, if this voice has
## not said it yet.
static func learn(words: PackedStringArray) -> void:
	if _has_voice():
		for probe: String in [TWICE, PROBE]:
			if not knows(probe) and not probe in _waiting and probe != _learning:
				_waiting.push_front(probe)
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
	_begun = -1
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
			var all := DisplayServer.tts_get_voices()
			for language in LANGUAGES:
				for voice in all:
					if str(voice["language"]).begins_with(language):
						_voices.append(voice)
				if not _voices.is_empty():
					_language = language
					break
		for i in _voices.size():
			if _voices[i]["name"] == FIRST_CHOICE.get(_language, ""):
				_choice = i
				break
	return not _voices.is_empty()
