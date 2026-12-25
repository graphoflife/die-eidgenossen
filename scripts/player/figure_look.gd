class_name FigureLook
extends Resource
## What a person looks like and wears. The defaults are the player: a
## mercenary on his way home in 1478. Set `look` of a Figure before it enters
## the tree; townspeople and later story characters use the same values.

## From SHIRT on: about 1890, see FigureClothes1890. The last three are for women.
enum Garment {DOUBLET, TUNIC, GOWN, KIRTLE, HABIT, SHIRT, WAISTCOAT, JACKET, GREATCOAT, SKIRT, KNIT_JACKET, WINTER_COAT}
enum Headwear {NONE, FELT_HAT, CAP, HOOD, COIF, VEIL, KERCHIEF, STRAW_HAT, CHAPERON, PEAKED_CAP, KNIT_CAP, BOWLER, LADY_HAT, HEADSCARF}
## What men wear on the legs about 1890.
enum Legs {TROUSERS, KNICKERBOCKERS}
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
## One of the styles in FigureParts.hair; empty = by length and headwear.
@export var hair_style: StringName = &""
## 0 = shaved, 0.5 = short, 1 = long.
@export var beard: float = 0.0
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
## Doublet, tunic, gown or kirtle.
@export var main_color := Color(0.068, 0.084, 0.098)
@export var second_color := Color(0.560, 0.470, 0.330)
@export var cloak_color := Color(0.255, 0.027, 0.021)
@export var lining_color := Color(0.400, 0.220, 0.045)
@export var hose_left := Color(0.390, 0.220, 0.045)
@export var hose_right := Color(0.052, 0.080, 0.118)
@export var hat_color := Color(0.120, 0.066, 0.036)
@export var leather := Color(0.112, 0.052, 0.025)
@export var tall_boots: bool = true
@export var slashed_sleeves: bool = true
@export var apron: bool = false
## A band of the second colour along the hem.
@export var trimmed: bool = false
## The player's moving cloak; only for `fine` figures without `cape`.
@export var has_cloak: bool = true
## A stiff cape on the back; the player's cloak is moving cloth instead.
@export var cape: bool = false
@export_group("About 1890")
@export var legs: Legs = Legs.TROUSERS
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
## Sword, dagger, bag and blanket.
@export var armed: bool = true
@export var feather: bool = true
@export var carries: Carries = Carries.NOTHING
@export_group("Detail")
## Moving cloak, fingers, blinking eyes: only for people seen close.
@export var fine: bool = true


## Clothes of about 1890 and not of the Middle Ages.
func is_late() -> bool:
	return garment >= Garment.SHIRT


## A skirt or gown down to the feet.
func has_long_skirt() -> bool:
	return garment in [Garment.KIRTLE, Garment.GOWN, Garment.HABIT, Garment.SKIRT, Garment.KNIT_JACKET, Garment.WINTER_COAT]
