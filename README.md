# Die Eidgenossen

Adventures through old Switzerland, in true size: a beautiful land, and not always a peaceful one. An early prototype, made with Godot.

## Download and install

| Your computer | Download | Size |
|---|---|---|
| **Windows** 10 or 11 | [**Die-Eidgenossen-Windows-Setup.exe**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Die-Eidgenossen-Windows-Setup.exe) | 310 MB |
| **Mac** with macOS 11 or newer | [**Die-Eidgenossen-Mac.dmg**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Die-Eidgenossen-Mac.dmg) | 340 MB |
| **Linux:** Ubuntu, Debian, Mint | [**Die-Eidgenossen-Linux.deb**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Die-Eidgenossen-Linux.deb) | 300 MB |
| **Linux:** all others | [**Die-Eidgenossen-Linux.tar.gz**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Die-Eidgenossen-Linux.tar.gz) | 300 MB |

The game is free and needs nothing else. It is not signed with a paid certificate, so Windows and Mac warn you the first time. This is how you get past it:

### Windows
1. Open the downloaded file.
2. If a blue window "Windows protected your PC" appears, click **More info**, then **Run anyway**.
3. Click through the installer. The game is then in the start menu and on the desktop.

To remove it: Settings, Apps, "Die Eidgenossen", Uninstall.

### Mac
1. Open the downloaded file and drag **Die Eidgenossen** onto **Applications**.
2. Open the game from Applications. The Mac says that it cannot check it: click **Done**.
3. Open **System Settings, Privacy & Security**, scroll down and click **Open Anyway**. You only need to do this once.

To remove it: drag it from Applications to the bin.

### Linux
**Ubuntu, Debian, Mint:** open the `.deb` file with the program for software and click Install. Or in a terminal, in the folder of the download:

```bash
sudo apt install ./Die-Eidgenossen-Linux.deb
```

**All others:** no administrator rights needed.

```bash
tar -xzf Die-Eidgenossen-Linux.tar.gz && bash Die-Eidgenossen/install.sh
```

The game is then in your menu of programs. To remove it: `sudo apt remove die-eidgenossen`, or `bash ~/.local/share/die-eidgenossen/uninstall.sh`.

### What the computer needs
A graphics chip from about the last eight years with new drivers (Vulkan, on Mac Metal) and 8 GB of memory. The first start takes longer. If it stutters, choose a lower quality in the settings, "Medium" on a laptop.
The game is made and played on Linux. On Windows and Mac only installing and starting were tested, by machine. Please [tell us](https://github.com/graphoflife/die-eidgenossen/issues) if something does not work.

## Pictures

![The valley where the game starts](docs/pictures/valley.jpg)
![Lucerne in 1478, the market](docs/pictures/lucerne_market.jpg)
![The Chapel Bridge in Lucerne](docs/pictures/chapel_bridge.jpg)

## How to play

| Key | |
|---|---|
| WASD and mouse | walk, look around |
| Shift, Space, Q | run, jump and climb, roll |
| E | use what is there |
| R, held | take something in hand |
| Left and right mouse button | use it, aim |
| M | map |
| H | whistle, hold it to call your horse |
| T | list of all lanes, in the lab |
| F1 | weather, time, season, places |
| F2 | fly; hold Shift to cross the whole country without loading |
| Esc | pause and settings |

A controller works too.

There is blood in the fights. It can be switched off in the settings.

## What is in it
- A small valley with a town and a story of its own, "The closed road".
- A lab where every mechanic can be tried: climbing, fighting, bow, grappling hook, swimming, skis, cars, aeroplane, helicopter and more.
- The land around Lake Lucerne from real height data, with Lucerne and the Entlebuch in 1478, Goldau before and after the landslide of 1806, the Rütli, Pilatus and Rigi.
- Flying across all of Switzerland without a loading screen, from the Lake of Constance to Geneva.
- The Lauberhorn race of today on skis, with gates, times and your own best run as a ghost.
- Weather, seasons, the true course of the sun, plants and animals.

What is documented, plausible or invented is noted in [HISTORY.md](docs/HISTORY.md).

## Build it yourself
1. Get [Godot 4.7.2](https://godotengine.org/download) (standard version).
2. Download or clone this repository and open `project.godot`. The first start imports all files and takes a few minutes.
3. Press F5.

The installers are made by [GitHub itself](.github/workflows/installers.yml) out of these files, whenever a new version gets a tag.

## Licence and credits
- [MIT](LICENSE): free for all, also for other games. Not covered are the parts below that come from others; they keep their own terms.
- Height data: ©swisstopo (DHM25, swissALTI3D), changed for this game. Free to use as long as this source is named.
- Recordings, parts of the people and instrument notes: public domain or CC0. Every source and author is listed in [ASSETS.md](docs/ASSETS.md).
- Made with the [Godot Engine](https://godotengine.org/license).
- Everything else was made for this game, with a lot of help from Claude.
