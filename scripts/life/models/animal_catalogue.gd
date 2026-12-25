class_name AnimalCatalogue
extends RefCounted
## Every model by name, for tools/make_animals.gd.


static func makers() -> Dictionary:
	var birds: Dictionary = {
		&"sparrow_cock": SongBirds.sparrow.bind(true), &"sparrow_hen": SongBirds.sparrow.bind(false), &"blackbird_cock": SongBirds.blackbird.bind(true),
		&"blackbird_hen": SongBirds.blackbird.bind(false), &"robin": SongBirds.robin, &"great_tit": SongBirds.great_tit, &"wagtail": SongBirds.wagtail,
		&"starling": SongBirds.starling.bind(true), &"swallow": SongBirds.swallow, &"jay": SongBirds.jay,
		&"pigeon": BigBirds.pigeon.bind(false), &"pigeon_chequered": BigBirds.pigeon.bind(true), &"crow": BigBirds.crow, &"raven": BigBirds.raven, &"chough": BigBirds.chough,
		&"hen_brown": BigBirds.hen.bind(0), &"hen_white": BigBirds.hen.bind(1), &"cock": BigBirds.hen.bind(2), &"drake": BigBirds.duck.bind(true), &"duck": BigBirds.duck.bind(false),
		&"duckling": BigBirds.duckling, &"coot": BigBirds.coot, &"goose": BigBirds.goose.bind(false), &"goose_pied": BigBirds.goose.bind(true),
		&"heron": BigBirds.heron, &"stork": BigBirds.stork, &"kite": BigBirds.kite,
		&"gull_winter": LakeBirds.gull.bind(false), &"gull_summer": LakeBirds.gull.bind(true), &"grebe": LakeBirds.grebe.bind(true), &"grebe_winter": LakeBirds.grebe.bind(false),
		&"dipper": LakeBirds.dipper, &"grey_wagtail": LakeBirds.grey_wagtail.bind(true), &"grey_wagtail_winter": LakeBirds.grey_wagtail.bind(false),
		&"golden_eagle": MountainBirds.golden_eagle.bind(false), &"golden_eagle_young": MountainBirds.golden_eagle.bind(true), &"bearded_vulture": MountainBirds.bearded_vulture,
		&"buzzard": MountainBirds.buzzard, &"kestrel": MountainBirds.kestrel, &"tawny_owl": MountainBirds.tawny_owl,
		&"ptarmigan": MountainBirds.ptarmigan.bind(false), &"ptarmigan_winter": MountainBirds.ptarmigan.bind(true), &"black_cock": MountainBirds.black_grouse.bind(true), &"grey_hen": MountainBirds.black_grouse.bind(false),
		&"capercaillie_cock": MountainBirds.capercaillie.bind(true), &"capercaillie_hen": MountainBirds.capercaillie.bind(false),
		&"water_pipit": MountainBirds.water_pipit.bind(true), &"water_pipit_winter": MountainBirds.water_pipit.bind(false), &"snow_finch": MountainBirds.snow_finch,
	}
	var result: Dictionary = {}
	for id: StringName in birds:
		result[id] = func() -> AnimalModel: return BirdModel.make(birds[id].call())
	var beasts: Dictionary = {
		&"cat_tabby": Beasts.cat.bind(0), &"cat_red": Beasts.cat.bind(1), &"cat_black": Beasts.cat.bind(2), &"dog": Beasts.dog, &"fox": Beasts.fox,
		&"hare": Beasts.hare, &"marmot": Beasts.marmot, &"squirrel": Beasts.squirrel, &"hedgehog": Beasts.hedgehog,
	}
	beasts.merge({&"frog": SmallBeasts.frog, &"lizard": SmallBeasts.lizard})
	for id: StringName in beasts:
		result[id] = func() -> AnimalModel: return BeastModel.make(beasts[id].call())
	var hoofed: Dictionary = {
		&"cow_red": Cattle.cow.bind(Cattle.Coat.RED), &"cow_dark": Cattle.cow.bind(Cattle.Coat.DARK), &"cow_fawn": Cattle.cow.bind(Cattle.Coat.FAWN), &"cow_pied": Cattle.cow.bind(Cattle.Coat.PIED),
		&"cow_striped": Cattle.cow.bind(Cattle.Coat.STRIPED), &"cow_lead": Cattle.cow.bind(Cattle.Coat.RED, true),
		&"calf_red": Cattle.calf.bind(Cattle.Coat.RED), &"calf_pied": Cattle.calf.bind(Cattle.Coat.PIED), &"calf_dark": Cattle.calf.bind(Cattle.Coat.DARK),
		&"goat_chestnut": Climbers.goat.bind(Climbers.Coat.CHESTNUT), &"goat_white": Climbers.goat.bind(Climbers.Coat.WHITE), &"goat_pied": Climbers.goat.bind(Climbers.Coat.PIED), &"goat_grey": Climbers.goat.bind(Climbers.Coat.GREY),
		&"kid_chestnut": Climbers.goat.bind(Climbers.Coat.CHESTNUT, true), &"kid_white": Climbers.goat.bind(Climbers.Coat.WHITE, true),
		&"chamois": Climbers.chamois.bind(false), &"chamois_winter": Climbers.chamois.bind(true), &"ibex_buck": Climbers.ibex.bind(true), &"ibex_goat": Climbers.ibex.bind(false),
		&"roe_buck": Climbers.roe.bind(true, false), &"roe_doe": Climbers.roe.bind(false, false), &"roe_winter": Climbers.roe.bind(false, true),
		&"stag": Climbers.red_deer.bind(true, false), &"hind": Climbers.red_deer.bind(false, false), &"stag_winter": Climbers.red_deer.bind(true, true), &"hind_winter": Climbers.red_deer.bind(false, true),
	}
	for id: StringName in hoofed:
		result[id] = func() -> AnimalModel: return HoofModel.make_from(hoofed[id].call())
	result[&"horse"] = func() -> AnimalModel: return HorseModel.make_horse(HorsePlan.plan())
	result.merge({
		&"trout": SmallBeasts.fish.bind(0.34, true), &"minnow": SmallBeasts.fish.bind(0.09, false), &"snail": SmallBeasts.snail, &"bat": SmallBeasts.bat, &"burrow": SmallBeasts.burrow,
		&"brimstone": Insects.brimstone, &"orange_tip": Insects.orange_tip, &"tortoiseshell": Insects.tortoiseshell, &"peacock": Insects.peacock, &"red_admiral": Insects.red_admiral, &"blue": Insects.blue,
		&"bumblebee": Insects.bumblebee, &"dragonfly": Insects.dragonfly, &"grasshopper": Insects.grasshopper, &"ladybird": Insects.ladybird,
	})
	return result
