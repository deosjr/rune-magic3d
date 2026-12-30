extends Node
## Hears a spell said into the microphone, so that it can be cast by saying
## it. A spike, to find out how well rune names are told apart.
##
## The hearing itself is done by the Vosk speech recogniser (voice/Ear.cs),
## which works offline from a model in voice/model. It is told which words
## to listen for, and whatever is said comes out as a row of those words,
## with "[unk]" where it could make out none of them. So it never hears a
## word that is no rune; it hears the wrong rune instead, or none.
##
## It only knows the words in its model's dictionary. A rune name that is
## in there is listened for as it is. SOUNDS_LIKE gives other words in the
## dictionary that a name is listened for as well, or instead where the
## name itself is not in there. A name with neither cannot be said. See
## [method heard_as].
##
## What it is to listen for is given to [method begin] as a dictionary from
## each word to what that word stands for. Sound goes to the recogniser as it
## comes, [method end] says that was all, and [signal heard] follows a
## moment later with what was made out.
##
## Without the C# part built, or without the model, nothing here does
## anything and [member why_not] says which it is.

const EAR := "res://voice/Ear.cs"
const MODEL := "res://voice/model/vosk-model-small-en-us-0.15"
const BUS := &"Ear"
const UNKNOWN := "[unk]"  ## What the recogniser gives for a sound that is none of its words.
const LINGER := 0.4  ## How long it listens on after you stop (s): the end of the last word is still on its way.

## Words in the recogniser's dictionary that sound like a name, for names
## that are not in it (beh, leh, unk) or that it has with another sound than
## the name may be said with (mu, which it has as "moo"). Any of them is
## heard as the name. Found by having synthetic voices say the names: a
## guess at how a person says them. Beh and leh are said with a long e, as
## "bay" and "lay".
const SOUNDS_LIKE := {
	"beh": ["bay"],
	"leh": ["lay"],
	"unk": ["hunk", "monk"],
	"mu": ["mew"],
}

## Emitted when what was said has been made out: a dictionary for each
## word, with "word" as the recogniser has it, "item" as what that stands
## for (&"" for a sound it could not place), "conf" as how sure it was (0 to
## 1) and "start" and "end" in seconds from when listening began.
signal heard(words: Array[Dictionary])

var listening := false  ## Between begin and end.
var why_not := ""       ## Why nothing can be heard, if nothing can.
var recording: AudioStream  ## Played into the ear in place of the microphone, when set: for trying it without one.

var _ear: RefCounted
var _vocabulary := {}  ## Word listened for -> what it stands for.
var _capture: AudioEffectCapture
var _source: AudioStreamPlayer
var _session := 0  ## Counts begins, so an end that was overtaken knows it.
var _lingering := false  ## Listening on for a moment after the end.
var _awaited := false  ## Whether the recogniser has been told that was all, and its answer is due.


func _ready() -> void:
	_open_ear()
	if _ear != null:
		_open_bus()


func _exit_tree() -> void:
	if _ear != null:
		_ear.Close()


## Whether a spell can be said right now. Not for the first moment of the
## game: the model takes a second or so to load.
func can_hear() -> bool:
	return _ear != null and _ear.IsReady()


## The words listened for when a rune goes by [param given]: the name
## itself if the recogniser has it, and what sounds like it. If that is
## none, the rune cannot be said.
func heard_as(given: String) -> PackedStringArray:
	var words := PackedStringArray()
	if not can_hear():
		return words
	var word := given.strip_edges().to_lower()
	if _ear.Knows(word):
		words.append(word)
	for like: String in SOUNDS_LIKE.get(word, []):
		if _ear.Knows(like) and not like in words:
			words.append(like)
	return words


## Starts listening for the words of [param vocabulary], which gives what
## each stands for. Whatever was being listened to is dropped.
func begin(vocabulary: Dictionary) -> void:
	if not can_hear():
		return
	_session += 1
	_lingering = false
	_awaited = false
	_vocabulary = vocabulary.duplicate()
	_ear.Begin(PackedStringArray(_vocabulary.keys()))
	_capture.clear_buffer()
	listening = true
	if recording != null:
		_source.stream = recording
		_source.play()


## Stops listening. What was said follows as [signal heard] once the last
## of it has been made out.
func end() -> void:
	if not listening:
		return
	listening = false
	_lingering = true
	var session := _session
	await get_tree().create_timer(LINGER).timeout
	if session != _session:
		return  # listening again already
	_pass_on()
	_lingering = false
	_ear.End()
	_awaited = true


## What has been made out so far of what is being said, as what each word
## stands for. It can still change.
func so_far() -> Array[StringName]:
	var items: Array[StringName] = []
	if _ear != null:
		for word: String in _ear.HeardSoFar().split(" ", false):
			items.append(_vocabulary.get(word, &""))
	return items


## Whether what was said is still being made out.
func busy() -> bool:
	return listening or _lingering or _awaited


## Gives the recogniser sound that is ready made, in place of what the
## microphone hears: 16-bit samples at 16 kHz, one channel. For trying it.
func hear_pcm(pcm: PackedByteArray) -> void:
	if can_hear():
		_ear.HearPcm(pcm)


func _process(_delta: float) -> void:
	if _ear == null:
		return
	if listening or _lingering:
		_pass_on()
	if _awaited and _ear.IsDone():
		_awaited = false
		var words: Array[Dictionary] = []
		for said: Dictionary in _ear.Heard():
			said["item"] = _vocabulary.get(said["word"], &"")
			words.append(said)
		heard.emit(words)
	if _ear.Error() != "" and why_not == "":
		why_not = _ear.Error()
		push_warning("Hearing: " + why_not)


## Hands the recogniser the sound that has come in since last time.
func _pass_on() -> void:
	var frames := _capture.get_frames_available()
	if frames > 0:
		_ear.Hear(_capture.get_buffer(frames), AudioServer.get_mix_rate())


func _open_ear() -> void:
	var model := ProjectSettings.globalize_path(MODEL)
	if not ClassDB.class_exists(&"CSharpScript"):
		# The standard Godot cannot run C# at all, and does not even see the script.
		why_not = "this is the standard Godot, and hearing needs the .NET version"
	elif not FileAccess.file_exists(EAR):
		why_not = "voice/Ear.cs is missing"
	elif not DirAccess.dir_exists_absolute(model):
		why_not = "no model at " + MODEL
	else:
		var script: Script = load(EAR)
		if script == null or not script.can_instantiate():
			why_not = "the C# part has not been built"
		else:
			_ear = script.new()
			_ear.Open(model)
	if why_not != "":
		print("Hearing: spells cannot be said, ", why_not)


## A bus of its own that nothing is heard from, with the microphone playing
## into it and a tap that hands on what goes by.
func _open_bus() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		bus = AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_mute(bus, true)
		var tap := AudioEffectCapture.new()
		tap.buffer_length = 1.0
		AudioServer.add_bus_effect(bus, tap)
	_capture = AudioServer.get_bus_effect(bus, 0)
	_source = AudioStreamPlayer.new()
	_source.bus = BUS
	add_child(_source)
	# No microphone where no sound comes out either (a run without a window).
	if AudioServer.get_driver_name() != "Dummy":
		_source.stream = AudioStreamMicrophone.new()
		_source.play()
