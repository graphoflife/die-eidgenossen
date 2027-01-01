# Game of the Alps

Adventures through old Switzerland, in true size: a beautiful land, and not always a peaceful one. An early prototype, made with Godot.

## Download and install

| Your computer | Download | Size |
|---|---|---|
| **Windows** 10 or 11 | [**Game-of-the-Alps-Windows-Setup.exe**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Game-of-the-Alps-Windows-Setup.exe) | about 1 GB |
| **Mac** with macOS 11 or newer | [**Game-of-the-Alps-Mac.dmg**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Game-of-the-Alps-Mac.dmg) | about 1 GB |
| **Linux:** Ubuntu, Debian, Mint | [**Game-of-the-Alps-Linux.deb**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Game-of-the-Alps-Linux.deb) | about 1 GB |
| **Linux:** all others | [**Game-of-the-Alps-Linux.tar.gz**](https://github.com/graphoflife/die-eidgenossen/releases/latest/download/Game-of-the-Alps-Linux.tar.gz) | about 1 GB |

All of Switzerland is in the download, in true size: nothing is loaded from the internet later. Keep about 3 GB free on your disk for installing; the downloaded file can be deleted afterwards.

The game is free and needs nothing else. It is not signed with a paid certificate, so Windows and Mac warn you the first time. This is how you get past it:

### Windows
1. Click **Game-of-the-Alps-Windows-Setup.exe** in the table above and wait for the download. If the browser says that the file is not often downloaded, choose **Keep**.
2. Open the file; it lies in your folder **Downloads**.
3. If a blue window "Windows protected your PC" appears, click **More info**, then **Run anyway**.
4. Click through the installer; no administrator is needed. The game is then in the start menu and on the desktop.

To remove it: **Settings, Apps, "Game of the Alps", Uninstall**.

### Mac
1. Click **Game-of-the-Alps-Mac.dmg** in the table above and wait for the download.
2. Open the file and drag **Game of the Alps** onto **Applications**.
3. Open the game from Applications. The Mac says that it cannot check it: click **Done**.
4. Open **System Settings, Privacy & Security**, scroll down and click **Open Anyway**. You only need to do this once.

To remove it: drag it from Applications to the bin.

### Linux
**Ubuntu, Debian, Mint:** open the `.deb` file with the program for software and click Install. Or in a terminal, in the folder of the download:

```bash
sudo apt install ./Game-of-the-Alps-Linux.deb
```

**All others** (Fedora, Arch, openSUSE and so on): download the `.tar.gz` file, then in a terminal, in the folder of the download. No administrator rights needed.

```bash
tar -xzf Game-of-the-Alps-Linux.tar.gz && bash Game-of-the-Alps/install.sh
```

The game is then in your menu of programs. To remove it: `sudo apt remove die-eidgenossen`, or `bash ~/.local/share/die-eidgenossen/uninstall.sh`.

### A newer version
Install it the same way over the old one. Your saved games and settings stay.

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
| G | take any vehicle, tool, skis or wings, anywhere: the Alpine Swift (a very fast aeroplane), helicopter, aeroplane, cars, boats |
| F2 | fly without anything; hold Shift to cross the whole country |
| Esc | pause and settings |

**The Alpine Swift, a very fast aeroplane:** press G and choose it. It flies where you look, 1000 km/h by itself and up to 3000 with Shift held. Ctrl held brakes it, and near the ground it lands by itself. F lets you look around while it flies straight on. N shows the names of towns and rivers, B those of all mountains.

**The way-finding flight:** press G and choose it. A cloud sets you down somewhere in the Alps, and you have to find one goal after the other: along rivers and valleys, over passes, to towns and mountains. Only at the goal do you see that you were right.
- *Easy:* choose one of three goals and read the way. Tab gives a hint (held: directions off or on), R lays a net of rivers, valleys, height lines and names over the land.
- *Hard:* you get the name of the goal, and nothing else.
- R held ends it.

A controller works too.

There is blood in the fights. It can be switched off in the settings.

## What is in it
- A small valley with a town and a story of its own, "The closed road".
- A lab where every mechanic can be tried: climbing, fighting, bow, grappling hook, swimming, skis, cars, aeroplane, helicopter and more.
- The land around Lake Lucerne from real height data, with Lucerne and the Entlebuch in 1478, Goldau before and after the landslide of 1806, the Rütli, Pilatus and Rigi.
- Flying across all of Switzerland without a loading screen, from the Lake of Constance to Geneva, over its real mountains, lakes and rivers, and on into the Alps of the neighbours.
- From the year 2000 on, the 4 million buildings of Switzerland where they really stand, in simple shapes.
- A way-finding flight over the Alps, with 425 passes.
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
- Data of Switzerland: heights ©swisstopo (DHM25, swissALTI3D), and rivers, names, woods and buildings: ©swisstopo (swissTLMRegio, swissTLM3D), changed for this game. Free to use as long as this source is named.
- Height data of the Alps outside Switzerland: Copernicus DEM GLO-30, changed for this game; produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30. Whoever passes the data on has to pass on this notice too.
- Recordings, parts of the people and instrument notes: public domain or CC0. Every source and author is listed in [ASSETS.md](docs/ASSETS.md).
- Made with the [Godot Engine](https://godotengine.org/license).
- Everything else was made for this game, with a lot of help from Claude.
