class_name FigureLook
extends Resource
## What a person looks like and wears. The defaults are the player: a
## mercenary on his way home in 1478. Set `look` of a Figure before it enters
## the tree; townspeople and later story characters use the same values.

## From SHIRT on: about 1890, see FigureClothes1890; SKIRT to WINTER_COAT are for women.
## From T_SHIRT on: today, see FigureClothesToday; from DOWN_JACKET on FigureClothesOutdoor.
enum Garment {DOUBLET, TUNIC, GOWN, KIRTLE, HABIT, SHIRT, WAISTCOAT, JACKET, GREATCOAT, SKIRT, KNIT_JACKET, WINTER_COAT,
	T_SHIRT, HOODIE, RAIN_JACKET, SUMMER_SHIRT, SUMMER_DRESS, SUIT, SKI_SUIT, OVERALL,
	DOWN_JACKET, TRACKSUIT, DUNGAREES, STRIPED_JUMPER, RAINCOAT, CITY_COAT, JUMPER_SKIRT}
enum Headwear {NONE, FELT_HAT, CAP, HOOD, COIF, VEIL, KERCHIEF, STRAW_HAT, CHAPERON, PEAKED_CAP, KNIT_CAP, BOWLER, LADY_HAT, HEADSCARF, BALL_CAP, SKI_HELMET, IRON_HAT, FLAT_HAT, ROLL_VEIL, RAIN_HAT}
## What men wear on the legs about 1890; the others are of today, for everybody.
enum Legs {TROUSERS, KNICKERBOCKERS, JEANS, WALKING, SHORTS}
## Today; everybody before wears what goes with the garment.
enum Shoes {USUAL, SNEAKERS, HIKING, POLISHED, SANDALS, RUBBER_BOOTS}
enum Carries {NOTHING, STICK, BACK_BASKET, HAND_BASKET, BOAT_HOOK}

@export_group("Body")
## 1 = 1.80 m tall.
@export var height: float = 1.0
@export var stoutness: float = 1.0
@export var head_size: float = 1.05
@export var woman: bool = false
## 0 = upright, 1 = bent with age.
@export var stoop: float = 0.0
@export var skin := Color(0.500, 0.325, 0.235)
@export var hair := Color(0.170, 0.092, 0.048)
@export var hair_length: float = 0.11
## One of the cuts in tools/people/hair_styles.py; empty = by length and headwear.
@export var hair_style: StringName = &""
## 0 = shaved, 0.5 = short, 1 = long.
@export var beard: float = 0.0
## Its form: moustache, goatee, short, full, long; empty: by the number above.
@export var beard_style: StringName = &""
## Over the upper lip only; not together with a beard.
@export var moustache: bool = false
@export_group("Face")
## One of the faces in assets/people, see tools/people/cast.py.
@export var face: StringName = &"player"
## How far this person differs from that face, see FigureHead.own(). 0 = not at all.
@export var own_face: float = 1.0
## Lines and spots in the skin, 0-1.
@export var age: float = 0.12
@export var childlike: float = 0.0
@export var eyes := Color(0.105, 0.150, 0.185)
## Shadow of a shaved beard, 0-1.
@export var stubble: float = 0.85
@export var freckles: float = 0.08
## How red nose and cheeks are, 1 = usual.
@export var ruddy: float = 0.80
@export_group("Clothes")
@export var garment: Garment = Garment.DOUBLET
@export var headwear: Headwear = Headwear.FELT_HAT
## Doublet, tunic, gown or kirtle; second_color = its hem, cuffs and front, veil and apron.
@export var main_color := Color(0.068, 0.084, 0.098)
@export var second_color := Color(0.560, 0.470, 0.330)
@export var cloak_color := Color(0.255, 0.027, 0.021)
@export var lining_color := Color(0.400, 0.220, 0.045)
@export var hose_left := Color(0.390, 0.220, 0.045)
@export var hose_right := Color(0.052, 0.080, 0.118)
@export var hat_color := Color(0.120, 0.066, 0.036)
@export var leather := Color(0.112, 0.052, 0.025)
@export var tall_boots: bool = true
@export var apron: bool = false
## Over a doublet, see FigureFinery: steel for the trunk, or puffed sleeves for a feast.
@export var breastplate: bool = false
@export var festive: bool = false
## Over a woman's gown: fur down to a broad belt, a gold chain. trim_color = belt.
@export var rich: bool = false
## The player's moving cloak; only for `fine` figures without `cape`.
@export var has_cloak: bool = true
## A stiff cape on the back; the player's cloak is moving cloth instead.
@export var cape: bool = false
@export_group("About 1890")
@export var legs: Legs = Legs.TROUSERS
@export var shoes: Shoes = Shoes.USUAL
## Jacket or coat of a woman; second_color is her blouse, main_color the skirt.
@export var top_color := Color(0.10, 0.09, 0.08)
## Scarf, tie, shawl, gaiters or fur collar.
@export var trim_color := Color(0.18, 0.04, 0.03)
@export var mitten_color := Color(0.20, 0.18, 0.15)
@export var apron_color := Color(0.420, 0.400, 0.350)
@export var rolled_sleeves: bool = false
@export var gaiters: bool = false
## Round hoops with cords under the boots, for deep snow.
@export var snowshoes: bool = false
@export var mittens: bool = false
@export var scarf: bool = false
@export var tie: bool = false
@export var shawl: bool = false
@export_group("Things")
## Sword and bag.
@export var armed: bool = true
@export var feather: bool = true
## A hunter's horn on a cord.
@export var horn: bool = false
@export var carries: Carries = Carries.NOTHING
@export_group("Detail")
## Moving cloak, fingers, blinking eyes: only for people seen close.
@export var fine: bool = true


## Clothes of about 1890 or of today, not of the Middle Ages.
func is_late() -> bool:
	return garment >= Garment.SHIRT


func is_today() -> bool:
	return garment >= Garment.T_SHIRT


## Two trouser legs, or a skirt that hides them?
func shows_legs() -> bool:
	return not has_long_skirt() and not has_knee_skirt() and (is_today() or not (woman and is_late()))


## A skirt of today, down to the knee.
func has_knee_skirt() -> bool:
	return garment == Garment.SUMMER_DRESS or garment == Garment.JUMPER_SKIRT


func is_outdoor() -> bool:
	return garment >= Garment.DOWN_JACKET


## A skirt or gown down to the feet.
func has_long_skirt() -> bool:
	return garment in [Garment.KIRTLE, Garment.GOWN, Garment.HABIT, Garment.SKIRT, Garment.KNIT_JACKET, Garment.WINTER_COAT]
