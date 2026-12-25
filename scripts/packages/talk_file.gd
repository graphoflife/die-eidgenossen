class_name TalkFile
extends RefCounted
## Checks a file of lines from a package: the same shape as in data/talk/, see
## docs/TALK.md, but every word of its conditions must be known, because a wrong
## one would stop the choice of a line.

const FEELINGS: Array[String] = ["calm", "listening", "glad", "laughing", "angry", "sad", "surprised", "afraid", "worried", "doubtful", "pain", "tired"]
const KINDS: Array[String] = ["say", "bye", "ouch", "cry"]
const WEATHERS: Array[String] = ["sun", "grey", "rain", "thunder", "snow", "snow_lies", "fog", "wind", "cold", "hot"]
const AGES: Array[String] = ["child", "grown", "old"]
const DEEDS: Array[String] = ["hit", "saw_hit", "bumped", "weapon", "halberd", "rides", "wet", "frozen", "again", "death_now", "death_later"]
const WORDS: Array[String] = ["id", "speaker", "gsw", "de", "en", "feeling", "audio", "reviewed"]
const LONGEST: int = 140


static func check(data: Dictionary, file: String, c: PackageCheck) -> void:
	c.at(file)
	c.only(data, ["when", "lines"] as Array[String])
	var when: Dictionary = c.object(data, "when")
	if not when.has("place"):
		c.say("the \"when\" of the file must name a \"place\", so that these lines are not heard everywhere")
	_check_when(when, c)
	var ids: Dictionary = {}
	for line: Variant in c.list(data, "lines", 1, 2000):
		c.at(file)
		if not line is Dictionary:
			c.say("each line must be an object { ... }")
			continue
		c.at("%s, line \"%s\"" % [file, line.get("id", "?")])
		check_words(line, WORDS + (["when", "kind", "then", "answers"] as Array[String]), ids, c)
		c.one_of(line, "kind", KINDS, false)
		if line.has("when"):
			_check_when(c.object(line, "when"), c)
		for more: Variant in c.list(line, "then", 1, 6) if line.has("then") else []:
			_check_part(more, ids, c)
		for answer: Variant in c.list(line, "answers", 1, 3) if line.has("answers") else []:
			check_answer(answer, [] as Array[String], ids, c)


## A sign of the wanderer and what is said to it. False = not even an object.
static func check_answer(answer: Variant, more: Array[String], ids: Dictionary, c: PackageCheck) -> bool:
	if not answer is Dictionary:
		c.say("each answer must be an object { ... }")
		return false
	c.only(answer, (["sign", "de", "en", "reply"] as Array[String]) + more)
	c.one_of(answer, "sign", HandSigns.SECONDS.keys())
	c.text(answer, "de")
	c.text(answer, "en")
	_check_part(answer.get("reply"), ids, c)
	return true


static func _check_part(part: Variant, ids: Dictionary, c: PackageCheck) -> void:
	if part is Dictionary:
		check_words(part, WORDS, ids, c)
	else:
		c.say("\"then\" and \"reply\" hold lines: { \"id\", \"gsw\", \"de\", \"en\", ... }")


static func check_words(line: Dictionary, fields: Array[String], ids: Dictionary, c: PackageCheck) -> void:
	c.only(line, fields)
	for field: String in ["id", "speaker", "gsw", "de", "en"]:
		c.text(line, field)
	if str(line.get("gsw", "")).length() > LONGEST:
		c.say("is too long to be read while walking: %d letters, %d allowed" % [str(line.gsw).length(), LONGEST])
	c.one_of(line, "feeling", FEELINGS, false)
	if not line.get("reviewed") is bool:
		c.say("needs \"reviewed\": false")
	# A recording would be loaded as a Godot resource, and those can hold code.
	if line.get("audio") != null:
		c.say("\"audio\" must be null: recordings from packages are not possible yet")
	if ids.has(line.get("id")):
		c.say("this id is there twice")
	ids[line.get("id")] = true


static func _check_when(when: Dictionary, c: PackageCheck) -> void:
	c.only(when, ["place", "year", "hour", "season", "weather", "spot", "trade", "age", "woman", "deed", "fact", "not_fact"] as Array[String])
	for field: String in ["year", "hour"]:
		if when.has(field):
			c.numbers(when[field], 2, "\"%s\"" % field)
	if when.has("woman") and not when.woman is bool:
		c.say("\"woman\" is true or false")
	var known: Dictionary = {place = Regions.all().map(func(region: Dictionary) -> String: return region.id) + ["dev"],
		season = QuestFile.SEASONS, weather = WEATHERS, age = AGES, deed = DEEDS, spot = [], trade = [], fact = [], not_fact = []}
	for field: String in known:
		if not when.has(field):
			continue
		for one: Variant in when[field] if when[field] is Array else [when[field]]:
			if not one is String:
				c.say("\"%s\" holds a word or a list of words" % field)
			elif not (known[field] as Array).is_empty() and not (known[field] as Array).has(one):
				c.say("\"%s\": \"%s\" is not known. Known: %s" % [field, one, ", ".join(known[field])])
