# rune-magic3d

A first-person puzzle game prototype in which magic is a programming language:
spells are rows of runes, and the world is what runs them.

## What you need

| | |
|---|---|
| **Godot 4.7.1, .NET version** | The download called "Godot Engine - .NET" from [godotengine.org](https://godotengine.org/download). The game has not been tried with the standard version. |
| **.NET 8 SDK** | Only for voice casting. |
| **A microphone** | Only for voice casting. |

The game itself needs nothing else: open the folder in Godot and press Play.
Everything below is for casting spells by saying them (hold R).

## Setting up voice casting

Voice casting uses the [Vosk](https://alphacephei.com/vosk/) speech recogniser
(Apache 2.0), offline. It comes in two parts, and neither is in this repository:

- the library, which the .NET build downloads by itself the first time (about 25 MB, from nuget.org);
- the model it listens with, which you fetch once per machine (a 40 MB download, about 70 MB unpacked).

All commands are run from the repository's folder.

### macOS

1. Install the .NET 8 SDK, from [dotnet.microsoft.com](https://dotnet.microsoft.com/download/dotnet/8.0) or with Homebrew:

   ```bash
   brew install dotnet@8
   ```

2. Fetch the model:

   ```bash
   curl -L -o model.zip https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip
   unzip -q model.zip -d voice/model
   rm model.zip
   ```

3. Open the project in Godot and press Play. Godot builds the C# part first; the first build needs the internet.
4. macOS asks whether Godot may use the microphone. If you said no, switch it on under
   System Settings → Privacy & Security → Microphone.

Vosk's library covers both Apple silicon and Intel.

### Windows

1. Install the .NET 8 SDK, from [dotnet.microsoft.com](https://dotnet.microsoft.com/download/dotnet/8.0) or with winget:

   ```powershell
   winget install Microsoft.DotNet.SDK.8
   ```

2. Fetch the model (PowerShell):

   ```powershell
   Invoke-WebRequest https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip -OutFile model.zip
   Expand-Archive model.zip -DestinationPath voice\model
   Remove-Item model.zip
   ```

3. Open the project in Godot and press Play. Godot builds the C# part first; the first build needs the internet.
4. If nothing is heard, check Settings → Privacy & security → Microphone:
   "Let desktop apps access your microphone" has to be on.

64-bit Intel/AMD only: Vosk has no build for Windows on ARM.

### Linux

1. Install the .NET 8 SDK with your package manager, for example on Debian or Ubuntu:

   ```bash
   sudo apt install dotnet-sdk-8.0
   ```

2. Fetch the model:

   ```bash
   curl -L -o model.zip https://alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip
   unzip -q model.zip -d voice/model
   rm model.zip
   ```

3. Open the project in Godot and press Play. Godot builds the C# part first; the first build needs the internet.

64-bit Intel/AMD only: Vosk has no build for Linux on ARM.

### Checking that it worked

The model should end up here, with these folders in it:

```
voice/model/vosk-model-small-en-us-0.15/
    am/  conf/  graph/  ivector/  README
```

In the game, hold R: "listening" appears above the ready spell. If voice casting
is not set up, it says why instead, and the same line is printed when the game starts:

| It says | What is missing |
|---|---|
| `this is the standard Godot, and hearing needs the .NET version` | The project was opened with the standard Godot. Get the .NET version: its file name has `mono` in it, and so does the version shown under Help → About Godot. |
| `no model at res://voice/model/...` | The model is not where it should be (step 2). |
| `the C# part has not been built` | The .NET SDK is missing, or the game was started from the command line before it was ever built (see below). |
| `listening`, but no runes ever appear | The microphone is not reaching the game: check the permission (step 4) and which input device the system uses. |

### Running without the editor

From the command line the C# part has to be built by hand, once and again after any change to a `.cs` file:

```bash
dotnet build "Room Prototype.csproj"
```

```bash
godot --path .
```

## The two worlds

The game starts in the castle: a courtyard, the reception hall, the small tower
with the jumping pad, and the floor above the hall. That is all of the castle
that is built.

Every world is drawn as in a comic: a surface is one flat colour where a light
falls on it and another in the shade, with a hard edge between, in a small
bright palette of sandstone, teal and vermilion, and lines of ink are drawn
round everything.

The rooms made before it are still there: the hub with its wings of lessons,
puzzles and workshops, and the trial of the small tower. To play those, start
the game with `--rooms` after a `--`:

```bash
godot --path . -- --rooms
```

From the editor, put `-- --rooms` in Project Settings > Editor > Run > Main Run
Args, or change `world` to `&"rooms"` near the top of `main.gd`.

A third world is the aviary: a hall with a flock of birds in it, each flying by
the spell on its back. A doorway to the east leads to a hall where two carved
stones drive a cloud of three hundred motes, and one to the west to a hall
where a turtle with a pen draws what you write on a field of blank stones; a
tome there says how to set up a snowflake, an arrowhead and a dragon. All
three halls are there to watch and to alter:

```bash
godot --path . -- --aviary
```

A fourth world is two rooms panelled in wood, side by side, there only to be
looked at: one in the straight, stepped lines of Art Deco, one in the whiplash
curves of Art Nouveau. Three statues of a man stand in the first, made in parts
so that they can point: one points at you wherever you walk, one at two things
at once, and one at nothing.

```bash
godot --path . -- --panels
```

The rooms keep three things the castle has dropped. Their book still takes NU,
which reverses a shove; in the castle FROM and TO say where a shove goes, and
the book does not take NU. Their plates are flat, shoving straight up
wherever you stand on them; a plate in the castle shoves away from a point
under its middle, so it leans the launch outward the nearer its edge you stand.
And their spells are paced by the runes they evaluate, thirty-two to a beat
of a quarter of a second, with a cast taking no time. Everywhere else a beat
is one frame, a spell is read through at once and makes one cast a beat, and
what ZU casts comes about a beat later, with whoever cast it waiting for it.
What spells shove, light and take in a beat is paid for together: every gem
or ring shares what it has over all that draws on it in that beat. And a
spell that goes on, and has emptied what it draws on, waits until that has
filled again: a loop that shoves goes round as often as its gem fills.

## Checking changes

Five scripted runs count failed checks: a playthrough of the castle and of the
rooms, one of where a shove goes when it is told (FROM, TO, ROT, ALONG), one of
the runes that sift, take and tie (EARTH, PLACE, LIT, MOVING, NEAR, BUT, OR,
TAKE, EACH, BIND, and the pace of spells), and one of the aviary. The rooms'
takes about 20 seconds, the aviary's a little over a minute, and the others
a few:

```bash
godot --headless --fixed-fps 60 --path . -s res://tests/castle.gd
```

```bash
godot --headless --fixed-fps 60 --path . -s res://tests/directions.gd
```

```bash
godot --headless --fixed-fps 60 --path . -s res://tests/reality.gd
```

```bash
godot --headless --fixed-fps 60 --path . -s res://tests/aviary.gd
```

```bash
godot --headless --fixed-fps 60 --path . -s res://tests/playtest.gd
```

The last tries voice casting too where that is set up, with a system voice
standing in for yours on a Mac, and skips it where it is not.
