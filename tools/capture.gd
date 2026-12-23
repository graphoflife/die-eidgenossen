extends Node
## Open tools/capture.tscn and press F6. Takes the milestone screenshots in a
## real window, then measures the frame rate. Edit the values below.

@export var take_screenshots: bool = true
@export var measure_speed: bool = false
## Only these shots; empty = all.
@export var only: Array[String] = []
@export var output_folder: String = "res://docs/screenshots"
## The scene to open.
@export var place: StringName = &"entlebuch"
## The year, and for place = open the spot in Swiss coordinates.
@export var year: int = 1478
@export var point := Vector2(688600, 211600)
@export var quality: StringName = &"high"
## A shot can also name its own season.
@export var season: StringName = &"spring"
@export var settle_seconds: float = 1.3
## At least so many frames as well: on a busy computer the seconds alone are too few.
@export var settle_frames: int = 30
## Stay open and take more pictures on request, see StudioDesk. Empty = close at the end.
@export var studio_folder: String = ""
@export var measure_seconds: float = 5.0

## Camera x, z, height above ground; target x, z, height above ground.
## "player": the player stands at x, z and looks along yaw, pitch (degrees).
const SHOTS: Array[Dictionary] = [
	{name = "00_start_view", hour = 5.1, weather = &"valley_fog", player = [-212.0, 78.0], yaw = 0.0, pitch = -4.5},
	{name = "00_start_view_scale_75", hour = 5.1, weather = &"valley_fog", player = [-212.0, 78.0], yaw = 0.0, pitch = -4.5, scale = 0.75},
	{name = "01_dawn_fog", hour = 6.6, weather = &"valley_fog", from = [-60.0, 130.0, 3.0], to = [-330.0, -160.0, 0.0]},
	{name = "02_midday_sun", hour = 12.5, weather = &"clear", player = [-212.0, 96.0], yaw = -20.0, pitch = -3.0},
	{name = "03_rain", hour = 14.0, weather = &"rain", player = [-236.0, 90.0], yaw = -8.0, pitch = -4.0},
	{name = "04_dusk", hour = 19.05, weather = &"clear", player = [-254.0, 40.0], yaw = 56.0, pitch = 2.0},
	{name = "10_sunset_from_the_pass", hour = 18.75, weather = &"clear", from = [380.0, -40.0, 3.0], to = [-300.0, -270.0, 330.0]},
	{name = "11_sunrise_from_the_pass", hour = 5.25, weather = &"clear", from = [440.0, -40.0, 3.0], to = [508.0, -64.0, 34.0]},
	{name = "12_dawn_facing_west", hour = 5.0, weather = &"valley_fog", from = [-60.0, 130.0, 3.0], to = [-330.0, -100.0, 70.0]},
	{name = "13_sun_behind_west_ridge", hour = 17.9, weather = &"clear", player = [-240.0, 60.0], yaw = 74.0, pitch = 4.0},
	{name = "14_valley_before_sun_reaches_it", hour = 6.3, weather = &"clear", player = [-262.0, 100.0], yaw = -72.0, pitch = 6.0},
	{name = "15_river", hour = 11.0, weather = &"clear", from = [-262.0, 62.0, 2.2], to = [-285.0, -10.0, 0.0]},
	{name = "16_river_close", hour = 15.0, weather = &"overcast", player = [-262.0, 24.0], yaw = 40.0, pitch = -16.0},
	{name = "17_lake_morning", hour = 9.0, weather = &"clear", from = [-296.0, -72.0, 2.4], to = [-335.0, -200.0, 6.0]},
	{name = "18_lake_sunset", hour = 18.7, weather = &"clear", player = [-283.0, -118.0], yaw = 62.0, pitch = -4.0},
	{name = "19_lake_from_above", hour = 13.0, weather = &"clear", from = [-235.0, -60.0, 9.0], to = [-325.0, -140.0, 0.0]},
	{name = "20_lake_rain", hour = 14.0, weather = &"rain", player = [-300.0, -76.0], yaw = 15.0, pitch = -8.0},
	{name = "21_hamlet_morning", hour = 7.6, weather = &"clear", from = [-174.0, 2.0, 7.0], to = [-232.0, 30.0, 0.0]},
	{name = "22_inn_front", hour = 9.3, weather = &"clear", from = [-212.0, 23.0, 1.9], to = [-229.0, 33.5, 2.4]},
	{name = "23_inn_room_day", hour = 10.0, weather = &"overcast", player = [-226.4, 32.1], up = 0.45, yaw = 122.0, pitch = -7.0},
	{name = "24_inn_room_night", hour = 21.5, weather = &"rain", player = [-226.7, 34.9], up = 0.45, yaw = 50.0, pitch = -7.0},
	{name = "25_chapel", hour = 18.3, weather = &"clear", player = [-186.5, -12.5], yaw = 24.0, pitch = 6.0},
	{name = "44_lake_lane", hour = 10.0, weather = &"clear", player = [-271.0, -90.0], yaw = 0.0, pitch = -6.0},
	{name = "26_hamlet_night", hour = 20.4, weather = &"overcast", player = [-212.0, 62.0], yaw = 22.0, pitch = -1.0},
	{name = "27_hamlet_rain", hour = 15.0, weather = &"rain", player = [-216.0, 2.0], yaw = 172.0, pitch = -4.0},
	{name = "28_path_start", hour = 10.0, weather = &"clear", trail = 0.27, yaw = 0.0, pitch = 0.0},
	{name = "29_footbridge", hour = 11.0, weather = &"overcast", bridge = 9.0, yaw = 12.0, pitch = -8.0},
	{name = "30_path_in_snowfall", hour = 14.0, weather = &"snowfall", trail = 0.62, yaw = 0.0, pitch = -4.0, walk = 4.0},
	{name = "31_blizzard", hour = 15.0, weather = &"blizzard", trail = 0.86, yaw = 0.0, pitch = -3.0, walk = 3.0},
	{name = "32_shelter_in_blizzard", hour = 17.6, weather = &"blizzard", shelter = Vector3(-3.5, 0.3, 9.0), yaw = -16.0, pitch = 0.0},
	{name = "33_shelter_room", hour = 17.6, weather = &"blizzard", shelter = Vector3(-0.3, 0.5, 0.5), yaw = -46.0, pitch = -8.0},
	{name = "34_hamlet_in_snow", hour = 9.0, weather = &"snowfall", player = [-216.0, 2.0], yaw = 172.0, pitch = -4.0, walk = 2.0},
	{name = "35_thunderstorm", hour = 17.0, weather = &"thunderstorm", player = [-212.0, 78.0], yaw = 12.0, pitch = 3.0, flash = true},
	{name = "36_smoke", hour = 7.9, weather = &"clear", from = [-206.0, -4.0, 5.0], to = [-229.0, 34.0, 5.0]},
	{name = "37_tracks", hour = 11.0, weather = &"clear", snow = true, trail = 0.70, yaw = 0.0, pitch = -24.0, walk = 5.0, turn_after = 155.0},
	{name = "38_panel", hour = 12.0, weather = &"clear", trail = 0.5, yaw = 0.0, pitch = -2.0, panel = true},
	{name = "39_wayside_cross", hour = 16.5, weather = &"clear", trail = 0.293, yaw = -14.0, pitch = 3.0},
	{name = "40_shelter_clear", hour = 10.0, weather = &"clear", shelter = Vector3(-4.5, 0.3, 11.0), yaw = -20.0, pitch = 2.0},
	{name = "41_frozen", hour = 13.0, weather = &"blizzard", trail = 0.95, yaw = 0.0, pitch = -4.0, warmth = 0.2},
	{name = "42_flowers", hour = 10.5, weather = &"clear", player = [-262.0, 84.0], yaw = -30.0, pitch = -12.0, walk = 1.2},
	{name = "43_figure", hour = 15.5, weather = &"clear", player = [-215.0, 40.0], yaw = 20.0, pitch = -6.0, walk = 1.0, turn_after = 140.0},
	# Lucerne
	{name = "50_lucerne_arrival", place = &"lucerne", hour = 16.2, weather = &"clear", player = [-440.0, 261.0], yaw = -50.0, pitch = -4.0},
	{name = "51_lucerne_chapel_bridge", place = &"lucerne", hour = 10.0, weather = &"clear", from = [-26.0, 40.0, 6.5], to = [48.0, 4.0, 13.0]},
	{name = "52_lucerne_market", place = &"lucerne", hour = 11.5, weather = &"clear", player = [-124.0, -84.0], yaw = -75.0, pitch = 2.0},
	{name = "53_lucerne_street", place = &"lucerne", hour = 15.0, weather = &"clear", player = [-215.0, -52.0], yaw = -92.0, pitch = 3.0},
	{name = "54_lucerne_lake_view", place = &"lucerne", hour = 9.0, weather = &"clear", from = [66.0, -66.0, 3.0], to = [600.0, 900.0, 60.0]},
	{name = "55_lucerne_pilatus", place = &"lucerne", hour = 9.5, weather = &"clear", from = [0.0, -70.0, 9.0], to = [-330.0, 600.0, 90.0]},
	{name = "56_lucerne_on_the_bridge", place = &"lucerne", hour = 17.0, weather = &"clear", player = [38.5, 32.0], yaw = 12.0, pitch = -2.0, up = 9.0},
	{name = "57_lucerne_wall", place = &"lucerne", hour = 17.3, weather = &"clear", from = [-150.0, -262.0, 16.0], to = [40.0, 60.0, 8.0]},
	{name = "58_lucerne_dusk", place = &"lucerne", hour = 19.0, weather = &"clear", from = [96.0, 74.0, 4.0], to = [-60.0, -70.0, 9.0]},
	{name = "59_lucerne_rain", place = &"lucerne", hour = 17.8, weather = &"rain", player = [-172.0, 100.0], yaw = 0.0, pitch = 2.0},
	{name = "60_lucerne_hofkirche", place = &"lucerne", hour = 17.0, weather = &"clear", from = [108.0, -88.0, 7.0], to = [235.0, -185.0, 12.0]},
	{name = "61_lucerne_valley_fog", place = &"lucerne", hour = 6.4, weather = &"valley_fog", player = [-440.0, 261.0], yaw = -50.0, pitch = -5.0},
	{name = "62_lucerne_photo_east", place = &"lucerne", hour = 15.0, weather = &"clear", fov = 40.0, from = [-80.0, -219.0, 24.0], to = [826.0, 204.0, 18.0]},
	{name = "63_lucerne_photo_south", place = &"lucerne", hour = 15.0, weather = &"clear", fov = 40.0, from = [-80.0, -219.0, 24.0], to = [-460.0, 706.0, 60.0]},
	{name = "64_lucerne_photo_pilatus", place = &"lucerne", hour = 10.5, weather = &"clear", fov = 38.0, from = [-20.0, -52.0, 3.0], to = [-440.0, 860.0, 90.0]},
	# Any spot of the big map, see `point` and `year`.
	{name = "100_open_n", place = &"open", hour = 10.0, weather = &"clear", player = [0.0, 0.0], yaw = 0.0, pitch = -4.0},
	{name = "101_open_e", place = &"open", hour = 10.0, weather = &"clear", player = [0.0, 0.0], yaw = -90.0, pitch = -4.0},
	{name = "102_open_s", place = &"open", hour = 10.0, weather = &"clear", player = [0.0, 0.0], yaw = 180.0, pitch = -4.0},
	{name = "103_open_w", place = &"open", hour = 10.0, weather = &"clear", player = [0.0, 0.0], yaw = 90.0, pitch = -4.0},
	{name = "104_open_above", place = &"open", hour = 11.0, weather = &"clear", from = [-300.0, 380.0, 90.0], to = [0.0, 0.0, 0.0]},
	{name = "105_open_map", place = &"open", hour = 11.0, weather = &"clear", player = [0.0, 0.0], yaw = 0.0, pitch = -4.0, panel = true},
	{name = "110_valley_arrival", place = &"entlebuch_1478", hour = 9.0, weather = &"clear", player = [-323.3, -424.0], yaw = 182.0, pitch = -3.0},
	{name = "111_valley_bridge", place = &"entlebuch_1478", hour = 10.0, weather = &"clear", from = [-272.0, -208.0, 1.4], to = [-248.0, -196.0, 1.0]},
	{name = "112_valley_hamlet", place = &"entlebuch_1478", hour = 16.5, weather = &"clear", player = [-222.0, -8.0], yaw = 190.0, pitch = -3.0},
	{name = "113_valley_river", place = &"entlebuch_1478", hour = 11.0, weather = &"clear", player = [-311.0, 100.0], yaw = 18.0, pitch = -7.0},
	{name = "119_valley_square", place = &"entlebuch_1478", hour = 10.0, weather = &"clear", from = [-196.0, 108.0, 2.0], to = [-212.0, 74.0, 1.4]},
	{name = "119b_gold_washer", place = &"entlebuch_1478", hour = 11.0, weather = &"clear", player = [184.0, 74.0], yaw = -10.0, pitch = -8.0},
	{name = "119c_lookout", place = &"entlebuch_1478", hour = 17.0, weather = &"clear", player = [41.0, 420.0], yaw = 45.0, pitch = -4.0},
	{name = "119d_rapids", place = &"entlebuch_1478", hour = 12.0, weather = &"clear", from = [-312.0, 98.0, 1.5], to = [-326.0, 60.0, 0.0]},
	{name = "114_valley_forest", place = &"entlebuch_1478", hour = 11.0, weather = &"clear", trail = 0.66, yaw = 0.0, pitch = -3.0},
	{name = "115_valley_above", place = &"entlebuch_1478", hour = 10.5, weather = &"clear", from = [-60.0, 330.0, 70.0], to = [-230.0, 20.0, 0.0]},
	{name = "116_valley_top", place = &"entlebuch_1478", hour = 11.0, weather = &"clear", from = [120.0, 420.0, 330.0], to = [-120.0, 0.0, 0.0]},
	{name = "117_valley_evening", place = &"entlebuch_1478", hour = 19.3, weather = &"clear", player = [-206.0, 150.0], yaw = 12.0, pitch = -3.0},
	{name = "118_valley_plain", place = &"entlebuch_1478", hour = 16.0, weather = &"clear", from = [-296.0, 190.0, 3.0], to = [-240.0, 60.0, 5.0]},
	{name = "120_pass_way_up", place = &"entlebuch_pass_1478", hour = 10.0, weather = &"clear", player = [-450.0, 74.0], yaw = -90.0, pitch = 2.0},
	{name = "121_pass_alp", place = &"entlebuch_pass_1478", hour = 10.5, weather = &"clear", player = [-272.0, 8.0], yaw = 60.0, pitch = -4.0},
	{name = "122_pass_shelter", place = &"entlebuch_pass_1478", hour = 15.0, weather = &"clear", trail = 0.60, yaw = 0.0, pitch = -4.0},
	{name = "123_pass_evening", place = &"entlebuch_pass_1478", hour = 18.6, weather = &"clear", player = [330.0, 84.0], yaw = 92.0, pitch = -8.0},
	{name = "124_pass_east", place = &"entlebuch_pass_1478", hour = 9.0, weather = &"clear", player = [344.0, 74.0], yaw = -90.0, pitch = -5.0},
	{name = "126_pass_spring", place = &"entlebuch_pass_1478", hour = 11.0, weather = &"clear", from = [37.0, 121.0, 1.7], to = [31.0, 128.0, 0.4]},
	{name = "127_pass_stone", place = &"entlebuch_pass_1478", hour = 17.0, weather = &"clear", player = [329.0, 96.0], yaw = -55.0, pitch = -4.0},
	{name = "125_pass_above", place = &"entlebuch_pass_1478", hour = 11.0, weather = &"clear", from = [-420.0, 250.0, 130.0], to = [60.0, 40.0, 0.0]},
	{name = "80_pilatus_n", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = 0.0, pitch = -5.0},
	{name = "81_pilatus_ne", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = -45.0, pitch = -5.0},
	{name = "82_pilatus_e", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = -90.0, pitch = -5.0},
	{name = "83_pilatus_se", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = -135.0, pitch = -5.0},
	{name = "84_pilatus_s", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = 180.0, pitch = -5.0},
	{name = "85_pilatus_sw", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = 135.0, pitch = -5.0},
	{name = "86_pilatus_w", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = 90.0, pitch = -5.0},
	{name = "87_pilatus_nw", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], up = 0.4, yaw = 45.0, pitch = -5.0},
	{name = "80_rigi_n", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = 0.0, pitch = -5.0},
	{name = "81_rigi_ne", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = -45.0, pitch = -5.0},
	{name = "82_rigi_e", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = -90.0, pitch = -5.0},
	{name = "83_rigi_se", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = -135.0, pitch = -5.0},
	{name = "84_rigi_s", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = 180.0, pitch = -5.0},
	{name = "85_rigi_sw", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = 135.0, pitch = -5.0},
	{name = "86_rigi_w", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = 90.0, pitch = -5.0},
	{name = "87_rigi_nw", place = &"rigi", hour = 10.0, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = 45.0, pitch = -5.0},
	{name = "90_rigi_alps_south", place = &"rigi", hour = 10.0, weather = &"clear", fov = 30.0, from = [0.0, 0.0, 9.0], to = [-22500.0, 52250.0, 0.0]},
	{name = "91_rigi_pilatus", place = &"rigi", hour = 10.0, weather = &"clear", fov = 26.0, from = [0.0, 0.0, 9.0], to = [-18425.0, 9400.0, 0.0]},
	{name = "92_rigi_lake_zug", place = &"rigi", hour = 10.0, weather = &"clear", fov = 50.0, from = [0.0, 0.0, 9.0], to = [1000.0, -9750.0, 0.0]},
	{name = "93_rigi_lauerz_mythen", place = &"rigi", hour = 10.0, weather = &"clear", fov = 40.0, from = [0.0, 0.0, 9.0], to = [12000.0, 2750.0, 0.0]},
	{name = "90_pilatus_jungfrau", place = &"pilatus", hour = 10.0, weather = &"clear", fov = 24.0, from = [0.0, 0.0, 9.0], to = [-20175.0, 48800.0, 0.0]},
	{name = "91_pilatus_titlis", place = &"pilatus", hour = 10.0, weather = &"clear", fov = 30.0, from = [0.0, 0.0, 9.0], to = [15375.0, 22450.0, 0.0]},
	{name = "92_pilatus_rigi", place = &"pilatus", hour = 10.0, weather = &"clear", fov = 34.0, from = [0.0, 0.0, 9.0], to = [18425.0, -9400.0, 0.0]},
	{name = "93_pilatus_lucerne", place = &"pilatus", hour = 10.0, weather = &"clear", fov = 30.0, from = [0.0, 0.0, 9.0], to = [4975.0, -8650.0, 0.0]},
	{name = "110_rigi_goldau", place = &"rigi", hour = 10.0, weather = &"clear", fov = 50.0, from = [228.0, -25.0, 2.6], to = [511.0, 22.0, 96.0]},
	{name = "111_rigi_goldau_evening", place = &"rigi", hour = 17.2, weather = &"clear", fov = 50.0, from = [228.0, -25.0, 2.6], to = [511.0, 22.0, 96.0]},
	{name = "112_goldau_morning", place = &"goldau_1478", hour = 7.9, weather = &"clear", from = [-88.0, -58.0, 8.0], to = [40.0, 40.0, 4.0]},
	{name = "113_goldau_road", place = &"goldau_1478", hour = 10.5, weather = &"clear", from = [-34.0, 3.0, 1.8], to = [30.0, 40.0, 3.0]},
	{name = "114_goldau_chapel", place = &"goldau_1478", hour = 16.5, weather = &"clear", from = [8.0, 24.0, 1.8], to = [33.0, 48.0, 3.4]},
	{name = "115_goldau_above", place = &"goldau_1478", hour = 14.5, weather = &"clear", from = [-60.0, 190.0, 38.0], to = [70.0, 50.0, 0.0]},
	{name = "116_goldau_dusk", place = &"goldau_1478", hour = 19.0, weather = &"clear", from = [130.0, 89.0, 1.8], to = [60.0, 58.0, 3.0]},
	{name = "117_goldau_bridge", place = &"goldau_1478", hour = 9.0, weather = &"clear", from = [-120.0, -54.0, 2.0], to = [-100.0, -24.0, 1.0]},
	{name = "118_goldau_people", place = &"goldau_1478", hour = 9.5, weather = &"clear", from = [38.0, 38.0, 1.7], to = [44.0, 46.0, 1.2]},
	{name = "118_goldau_talk", place = &"goldau_1478", hour = 9.5, weather = &"clear", fov = 45.0, from = [48.0, 49.5, 1.6], to = [44.0, 46.0, 1.2]},
	{name = "118_goldau_fork", place = &"goldau_1478", hour = 10.5, weather = &"clear", fov = 45.0, from = [180.0, 109.0, 1.6], to = [176.0, 113.0, 1.2]},
	{name = "119_goldau_yard", place = &"goldau_1478", hour = 8.5, weather = &"clear", from = [60.0, 62.0, 2.0], to = [84.0, 80.0, 0.8]},
	{name = "126_goldau_cross_near", place = &"goldau_1807", hour = 9.5, weather = &"overcast", from = [40.5, 41.5, 1.7], to = [34.0, 47.4, 1.1]},
	{name = "127_goldau_digger", place = &"goldau_1807", hour = 10.0, weather = &"clear", from = [-39.5, -28.5, 1.6], to = [-44.0, -32.5, 0.9]},
	{name = "128_goldau_rubble_near", place = &"goldau_1807", hour = 10.0, weather = &"clear", from = [120.0, 20.0, 1.6], to = [126.0, 12.0, 0.0]},
	{name = "138_ruetli_fire", place = &"ruetli_1291", hour = 18.6, weather = &"clear", from = [63.6, 90.2, 1.6], to = [58.4, 93.2, 0.8]},
	{name = "138_ruetli_faces", place = &"ruetli_1291", hour = 18.2, weather = &"clear", fov = 30.0, from = [62.2, 94.6, 1.35], to = [58.4, 93.2, 1.1]},
	{name = "129_goldau_wood", place = &"goldau_1807", hour = 10.0, weather = &"clear", from = [-31.0, -27.0, 1.6], to = [-44.0, -32.5, 0.3]},
	{name = "126_goldau_faces", place = &"goldau_1807", hour = 10.5, weather = &"clear", fov = 34.0, from = [33.6, 43.0, 1.5], to = [37.6, 45.0, 1.1]},
	{name = "139_ruetli_trail", place = &"ruetli_1291", hour = 9.5, weather = &"clear", from = [44.0, 112.0, 1.7], to = [47.0, 80.0, 0.6]},
	{name = "120_goldau_debris", place = &"goldau_1807", hour = 9.0, weather = &"clear", from = [-104.0, -40.0, 5.0], to = [30.0, 0.0, 2.0]},
	{name = "121_goldau_cross", place = &"goldau_1807", hour = 17.2, weather = &"clear", from = [40.5, 37.5, 1.7], to = [32.0, 48.5, 1.7]},
	{name = "122_goldau_debris_road", place = &"goldau_1807", hour = 10.5, weather = &"clear", from = [40.0, -2.0, 1.8], to = [90.0, 36.0, 1.6]},
	{name = "123_goldau_giant", place = &"goldau_1807", hour = 15.0, weather = &"clear", from = [322.0, 92.0, 1.8], to = [372.0, 52.0, 3.0]},
	{name = "124_goldau_debris_above", place = &"goldau_1807", hour = 14.5, weather = &"clear", from = [40.0, 260.0, 45.0], to = [60.0, 40.0, 0.0]},
	{name = "125_goldau_debris_fog", place = &"goldau_1807", hour = 6.7, weather = &"valley_fog", from = [-60.0, -78.0, 2.0], to = [-10.0, -40.0, 3.0]},
	{name = "130_ruetli_stage", place = &"ruetli_1291", hour = 9.5, weather = &"clear", player = [6.0, 226.0], yaw = -24.0, pitch = -4.0},
	{name = "131_ruetli_morning", place = &"ruetli_1291", hour = 7.4, weather = &"clear", from = [50.0, 82.0, 1.9], to = [120.0, 130.0, 14.0]},
	{name = "132_ruetli_uri", place = &"ruetli_1291", hour = 10.5, weather = &"clear", from = [44.0, 60.0, 1.9], to = [110.0, 160.0, 4.0]},
	{name = "133_ruetli_dusk", place = &"ruetli_1291", hour = 19.1, weather = &"clear", from = [52.0, 97.0, 1.9], to = [90.0, 78.0, 3.0]},
	{name = "134_ruetli_moon", place = &"ruetli_1291", hour = 21.2, weather = &"clear", from = [49.0, 88.0, 2.0], to = [100.0, 116.0, 14.0]},
	{name = "135_ruetli_landing", place = &"ruetli_1291", hour = 11.0, weather = &"clear", from = [96.5, -56.0, 2.2], to = [108.0, -45.0, 0.3]},
	{name = "136_ruetli_above", place = &"ruetli_1291", hour = 13.0, weather = &"clear", from = [250.0, -60.0, 90.0], to = [40.0, 80.0, 0.0]},
	{name = "137_ruetli_hut", place = &"ruetli_1291", hour = 16.0, weather = &"clear", from = [10.0, 74.0, 1.9], to = [-13.0, 62.0, 1.6]},
	{name = "94_rigi_fog_sea", place = &"rigi", hour = 7.5, weather = &"valley_fog", player = [2.0, -1.0], up = 0.4, yaw = 150.0, pitch = -6.0},
	{name = "95_rigi_sunset", place = &"rigi", hour = 18.6, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = 80.0, pitch = -4.0},
	{name = "96_rigi_sunrise", place = &"rigi", hour = 5.75, weather = &"clear", player = [0.0, 0.0], up = 0.4, yaw = -100.0, pitch = -4.0},
	{name = "97_rigi_rain", place = &"rigi", hour = 14.0, weather = &"rain", player = [0.0, 0.0], up = 0.4, yaw = 120.0, pitch = -4.0},
	{name = "98_rigi_path", place = &"rigi", hour = 10.0, weather = &"clear", player = [-300.0, 160.0], up = 0.4, yaw = -70.0, pitch = -2.0},
	{name = "99_rigi_from_below", place = &"rigi", hour = 11.0, weather = &"clear", from = [300.0, 420.0, 6.0], to = [0.0, 0.0, 0.0]},
	{name = "70_pilatus_north", place = &"pilatus", hour = 10.0, weather = &"clear", player = [-2.0, 0.0], yaw = -33.0, pitch = -14.0},
	{name = "71_pilatus_alps", place = &"pilatus", hour = 9.0, weather = &"clear", player = [2.0, 7.0], yaw = 165.0, pitch = -5.0},
	{name = "72_pilatus_ridge", place = &"pilatus", hour = 11.0, weather = &"clear", player = [-272.0, 64.0], yaw = -80.0, pitch = 4.0},
	{name = "73_pilatus_arrival", place = &"pilatus", hour = 14.0, weather = &"clear", player = [-438.0, 18.0], yaw = -88.0, pitch = 2.0},
	{name = "74_pilatus_sunrise", place = &"pilatus", hour = 5.6, weather = &"clear", player = [2.0, -2.0], yaw = -65.0, pitch = -6.0},
	{name = "75_pilatus_lucerne", place = &"pilatus", hour = 10.0, weather = &"clear", fov = 14.0, from = [2.0, -4.0, 2.0], to = [1003.0, -1782.0, 0.0]},
	{name = "100_lucerne_harbour", place = &"lucerne", hour = 10.0, weather = &"clear", from = [81.0, 42.0, 13.5], to = [60.0, 66.0, 3.0]},
	{name = "101_lucerne_river_lane", place = &"lucerne", hour = 10.0, weather = &"clear", player = [-20.0, -56.3], yaw = 80.0, pitch = -4.0},
	{name = "102_lucerne_fields_south", place = &"lucerne", hour = 10.5, weather = &"clear", from = [-140.0, 129.0, 11.0], to = [-60.0, 330.0, 0.0]},
	{name = "103_lucerne_from_above", place = &"lucerne", hour = 11.0, weather = &"clear", from = [-60.0, 420.0, 105.0], to = [-70.0, 60.0, 0.0]},
	{name = "104_lucerne_field_track", place = &"lucerne", hour = 9.5, weather = &"clear", player = [-30.0, 175.5], yaw = 200.0, pitch = -6.0},
	{name = "105_lucerne_great_church", place = &"lucerne", hour = 10.0, weather = &"clear", from = [130.0, -60.0, 17.0], to = [250.0, -170.0, 4.0]},
	{name = "106_lucerne_from_lake", place = &"lucerne", hour = 10.0, weather = &"clear", from = [150.0, -20.0, 11.0], to = [40.0, -60.0, 6.0]},
	{name = "107_lucerne_vines", place = &"lucerne", hour = 14.0, weather = &"clear", player = [-110.0, -205.0], yaw = 150.0, pitch = -10.0},
	# Plants. Open places need `point`: meadow and wood 671500, 201000 (Stans), lily 656700, 221500 (Lake Sempach).
	{name = "110_plants_meadow", place = &"open", hour = 10.0, weather = &"clear", from = [0.0, 0.0, 0.9], to = [0.0, -8.0, 0.1]},
	{name = "110_plants_wood", place = &"open", hour = 10.0, weather = &"clear", from = [-440.0, -360.0, 1.7], to = [-455.0, -375.0, 1.0]},
	{name = "110_plants_lily", place = &"open", hour = 10.0, weather = &"clear", plant = &"water_lily", near = [-162.0, 58.0], away = 3.0},
	{name = "110_edelweiss", place = &"pilatus", season = &"summer", hour = 11.0, weather = &"clear", plant = &"edelweiss", near = [-36.0, 108.0], away = 0.6},
	{name = "110_edelweiss_3m", place = &"pilatus", season = &"summer", hour = 11.0, weather = &"clear", plant = &"edelweiss", near = [-36.0, 108.0], away = 3.0},
	{name = "110_plants_rose", place = &"pilatus", season = &"summer", hour = 11.0, weather = &"clear", from = [-31.0, 115.0, 1.2], to = [-36.5, 107.0, 0.3]},
	{name = "110_plants_spruce", place = &"rigi", season = &"summer", hour = 11.0, weather = &"clear", from = [-440.0, -440.0, 1.7], to = [-455.0, -455.0, 1.0]},
	{name = "110_plants_ridge", place = &"pilatus", season = &"summer", hour = 11.0, weather = &"clear", plant = &"gentian_spring", near = [-36.0, 108.0], away = 1.6},
	{name = "110_plants_alp", place = &"rigi", hour = 10.0, weather = &"clear", from = [-150.0, 175.0, 1.0], to = [-155.0, 183.0, 0.1]},
	{name = "130_lucerne78_arrival", place = &"lucerne_1478", hour = 10.0, weather = &"clear", from = [-520.0, 300.0, 9.0], to = [-60.0, 20.0, 0.0]},
	{name = "131_lucerne78_chapel_bridge", above_water = true, place = &"lucerne_1478", hour = 10.0, weather = &"clear", from = [-98.0, 168.0, 6.5], to = [40.0, 40.0, 5.0]},
	{name = "132_lucerne78_market", place = &"lucerne_1478", hour = 11.5, weather = &"clear", player = [-101.0, 7.0], yaw = -12.0, pitch = 2.0},
	{name = "133_lucerne78_pilatus", place = &"lucerne_1478", hour = 9.5, weather = &"clear", player = [-66.8, 46.5], up = 4.2, yaw = 162.0, pitch = 3.0},
	{name = "134_lucerne78_musegg", place = &"lucerne_1478", hour = 15.0, weather = &"clear", from = [-190.0, -240.0, 13.0], to = [60.0, 160.0, 0.0]},
	{name = "135_lucerne78_dusk", above_water = true, place = &"lucerne_1478", hour = 19.0, weather = &"clear", from = [60.0, 140.0, 4.0], to = [-60.0, 20.0, 9.0]},
	{name = "136_lucerne78_above", place = &"lucerne_1478", hour = 11.0, weather = &"clear", from = [120.0, 520.0, 210.0], to = [-60.0, 20.0, 0.0]},
	{name = "137_lucerne78_street", place = &"lucerne_1478", hour = 13.0, weather = &"clear", player = [-52.0, -98.0], yaw = 58.0, pitch = 2.0},
	{name = "138_lucerne78_mills", above_water = true, place = &"lucerne_1478", hour = 14.0, weather = &"clear", from = [-300.0, 118.0, 8.0], to = [-380.0, 20.0, 3.0]},
	{name = "139_lucerne78_great_church", above_water = true, place = &"lucerne_1478", hour = 16.0, weather = &"clear", from = [330.0, -240.0, 9.0], to = [500.0, -380.0, 10.0]},
	{name = "140_lucerne78_river_front", above_water = true, place = &"lucerne_1478", hour = 11.0, weather = &"clear", from = [-200.0, 150.0, 5.0], to = [-120.0, 40.0, 5.0]},
	{name = "141_lucerne78_small_town", place = &"lucerne_1478", hour = 15.0, weather = &"clear", from = [-215.0, 400.0, 12.0], to = [-250.0, 200.0, 4.0]},
	{name = "142_lucerne78_brook", place = &"lucerne_1478", hour = 12.0, weather = &"clear", from = [-310.0, 262.0, 3.4], to = [-298.0, 206.0, 1.0]},
	{name = "143_lucerne78_mill_lane", place = &"lucerne_1478", hour = 12.5, weather = &"clear", player = [-262.0, 7.5], yaw = 96.0, pitch = 2.0},
	{name = "144_lucerne78_kriens_road", place = &"lucerne_1478", hour = 10.0, weather = &"clear", player = [-388.0, 510.0], yaw = -20.0, pitch = 1.0},
	{name = "146_lucerne78_woodcut", above_water = true, place = &"lucerne_1478", hour = 10.0, weather = &"clear", from = [205.0, 14.0, 38.0], to = [-60.0, 4.0, 0.0]},
	{name = "147_lucerne78_bridge_close", above_water = true, place = &"lucerne_1478", hour = 10.0, weather = &"clear", from = [66.0, 72.0, 2.6], to = [30.0, 78.0, 3.2]},
	{name = "148_lucerne78_on_bridge", place = &"lucerne_1478", hour = 10.0, weather = &"clear", player = [55.0, 31.0], up = 5.8, yaw = 148.0, pitch = 2.0},
	{name = "149_lucerne78_works", above_water = true, place = &"lucerne_1478", hour = 10.0, weather = &"clear", from = [38.0, 158.0, 6.0], to = [2.0, 104.0, 4.0]},
	{name = "150_rigi_to_lucerne", place = &"rigi", hour = 10.0, weather = &"clear", from = [-160.0, 30.0, 12.0], to = [-13525.0, 650.0, -1310.0], fov = 9.0},
	{name = "151_lucerne78_night", place = &"lucerne_1478", hour = 21.5, weather = &"clear", player = [-101.0, 7.0], yaw = -12.0, pitch = 2.0},
	{name = "152_lucerne78_rain", place = &"lucerne_1478", hour = 16.0, weather = &"rain", player = [55.0, 31.0], up = 5.8, yaw = -32.0, pitch = 2.0},
	{name = "153_lucerne78_wine_market", place = &"lucerne_1478", hour = 11.0, weather = &"clear", from = [-170.5, 5.0, 3.6], to = [-187.0, 15.0, 2.4]},
	{name = "154_lucerne78_morning", place = &"lucerne_1478", hour = 6.8, weather = &"clear", above_water = true, from = [120.0, 40.0, 4.0], to = [20.0, 70.0, 6.0]},
	{name = "170_lucerne78_smithy", place = &"lucerne_1478", hour = 11.0, weather = &"clear", work = &"smithy", from_road = true},
	{name = "171_lucerne78_basel_road", place = &"lucerne_1478", hour = 10.0, weather = &"clear", work = &"hostel"},
	{name = "172_lucerne78_boat_builder", place = &"lucerne_1478", hour = 10.0, weather = &"clear", work = &"boat_builder"},
	{name = "173_lucerne78_tanners", place = &"lucerne_1478", hour = 12.0, weather = &"clear", work = &"tanners"},
	{name = "174_lucerne78_warehouse", place = &"lucerne_1478", hour = 11.0, weather = &"clear", work = &"warehouse"},
	{name = "175_lucerne78_landing", place = &"lucerne_1478", hour = 11.0, weather = &"clear", work = &"hoist"},
	{name = "176_lucerne78_rope_walk", place = &"lucerne_1478", hour = 15.0, weather = &"clear", work = &"rope_walk"},
	{name = "177_lucerne78_brick_kiln", place = &"lucerne_1478", hour = 16.0, weather = &"clear", work = &"brick_kiln"},
	{name = "178_lucerne78_hospital_court", place = &"lucerne_1478", hour = 12.0, weather = &"clear", work = &"hospital_court"},
	{name = "179_lucerne78_herb_garden", place = &"lucerne_1478", hour = 12.0, weather = &"clear", work = &"herb_garden"},
	{name = "183_lucerne78_inn_court", place = &"lucerne_1478", hour = 12.0, weather = &"clear", work = &"inn_court", back = 6.0, aside = 3.0},
	{name = "184_lucerne78_schal_rain", place = &"lucerne_1478", hour = 14.0, weather = &"rain", player = [-186.7, 14.6], yaw = 60.0, pitch = 4.0},
	{name = "185_lucerne78_rowers", place = &"lucerne_1478", hour = 10.0, weather = &"clear", above_water = true, boat = 1},
	{name = "186_lucerne78_arcade_rain", place = &"lucerne_1478", hour = 14.0, weather = &"rain", arcade = true},
	{name = "180_bridge_fire", place = &"lucerne_1993", season = &"summer", hour = 1.2, weather = &"clear", above_water = true, from = [95.0, 78.0, 3.5], to = [10.0, 92.0, 9.0]},
	{name = "181_bridge_fire_close", place = &"lucerne_1993", season = &"summer", hour = 1.2, weather = &"clear", player = [80.0, -17.0], up = 4.2, yaw = 160.0, pitch = 4.0},
	{name = "182_bridge_after_fire", place = &"lucerne_1993", season = &"summer", hour = 7.4, weather = &"valley_fog", above_water = true, from = [95.0, 78.0, 3.5], to = [10.0, 92.0, 7.0]},
	{name = "145_lucerne78_plan", place = &"lucerne_1478", hour = 12.0, weather = &"clear", from = [-80.0, 80.0, 760.0], to = [-80.0, 60.0, 0.0]},
	# Kinds of cloud. Looking up on purpose.
	{name = "110_sky_fleecy", place = &"lucerne", hour = 9.0, weather = &"fleecy_rows", from = [66.0, -66.0, 3.0], to = [600.0, 900.0, 330.0]},
	{name = "111_sky_fleecy_sunset", place = &"lucerne", hour = 18.6, weather = &"fleecy_rows", from = [90.0, 60.0, 4.0], to = [-400.0, 60.0, 130.0]},
	{name = "112_sky_halo", place = &"lucerne", hour = 9.0, weather = &"sun_halo", from = [66.0, -66.0, 3.0], to = [700.0, 260.0, 440.0]},
	{name = "113_sky_foehn", place = &"lucerne", hour = 10.0, weather = &"foehn", from = [66.0, -66.0, 3.0], to = [500.0, 900.0, 250.0]},
	{name = "114_sky_layers", place = &"lucerne", hour = 9.0, weather = &"broken_layers", from = [66.0, -66.0, 3.0], to = [700.0, 400.0, 240.0]},
	{name = "115_sky_towers", place = &"lucerne", hour = 16.0, weather = &"storm_towers", from = [66.0, -66.0, 3.0], to = [400.0, 900.0, 170.0], season = &"summer"},
	{name = "116_sky_after_storm", place = &"lucerne", hour = 18.4, weather = &"after_storm", from = [66.0, -66.0, 3.0], to = [900.0, 100.0, 330.0]},
	{name = "117_sky_high_fog_below", place = &"lucerne", hour = 11.0, weather = &"high_fog", from = [66.0, -66.0, 3.0], to = [600.0, 900.0, 120.0], season = &"autumn"},
	{name = "118_sky_hat", place = &"lucerne", hour = 10.5, weather = &"mountain_hat", fov = 38.0, from = [-20.0, -52.0, 3.0], to = [-440.0, 860.0, 90.0]},
	{name = "119_sky_scraps", place = &"lucerne", hour = 14.0, weather = &"rain", from = [66.0, -66.0, 3.0], to = [600.0, 900.0, 250.0]},
	{name = "120_sky_towers_rigi", place = &"rigi", hour = 16.5, weather = &"storm_towers", from = [0.0, 0.0, 9.0], to = [4000.0, 22000.0, 3500.0], season = &"summer"},
	{name = "121_sky_high_fog_rigi", place = &"rigi", hour = 9.0, weather = &"high_fog", player = [2.0, -1.0], up = 0.4, yaw = 150.0, pitch = -6.0, season = &"autumn"},
	{name = "122_sky_hat_rigi", place = &"rigi", hour = 10.0, weather = &"mountain_hat", fov = 26.0, from = [0.0, 0.0, 9.0], to = [-18425.0, 9400.0, 0.0]},
	{name = "123_sky_foehn_rigi", place = &"rigi", hour = 15.0, weather = &"foehn", from = [0.0, 0.0, 9.0], to = [-4000.0, 22000.0, 4500.0]},
	{name = "124_sky_high_fog_sunset", place = &"rigi", hour = 16.9, weather = &"high_fog", player = [0.0, 0.0], up = 0.4, yaw = 80.0, pitch = -4.0, season = &"autumn"},
	{name = "125_sky_layers_rigi", place = &"rigi", hour = 9.0, weather = &"broken_layers", player = [0.0, 0.0], up = 0.4, yaw = 180.0, pitch = 2.0},
	{name = "126_sky_high_fog_pilatus", place = &"pilatus", hour = 10.0, weather = &"high_fog", player = [-2.0, 0.0], up = 0.4, yaw = -45.0, pitch = -8.0, season = &"winter"},
	{name = "127_sky_hat_pilatus", place = &"pilatus", hour = 10.0, weather = &"mountain_hat", fov = 40.0, from = [0.0, 0.0, 9.0], to = [7589.0, 4800.0, 0.0]},
	{name = "128_sky_light_shafts", place = &"rigi", hour = 16.8, weather = &"broken_layers", player = [0.0, 0.0], up = 0.4, yaw = 72.0, pitch = 2.0},
	{name = "129_sky_shafts_lucerne", place = &"lucerne", hour = 8.0, weather = &"broken_layers", from = [66.0, -66.0, 3.0], to = [900.0, 60.0, 190.0]},
	{name = "130_autumn_noon", hour = 12.0, weather = &"clear", player = [-212.0, 96.0], yaw = -20.0, pitch = -3.0, season = &"autumn"},
	{name = "131_winter_morning", hour = 9.0, weather = &"clear", player = [-212.0, 96.0], yaw = -20.0, pitch = -3.0, season = &"winter"},
	{name = "132_winter_storm", hour = 13.0, weather = &"blizzard", player = [-216.0, 2.0], yaw = 172.0, pitch = -4.0, season = &"winter"},
	{name = "133_summer_storm", hour = 17.0, weather = &"thunderstorm", player = [-212.0, 78.0], yaw = 12.0, pitch = 3.0, season = &"summer"},
	{name = "134_autumn_rain", hour = 15.0, weather = &"rain", player = [-236.0, 90.0], yaw = -8.0, pitch = 3.0, season = &"autumn"},
	{name = "135_entlebuch_hat", hour = 10.0, weather = &"mountain_hat", player = [-212.0, 96.0], yaw = -20.0, pitch = 6.0},
	{name = "136_entlebuch_high_fog_pass", hour = 10.0, weather = &"high_fog", from = [400.0, -40.0, 3.0], to = [-300.0, 40.0, 0.0], season = &"autumn"},
	{name = "137_entlebuch_foehn", hour = 11.0, weather = &"foehn", player = [-212.0, 96.0], yaw = 160.0, pitch = 10.0, season = &"autumn"},
	{name = "138_winter_dusk", hour = 16.1, weather = &"fair", player = [-254.0, 40.0], yaw = 56.0, pitch = 2.0, season = &"winter"},
	# Burning evenings and mornings, "fire" = strength. Sunset is at 18.93 in spring, 17.12 in autumn.
	{name = "140_fire_lake_before", place = &"lucerne", hour = 18.55, weather = &"fleecy_rows", fire = 1.0, from = [90.0, 60.0, 4.0], to = [-400.0, 60.0, 130.0]},
	{name = "141_fire_lake_peak", place = &"lucerne", hour = 19.06, weather = &"fleecy_rows", fire = 1.0, from = [90.0, 60.0, 4.0], to = [-400.0, 60.0, 130.0]},
	{name = "142_fire_lake_late", place = &"lucerne", hour = 19.26, weather = &"fleecy_rows", fire = 1.0, from = [90.0, 60.0, 4.0], to = [-400.0, 60.0, 130.0]},
	{name = "143_fire_lake_after", place = &"lucerne", hour = 19.5, weather = &"fleecy_rows", fire = 1.0, from = [90.0, 60.0, 4.0], to = [-400.0, 60.0, 130.0]},
	{name = "144_pastel_lake", place = &"lucerne", hour = 19.06, weather = &"fleecy_rows", fire = 0.0, from = [90.0, 60.0, 4.0], to = [-400.0, 60.0, 130.0]},
	{name = "145_fire_lake_east", place = &"lucerne", hour = 19.1, weather = &"fleecy_rows", fire = 1.0, from = [66.0, -66.0, 3.0], to = [900.0, 300.0, 200.0]},
	{name = "146_fire_layers_morning", place = &"lucerne", hour = 4.93, weather = &"broken_layers", fire = 1.0, from = [66.0, -66.0, 3.0], to = [900.0, -20.0, 200.0]},
	{name = "147_fire_rigi_evening", place = &"rigi", hour = 17.24, weather = &"foehn", fire = 1.0, season = &"autumn", player = [0.0, 0.0], up = 0.4, yaw = 95.0, pitch = 3.0},
	{name = "148_fire_rigi_morning", place = &"rigi", hour = 6.72, weather = &"fleecy_rows", fire = 1.0, season = &"autumn", player = [0.0, 0.0], up = 0.4, yaw = -115.0, pitch = 3.0},
	{name = "149_fire_rigi_alps", place = &"rigi", hour = 17.2, weather = &"fleecy_rows", fire = 1.0, season = &"autumn", player = [0.0, 0.0], up = 0.4, yaw = 180.0, pitch = 2.0},
	{name = "150_fire_valley_clear", hour = 19.1, weather = &"clear", fire = 1.0, player = [-254.0, 40.0], yaw = 56.0, pitch = 4.0},
	{name = "151_fire_towers", place = &"lucerne", hour = 19.72, weather = &"storm_towers", fire = 1.0, season = &"summer", from = [66.0, -66.0, 3.0], to = [400.0, 900.0, 170.0]},
	{name = "05_night_window", hour = 22.6, weather = &"clear", player = [-211.0, 75.0], yaw = -38.0, pitch = -2.0},
	{name = "06_forest_shafts", hour = 9.6, weather = &"valley_fog", player = [-150.0, 6.0], yaw = -112.0, pitch = 5.0},
	{name = "09_dense_forest_rain", hour = 10.0, weather = &"rain", player = [30.0, -104.0], yaw = 60.0, pitch = 3.0},
	{name = "08_debug_panel", hour = 16.5, weather = &"overcast", player = [-236.0, 90.0], yaw = -10.0, pitch = -3.0, panel = true},
	{name = "07_from_the_pass", hour = 8.6, weather = &"valley_fog", from = [400.0, -40.0, 3.0], to = [-300.0, 40.0, 0.0]},
]
const SPEED_TESTS: Array[String] = ["00_start_view", "00_start_view_scale_75", "02_midday_sun", "03_rain", "06_forest_shafts", "07_from_the_pass", "09_dense_forest_rain", "15_river", "18_lake_sunset", "21_hamlet_morning", "23_inn_room_day", "27_hamlet_rain", "30_path_in_snowfall", "31_blizzard", "34_hamlet_in_snow", "35_thunderstorm", "50_lucerne_arrival", "51_lucerne_chapel_bridge", "52_lucerne_market", "54_lucerne_lake_view", "57_lucerne_wall", "59_lucerne_rain"]

## In the year 1993: the night of the fire, else a day after it.
@export var bridge_burns: bool = false

var _main: Node
var _camera := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	# With V-Sync the desktop slows a hidden window down to 1 fps.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var started: int = Time.get_ticks_msec()
	WorldTime.use(year)
	ChapelBridge.in_flames = bridge_burns
	OpenShape.choose(point)
	_main = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(_main)
	print("world built in %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	_main.get_node("DebugPanel").visible = false
	# Real mouse movement must not turn the camera during a shot.
	_main.get_node("Player/CameraRig").set_process_unhandled_input(false)
	_camera.far = TerrainShape.shared().view_distance()
	_camera.fov = 62.0
	add_child(_camera)
	Quality.use(quality)
	Weather.auto_change = false
	DayClock.running = false
	if studio_folder != "":
		var desk := StudioDesk.new(studio_folder, _take)
		add_child(desk)
		return
	await _run()
	get_tree().quit()


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	if take_screenshots:
		await GpuTurn.take(self)
		for shot: Dictionary in SHOTS:
			if shot.get("place", &"entlebuch") == place and (only.is_empty() or only.has(shot.name)) and not shot.has("scale"):
				await _take(shot)
	if measure_speed:
		GpuTurn.give_back()
		await GpuTurn.take(self, true)
		for shot: Dictionary in SHOTS:
			if shot.get("place", &"entlebuch") == place and (SPEED_TESTS if only.is_empty() else only).has(shot.name):
				await _measure(shot)


## Stands before the workshop of this kind in Lucerne 1478.
func _in_front_of_work(shot: Dictionary) -> Dictionary:
	var found: Dictionary = shot.duplicate()
	for work: Dictionary in Plan1478.works():
		if work.kind == shot.work:
			var out := Vector2(sin(work.facing), cos(work.facing))
			var eye: Vector2 = work.at + out * float(shot.get("back", minf((work.half as Vector2).y + 9.0, 22.0))) + out.orthogonal() * float(shot.get("aside", 5.0))
			if shot.has("from_road"):
				eye = work.road
			found.from = [eye.x, eye.y, 3.2]
			found.to = [(work.at as Vector2).x, (work.at as Vector2).y, 1.6]
	return found


## shot = one of SHOTS, its name, or a new one from a request.
func _take(wish: Variant) -> void:
	var shot: Dictionary = wish if wish is Dictionary else {}
	for known: Dictionary in SHOTS:
		if wish is String and known.name == wish:
			shot = known
	if shot.is_empty():
		print("no shot called %s" % wish)
		return
	if shot.get("place", place) != place:
		print("%s belongs to %s, not to %s" % [shot.name, shot.place, place])
		return
	await _set_up(shot)
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s.png" % [output_folder, shot.name]
	print("%s %s %s" % [path, image.get_size(), error_string(image.save_png(path))])


func _set_up(shot: Dictionary) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	get_viewport().scaling_3d_scale = shot.get("scale", Quality.values.render_scale)
	Season.use(shot.get("season", season))
	DayClock.set_hours(shot.hour)
	var panel: CanvasLayer = _main.get_node("DebugPanel")
	panel.visible = shot.has("panel")
	(panel.get("_panel") as Control).visible = shot.has("panel")
	if shot.has("panel"):
		panel.call("_show_map")
	Weather.burning.override = shot.get("fire", 0.0)
	Weather.jump_to(shot.weather)
	if shot.has("snow"):
		Weather.jump_to(&"snowfall")
		Weather.keep_snow_and_jump_to(shot.weather)
	shot = _resolve_place(shot)
	if shot.has("boat"):
		var boat: Node3D = (_main.get_node("World/LakeBoats").get("_boats") as Array)[shot.boat].node
		var side: Vector3 = boat.position + boat.basis * Vector3(5.5, 0, -3.5)
		shot = shot.merged({from = [side.x, side.z, 1.9], to = [boat.position.x, boat.position.z, 1.0]})
	if shot.has("arcade"):
		# In the first walk under houses on the Corn Market, looking out.
		var walks: Array = (_main.get_node("World/TownHouses").get("_arcades") as Array).duplicate()
		var market: Vector3 = shape.on_ground(Plan1478.square("Kornmarkt"))
		walks.sort_custom(func(a: Array, b: Array) -> bool: return market.distance_squared_to(a[0]) < market.distance_squared_to(b[0]))
		var eye: Vector3 = (walks[0][0] as Vector3).lerp(walks[0][1], 0.15)
		var out: Vector3 = eye.lerp(market, 0.25).lerp(walks[0][1], 0.5)
		shot = shot.merged({from = [eye.x, eye.z, 1.6], to = [out.x, out.z, 1.5]})
	if shot.has("work"):
		shot = _in_front_of_work(shot)
	if shot.has("player"):
		var player: CharacterBody3D = _main.get_node("Player")
		player.position = Vector3(shot.player[0], shape.height_at(shot.player[0], shot.player[1]) + shot.get("up", 0.05), shot.player[1])
		player.velocity = Vector3.ZERO
		player.get_node("Body").rotation.y = deg_to_rad(shot.yaw)
		var rig: Node3D = player.get_node("CameraRig")
		rig.set("yaw", deg_to_rad(shot.yaw))
		rig.set("pitch", deg_to_rad(shot.pitch))
		rig.call("snap")
		(rig.get_node("Arm/Camera") as Camera3D).make_current()
	elif shot.has("plant"):
		await _look_at_plant(shot, shape)
	else:
		# above_water = true: heights over the lake, not over its bed.
		var water: float = shape.water_line() if shot.get("above_water", false) else -INF
		var from := Vector3(shot.from[0], maxf(shape.height_at(shot.from[0], shot.from[1]), water) + shot.from[2], shot.from[1])
		var to := Vector3(shot.to[0], maxf(shape.height_at(shot.to[0], shot.to[1]), water) + shot.to[2], shot.to[1])
		_camera.fov = shot.get("fov", 62.0)
		_camera.look_at_from_position(from, to)
		_camera.make_current()
	(_main.get_node("Player/Survival") as Survival).warmth = shot.get("warmth", 1.0)
	if shot.has("walk"):
		Input.action_press(&"move_forward")
		await get_tree().create_timer(shot.walk).timeout
		Input.action_release(&"move_forward")
		_main.get_node("Player/CameraRig").set("yaw", deg_to_rad(shot.yaw + shot.get("turn_after", 0.0)))
	var first_frame: int = Engine.get_frames_drawn()
	await get_tree().create_timer(settle_seconds).timeout
	while Engine.get_frames_drawn() < first_frame + settle_frames:
		await get_tree().process_frame
	if shot.has("person"):
		# "person" = n-th nearest to the player, -1 = the player: a portrait, see portrait.gd.
		Portrait.aim(_camera, shot, _main)
		await get_tree().process_frame
	if shot.has("flash"):
		Weather.strike(600.0)
		await get_tree().create_timer(0.05).timeout
	await RenderingServer.frame_post_draw


## plant = species, near = where to look for one, away = from how far one sees it.
func _look_at_plant(shot: Dictionary, shape: TerrainShape) -> void:
	_camera.fov = shot.get("fov", 50.0)
	_camera.position = shape.on_ground(Vector2(shot.near[0], shot.near[1]), 1.5)
	_camera.make_current()
	await get_tree().create_timer(4.0).timeout
	var at: Vector3 = _main.get_node("World/Flowers").call("nearest", shot.plant, _camera.position)
	if at == Vector3.INF:
		print("no %s near %s" % [shot.plant, shot.near])
		return
	print("%s stands at %s, %d m above the sea" % [shot.plant, at, shape.sea_height(at.y)])
	var downhill: Vector3 = (shape.normal_at(at.x, at.z) * Vector3(1, 0, 1) + Vector3(0.001, 0, 0.002)).normalized()
	var eye: Vector3 = at + (downhill + Vector3.UP * 0.55).normalized() * float(shot.away)
	eye.y = maxf(eye.y, shape.height_at(eye.x, eye.z) + 0.15)
	_camera.look_at_from_position(eye, at + Vector3.UP * 0.05)


## Spots along the path are given as a share of its length, as metres before
## the bridge, or in the shelter's own coordinates.
func _resolve_place(shot: Dictionary) -> Dictionary:
	if not (shot.has("trail") or shot.has("bridge") or shot.has("shelter")):
		return shot
	var ways: Ways = Ways.shared()
	var result: Dictionary = shot.duplicate()
	if shot.has("trail") or shot.has("bridge"):
		var i: int = int(shot.get("trail", 0.0) * ways.trail.size())
		if shot.has("bridge"):
			i = ways.nearest_index(ways.trail, ways.crossings[0]) - int(shot.bridge / 3.0)
		var along: Vector2 = ways.trail[i + 3] - ways.trail[i]
		result.player = [ways.trail[i].x, ways.trail[i].y]
		result.yaw = rad_to_deg(atan2(-along.x, -along.y)) + shot.yaw
	elif shot.has("shelter"):
		var hut: Node3D = _main.get_node("World/TrailMarks/Shelter")
		var at: Vector3 = hut.to_global(shot.shelter)
		result.player = [at.x, at.z]
		result.up = at.y - TerrainShape.shared().height_at(at.x, at.z) if absf(shot.shelter.z) < 2.5 else 0.1
		result.yaw = rad_to_deg(hut.rotation.y) + shot.yaw
	return result


## Clock of an Intel chip under Linux in MHz, or 0. It falls when other programs
## are busy; milliseconds times clock can be compared between runs.
func _gpu_clock() -> float:
	for card: int in 3:
		var path: String = "/sys/class/drm/card%d/device/tile0/gt0/freq0/act_freq" % card
		if FileAccess.file_exists(path):
			return FileAccess.open(path, FileAccess.READ).get_line().to_float()
	return 0.0


func _measure(shot: Dictionary) -> void:
	await _set_up(shot)
	var times := PackedFloat32Array()
	var gpu_sum: float = 0.0
	var gpu_times := PackedFloat32Array()
	var clocks: float = 0.0
	var viewport: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var start: int = Time.get_ticks_usec()
	var last: int = start
	while last - start < measure_seconds * 1000000.0:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		gpu_times.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		gpu_sum += gpu_times[-1]
		clocks += _gpu_clock()
		last = now
	times.sort()
	# The fastest tenth tells most about the scene when other programs use the machine too.
	gpu_times.sort()
	var average: float = (last - start) / 1000.0 / times.size()
	print("%s: %.1f fps average, GPU %.1f ms per frame (fastest tenth %.1f; %.0f MHz, %.1f M cycles), slowest 1%% %.1f ms, %d draw calls, %.2f M triangles" % [shot.name, 1000.0 / average, gpu_sum / times.size(), gpu_times[int(gpu_times.size() * 0.1)], clocks / times.size(), gpu_sum / times.size() * clocks / times.size() / 1000.0,
			times[int(times.size() * 0.99)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0])
