using Godot;
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Threading;
using Vosk;

/// <summary>
/// Hears spoken words, with the Vosk speech recogniser, offline.
///
/// It is told which words to listen for and hears nothing else: whatever is
/// said comes out as a row of those words, or as "[unk]" where it could make
/// out none of them. It only knows words in its model's dictionary, so a word
/// has to be asked about with Knows before it is listened for.
///
/// The listening is done on a thread of its own. Everything here is called
/// from the game's thread and returns at once: Begin, then Hear with sound as
/// it comes, then End; HeardSoFar while it goes on, and Heard once IsDone.
///
/// A spike: this is the only C# in the game, there because Vosk comes as a
/// C# package. The game does without it where it has not been built.
/// </summary>
public partial class Ear : RefCounted
{
	public const int Rate = 16000;  // What the recogniser wants to be given (Hz).
	public const string Unknown = "[unk]";

	private readonly BlockingCollection<Action> _work = new();
	private Thread _thread;
	private Model _model;
	private VoskRecognizer _recognizer;
	private readonly List<Godot.Collections.Dictionary> _words = new();  // Of the stretches finished so far.

	private volatile bool _ready;
	private volatile string _error = "";
	private volatile string _soFar = "";
	private volatile Godot.Collections.Array _heard;
	private volatile int _listening;  // Counts Begins, so sound sent for an earlier one is dropped.

	// Bringing the game's sound down to Rate, kept from one Hear to the next.
	private double _sum;
	private int _count;
	private double _phase;

	private static bool _found;  // Whether Vosk has been told where its own library is.

	// Vosk's library of machine code is put beside the game's C# when that is
	// built, and the engine does not look there for it by itself.
	private static void FindLibrary()
	{
		if (_found)
			return;
		_found = true;
		NativeLibrary.SetDllImportResolver(typeof(Model).Assembly, (name, assembly, search) =>
		{
			var file = RuntimeInformation.IsOSPlatform(OSPlatform.Windows) ? "libvosk.dll"
				: RuntimeInformation.IsOSPlatform(OSPlatform.OSX) ? "libvosk.dylib" : "libvosk.so";
			foreach (var folder in new[] {
				Path.GetDirectoryName(assembly.Location),
				Path.GetDirectoryName(typeof(Ear).Assembly.Location),
				AppContext.BaseDirectory })
			{
				if (string.IsNullOrEmpty(folder))
					continue;
				var path = Path.Combine(folder, file);
				if (File.Exists(path) && NativeLibrary.TryLoad(path, out var handle))
					return handle;
			}
			return IntPtr.Zero;
		});
	}

	/// <summary>Loads the model in the folder at <paramref name="path"/>, off the game's thread.</summary>
	public void Open(string path)
	{
		if (_thread != null)
			return;
		FindLibrary();
		_thread = new Thread(() =>
		{
			try
			{
				Vosk.Vosk.SetLogLevel(-1);
				_model = new Model(path);
				_ready = true;
			}
			catch (Exception e)
			{
				_error = e.GetType().Name + ": " + e.Message;
				return;
			}
			foreach (var job in _work.GetConsumingEnumerable())
			{
				try { job(); }
				catch (Exception e) { _error = e.GetType().Name + ": " + e.Message; }
			}
			_recognizer?.Dispose();
			_model.Dispose();
		})
		{ IsBackground = true, Name = "Ear" };
		_thread.Start();
	}

	/// <summary>Stops listening for good.</summary>
	public void Close()
	{
		if (_thread == null || _work.IsAddingCompleted)
			return;
		_work.CompleteAdding();
		_thread.Join(2000);
	}

	public bool IsReady() => _ready;

	/// <summary>What went wrong, if anything did.</summary>
	public string Error() => _error;

	/// <summary>Whether <paramref name="word"/> is in the model's dictionary, and so can be listened for.</summary>
	public bool Knows(string word)
	{
		return _ready && word.Length > 0 && _model.FindWord(word.ToLowerInvariant()) >= 0;
	}

	/// <summary>Starts listening for these words and no others.</summary>
	public void Begin(string[] words)
	{
		if (!_ready)
			return;
		var grammar = new List<string>(words) { Unknown };
		var json = JsonSerializer.Serialize(grammar);
		Interlocked.Increment(ref _listening);
		_sum = 0.0;
		_count = 0;
		_phase = 0.0;
		_soFar = "";
		_heard = null;
		_work.Add(() =>
		{
			_recognizer?.Dispose();
			_recognizer = new VoskRecognizer(_model, Rate, json);
			_recognizer.SetWords(true);
			_words.Clear();
		});
	}

	/// <summary>Gives it sound as the game has it: frames of left and right at <paramref name="mixRate"/> a second.</summary>
	public void Hear(Vector2[] frames, float mixRate)
	{
		if (!_ready || frames.Length == 0)
			return;
		var samples = new List<short>(frames.Length * Rate / (int)mixRate + 2);
		foreach (var frame in frames)
		{
			_sum += (frame.X + frame.Y) * 0.5;
			_count += 1;
			_phase += Rate;
			if (_phase >= mixRate)
			{
				_phase -= mixRate;
				samples.Add((short)Math.Clamp(_sum / _count * 32767.0, -32768.0, 32767.0));
				_sum = 0.0;
				_count = 0;
			}
		}
		HearSamples(samples.ToArray());
	}

	/// <summary>Gives it sound already at Rate: 16-bit samples, low byte first, one channel.</summary>
	public void HearPcm(byte[] pcm)
	{
		var samples = new short[pcm.Length / 2];
		Buffer.BlockCopy(pcm, 0, samples, 0, samples.Length * 2);
		HearSamples(samples);
	}

	private void HearSamples(short[] samples)
	{
		if (!_ready || samples.Length == 0)
			return;
		var listening = _listening;
		_work.Add(() =>
		{
			if (listening != _listening || _recognizer == null)
				return;
			if (_recognizer.AcceptWaveform(samples, samples.Length))
				Keep(_recognizer.Result());  // it heard a silence: that stretch is settled
			var said = Said(_recognizer.PartialResult(), "partial");
			if (said.Length > 0)
				_soFar = said;  // it goes blank for a moment at a silence
		});
	}

	/// <summary>Tells it that was all. Heard has the words once IsDone.</summary>
	public void End()
	{
		if (!_ready)
			return;
		var listening = _listening;
		_work.Add(() =>
		{
			if (listening != _listening || _recognizer == null)
				return;
			Keep(_recognizer.FinalResult());
			var heard = new Godot.Collections.Array();
			foreach (var word in _words)
				heard.Add(word);
			_soFar = Said("", "");
			_heard = heard;
		});
	}

	/// <summary>The words made out up to now, with a space between. They can still change.</summary>
	public string HeardSoFar() => _soFar;

	public bool IsDone() => _heard != null;

	/// <summary>
	/// What was heard, in order: for each word a dictionary of "word", "start" and "end"
	/// (s from Begin) and "conf" (0 to 1, how sure it was). Empty until IsDone.
	/// </summary>
	public Godot.Collections.Array Heard() => _heard ?? new Godot.Collections.Array();

	// Adds the words of a finished stretch.
	private void Keep(string result)
	{
		using var doc = JsonDocument.Parse(result);
		if (!doc.RootElement.TryGetProperty("result", out var words))
			return;
		foreach (var word in words.EnumerateArray())
		{
			_words.Add(new Godot.Collections.Dictionary
			{
				{ "word", word.GetProperty("word").GetString() },
				{ "start", word.GetProperty("start").GetDouble() },
				{ "end", word.GetProperty("end").GetDouble() },
				{ "conf", word.GetProperty("conf").GetDouble() },
			});
		}
	}

	// The settled words and then the unsettled ones of a partial result.
	private string Said(string result, string key)
	{
		var said = new List<string>();
		foreach (var word in _words)
			said.Add((string)word["word"]);
		if (result.Length > 0)
		{
			using var doc = JsonDocument.Parse(result);
			if (doc.RootElement.TryGetProperty(key, out var text) && text.GetString().Length > 0)
				said.Add(text.GetString());
		}
		return string.Join(" ", said);
	}
}
