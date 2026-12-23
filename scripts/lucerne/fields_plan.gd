class_name FieldsPlan
extends RefCounted
## The farmland around Lucerne. Only data. Fields lie in blocks of narrow
## strips, each block belongs to one third of the land: winter grain, summer
## grain, fallow. Farms stand in small groups along the tracks.

enum Third { WINTER, SUMMER, FALLOW, PLOTS }
enum Crop { NONE, SPELT, RYE, OATS, BARLEY, PLOUGHED, WEEDS, HEMP, FLAX, CABBAGE }

const CART: int = GradedWay.Kind.CART
const FOOT: int = GradedWay.Kind.FOOT
## Tracks through the fields: kind, half width, course.
const TRACKS: Array[Array] = [
	[CART, 1.6, [Vector2(-180, 155), Vector2(-160, 160), Vector2(-120, 163), Vector2(-60, 171), Vector2(20, 180), Vector2(80, 196), Vector2(140, 222), Vector2(205, 262), Vector2(262, 302), Vector2(300, 350), Vector2(330, 420), Vector2(345, 508)]],
	[CART, 1.6, [Vector2(-236, 210), Vector2(-215, 250), Vector2(-170, 290), Vector2(-110, 318), Vector2(-50, 352), Vector2(-20, 410), Vector2(-28, 470), Vector2(-25, 508)]],
	[CART, 1.5, [Vector2(20, 180), Vector2(26, 230), Vector2(10, 280), Vector2(-20, 330), Vector2(-46, 354)]],
	[CART, 1.5, [Vector2(-262, 224), Vector2(-290, 190), Vector2(-300, 150), Vector2(-303, 100), Vector2(-306, 60), Vector2(-318, 34), Vector2(-345, 22)]],
	[CART, 1.5, [Vector2(80, 196), Vector2(116, 262), Vector2(152, 320), Vector2(142, 390), Vector2(122, 450), Vector2(118, 508)]],
	# Over the ridge behind the wall, down with steps to the church gate.
	[CART, 1.5, [Vector2(-344, -76), Vector2(-338, -130), Vector2(-334, -190), Vector2(-305, -246), Vector2(-230, -262), Vector2(-140, -266), Vector2(-60, -264), Vector2(0, -262), Vector2(38, -254)]],
	[FOOT, 1.6, [Vector2(38, -254), Vector2(66, -246), Vector2(84, -226), Vector2(100, -206), Vector2(108, -178), Vector2(107, -146), Vector2(101, -119)]],
	# Around the inlet and up the valley behind the church.
	[FOOT, 1.7, [Vector2(101, -119), Vector2(112, -144), Vector2(124, -172), Vector2(148, -190), Vector2(176, -192), Vector2(204, -180)]],
	[CART, 1.6, [Vector2(212, -186), Vector2(201, -204), Vector2(190, -240), Vector2(180, -290), Vector2(172, -350), Vector2(182, -420), Vector2(188, -508)]],
	[FOOT, 1.6, [Vector2(250, -160), Vector2(262, -140), Vector2(286, -128), Vector2(330, -134), Vector2(372, -150)]],
]
## Middle, direction of the strips in degrees, length, breadth of the block,
## which third, bend of the strips in metres.
const BLOCKS: Array[Array] = [
	[Vector2(-60, 149), 86.0, 20.0, 190.0, Third.PLOTS, 0.0], [Vector2(-228, 128), 62.0, 34.0, 60.0, Third.PLOTS, 1.0],
	[Vector2(-116, 214), 78.0, 84.0, 92.0, Third.WINTER, 5.0], [Vector2(-26, 226), 88.0, 88.0, 78.0, Third.SUMMER, -4.0], [Vector2(62, 222), 98.0, 52.0, 60.0, Third.FALLOW, 3.0],
	[Vector2(-262, 158), 70.0, 62.0, 62.0, Third.SUMMER, 4.0], [Vector2(-338, 130), 88.0, 72.0, 44.0, Third.FALLOW, 4.0], [Vector2(-338, 208), 20.0, 80.0, 40.0, Third.WINTER, -4.0],
	[Vector2(-268, 298), 48.0, 84.0, 84.0, Third.FALLOW, 6.0], [Vector2(-184, 334), 62.0, 66.0, 84.0, Third.WINTER, -5.0], [Vector2(-112, 430), 80.0, 92.0, 96.0, Third.SUMMER, 5.0],
	[Vector2(-256, 448), 74.0, 84.0, 104.0, Third.SUMMER, 6.0], [Vector2(-370, 400), 86.0, 90.0, 100.0, Third.WINTER, 5.0], [Vector2(40, 410), 84.0, 100.0, 92.0, Third.WINTER, -6.0],
	[Vector2(70, 310), 66.0, 74.0, 74.0, Third.FALLOW, 5.0], [Vector2(206, 322), 52.0, 84.0, 84.0, Third.WINTER, 5.0], [Vector2(218, 420), 78.0, 96.0, 110.0, Third.FALLOW, -5.0],
	[Vector2(114, 158), 34.0, 54.0, 72.0, Third.SUMMER, 3.0], [Vector2(180, 206), 40.0, 56.0, 64.0, Third.FALLOW, -3.0], [Vector2(300, 288), 48.0, 60.0, 60.0, Third.SUMMER, 3.0],
	[Vector2(-336, -58), 74.0, 26.0, 60.0, Third.PLOTS, 0.0], [Vector2(-318, -150), 90.0, 54.0, 24.0, Third.FALLOW, 2.0],
	[Vector2(-190, -289), 4.0, 96.0, 42.0, Third.SUMMER, 4.0], [Vector2(-82, -290), -4.0, 92.0, 44.0, Third.WINTER, -4.0], [Vector2(8, -284), 8.0, 62.0, 36.0, Third.FALLOW, 3.0],
	[Vector2(140, -250), 82.0, 78.0, 66.0, Third.WINTER, 5.0], [Vector2(206, -330), 84.0, 76.0, 40.0, Third.SUMMER, -3.0], [Vector2(138, -345), 86.0, 76.0, 56.0, Third.FALLOW, 4.0], [Vector2(150, -440), 84.0, 90.0, 54.0, Third.WINTER, 4.0],
	[Vector2(270, -112), -10.0, 60.0, 44.0, Third.SUMMER, 3.0], [Vector2(335, -112), -14.0, 54.0, 36.0, Third.WINTER, 3.0], [Vector2(320, -152), -8.0, 60.0, 26.0, Third.FALLOW, 2.0],
]
## Shares of the crops in each third.
const SOWN: Dictionary = {
	Third.WINTER: [Crop.SPELT, Crop.SPELT, Crop.SPELT, Crop.RYE], Third.SUMMER: [Crop.OATS, Crop.BARLEY, Crop.OATS, Crop.BARLEY],
	Third.FALLOW: [Crop.PLOUGHED, Crop.WEEDS, Crop.WEEDS], Third.PLOTS: [Crop.CABBAGE, Crop.HEMP, Crop.FLAX, Crop.CABBAGE],
}
const STRIP_WIDTH := Vector2(4.6, 8.4)
const PLOT_WIDTH := Vector2(3.4, 6.5)

enum Build { HOUSE, BARN, SHED, HAY, CROSS, CHAPEL, KILN }
## Buildings outside the walls: what, x and z, direction of the front in
## degrees (0 = south, 90 = east), width, depth.
const BUILDINGS: Array[Array] = [
	# In front of the south gate: inn, smithy, sheds.
	[Build.HOUSE, Vector2(-184, 141), 80.0, 10.0, 8.5], [Build.BARN, Vector2(-196, 152), 78.0, 7.0, 9.0], [Build.HOUSE, Vector2(-161, 146), -80.0, 8.0, 7.5], [Build.SHED, Vector2(-151, 141), 0.0, 5.0, 4.0],
	[Build.HOUSE, Vector2(-200, 172), 62.0, 7.5, 7.0], [Build.SHED, Vector2(-210, 164), 62.0, 5.0, 4.0], [Build.HOUSE, Vector2(-168, 170), -70.0, 7.5, 8.0], [Build.CROSS, Vector2(-184, 158.5), 60.0, 0.0, 0.0],
	# Along the track to the east.
	[Build.HOUSE, Vector2(-88, 176.5), 190.0, 9.0, 8.0], [Build.BARN, Vector2(-74, 180), 185.0, 8.0, 10.0], [Build.SHED, Vector2(-97, 172), 95.0, 4.5, 4.0],
	[Build.HOUSE, Vector2(38, 192), 195.0, 9.0, 8.0], [Build.BARN, Vector2(52, 197), 195.0, 8.0, 10.0], [Build.CROSS, Vector2(25, 184.5), 200.0, 0.0, 0.0],
	[Build.HOUSE, Vector2(142, 233), 210.0, 9.0, 8.5], [Build.BARN, Vector2(158, 240), 215.0, 8.0, 11.0], [Build.HOUSE, Vector2(152, 219), 35.0, 8.0, 7.5], [Build.SHED, Vector2(131, 229), 120.0, 5.0, 4.0],
	[Build.HOUSE, Vector2(252, 306), 220.0, 9.0, 8.0], [Build.BARN, Vector2(244, 294), 225.0, 8.0, 10.0],
	# Along the hill road and the track to the south.
	[Build.HOUSE, Vector2(-252, 208), 140.0, 9.0, 8.0], [Build.BARN, Vector2(-243, 226), -60.0, 8.0, 10.0], [Build.SHED, Vector2(-266, 209), 150.0, 5.0, 4.0], [Build.HOUSE, Vector2(-224, 216), 200.0, 8.0, 7.5], [Build.CROSS, Vector2(-238, 217), 100.0, 0.0, 0.0],
	[Build.HOUSE, Vector2(-146, 294), 160.0, 9.0, 8.0], [Build.BARN, Vector2(-134, 299), 160.0, 8.0, 10.0], [Build.HOUSE, Vector2(-34, 362), 120.0, 9.0, 8.0], [Build.BARN, Vector2(-28, 346), 235.0, 8.0, 11.0], [Build.SHED, Vector2(-58, 366), 60.0, 5.0, 4.0],
	[Build.HOUSE, Vector2(10, 306), -60.0, 8.5, 8.0], [Build.BARN, Vector2(2, 318), -60.0, 7.5, 9.5], [Build.HOUSE, Vector2(160, 338), -90.0, 9.0, 8.0], [Build.BARN, Vector2(162, 354), -95.0, 8.0, 10.0],
	[Build.HAY, Vector2(-92, 262), 80.0, 4.5, 4.5], [Build.HAY, Vector2(-330, 172), 100.0, 4.5, 4.5], [Build.HAY, Vector2(82, 340), 60.0, 4.5, 4.5], [Build.HAY, Vector2(-292, 262), 40.0, 4.5, 4.5],
	# Down the river: brickworks and boatmen's sheds.
	[Build.KILN, Vector2(-330, 16), 20.0, 7.0, 7.0], [Build.SHED, Vector2(-318, 21), 10.0, 9.0, 5.0], [Build.HOUSE, Vector2(-315, 48), -80.0, 8.0, 7.5], [Build.BARN, Vector2(-296, 44), 80.0, 7.0, 9.0], [Build.SHED, Vector2(-300, 22), 175.0, 6.0, 4.5],
	# North bank, below the west gate.
	[Build.HOUSE, Vector2(-318, -64), 160.0, 8.0, 7.5], [Build.BARN, Vector2(-329, -80), 100.0, 7.5, 9.0], [Build.SHED, Vector2(-311, -76), 90.0, 4.5, 4.0], [Build.HOUSE, Vector2(-356, -94), 120.0, 8.5, 8.0], [Build.SHED, Vector2(-322, -46), 10.0, 7.0, 4.5], [Build.CROSS, Vector2(-341, -82), 140.0, 0.0, 0.0],
	# On the ridge and in the valley behind the church.
	[Build.HOUSE, Vector2(-250, -273), 10.0, 9.0, 8.0], [Build.BARN, Vector2(-265, -270), 15.0, 8.0, 10.0], [Build.HAY, Vector2(-128, -278), 5.0, 4.5, 4.5], [Build.BARN, Vector2(48, -268), -30.0, 7.5, 9.0],
	[Build.HOUSE, Vector2(178, -222), 100.0, 8.5, 8.0], [Build.BARN, Vector2(174, -238), 100.0, 8.0, 10.0], [Build.HOUSE, Vector2(162, -298), 80.0, 9.0, 8.0], [Build.BARN, Vector2(162, -314), 85.0, 8.0, 10.0], [Build.SHED, Vector2(190, -304), 260.0, 5.0, 4.0],
	# The canons live beside their church.
	[Build.HOUSE, Vector2(203, -196), 115.0, 10.0, 8.0], [Build.HOUSE, Vector2(236, -155.5), 170.0, 10.0, 8.0], [Build.HOUSE, Vector2(251, -149.5), 172.0, 9.0, 8.0], [Build.SHED, Vector2(224, -156), 165.0, 5.0, 4.0],
	# The lepers' house by the road, well away from the town, with its chapel.
	[Build.HOUSE, Vector2(378, -183), 200.0, 10.0, 7.5], [Build.CHAPEL, Vector2(364, -186), 190.0, 4.4, 6.5], [Build.CROSS, Vector2(304, -161), 200.0, 0.0, 0.0],
	[Build.HOUSE, Vector2(300, -138), 185.0, 8.5, 8.0], [Build.BARN, Vector2(286, -140), 175.0, 7.5, 9.5], [Build.HAY, Vector2(236, -128), 60.0, 4.5, 4.5],
]
## Fenced pasture and orchards: four corners, use as in GroundsPlan.
const PADDOCKS: Array[Array] = [
	[[Vector2(-198, 184), Vector2(-178, 176), Vector2(-164, 192), Vector2(-182, 206)], GroundsPlan.Use.ORCHARD],
	[[Vector2(-112, 178), Vector2(-94, 178), Vector2(-92, 192), Vector2(-110, 191)], GroundsPlan.Use.ORCHARD], [[Vector2(34, 200), Vector2(46, 202), Vector2(44, 218), Vector2(31, 216)], GroundsPlan.Use.ORCHARD],
	[[Vector2(-282, 222), Vector2(-262, 232), Vector2(-272, 252), Vector2(-292, 242)], GroundsPlan.Use.ORCHARD], [[Vector2(-360, 58), Vector2(-324, 60), Vector2(-322, 88), Vector2(-356, 86)], GroundsPlan.Use.GOATS],
	[[Vector2(-16, 366), Vector2(0, 372), Vector2(-4, 390), Vector2(-18, 388)], GroundsPlan.Use.ORCHARD], [[Vector2(166, 244), Vector2(186, 258), Vector2(176, 274), Vector2(156, 258)], GroundsPlan.Use.ORCHARD],
	[[Vector2(-388, -134), Vector2(-350, -124), Vector2(-350, -158), Vector2(-388, -172)], GroundsPlan.Use.VINES], [[Vector2(-388, -176), Vector2(-350, -162), Vector2(-348, -192), Vector2(-384, -206)], GroundsPlan.Use.ORCHARD],
	[[Vector2(-300, -258), Vector2(-272, -260), Vector2(-274, -284), Vector2(-298, -280)], GroundsPlan.Use.ORCHARD], [[Vector2(-228, -238), Vector2(-150, -244), Vector2(-150, -257), Vector2(-228, -253)], GroundsPlan.Use.GOATS],
	[[Vector2(-100, -243), Vector2(-20, -240), Vector2(-20, -255), Vector2(-100, -255)], GroundsPlan.Use.ORCHARD],
	[[Vector2(208, -222), Vector2(226, -222), Vector2(224, -252), Vector2(204, -250)], GroundsPlan.Use.ORCHARD], [[Vector2(236, -224), Vector2(276, -222), Vector2(272, -252), Vector2(236, -254)], GroundsPlan.Use.GOATS],
	[[Vector2(120, -200), Vector2(168, -204), Vector2(166, -216), Vector2(118, -212)], GroundsPlan.Use.ORCHARD], [[Vector2(348, -168), Vector2(390, -168), Vector2(388, -156), Vector2(352, -156)], GroundsPlan.Use.BEDS],
	[[Vector2(92, 96), Vector2(118, 104), Vector2(110, 126), Vector2(84, 118)], GroundsPlan.Use.ORCHARD], [[Vector2(-292, 74), Vector2(-277, 74), Vector2(-262, 106), Vector2(-288, 116)], GroundsPlan.Use.ORCHARD],
]
