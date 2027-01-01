# Assets

Only self-made or CC0, with two exceptions: the height data of swisstopo and of Copernicus. Ask the user before downloading anything.

| File | What | Source | Licence |
|---|---|---|---|
| `assets/audio/*.wav` | All sounds: wind, rain, water, fire, thunder, bells, doors, tools, voices of the town, whistling (tunes made up for the game), steps on twelve grounds, breath, coughing, and animals (`life_*`) | self-made, calculated by `tools/make_sounds.py` and `tools/sounds/` | ours |
| `assets/audio/feet/*.wav` | Steps of the player: walk, run and sneak on thirteen grounds, and cloth. Body, sole and floor calculated by `tools/make_steps.py`; the voice of the ground mixed in from the recordings below: leaves (also in grass and tall grass), gravel (also in earth), stone (also in cobbles), wood, bridge, snow (also in sand), mud. The rest is calculated only | self-made, with public domain and CC0 recordings listed below | ours |
| `clay_clink_*`, `clay_slide`, `crowd_oh_*`, `crowd_laugh_*`, `pour_*.wav` | Clay on clay, clay on wood, a table that says "oh" or laughs, a jug being filled | self-made, calculated by `tools/make_room_sounds.py` | ours |
| `applause_*.wav` | A handful of people clap at the edge of a ring | self-made, `tools/sounds/applause.py` | ours |
| `assets/howto/felling_*`, `rock_*`, `wrestling_*`, `bow_*`, `fight_*`, `hook_*`, `plank_*`, `bomb_*`, `boomerang_*`, `moving_*.webp` | Pictures of the cards | stills of the game itself (`tools/howto_crafts.tscn`) | ours |
| `assets/life/*.res` | Animal models | self-made, built by `tools/make_animals.tscn` | ours |
| `assets/audio/recorded/` | Real recordings, see the table below; cut by `tools/cut_recordings.py`. They replace the calculated file with the same name. | see below | public domain |
| `assets/textures/*.png` | Thirteen surface patterns: grass, soil, slabs, rock, wood, plaster, paving, gravel, masonry, tiles, bark, needles, leaves | self-made, painted by `tools/make_textures.gd` | ours |
| `assets/textures/sprays.png`, `herbs.png` | Cut-outs: four leafy twigs, twenty flowers, leaves, a fern and seed heads | self-made, painted by `tools/make_leaf_textures.gd` | ours |
| `assets/title/dawn.png` | Blurred still of the title picture, shown while the title loads and as the start picture of the program | self-made: picture of the game itself, shrunk and blurred | ours |
| `assets/icon/icon.svg` | Icon of the game: the two Mythen at sunrise over the lake | self-made, drawn by hand as SVG | ours |
| Rocks, dry-stone walls, snow on roofs, dead wood, mushrooms, bushes | Shapes built when the game loads | self-made in code (`rock_shapes.gd`, `roof_snow.gd`, `dead_wood*.gd`, `undergrowth_meshes.gd`) | ours |
| `assets/textures/clumps.png` | Cut-outs: four round bunches of leaves (oval, maple, willow, blossom) for the painted trees | self-made, painted by `tools/make_leaf_textures.gd` | ours |
| `assets/textures/water_*.png` | Wave, light and foam patterns of the water | self-made, calculated by `tools/make_water.py` | ours |
| `data/land/middle.png`, `data/land/wide.png`, `data/land/lakes.json` | Real heights of Switzerland for the big map, every 25 m around Lake Lucerne and every 100 m elsewhere; natural lakes. Land abroad is made up | cut out of [DHM25](https://www.swisstopo.admin.ch/en/height-model-dhm25) by `tools/make_land.py` | swisstopo OGD terms, **credit required: ©swisstopo** |
| `data/lucerne_heights.png`, `data/pilatus_heights.png` and the two `*_heights_near.png` | Real heights around Lucerne and around the Pilatus; the "near" files are finer, one value every 25 m | cut out of [DHM25](https://www.swisstopo.admin.ch/en/height-model-dhm25) by `tools/make_mountains.py`, lakes set to 0 | swisstopo OGD terms: free to use, change and sell, **credit required: ©swisstopo**. Shown in the F1 panel; keep it in every release |
| `data/land/fine/ranft.webp` | Real heights of the Ranft gorge and Flüeli, every 2 m, 1.2 km square, 185 kB. Cut by `tools/make_ranft_ground.py` | swisstopo swissALTI3D 2022, ©swisstopo | open government data, credit ©swisstopo |
| `data/land/fine/ranft_1478.webp` | The same ground as in 1478, 160 kB: roads, yards and platforms of today filled in by `tools/clean_ranft_ground.py` (the game uses this one) | made from the file above, ©swisstopo | open government data, credit ©swisstopo |
| `data/land/squares/*.webp` | Real heights, every 25 m, of nine places outside the big map's fine part: Oeschinensee, Jungfrau, Aletsch, Stellisee, Crans-Montana, Upper Engadine, Palpuogna, Monte Brè, Murten. Beyond the border the 100 m heights fill in. Cut by `tools/make_land_squares.py`, packed without loss, 3.1 MB | swisstopo DHM25, ©swisstopo | open government data, credit ©swisstopo |
| `data/land/squares/aletsch_ice.webp` | Where the Aletsch glacier lies and along which lines it flows, worked out from the heights above by `tools/make_ice.py` | self-made from swisstopo DHM25, ©swisstopo | as above |
| `data/land/measured.png` | Which part of the big map is measured, for its soft edge in the menu | out of `wide.png` by `tools/make_map_edge.py` | as `wide.png` |
| `data/land/fine/*` | Real ground of three ski runs: a strip of about 260 m to each side of the course, every 2 m; for Corviglia and Piste Nationale also the land around, every 26 m | cut out of swissALTI3D, 2 m, by `tools/make_ski_runs.py`: Lauberhorn (E 2636-2641, N 1158-1163, state 2025), Corviglia (E 2779-2784, N 1151-1155, 2023), Piste Nationale (E 2601-2606, N 1127-1133, 2024); 75 tiles of 1 km, not kept | swisstopo, [free geodata terms](https://www.swisstopo.admin.ch/en/conditions-geodata), **credit required: ©swisstopo** |
| `data/land/alti/*.land` (not in git) | Real heights of the whole country, every 2 m where the land needs it, thinned with a bound on the error by `tools/alti/thin_blocks.py`. Without them the game uses the coarser heights above | swisstopo swissALTI3D 2 m, newest year of each km2, 43 650 tiles, 47.9 GB, fetched from [data.geo.admin.ch](https://data.geo.admin.ch/api/stac/v0.9/collections/ch.swisstopo.swissalti3d) from 25 December 2026 on by `tools/alti/fetch_heights.py`; ©swisstopo | [terms read 25 December 2026](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices): use, passing on, change and sale are free, naming the source is a duty |
| `data/land/alps.png`, `alps_water.png`, the land abroad in `wide.png`, tiles abroad in `alti/far_4.land` and `far_5.land` | Heights of the whole Alps with a band around them: every 32 and 64 m near by, every 100 to 200 m far away; lakes and sea. Forests and roofs are measured with them. Made by `tools/cover/make_alps.py` and `tools/alti/thin_blocks.py`, fitted to swisstopo's heights at the border | Copernicus DEM GLO-30 (public tiles, 55 files, https://copernicus-dem-30m.s3.amazonaws.com/), downloaded 30 December 2026: produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved | COP-DEM-GLO-30-F, full, free and open licence: the notice must stay visible and be passed on. The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30. |
| `data/land/cover/today_*.png` | What lies where today, every 25 m: wood, rock, scree, glacier, bog, orchards, vines, settlements, lakes, reservoirs; made by `tools/cover/make_cover.py`, 7.3 MB | swisstopo swissTLMRegio 2026, 141 MB, fetched 25 December 2026 from [data.geo.admin.ch](https://data.geo.admin.ch/api/stac/v0.9/collections/ch.swisstopo.swisstlmregio); ©swisstopo | as above |
| `data/land/water/*` | Shores, levels and names of 3844 standing waters from 1000 m2 on, 2.3 MB; made by `tools/cover/make_waters.py` | out of swissALTI3D 2 m and swissTLMRegio 2026, both listed here, nothing new fetched; ©swisstopo | as above |
| `data/land/lake_years.json` | From which year a reservoir (and Lac de Derborence) stands, full level of three; "unverified" where no year was found | facts read 26 December 2026 on de.wikipedia.org: "Liste der Speicherseen in der Schweiz" and the pages of single lakes; no text taken over | facts, own table |
| `data/land/streams.land` | 42 600 km of rivers and streams with 5392 names, also some way beyond the border, 3.2 MB; made by `tools/cover/make_streams.py`, which moves the lines of the map into the channels of the measured heights. Widths are guesses from the classes of the map | the same swissTLMRegio 2026 and swissALTI3D 2 m, nothing new fetched; ©swisstopo | as above |
| `data/land/buildings.land` | Every building of today as rectangles: place, size, turn, ground, kind; heights are our guess. Made by `tools/cover/make_buildings.py` | swisstopo swissTLM3D 2026-02, only the layer `TLM_GEBAEUDE_FOOTPRINT`, 0.94 GB of the file `swisstlm3d_2026-02_2056_5728.shp.zip`, fetched 30 December 2026 from data.geo.admin.ch with the user's yes; ©swisstopo | free use with the source named (open federal data) |
| `data/land/flight_net.json` | net of the way-finding flight: passes, towns, mountains, valleys, 0.5 MB; made by `tools/cover/make_flight_net.py` from the files of this list | swissTLMRegio 2026, heights and buildings below; ©swisstopo | as above |
| `data/land/names.json` | 20 400 names of towns, villages, mountains, passes and rivers, 0.8 MB; made by `tools/cover/make_names.py` | the same swissTLMRegio 2026; ©swisstopo | as above |
| `data/land/switzerland.png` | The national border, inside white, every 200 m; made by `tools/cover/make_country.py`, 33 KB | the same swissTLMRegio 2026; ©swisstopo | as above |
| (no files) | All terrain, plants, buildings, people, furniture, the sky and the noise textures are generated by code in `scripts/world/`, `scripts/hamlet/`, `scripts/lucerne/`, `scripts/player/`, `scripts/mountain/` and `shaders/` | self-made | ours |
| `assets/people/*` | Faces with expressions, skin, hair, beards and hands of all people | hair and beards self-made (`tools/people/locks.py`); the rest mixed for this game by `tools/make_faces.py` and `tools/make_people.gd` out of parts of MakeHuman, see the table below | CC0 |

## Parts of MakeHuman (people)
All CC0 1.0. Read at the source on 22 December 2026: `LICENSE.ASSETS.md` of the project, the
[list of packs](https://static.makehumancommunity.org/assets/assetpacks.html) and the `license` field of every item.
The program MakeHuman itself (AGPL) is not used, and neither is any item whose own file names another licence:
`culturalibre_hair_02`, `elvs_double_mh_braid` and `rehmanpolanski_hair_bun_brown` say AGPL3 inside, although their pack says CC0.
No face is meant to look like a real person.

| Used | Source | Authors |
|---|---|---|
| Base mesh `base.obj`, shape targets, hand weights (`default.mhskel`, `default_weights.mhw`) | [makehuman](https://github.com/makehumancommunity/makehuman), folder `makehuman/data`, commit a8bc2d54 | MakeHuman team (Data Collection AB, Joel Palmius, Jonas Hauquier) |
| Skins `young`, `middleage` and `old` of `caucasian_male` and `caucasian_female`, the young ones also in their second version; `eyebrow001` to `012`; `eyelashes01` | pack [MakeHuman system assets](https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip) | the same |

To bake again: put the `data` folder as `mh` and each unpacked pack as `src/<pack name>` into `.godot/makehuman/`,
run `python3 tools/make_faces.py`, `python3 tools/grow_hair.py`, `python3 tools/retouch_faces.py`, then `godot --headless --path . --script res://tools/make_people.gd`, then `--import`.

## Movements
| Used | Source | Author | Licence |
|---|---|---|---|
| `data/movements.json`: turns of the joints in `Walk_Loop` and `Jog_Fwd_Loop`, one stride each; how far the chest is bent in `Idle_Loop` | [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html), standard version 1.0, fetched 24 December 2026 from store.godotengine.org/asset/quaternius/universal-animation-library | Quaternius | CC0 1.0 (`License.txt` in the pack) |

Made by an animator, not measured from people. Nothing of the library's figure is used, and its file is not in the repository.
To convert again: put its glTF file at `.godot/library/animations.glb`, run `python3 -I tools/convert_movements.py`.
The leg angles of our own walk and run (`scripts/player/gait_curves.gd`) are rounded textbook values, no file.

## Recordings
Downloaded on 2026-12-22 with the user's permission. archive.org: Public Domain Mark 1.0, read from the item's data. National Park Service: public domain, credit "NPS" asked for. Checked by spectrogram only; nobody has listened to them yet.

| File in `assets/audio/recorded/` | Title | Author | Page | Changed |
|---|---|---|---|---|
| `brook.wav` | L'Estrech, Belvédère (little brook) | Wijnand Bredewold | [page](https://archive.org/details/aporee_68190_78953) | 26 s made into a loop |
| `lake.wav` | Lake Tauragnas, waves | alas23/sala | [page](https://archive.org/details/aporee_57020_65220) | 30 s loop, rumble removed |
| `wind_needles.wav` | Morasko Nature Reserve, windy forest | maciej janasik | [page](https://archive.org/details/aporee_65303_75422) | loop, birds above 4.5 kHz filtered out |
| `wind_leaves.wav` | Poplar leaves fluttering in the wind | Peter Cusack | [page](https://archive.org/details/aporee_67673_78334) | three stretches without crows joined into a loop |
| `oar_1-7.wav` | Rowing to Bahari Temple island, Phewa Lake | RorySmith | [page](https://archive.org/details/aporee_22939_26641) | single strokes cut |
| `thunder_1-4.wav, thunder_near_2-4.wav` | Summer Thunder, Malvern | david.j.pitt | [page](https://archive.org/details/aporee_60183_69123) | single claps cut, fade out |
| `thunder_near_1.wav` | Thunder | US National Park Service | [page](https://www.nps.gov/subjects/sound/sounds-thunder.htm) | first 26 s, fade out |
| `life_blackbird_1-12.wav` | Blackbird song, Vallée des Traouiero | Yponomeutaneko | [page](https://archive.org/details/aporee_45002_51132) | single phrases cut |
| `life_robin_1-10.wav` | Robin singing in Trelissick Gardens | listed only by a shortened e-mail address | [page](https://archive.org/details/aporee_16880_19663) | single phrases cut |
| `step_, run_, land_leaves` | Trelissick, Walking on Leaves | listed only by a shortened e-mail address | [page](https://archive.org/details/aporee_16907_19692) | single steps cut; landing = two steps at once |
| `step_, run_, land_gravel` | Walking on Chesil Beach | JOe Stevens | [page](https://archive.org/details/aporee_16304_18905) | single steps cut; landing = two steps at once |
| `step_, run_, land_snow` | Walking on Snow (CC0 1.0) | Paul Thompson | [page](https://archive.org/details/WalkingOnSnow) | single steps cut; landing = two steps at once |
| `step_, run_, land_bridge and _wood` | Viaducto de Conchi, Footsteps on a wooden bridge | Felix BLUME | [page](https://archive.org/details/aporee_37135_42540) | single steps cut; landing = two steps at once |

Second batch, cut by `tools/cut_voices.py` (rumble and steady hiss lowered, cut, made as loud as the calculated sound). Licence read from the item's data or file page on the date given. Checked by spectrogram only; nobody has listened to them.

| Sounds in `assets/audio/recorded/` | Title | Author | Page | Licence, date |
|---|---|---|---|---|
| `anvil`, `murmur` | Hosingen, Luxemburg - Hosingen, nature park house, summer fair, forging stand | Frank Schulte | [page](https://archive.org/details/aporee_14355_16708) | Public Domain Mark 1.0, 2026-12-22 |
| `bow` | Deep twang of loose bow string | stephan | [page](https://commons.wikimedia.org/wiki/File:Deep_twang_of_loose_bow_string.ogg) | Public domain, 2026-12-23 |
| `chop` | Sněžné, Vysočina, Czech Republic - chopping wood in the shed | martinpufin | [page](https://archive.org/details/aporee_47547_54025) | Public Domain Mark 1.0, 2026-12-22 |
| `cow_breath` | Bourgueil, France - Cows eating grass in Bourgueil | RorySmith | [page](https://archive.org/details/aporee_25840_29907) | Public Domain Mark 1.0, 2026-12-22 |
| `cow_chew` | Punnetts Town, UK - Lizzie and Betty (cows) eating from bucket | rubicana@gma... | [page](https://archive.org/details/aporee_34763_39962) | Public Domain Mark 1.0, 2026-12-22 |
| `cowbell` | Grünten, Allgäu (Rettenberg, Deutschland) - kuhglocken (cow bells) | fanfar@fan... | [page](https://archive.org/details/aporee_19585_22744) | Public Domain Mark 1.0, 2026-12-22 |
| `cowbell` | Cierfs, Schweiz - Kuhglocken | jm-f | [page](https://archive.org/details/aporee_29416_33855) | Public Domain Mark 1.0, 2026-12-22 |
| `creak` | Creaky wooden casket | stephan | [page](https://commons.wikimedia.org/wiki/File:Creaky_wooden_casket.ogg) | Public domain, 2026-12-23 |
| `creak` | Opechensky Posad, Novgorodskaya region, Russia - Opechensky_Posad_July_28_2013_summer_day_door | antkuryshev@yan... | [page](https://archive.org/details/aporee_20976_24336) | Public Domain Mark 1.0, 2026-12-22 |
| `door_close` | Closing an old door | ezwa | [page](https://commons.wikimedia.org/wiki/File:Closing_an_old_door.ogg) | Public domain, 2026-12-23 |
| `door_close` | Springlocked cellar door | stephan | [page](https://commons.wikimedia.org/wiki/File:Springlocked_cellar_door.ogg) | Public domain, 2026-12-23 |
| `door_open` | Door handle creaking | stephan | [page](https://commons.wikimedia.org/wiki/File:Door_handle_creaking.ogg) | Public domain, 2026-12-23 |
| `door_open`, `door_close` | Squeaky door | leonmire | [page](https://commons.wikimedia.org/wiki/File:Squeaky_door.ogg) | Public domain, 2026-12-23 |
| `fire` | Buryanek State Recreation Area - Camp Fire | Matt Todd | [page](https://archive.org/details/aporee_57170_65434) | Public Domain Mark 1.0, 2026-12-22 |
| `fire` | Dry grass burning in open fireplace | ezwa | [page](https://commons.wikimedia.org/wiki/File:Dry_grass_burning_in_open_fireplace.ogg) | Public domain, 2026-12-23 |
| `goatbell` | south from Machico - goat bells | maciej janasik | [page](https://archive.org/details/aporee_29270_33685) | Public Domain Mark 1.0, 2026-12-22 |
| `hoof_stone` | Greycoat Place - Military Horses | Toby Cottrell | [page](https://archive.org/details/aporee_36887_42270) | Public Domain Mark 1.0, 2026-12-22 |
| `life_bee` | Hummel bee | soerena | [page](https://commons.wikimedia.org/wiki/File:Hummel_bee.ogg) | Public domain, 2026-12-23 |
| `life_cat` | 39 Rue Alkadira, Asilah 90055, Morocco - Cats wailing | bradley.davies90 | [page](https://archive.org/details/aporee_47995_54581) | Public Domain Mark 1.0, 2026-12-22 |
| `life_cock` | SP216, 50, 70010 Fasano BR, Italia - Rooster, birds and sparse traffic | info | [page](https://archive.org/details/aporee_59290_68050) | Public Domain Mark 1.0, 2026-12-22 |
| `life_cock` | Medium rooster crowing | alys | [page](https://commons.wikimedia.org/wiki/File:Medium_rooster_crowing.ogg) | Public domain, 2026-12-23 |
| `life_cow` | Halenfeld, 54608 Buchet, Deutschland - Kuhstall / Cowshed | Matthes | [page](https://archive.org/details/aporee_23976_27844) | Public Domain Mark 1.0, 2026-12-22 |
| `life_cow`, `life_cow_low` | Arivaca Desert (Arizona) - Cows’ choir around a pound in the desert | Felix BLUME | [page](https://archive.org/details/aporee_54279_62059) | Public Domain Mark 1.0, 2026-12-22 |
| `life_cuckoo` | Punnetts Town, Heathfield TN21 9PJ, UK - Cuckoo Calling 1 May 2019 | rubicana | [page](https://archive.org/details/aporee_44137_50206) | Public Domain Mark 1.0, 2026-12-22 |
| `life_cuckoo` | stump, Piramida, Slovenia - cuckoo | OR poiesis | [page](https://archive.org/details/aporee_17657_20539) | Public Domain Mark 1.0, 2026-12-22 |
| `life_dog` | Poznan, Mateckigo road - fenced dog | maciej janasik | [page](https://archive.org/details/aporee_23408_27179) | Public Domain Mark 1.0, 2026-12-22 |
| `life_dog` | Mariánské Radčice, Tschechische Republik - Dogs | info@afternatu... | [page](https://archive.org/details/aporee_30066_34577) | Public Domain Mark 1.0, 2026-12-22 |
| `life_duck` | Frenetic mallard ducks competing for bread crumbs on the banks of the frozen lake, Berlin, Germany - Frenetic mallard ducks competing for bread crumbs on the banks of the frozen lake | Peter Cusack | [page](https://archive.org/details/aporee_71113_82937) | Public Domain Mark 1.0, 2026-12-22 |
| `life_finch` | Wind farm: a rotating humming generator in the green environment, cycles of birds, weather, distance; audio stream, 16321 Bernau bei Berlin, Germany - Varying rotation in the late morning, a chaffinch sings | Peter Cusack | [page](https://archive.org/details/aporee_52821_60364) | Public Domain Mark 1.0, 2026-12-22 |
| `life_fox` | 3 Harp Meadow Ln, Colchester CO2 7LB, UK - Fox Screaming, 1am. | philipmill6 | [page](https://archive.org/details/aporee_42442_48404) | Public Domain Mark 1.0, 2026-12-22 |
| `life_frog` | XFH4+62 Ittigen, Schweiz - Frog pond | oliver_schaer | [page](https://archive.org/details/aporee_64560_74505) | Public Domain Mark 1.0, 2026-12-22 |
| `life_goat` | Gut Adolfshof, Hämelerwald - Zicklein | jm-f | [page](https://archive.org/details/aporee_56429_64547) | Public Domain Mark 1.0, 2026-12-22 |
| `life_goat` | Herd of goats bleating | stephan | [page](https://commons.wikimedia.org/wiki/File:Herd_of_goats_bleating.ogg) | Public domain, 2026-12-23 |
| `life_grasshopper` | Crickets, Václavice, Provodov-Šonov, Czechia - Cvrčci nad Václavicemi | Milos Vojtěchovsky | [page](https://archive.org/details/aporee_57793_66161) | Public Domain Mark 1.0, 2026-12-22 |
| `life_grebe`, `life_thrush` | Fauler See audio stream, mid March 2025, Berlin-Weissensee, Am Faulen See, 13088 Berlin, Germany - Dusk, late birds of the day, song thrushes and a little grebe, Berlin city roar, rumbling trams | Peter Cusack | [page](https://archive.org/details/aporee_67357_77945) | Public Domain Mark 1.0, 2026-12-22 |
| `life_gull` | Gull 1 | avphillips | [page](https://commons.wikimedia.org/wiki/File:Gull_1.ogg) | Public domain, 2026-12-23 |
| `life_gull` | Gull 2 | avphillips | [page](https://commons.wikimedia.org/wiki/File:Gull_2.ogg) | Public domain, 2026-12-23 |
| `life_hen` | Hen announcing shes lain an egg | alys | [page](https://commons.wikimedia.org/wiki/File:Hen_announcing_shes_lain_an_egg.ogg) | Public domain, 2026-12-23 |
| `life_hen` | Hens leaving coop | alys | [page](https://commons.wikimedia.org/wiki/File:Hens_leaving_coop.ogg) | Public domain, 2026-12-23 |
| `life_hen` | Chickens, Minute Man National Historical Park | NPS | [page](https://www.nps.gov/subjects/sound/sounds-chickens.htm) | Public domain (US National Park Service), 2026-12-22 |
| `life_horse`, `horse_chew` | Horse, Santorini, Grecja - (57) BI Horse - close encounter | Piotrek Zyla | [page](https://archive.org/details/aporee_49937_56951) | Public Domain Mark 1.0, 2026-12-22 |
| `life_jackdaw` | Chediston Hall Solar Farm audio stream day and night, hums, passing birds and distant bangs, 9F2C+GH Halesworth, UK - Hum, jackdaws, cooling fans turn 'on' | Peter Cusack | [page](https://archive.org/details/aporee_64958_75044) | Public Domain Mark 1.0, 2026-12-22 |
| `life_lamb` | New Born Lambs in the lambing shed. - Bredenbury, herefordshire, UK | david.j.pitt | [page](https://archive.org/details/aporee_52780_60299) | Public Domain Mark 1.0, 2026-12-22 |
| `life_marmot` | 6PH4+PG Allos, France - Marmot in the morning | Justine Piquard | [page](https://archive.org/details/aporee_63356_72892) | Public Domain Mark 1.0, 2026-12-22 |
| `life_owl` | Joseph SARDIN - Chouette hulotte 2 | Joseph SARDIN | [page](https://commons.wikimedia.org/wiki/File:Joseph_SARDIN_-_Chouette_hulotte_2.ogg) | CC0, 2026-12-23 |
| `life_owl` | Owls, Hanley Rd, Malvern, UK | david.j.pitt | [page](https://archive.org/details/aporee_61556_70799) | Public Domain Mark 1.0, 2026-12-22 |
| `life_pig` | Atherington EX37, UK - Pigs grunt, sniff, eat | RorySmith | [page](https://archive.org/details/aporee_34298_39429) | Public Domain Mark 1.0, 2026-12-22 |
| `life_raven` | Yellowstone sound library - Common Raven - 001 | NPS/David Restivo | [page](https://commons.wikimedia.org/wiki/File:Yellowstone_sound_library_-_Common_Raven_-_001.mp3) | Public domain, 2026-12-23 |
| `life_raven` | Common Raven Grand Teton National Park | National Park Service | [page](https://commons.wikimedia.org/wiki/File:Common_Raven_Grand_Teton_National_Park.ogg) | Public domain, 2026-12-23 |
| `life_raven` | Suchy Las, road surrounding the landfill site - raven passing | maciej janasik | [page](https://archive.org/details/aporee_16619_19308) | Public Domain Mark 1.0, 2026-12-22 |
| `life_sheep` | Sheep bleating | earthcalling | [page](https://commons.wikimedia.org/wiki/File:Sheep_bleating.ogg) | Public domain, 2026-12-23 |
| `life_sheep` | Broad Oak, Heathfield TN21, UK - Heathfield Show Sheep Tent | rubicana | [page](https://archive.org/details/aporee_36704_42062) | Public Domain Mark 1.0, 2026-12-22 |
| `life_sparrow` | Joseph Sardin - Passer domesticus tschilp call | Joseph Sardin | [page](https://commons.wikimedia.org/wiki/File:Joseph_Sardin_-_Passer_domesticus_tschilp_call.oga) | CC0, 2026-12-23 |
| `life_stag` | 5MPW+5X Locquignol, France - Brame du cerf à 7h | Emmanuel Faivre | [page](https://archive.org/details/aporee_58365_66958) | Public Domain Mark 1.0, 2026-12-22 |
| `life_stork` | Vilafranca, Comunitat Valenciana, Espanya - Cigonyes a Vilafranca / Storks in Vilafranca | Pau Monfort (paumm) | [page](https://archive.org/details/aporee_69611_81042) | Public Domain Mark 1.0, 2026-12-22 |
| `life_swift` | Poland, Poznan, Sobieskiego housing complex - swallows | maciej janasik | [page](https://archive.org/details/aporee_46184_52468) | Public Domain Mark 1.0, 2026-12-22 |
| `life_tit` | Ripples under the foot bridge, passers by, a great tit sings, 132 Chediston St, Halesworth IP19 8BJ, UK - Ripples under the foot bridge, passers by, a great tit sings | Peter Cusack | [page](https://archive.org/details/aporee_66364_76731) | Public Domain Mark 1.0, 2026-12-22 |
| `life_woodpecker` | Kwartelpad, 2566 DB Den Haag, Nederland - Great Spotted Woodpecker | Thijs Geritz | [page](https://archive.org/details/aporee_52384_59831) | Public Domain Mark 1.0, 2026-12-22 |
| `mallet` | Hitting wooden pole | stephan | [page](https://commons.wikimedia.org/wiki/File:Hitting_wooden_pole.ogg) | Public domain, 2026-12-23 |
| `oar_creak`, `rope` | Piazza del Porto, 8, 08020 La Caletta NU, Italy - boat rope | maciej janasik | [page](https://archive.org/details/aporee_63401_72939) | Public Domain Mark 1.0, 2026-12-22 |
| `rain_far` | Sintra, trail towards Castelo dos Mouros - rain in the forest | maciej janasik | [page](https://archive.org/details/aporee_19885_23137) | Public Domain Mark 1.0, 2026-12-22 |
| `rain_leaves`, `rain_grass` | 4WVP+JF Tranekær, Danmark - Langeland sound of rain on leaves | audiotraction | [page](https://archive.org/details/aporee_58350_66941) | Public Domain Mark 1.0, 2026-12-22 |
| `rain_light` | Polarmuseet, Søndre Tollbodgate 11B, 9008 Tromsø / Romsa, North Norway / Sápmi - Streambox recording of rain on the roofslates of the Polarmuseet | anguscarlyle | [page](https://archive.org/details/aporee_64131_73979) | Public Domain Mark 1.0, 2026-12-22 |
| `river` | 5CCH+49 Hollersbach im Pinzgau, Austria - Alpine Stream 2 | htuggle | [page](https://archive.org/details/aporee_65017_75100) | Public Domain Mark 1.0, 2026-12-22 |
| `sheepbell` | FHJG+HM Ilvesheim, Deutschland - Sheeps bells | matthias.feuersenger | [page](https://archive.org/details/aporee_62622_72057) | Public Domain Mark 1.0, 2026-12-22 |
| `splash`, `life_plop`, `land_water` | Bathtub water splashes | gradha | [page](https://commons.wikimedia.org/wiki/File:Bathtub_water_splashes.ogg) | Public domain, 2026-12-23 |
| `step_mud`, `run_mud`, `land_mud` | Copse by Portesham, Dorset, UK - Muddy walk | jhearing@btintern... | [page](https://archive.org/details/aporee_19888_23140) | Public Domain Mark 1.0, 2026-12-22 |
| `step_stone`, `run_stone`, `land_stone` | quarry, Marušići, Croatia - void voices - stony chambers of exploitation - steps | Petra Kapš | [page](https://archive.org/details/aporee_15263_17798) | Public Domain Mark 1.0, 2026-12-22 |
| `stones_fall` | Assorted gravel rock and stones | stephan | [page](https://commons.wikimedia.org/wiki/File:Assorted_gravel_rock_and_stones.ogg) | Public domain, 2026-12-23 |
| `town_bell`, `chapel_bell` | Bastendorf, Tandel, Luxemburg - Bastendorf, church, bell | Frank Schulte | [page](https://archive.org/details/aporee_14369_16722) | Public Domain Mark 1.0, 2026-12-22 |
| `twig` | Snapping twig | stephan | [page](https://commons.wikimedia.org/wiki/File:Snapping_twig.ogg) | Public domain, 2026-12-23 |
| `waterfall` | Zakopane, Poland, Siklawica waterfall | alas23/sala | [page](https://archive.org/details/aporee_70170_81768) | Public Domain Mark 1.0, 2026-12-22 |

### Recordings of movement
Downloaded on 2026-12-25 with the user's permission, cut by `tools/cut_moves.py` into `assets/audio/recorded/feet/`; only the cut pieces are in the project. Licence as marked on archive.org: CC0 1.0. One doubt: the CC0 mark was set by the uploader of the tapes (Jason Scott, tapes from Craig Smith, USC), not by each recordist. "Red" = Red Library, "SSE" = SSE Library, sound effects from the USC Cinema and/or the Sunset Editorial Collection; no recordist is named.

| Sounds | Made from | Page |
|---|---|---|
| `stroke`, `wade`, `water_walk`, `water_sneak`, `float` | R29-23-Rhythmic Movement of Water | [Red: Water 2](https://archive.org/details/Red_Library_Water_2) |
| `water_walk`, `water_run`, `water_land` | R23-25-Water Splash | [Red: Water 2](https://archive.org/details/Red_Library_Water_2) |
| `water_run`, `water_land` | R23-15-Several Water Splashes | [Red: Water 1](https://archive.org/details/Red_Library_Water_1) |
| `water_land` | R23-06-Man Splashing, R23-09-Water Splashes | [Red: Water 1](https://archive.org/details/Red_Library_Water_1) |
| `plunge`, `come_up` | R27-11-Water Splash Into and Out of Tub. | [Red: Water 2](https://archive.org/details/Red_Library_Water_2) |
| dark part under all of them except `water_sneak` and `come_up` | R23-45-Jumping Into Water, R27-11-Water Splash Into and Out of Tub. | [Red: Water 2](https://archive.org/details/Red_Library_Water_2) |
| `swim_bed` | R23-24-Person Swimming | [Red: Water 2](https://archive.org/details/Red_Library_Water_2) |
| `jump` | R26-10-Shaking Heavy Cloth, R12-62-Bridle and Leather Foley | [Red: Foley Props 3](https://archive.org/details/Red_Library_Foley_Props_3), [1](https://archive.org/details/Red_Library_Foley_Props_1) |
| `weight` | R15-19-Muffled Body Fall, Body falls on dirt; grunts, R18-13-Heavy Clothing Movement in Room | [Red: Fights](https://archive.org/details/Red_Library_Fights), [SSE: FIGHT](https://archive.org/details/SSE_Library_FIGHT), [Red: Foley Props 2](https://archive.org/details/Red_Library_Foley_Props_2) |
| `tumble` | Body falls on dirt; grunts, R18-13, R23-18-Movement on Dirt | SSE: FIGHT, Red: Foley Props 2 and [3](https://archive.org/details/Red_Library_Foley_Props_3) |
| `tumble_hard` | Two body falls on wood, R09-81-Someone Falling Down, R18-13 | SSE: FIGHT, Red: Fights, Red: Foley Props 2 |
| `hand` | R15-21-Soft Slaps, R23-18 | Red: Fights, Red: Foley Props 3 |
| `haul` | R18-13, Mountain climbing; much dirt debris & clothing | Red: Foley Props 2, [SSE: FOOTSTEPS](https://archive.org/details/SSE_Library_FOOTSTEPS) |
| `rustle` | R18-13, R12-62 | Red: Foley Props 2 and 1 |
| `slide_soft`, `slide_rough`, `slide_smooth` | R10-52-Large Object Dragged on Ground, R10-10-Sliding Steps on Gravel, R18-34-Drag Body Across Floor | Red: Foley Props 1, [Red: Footsteps 1](https://archive.org/details/Red_Library_Footsteps_1), Red: Foley Props 2 |
| `breath_in`, `gasp`, `breath_out` | Panting Medium, Panting Slow; here the author Nicholas A. Judy set the CC0 mark for his own recordings | [Designer's Choice: Human](https://archive.org/details/Designers-Choice-Collection-Human) |

### Recordings of weapons
Same download, licence and doubt as above; cut by `tools/cut_arms.py` into `assets/audio/recorded/arms/`. Pages: [SSE: WEAPONS](https://archive.org/details/SSE_Library_WEAPONS), [Red: Weapons Swords](https://archive.org/details/Red_Library_Weapons_Swords), [Red: Fights](https://archive.org/details/Red_Library_Fights), [Red: Creaks](https://archive.org/details/Red_Library_Creaks), [Red: Tools](https://archive.org/details/Red_Library_Tools), Red: Foley Props 1-3 and SSE: FIGHT as above.

| Sounds | Made from |
|---|---|
| `blade_draw`, `blade_away` | R26-25-Drawing Swords From Sheaths, R27-06-Draw Sword from Sheath (Red: Weapons Swords), R12-62 |
| `grab` | R12-62, R15-21-Soft Slaps, R18-13-Heavy Clothing Movement in Room |
| `falls` | Body falls on dirt; grunts, R18-13 |

### Blows, tools and bows in one style
Same licence and doubt as above, downloaded on 2026-12-25 with the user's permission. Built by `tools/cut_style.py` into `assets/audio/recorded/arms/` and `tools/`: several recordings on top of each other, cut tight, glided in pitch, filtered and pressed; the clear tones (`ring`, `clash`, `pick_stone`, `anvil`, `hook_bites`) are recorded knocks from which only a few narrow bands are let through. No calculated noise or tones.

Pages: [Red: Weapons Swords](https://archive.org/details/Red_Library_Weapons_Swords), [Red: Fights](https://archive.org/details/Red_Library_Fights), [Red: Impacts](https://archive.org/details/Red_Library_Impacts), [Red: Foley Props 1](https://archive.org/details/Red_Library_Foley_Props_1), [3](https://archive.org/details/Red_Library_Foley_Props_3), [4](https://archive.org/details/Red_Library_Foley_Props_4), [5](https://archive.org/details/Red_Library_Foley_Props_5), [Red: Creaks](https://archive.org/details/Red_Library_Creaks), [Red: Tools](https://archive.org/details/Red_Library_Tools), [Red: Metal](https://archive.org/details/Red_Library_Metal), [SSE: WEAPONS](https://archive.org/details/SSE_Library_WEAPONS), [SSE: FIGHT](https://archive.org/details/SSE_Library_FIGHT), [SSE: METAL](https://archive.org/details/SSE_Library_METAL), [SSE: ROCKS](https://archive.org/details/SSE_Library_ROCKS), [SSE: WOOD](https://archive.org/details/SSE_Library_WOOD), [SSE: TOOLS](https://archive.org/details/SSE_Library_TOOLS), [SSE: DIRT SAND](https://archive.org/details/SSE_Library_DIRT_SAND), [Designer's Choice: Rocks](https://archive.org/details/Designers-Choice-Collection-Rocks) (author Nicholas A. Judy, who set the CC0 mark himself).

In many of them, called "body" below: R24-08-Single Thumps or Whacks, R15-20-Padded Hits, R15-21-Soft Slaps (Red: Fights), R27-08-Snap and Break Large Stick or Limb (Red: Foley Props 4). "Sword" is R26-32-Single Sword Hits, "wood" R19-45-Sword or Metal Objects hit Wood (Red: Weapons Swords).

| Sounds | Made from |
|---|---|
| `swish`, `swish_strong`, `swish_light`, `swish_fist`, `gathers` | R26-27-Sword Whooshes, R26-29-Sword Whooshes (Red: Weapons Swords), Five arrows whoosh by (SSE: WEAPONS) |
| `swish_club`, `swish_heavy`, `swish_broad` | the same with R26-31-Large Sword Whooshes (Red: Weapons Swords) |
| `cut` | body, sword |
| `blunt` | R15-03-Boxing Punches (Red: Fights), body |
| `club` | body, wood |
| `deep` | body, R15-19-Muffled Body Fall (Red: Fights) |
| `blade_wood` | wood, body, sword, R27-16-Wood Splinters and Creaks (Red: Creaks) |
| `blade_stone` | R26-21-Metal Hand Tools on Stone (Red: Tools), body, sword, CU Small Stones, Kicked (Designer's Choice: Rocks) |
| `clash`, `guard`, `ring` | sword, body |
| `shield` | R28-55-Thumps on Large Hollow Wooden Surface (Red: Impacts), wood, sword, body |
| `clack` | wood, Striking chisel with wooden hammer (SSE: TOOLS), body |
| `bow_draw` | R04-51-Creaky Wood (Red: Creaks), R12-62-Bridle and Leather Foley (Red: Foley Props 1) |
| `bow_shot` | R25-12-Large Plucked Bow on Wood (Red: Foley Props 3), Five arrows whoosh by, body |
| `arrow_wood` | wood, Arrow being shot into hard wood (SSE: WEAPONS), body |
| `arrow_body` | body, Shooting person with arrow (SSE: WEAPONS) |
| `arrow_earth` | No recording of an arrow in earth was found: Body falls on dirt; grunts (SSE: FIGHT), body |
| `arrow_stone` | No recording of an arrow on stone was found: R26-21, Arrow being shot into hard wood, Shooting gallery or anvil (SSE: METAL), body |
| `crossbow_click`, `crossbow_shot` | Cross bow load and shot (SSE: WEAPONS), R28-55, Five arrows whoosh by, body |
| `pick_stone` | R26-21, Shooting gallery or anvil, CU Small Stones, body |
| `stone_breaks` | Heavy stone falling onto stone (SSE: ROCKS), CU Small Stones, Falling rock & dirt debris (SSE: DIRT SAND), body |
| `axe_wood` | Two people chopping a tree with axes (SSE: WOOD), wood, R27-16, body |
| `anvil` | Blacksmith hitting anvil with hammer (SSE: METAL), body |
| `iron` | Shooting gallery or anvil, body |
| `hook_throw`, `hook_bites`, `hook_misses` | No recording of a grapnel was found: Whip whoosh (SSE: WEAPONS), R27-41-Metal Gear Rattles on Army (Red: Foley Props 5), R27-37-Metal Clanks and Hits (Red: Metal), R26-21, Shooting gallery or anvil, body |

### Recordings of tools, wood, stone and iron
Same download, licence and doubt as above; cut by `tools/cut_tools.py` into `assets/audio/recorded/tools/`. Pages: [Red: Tools](https://archive.org/details/Red_Library_Tools), [SSE: WOOD](https://archive.org/details/SSE_Library_WOOD), [SSE: ROCKS](https://archive.org/details/SSE_Library_ROCKS), [SSE: METAL](https://archive.org/details/SSE_Library_METAL), [Red: Metal](https://archive.org/details/Red_Library_Metal), [Red: Creaks](https://archive.org/details/Red_Library_Creaks), [Red: Foley Props 5](https://archive.org/details/Red_Library_Foley_Props_5), Red: Foley Props 1-4, Fights, Weapons Swords, SSE: FIGHT and the water recordings as above.

| Sounds | Made from |
|---|---|
| `axe_out`, `tree_creak`, `rod_bends` | R04-51-Creaky Wood (Red: Creaks), R27-16, R12-62-Bridle and Leather Foley |
| `branch`, `tree_crack` | R27-08-Snap and Break Large Stick or Limb (Red: Foley Props 4), Two people chopping, R15-09-Axe Hits (Red: Tools), R27-16 |
| `leaves` | R22-38-Crush Leaves and Twigs (Red: Foley Props 3) |
| `tree_lands`, `log_lands` | No clean recording of a falling tree was found: Body falls on dirt; grunts, much slower, with R15-09, R22-38, R27-08, Two people chopping |
| `stone_lands` | Heavy stone falling onto stone (SSE: ROCKS), R28-57, R26-21, R24-08 |
| `bellows` | No recording of bellows was found: R26-31-Large Sword Whooshes, much slower, R12-62 |
| `plop`, `fish` | R23-25, R29-23, R23-15, R23-09, the approved recordings of water |
| `scrape` | R30-08-Big Wooden Scrape and Quick Movement (Red: Foley Props 5) |
| `gear` | R12-62, R27-41, R15-21-Soft Slaps |

### Recordings of wings
Downloaded on 2026-12-26 from archive.org with the user's permission; cut by `tools/cut_wings.py` into `assets/audio/recorded/life/`. Each file is one whole, unbroken piece of a recording, only faded at both ends, freed of rumble and partly played faster or slower. The originals are not in the repository.
**Doubt:** the CC0 mark of the first three was set by the person who uploaded the tapes (collection of Craig Smith, USC), not by each recordist. The last three were marked as public domain on their own pages (Public Domain Mark 1.0).

| Sounds | Made from | Author | Licence | Page |
|---|---|---|---|---|
| `wings_pigeon`, `wings_big`, `wings_small_3` | R21-40b-Bird Wings Flapping | unknown (USC tapes) | CC0 1.0 | [Red: Animals Birds](https://archive.org/details/Red_Library_Animals_Birds) |
| `wings_small_1`, `_2`, `wings_small_flock_1` | Birds lightly flying and chirping | unknown (USC tapes) | CC0 1.0 | [SSE: BIRDS](https://archive.org/details/SSE_Library_BIRDS) |
| `wings_water` | Goose wing flaps indoors; or indoor fight | unknown (USC tapes) | CC0 1.0 | [SSE: BIRDS](https://archive.org/details/SSE_Library_BIRDS) |
| `wings_pigeon_flock`, `wings_small_flock_2`, `_3` | piegionstru | maciej janasik | Public Domain Mark 1.0 | [aporee 64613](https://archive.org/details/aporee_64613_74566) |
| not used: too quiet and dull | ZOOM000820210327203817 (pigeons on wet plywood) | giantgorilla991 | Public Domain Mark 1.0 | [aporee 52691](https://archive.org/details/aporee_52691_60202) |
| not used: the geese call through all of it | GeeseTakeoffBredenbury | david.j.pitt | Public Domain Mark 1.0 | [aporee 53156](https://archive.org/details/aporee_53156_60742) |

### Recordings of the horse
Same download, licence and doubt as above; cut by `tools/cut_horse.py` into `assets/audio/recorded/horse/`. Pages: [Red: Animals Horses 1](https://archive.org/details/Red_Library_Animals_Horses_1), [Red: Animals Horses 2](https://archive.org/details/Red_Library_Animals_Horses_2), Red: Foley Props 1 and SSE: FIGHT as above.

| Sounds | Made from |
|---|---|
| `hoof_grass` | R13-50-Horse Heavy Gallop (Horses 2), R13-32-Horse in Tall Grass (Horses 1) |
| `hoof_dirt`, `hoof_gravel`, `hoof_wood` | R13-13-Horse Steady on Dirt, R13-21-Horse on Gravel, R13-07-Horse on Wood (Horses 1), each with the low part of R13-50 |
| `hoof_stone` | R13-53-Horse Trotting on Stone (Horses 2), R13-17-Horse on Stone (Horses 1), R13-50 |
| `hoof_snow` | R13-64-Horses Through Snow or Brush (Horses 2), R13-50 |
| `hoof_water` | R23-15 and R23-25, the approved recordings of water, R13-50 |
| `lands` | R13-50, slower, Body falls on dirt; grunts |
| `snort` | R12-57-Horses Snorting, R13-04-Horse Snort (Horses 1) |
| `neigh`, `breath` | R12-55-Small Horse Whinnies, R13-05-Horse Breathing (Horses 1); too few takes, so some come back lower |
| `saddle` | R12-59-Saddle and Tack Foley (Red: Foley Props 1) |

## Instruments
Fetched and made by `tools/make_music.py`, checked by `tools/check_music.py`; downloaded on 2026-12-22 and 23, licences read on the pages. Links to listen: MUSIC_CHECK.md. Nobody has listened yet.

| File in `assets/audio/` | Made from | Author | Page | Licence |
|---|---|---|---|---|
| `music/fife_1-9.wav` | single notes of a modern flute, without vibrato, tuned, evened, looped | Sam Gossner, Simon Dalzell (Versilian Studios) | [VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE) | CC0 1.0 |
| `music/alphorn_1-9.wav` | single notes of a French horn, moved to the natural notes of a horn of 3.7 m and made darker; **not a real alphorn** | the same | [VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE) | CC0 1.0 |
| `music/oergeli_1-9.wav`, `oergeli_drone_1.wav` | single notes of two mouth organs, two reeds a note plus the octave; **not a real Schwyzerörgeli** | Versilian Studios and helpers | [VCSL](https://github.com/sgossner/VCSL) | CC0 1.0 |
| `music/truempi_1-9.wav` | nothing: a plucked steel tongue in front of a mouth, calculated | self-made | | ours |
| `mood/*.ogg` | the background music: composed for this game (`tools/mood_score.py`), played by `tools/make_mood_music.py` with single recorded notes of folk harp, piano, tenor recorder and plucked psaltery | music ours; recordings Versilian Studios and helpers | [VCSL](https://github.com/sgossner/VCSL), downloaded 2026-12-23 | CC0 1.0 |
| the same files | cellos and violins in them | Sam Gossner, Simon Dalzell (Versilian Studios) | [VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE), downloaded 2026-12-23 | CC0 1.0 |
| `recorded/life_howl_1-2.wav` | "Jem howls", a chihuahua, slowed down to a bigger dog | amethysta | [page](https://commons.wikimedia.org/wiki/File:Jem_howls.ogg) | public domain |
| `far_whistle_1-2.wav`, `far_train_1-2.wav`, `far_rockfall_1-3.wav` | nothing: whistle of a steamer, train and falling stone, heard from far above (`tools/sounds/far_valley.py`), calculated | self-made | | ours |
| `coin_1-2.wav` | nothing: a small silver coin, calculated | self-made | | ours |
| `assets/people/cuts_man.png`, `cuts_woman.png`, `beards.png` | small pictures of all haircuts and beards for the page "Your person", taken from our own figures (`tools/make_cut_pictures.tscn`) | self-made | | ours |
| `assets/outfits/*.png` | small pictures of all outfits for the page "Choose clothes", taken from our own figures (`tools/make_outfit_pictures.tscn`) | self-made | | ours |
| `assets/howto/*.webp` | moving pictures of the cards "How it works", taken from the game itself (`tools/howto_look.tscn`, `tools/howto_lab_look.tscn`, `tools/howto_play.tscn`) | self-made | | ours |

Tunes (`data/tunes.json`): "L'homme armé" is a song of the 15th century, free of rights; its second voice and the "Evening call" are our own.
