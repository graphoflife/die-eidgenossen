"""Works out the plan of Lucerne in 1478 and writes data/lucerne_1478.json.

Start: python3 tools/make_lucerne_1478.py   (plain Python, no download)

The course of streets, walls and shores was read by eye from Franz Xaver
Schumacher's surveyed view of 1792 (Wikimedia Commons, "Elevationsplan der Stadt
Luzern"), laid under a grid of Swiss coordinates (LV03). What still stands today
gives the frame: see FIXED. What was built after 1478 is left out, following
Martinus Martini's view of 1597, the woodcut in Etterlin's chronicle (1507) and
the excavation of the Mill Square (Kueng). Read docs/LUCERNE_1478.md first.

Every reading is [view, column, row]: a pixel of one of the VIEWS of that picture.
"""
import json
import math
import os

ZERO = (665975.0, 211600.0)          # x = 0, z = 0 of the region
TARGET = os.path.join(os.path.dirname(__file__), "..", "data", "lucerne_1478.json")

# From metres (east of 666000, north of 211600) to pixels of the picture.
TO_COLUMN = (1.115341531080109, -0.05708068847284486, 967.29492742674)
TO_ROW = (0.09569553894473815, -1.4351535572101142, 650.542710044936)
# The enlarged views that were read: middle in metres, magnification.
VIEWS = {"A": (-150, 60, 3), "B": (-420, -60, 3), "C": (80, 130, 3), "D": (400, 300, 3), "E": (-260, -220, 3), "F": (-420, 190, 2.6), "G": (-40, -180, 2.6)}
SCREEN = (1172.0, 937.0, 1600.0, 1280.0)
# Where the picture says a building is, and where it really is (metres as above).
# Towers and churches: coordinates of their Wikipedia articles.
FIXED = [
    ((-603, 73), (-591, 117)), ((-496, 163), (-494, 149)), ((-394, 204), (-392, 183)), ((-305, 231), (-313, 213)), ((-213, 264), (-215, 251)),
    ((-133, 295), (-131, 290)), ((-53, 314), (-63, 323)), ((13, 334), (9, 345)), ((120, 319), (124, 329)),
    ((-10, -116), (3, -99)), ((70, 58), (50, 39)), ((500, 400), (511, 396)), ((-440, -25), (-420, -31)), ((-440, -98), (-412, -95)),
    ((-75, -22), (-86, -27)), ((-275, -283), (-281, -276)), ((-235, -205), (-223, -204)),
]
# Ends and bends of the bridges. Chapel Bridge: 279 m in all, 205 m stand today between (56, 12)
# and (-48, -158); 15 m were cut off in the north, about 59 m in the south. Mill bridge: 112 m.
FIXED_READINGS = [
    (("C", 605, 730), (59, 20)), (("G", 610, 228), (-6, -90)), (("G", 460, 372), (-52, -156)), (("G", 372, 412), (-106, -180)),
    (("B", 672, 322), (-375, -5)), (("B", 520, 350), (-428, -21)), (("B", 440, 600), (-441, -78)),
    (("B", 968, 645), (-262, -89)), (("B", 1002, 835), (-250, -141)),
]


def metres(view, column, row):
    """From a reading to metres east of 666000 and north of 211600."""
    east, north, times = VIEWS[view]
    middle = (TO_COLUMN[0] * east + TO_COLUMN[1] * north + TO_COLUMN[2], TO_ROW[0] * east + TO_ROW[1] * north + TO_ROW[2])
    a = (column * SCREEN[2] / SCREEN[0] - SCREEN[2] / 2) / times + middle[0] - TO_COLUMN[2]
    b = (row * SCREEN[3] / SCREEN[1] - SCREEN[3] / 2) / times + middle[1] - TO_ROW[2]
    size = TO_COLUMN[0] * TO_ROW[1] - TO_COLUMN[1] * TO_ROW[0]
    return (TO_ROW[1] * a - TO_COLUMN[1] * b) / size, (TO_COLUMN[0] * b - TO_ROW[0] * a) / size


def corrected(point):
    """Pulls the picture towards what is known for sure near by."""
    east = north = weight = 0.0
    for seen, real in FIXED + [(metres(*reading), real) for reading, real in FIXED_READINGS]:
        near = 1.0 / ((point[0] - seen[0]) ** 2 + (point[1] - seen[1]) ** 2 + 45.0 ** 2) ** 1.5
        east += (real[0] - seen[0]) * near
        north += (real[1] - seen[1]) * near
        weight += near
    return point[0] + east / weight, point[1] + north / weight


def place(reading):
    """x and z of the region. A pair instead of a reading is real already."""
    east, north = corrected(metres(*reading)) if isinstance(reading[0], str) else reading
    return [round(east + 666000.0 - ZERO[0], 1), round(ZERO[1] - 211600.0 - north, 1)]


def line(view, *spots):
    return [spot if len(spot) == 3 or isinstance(spot, list) else (view, spot[0], spot[1]) for spot in spots]


# --- Readings -----------------------------------------------------------------

# Name, half the width in metres, course. In 1478 there were no names on the walls;
# these are today's or Martini's.
STREETS = [
    ["Kapellgasse", 3.0, line("A", (690, 575), (740, 545), (850, 520), (960, 490), (1040, 470))],
    ["Weggisgasse", 3.0, line("A", (505, 520), (600, 430), (700, 345), (790, 265), (835, 195))],
    ["Roessligasse", 3.0, line("A", (200, 618), (300, 612), (400, 565), (500, 525))],
    ["Kramgasse", 2.6, line("A", (270, 668), (330, 712), (430, 690))],
    ["Weinmarktgasse", 2.6, line("A", (450, 690), (530, 670), (610, 640), (680, 625))],
    ["Hirschengasse", 2.4, line("A", (530, 550), (585, 620))],
    ["Furrengasse", 2.6, line("A", (690, 640), (830, 635), (945, 585), (1070, 520))],
    ["Reussgasse", 2.8, line("A", (440, 700), (425, 790), (330, 890), (255, 930))],
    ["Metzgerrainli", 1.7, line("A", (560, 670), (545, 780), (600, 855))],
    ["Rathaussteig", 1.8, line("A", (705, 690), (735, 790))],
    ["Graggengasse", 2.2, line("A", (490, 505), (460, 420), (445, 345))],
    ["Eisengasse", 1.8, line("A", (715, 560), (700, 460), (650, 390))],
    ["Sternengasse", 1.8, line("A", (835, 520), (800, 400), (745, 310))],
    ["Theilinggasse", 2.0, line("A", (980, 485), (965, 380), (900, 260), (845, 200))],
    ["Hintere Ledergasse", 2.4, line("C", (300, 350), (400, 390), (520, 385), (620, 370))],
    ["Muehlegasse", 2.0, [[-338, 6], [-343, 24], [-350, 38]]],
    ["Hertensteinstrasse", 3.2, line("C", (262, 300), (380, 215), (480, 140), (600, 55), ("D", 60, 330), ("D", 120, 250), ("D", 152, 150))],
    ["Pfistergasse", 3.0, line("B", (400, 625), (500, 640), (580, 680), (660, 760), (740, 850), ("E", 300, 385), ("E", 395, 440))],
    ["Reusssteg", 2.4, line("B", (500, 615), (600, 640), (700, 715), (820, 775))],
    ["Krongasse", 2.8, line("E", (590, 245), (608, 330), (620, 415), (570, 475), (500, 545))],
    ["Burgergasse", 2.4, line("E", (440, 300), (445, 380), (430, 470), (425, 560), (440, 650), (480, 740))],
    ["Barfuessergasse", 2.4, line("E", (620, 415), (690, 385), (760, 380), (860, 400))],
    ["Rosengasse", 2.0, line("E", (500, 545), [-303, -269], [-303.5, -302])],
    ["Muenzgasse", 2.0, line("E", (240, 400), (300, 470), (385, 490))],
    ["Bruchgasse", 2.4, [[-391.6, -226.8]] + line("E", (260, 480), (290, 470))],
    # Where lanes meet bridges and gates: laid out by hand.
    ["South of the chapel", 1.8, [[28, 36], [36, 28], [50, 28], [63, 30]]],
    ["North of the chapel", 2.6, [[24, 62], [50, 57], [70, 58], [75, 64]]],
    ["Behind the chapel", 1.9, [[70, 58], [66.5, 46], [61, 38], [58.5, 29.3]]],
    # Two narrow lanes with a row of nine wooden houses between them, where the Mill
    # Square is today (Kueng, Abb. 9). Pulled down in the 1480s or 1490s.
    ["Vordere Muehlengasse", 1.7, [[-273, -6], [-285, -6], [-305, -8], [-347, -16], [-361, -8], [-367.5, -0.3]]],
    ["Hintere Muehlengasse", 1.7, [[-296, 12.5], [-303, 14], [-350, 3], [-361, -1], [-367.5, -0.3]]],
    ["End of the mill lanes", 1.7, [[-303, 14], [-295, 12.5], [-294, 2], [-291, -7]]],
    ["To the mill gate", 1.7, [[-350, 3], [-356, 5], [-363, 13], [-370, 21]]],
    ["To the Reuss bridge", 2.8, [[-286, -82], [-272, -80], [-263.5, -78]]],
    ["Bridge head", 2.8, [[-250, -143], [-247, -132]]],
    ["Behind the Basel gate", 2.4, [[-456, -92], [-441, -82]]],
    ["Over the brook", 2.4, [[-329, -207], [-312, -210], [-300, -226], [-294, -239]]],
    ["Lower brook bridge", 2.0, [[-319, -139], [-311, -147], [-308, -157]]],
    ["To the upper gate", 2.4, [[-309, -302], [-319, -310], [-324, -323]]],
    ["To the Kriens gate", 2.4, [[-168, -186], [-165, -210], [-162.4, -228.5], [-149, -238.2], [-134, -249.1]]],
    ["To the Freienhof", 2.4, [[-117, -198], [-112, -190], [-108, -180]]],
    ["Behind the lake wall", 1.9, [[36, 70], [52, 78], [60, 100], [62, 125], [58, 142]]],
    ["Before the inner gate", 3.0, [[-44.9, 146.9], [-48.2, 153.8], [-50, 167], [-54, 172]]],
]

# Outside the walls: name, half width, course.
ROADS = [
    ["To Kriens", 2.4, line("E", (440, 800), (425, 850), [-345, -400], [-372, -470], [-430, -540], [-480, -640])],
    ["To the lake moor", 1.6, [[-149, -238]] + line("E", (842, 570), (860, 590), (985, 760), (1060, 900), [-20, -400], [70, -500], [130, -640])],
    ["Bruch road", 1.8, [[-391.6, -226.8]] + line("E", (180, 510), (100, 610), (30, 690), [-560, -330], [-640, -372])],
    ["To Basel", 2.2, line("B", (385, 600), (300, 560), (130, 470), [-618, -28], [-640, -20])],
    ["Musegg lane", 1.4, line("F", (505, 850), (530, 775), (600, 720), (760, 690), (900, 620), (1100, 590), (1160, 640))],
    ["To the Schirmer gate", 1.6, line("A", (445, 345), [-202, 112], [-161, 130], (555, 100), [-160, 220], [-151, 258], [-127, 282], [-135, 298], [-150, 330], [-190, 420], [-260, 520], [-300, 640])],
    ["Hof suburb", 2.6, line("D", (152, 150), [233.4, 412], [238, 420], (250, 85), (420, 88), (560, 92), (600, 150), (590, 250), (560, 350), (505, 395))],
    ["To Zurich", 2.2, line("D", (560, 92), (590, 20), [420, 480], [470, 560], [520, 640])],
    ["To Kuessnacht", 2.0, line("D", (590, 250), (640, 370), (760, 380), (900, 350), [575, 330], [640, 315])],
]

# Name, centre and radius.
SQUARES = [
["Weinmarkt", ("A", 440, 690), 11], ["Weinmarkt", ("A", 395, 730), 8],
    ["Kornmarkt", ("A", 670, 655), 12], ["Hirschenplatz", ("A", 515, 545), 9], ["Kapellplatz", ("C", 500, 600), 13], ["Kapellplatz", ("C", 440, 640), 9],
    ["Fischmarkt", ("A", 395, 790), 7], ["Barfuesserplatz", ("E", 560, 480), 10], ["Baslertor", ("B", 420, 615), 7], ["Hof", ("D", 640, 270), 14],
    ["Predigtplatz", ("D", 690, 210), 9],
]

# The south shore beyond the moor east of the small town is guessed: land was won
# from the lake there in the 19th century. At the border it meets today's shore.
# Banks of lake and Reuss. The water lies on the right of each line.
RIGHT_BANK = line("D", (960, 400), (880, 405), (760, 430), (640, 460), (590, 500), (520, 460), (470, 430), (420, 415), (330, 478), (295, 482), (200, 525), (80, 600)) \
    + line("C", (830, 135), (750, 182), (660, 232), (612, 252), (640, 330), (632, 420), (636, 500), (640, 600), (625, 680), (598, 735), (540, 760), (400, 865)) \
    + line("A", (850, 745), (740, 795), (610, 870), (500, 925)) \
    + line("B", (870, 600), (790, 480), (735, 390), (665, 305), (600, 272), (430, 188), (370, 108), (150, 55)) + [[-606, 98], [-640, 96], [-690, 122], [-760, 165]]
LEFT_BANK = [[-760, 118], [-690, 72], [-640, 47]] + line("B", (70, 222), (180, 362), (270, 402), (420, 492), (500, 545), (590, 602), (650, 645), (720, 702), (830, 762), (960, 775)) \
    + line("E", (590, 245), (690, 262), (745, 330), (840, 300), (890, 330), (925, 400)) \
    + line("G", (440, 470), (560, 425), (690, 412), (755, 430), (770, 380), (820, 312), (880, 268), (1080, 232)) \
    + [[250, -60], [330, -92], [405, -145], [455, -205], [520, -250], [590, -285], [640, -302], [760, -330]]

# Water ditches of the small town and the mouth of the inner ditch: half width, course.
DITCHES = [
    [8.0, line("B", (395, 690), ("E", 20, 170), ("E", 200, 500), ("E", 400, 835))],
    [7.0, line("E", (400, 835), (560, 790), (700, 700), (810, 600), (900, 480), (945, 410))],
    [6.0, line("C", (640, 300), (580, 275), (450, 318), (340, 300))],
]
# The Krienbach runs open through the small town.
BROOK = [2.2, [[-440, -640], [-392, -520], [-350, -440]] + line("E", (445, 860), (470, 780), (418, 680), (398, 600), (394, 520), (410, 450), (426, 330), (430, 236))]

BRIDGES = {
    "kapellbruecke": [[63, 30], [56, 12], [-6, -90], [-52, -156], [-108, -180]],
    "hofbruecke": [[75, 64], [84, 70]] + line("C", (652, 480), (668, 400), (684, 320), (722, 278), (770, 236), (870, 176), (1000, 96)) + line("D", (380, 465), (492, 398)),
    "reussbruecke": [[-263.5, -78], [-250, -143]],
    "spreuerbruecke": [[-374, -3], [-400, -12], [-428, -21], [-436, -48], [-441, -82]],
}
WEIR = line("B", (632, 455), (770, 610), (885, 755))
# In the river beside the bridge of the mills.
MILLS = line("B", (640, 365), (675, 385), (708, 405), (560, 410))
# The grinding mill stood below that bridge at the right bank (Kueng).
MILLS.append([-415, 4])

# Towers of the Musegg, west to east: name, height, form.
MUSEGG = [["Noelliturm", [-591, 117], 24, "round"], ["Maennliturm", [-494, 149], 29, "watch"], ["Luegisland", [-392, 183], 42, "spire"], ["Wachtturm", [-313, 213], 26, "pyramid"],
    ["Zytturm", [-215, 251], 30, "clock"], ["Schirmerturm", [-131, 290], 25, "gate"], ["Pulverturm", [-63, 323], 25, "pyramid"], ["Allenwindenturm", [9, 345], 24, "pyramid"],
    ["Daechliturm", [124, 329], 20, "pyramid"]]
OUTER_WEGGISTOR = ("D", 152, 128)
# The wall of the small town behind its ditch, with towers and gates.
SMALL_TOWN_WALL = line("B", (420, 640), ("E", 60, 165), ("E", 235, 490), ("E", 430, 800), ("E", 560, 745), ("E", 700, 655), ("E", 790, 575), ("E", 868, 470), ("E", 893, 395))
SMALL_TOWN_TOWERS = [["Judenturm", ("E", 110, 262), 15, "pyramid"], ["Bruchturm", ("E", 200, 425), 15, "pyramid"], ["Kesselturm", ("E", 330, 645), 15, "pyramid"],
    ["Oberturm", ("E", 405, 765), 17, "pyramid"], ["Spitalturm", ("E", 590, 728), 13, "pyramid"], ["Kropfturm", ("E", 660, 684), 13, "pyramid"], ["Frauenturm", ("E", 893, 395), 14, "spire"]]
# Name, place, height, direction of the road through it (two points, from the town outwards).
GATES = [
    ["Baslertor", ("B", 400, 622), 18, line("B", (430, 628), (340, 580))],
    ["Bruchtor", ("E", 228, 488), 15, line("E", (260, 480), (180, 510))],
    ["Obertor", ("E", 442, 795), 19, line("E", (450, 760), (432, 850))],
    ["Kriensertor", ("E", 815, 545), 17, [[-162.4, -228.5], [-129.9, -252.1]]],
    ["Outer Weggistor", OUTER_WEGGISTOR, 18, line("D", (145, 180), (160, 90))],
    ["Inner Weggistor", ("A", 835, 180), 20, [[-46.5, 141], [-50, 167]]],
    ["Graggentor", ("A", 447, 352), 17, line("A", (455, 400), (445, 330))],
    ["Muehletor", [-364, 14], 15, [[-358, 7], [-371, 22]]],
    # On the side of the lake, from the woodcut of 1507: arches in the wall, and the tower where the Hof bridge begins.
    ["Hof bridge gate", [77.3, 65.5], 15, [[72.5, 62], [84, 70]]],
    ["Water gate", [73.5, 48], 7.5, [[66, 49], [80, 46]]],
    ["Chapel bridge, south gate", [-107, -180], 9.5, [[-115, -184], [-98, -176]]],
    ["Hof gate", ("D", 503, 392), 11, line("D", (480, 405), (540, 370))],
]
# Battlemented walls at the water (woodcut of 1507): right bank from the chapel to the ditch, left bank beside the bridge.
LAKE_WALLS = [
    [[65, 33], [71, 42.5], [74.5, 50], [78, 60], [80, 69], [81, 103], [84, 132], [93, 166], [87, 194]],
    [[-91, -194], [-101, -183], [-107, -180], [-123, -171.5], [-174, -173.5], [-190, -158]],
]
LAKE_TOWERS = [["Corner tower", [81.5, 112], 13, "round"], ["Baghardsturm", [93, 166], 16, "pyramid"]]
# The older ditch on the north side, dry and green in 1478 (guessed), along today's Loewengraben.
OLD_DITCH = [5.5, line("A", (75, 470), (260, 410), (400, 345), (540, 270), (690, 210), (815, 130))]
SITES = {
    "peterskapelle": [50, 40], "rathaus": [-86, -27], "franciscans": [-281, -276], "hofkirche": [511, 396], "wasserturm": [3, -99],
    "freienhof": ("E", 845, 355), "landing": ("E", 780, 345), "hospital": ("E", 660, 610), "hofbridge_landing": ("C", 660, 560),
}


def every(points):
    return [place(p) for p in points]


def length(points):
    return sum(((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** 0.5 for a, b in zip(points, points[1:]))


# Streets that meet the river end behind the quay, not on its edge: name, number of the first point, points in x and south.
ENDS = [
    ("Krongasse", 0, [[-221.3, 134.8]]),
    ("Reussgasse", -1, [[-258.5, 78.5]]),
    # Around the corner to the entrance of the chapel bridge, not against its side.
    ("South of the chapel", 2, [[74.0, -30.0], [80.0, -35.5]]),
    ("To the Reuss bridge", 0, [[-258.5, 78.5], [-247.0, 77.4], [-238.5, 76.8]]),
]


def keep_ashore(streets):
    for name, first, points in ENDS:
        for street in streets:
            if street[0] == name:
                first = first % len(street[2])
                street[2][first:first + len(points)] = points
    return streets


def through_gates(ways, gates):
    """A road that passes a gate goes through its middle."""
    for name, middle, _, course in gates:
        for way in ways:
            if way[0] != "Hof suburb" or name not in ("Outer Weggistor", "Hof gate"):
                continue
            points = way[2]
            nearest = min(range(len(points)), key=lambda i: math.dist(points[i], place(middle)))
            inside, outside = every(course)
            if math.dist(points[max(nearest - 1, 0)], inside) > math.dist(points[max(nearest - 1, 0)], outside):
                inside, outside = outside, inside
            points[nearest:nearest + 1] = [inside, place(middle), outside]
    return ways


def main():
    plan = {
        "source": "tools/make_lucerne_1478.py, read from F. X. Schumacher 1792 and M. Martini 1597, see docs/LUCERNE_1478.md",
        "streets": keep_ashore([[name, half, every(course)] for name, half, course in STREETS]),
        "roads": through_gates([[name, half, every(course)] for name, half, course in ROADS], GATES),
        "squares": [[name, *place(middle), radius] for name, middle, radius in SQUARES],
        "right_bank": every(RIGHT_BANK), "left_bank": every(LEFT_BANK),
        "ditches": [[half, every(course)] for half, course in DITCHES], "brook": [BROOK[0], every(BROOK[1])], "old_ditch": [OLD_DITCH[0], every(OLD_DITCH[1])],
        "bridges": {name: every(course) for name, course in BRIDGES.items()}, "weir": every(WEIR), "mills": every(MILLS),
        "musegg": [[name, *place(at), high, form] for name, at, high, form in MUSEGG],
        "small_town_wall": every(SMALL_TOWN_WALL), "small_town_towers": [[name, *place(at), high, form] for name, at, high, form in SMALL_TOWN_TOWERS],
        "lake_walls": [every(course) for course in LAKE_WALLS], "lake_towers": [[name, *place(at), high, form] for name, at, high, form in LAKE_TOWERS],
        "gates": [[name, *place(at), high, every(way)] for name, at, high, way in GATES],
        "sites": {name: place(at) for name, at in SITES.items()},
    }
    with open(TARGET, "w", encoding="utf-8") as file:
        json.dump(plan, file, ensure_ascii=False, indent=1)
        file.write("\n")
    for name, course in plan["bridges"].items():
        print(name, "%.0f m" % length(course))


if __name__ == "__main__":
    main()
