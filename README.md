<picture><img src="docs/logo.svg" alt="Gauge Screen" width="420"></picture>

Shows gauge pages full screen on a small second monitor. Page 1 has every gauge
from the top panel: 18 dials, one bar per CPU core, and the
[Claude weekly and Fable limits](https://github.com/mamounalghaslan/qml-claude-usage-bars). Page 2 follows the local LLM server run by
[Syncyard](https://github.com/mamounalghaslan/syncyard) — Basalt or llama.cpp, whichever
answers on its port. Page 3 is the mascot.

- **Switch pages:** Super+G goes to the next page, and from the last back to the
  first. To pick a page, click the tray icon.
- **Start / stop:** pick a page in the tray popup, or start **Gauge Screen** from
  the application menu. "Turn off" in the popup closes it.
- It is not listed in the task manager.
- It stays visible while the screen is locked (it sleeps with the displays). Pages
  cannot be switched while locked, and typing only ever reaches the lock screen.
- It opens on the smallest monitor of up to 1024×768 pixels. `--screen DP-3` picks one by name.
- Unplug that monitor and the gauges hide; plug it back in and they return. Started
  without it, the app waits for it, and the tray popup says so.
- `make autostart` starts it at login, hidden until the small monitor is connected.
  `make no-autostart` undoes that. With `--only-if-connected` it quits instead if
  there is no such monitor within 10 seconds.
- It covers Plasma's panels on that monitor. Plasma ties panels to a screen number,
  not to a monitor, so do not remove panels to clear the small one: the same number
  can be the laptop screen when another monitor is plugged in.

## The Syncyard page

Follows the model [Syncyard](https://github.com/mamounalghaslan/syncyard) is running. Syncyard runs one model at a time, on the
port of its runtime — 9931 for llama.cpp, 9932 for Basalt — so the page looks for
a server on both, and follows whichever answers. It probes at startup, and again
whenever the server stops answering or stops being the one it was: Basalt when its
`/metrics` answers with the status, a llama.cpp server (`llama serve`) otherwise,
so switching runtimes in Syncyard is picked up while it can be.
`--syncyard-port` follows one port instead. It reads `/slots` — and `/metrics`
too for Basalt — two to four times a second. Basalt is asked only while the page is
showing; llama.cpp always, because its speeds have to be timed as they happen.
LocalAI and servers that need an API key are not supported.

Each number is current / max:

| | current | max |
|---|---|---|
| Context | tokens in the context window | its size |
| Input | prompt tokens, cached ones included | context size |
| Output | tokens written | the request's limit, or the room left |
| Cached | prompt tokens reused from before | input |
| Read, Write | tokens per second | fastest since the server started |

With Basalt the page shows more, when the server reports it:

- The status also says how much of the prompt has been read, whether the model is
  thinking, answering or calling a tool, how far it has loaded, and how many requests wait.
- The part of the prompt still to be read is faint in the bar.
- **Drafts** is how many tokens guessed ahead were right, of how many; the column
  appears only when the server reports draft counters. More right guesses make
  writing faster.
- Short answers are never missed: Basalt remembers finished requests. Only the output
  limit of one that was not watched is unknown.
- The fastest speeds are Basalt's own records, which count only prompts of 4096 new tokens
  and answers of 256 tokens or more.

When an answer ends its numbers stay until the next one. A dash means unknown: a
prompt read in under about half a second cannot be timed, and an answer that starts and
ends between two looks leaves only its context size (shown grey in the bar).
With several slots, the busy one is shown.

The logic is in `qml/basalt.js` and `qml/llm.js`, tested against replies recorded
from Basalt 0.7.3 and llama.cpp build 13112.

## The mascot

Two eyes and a mouth that live on this machine. The colour is heat: white, yellow,
orange and red at 60, 70, 80 and 90 °C, for the hotter of CPU and GPU. Every 8 to 20
seconds it does something picked at random from what fits the moment: idle acts when
all is calm, others for CPU or GPU load, heat, loud fans, full memory, big downloads
or nearly used-up [Claude limits](https://github.com/mamounalghaslan/qml-claude-usage-bars). It sleeps while the screen is locked.

To see an act now (names are in `qml/mascot.js`):

```
busctl --user call local.gaugescreen /GaugeScreen local.gaugescreen1 Act s wink
```

To add one, add an entry to `ACTS` in `qml/mascot.js` and run `make test`. The levels
at which it starts to care are in `signals()` in the same file.

The layout is drawn for 960×640 and scaled to fit other sizes. Colours follow the
Plasma colour scheme, except the gauge colours, which are the panel's.

## Install

```
make install
```

This also installs the tray widget and moves KWin's Grid View from Super+G to
Super+Shift+G. `make uninstall` undoes all of it.

The launcher is a small C++ program; the gauges are QML. The first build downloads
Fedora's header packages into `deps/`, so nothing is installed system-wide.
After editing only `qml/`, just restart the app. After editing `plasmoid/`, run
`make install` and restart Plasma (`systemctl --user restart plasma-plasmashell`).

## How it works

- `src/main.cpp` places the window and owns the current page. It is a layer-shell
  window, like a panel, which keeps it out of the task manager. KWin's
  `kde_lockscreen_overlay_v1` protocol keeps it visible on the lock screen.
- `plasmoid/` is the tray widget. It talks to the app over D-Bus
  (`local.gaugescreen`, `/GaugeScreen`).

## Changing gauges

Sensors, ranges and colours are listed in `qml/GaugesPage.qml` and the `*Dials.qml` files it shares with page 2. They are copies of the
panel widgets' settings, so a change in the panel is not picked up here.

The Claude bars are optional. They read the file written by the timer in
[qml-claude-usage-bars](https://github.com/mamounalghaslan/qml-claude-usage-bars),
which is installed separately. Without it the two bars stay dimmed and show a dash;
everything else works.

## Tests

```
make test
build/gauge-screen --grab picture.png   # save what the window looks like
```

## License

[MIT](LICENSE), except the gauge in `docs/logo.svg`: it is the "speedometer" icon from
[KDE Breeze](https://invent.kde.org/frameworks/breeze-icons), recoloured, under
[LGPL-3.0-or-later](https://www.gnu.org/licenses/lgpl-3.0.html).
