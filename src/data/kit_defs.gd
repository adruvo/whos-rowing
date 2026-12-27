class_name KitDefs
extends RefCounted
## The six kits (docs/stations.md). A crew packs two for a voyage, the first step is aboard from the
## start, the yard sells the second and the third. The third changes a rule (KitRules). Parallel
## tables, index = kit. The steps live in the voyage's upgrades under the id of the kit.

enum Kit { RACER, TINKER, FISHER, ICEBREAKER, CIRCUS, SMUGGLER }

const IDS: PackedStringArray = ["racer", "tinker", "fisher", "icebreaker", "circus", "smuggler"]
const PACKED: int = 2
const STEPS: int = 3
## What a step costs: the first comes with the kit.
const COSTS: PackedInt32Array = [0, 150, 280]
## What a new crew finds aboard when nobody has chosen yet.
const FIRST: PackedStringArray = ["tinker", "fisher"]
## The parts (BoatSpec, BoatModel) that come with each step.
const PARTS: Array[Array] = [
	[["drum"], ["big_blades", "sail"], []],
	[["pump"], ["hull_plates"], []],
	[["boathook", "ladder"], [], []],
	[["icebreaker"], ["bumpers", "anchor", "high_rails"], []],
	[["grippy_deck"], ["horn"], []],
	[["high_rails"], ["keel"], []],
]
## Every part a boat can have.
const PART_IDS: PackedStringArray = [
	"hull_plates",
	"high_rails",
	"grippy_deck",
	"big_blades",
	"keel",
	"anchor",
	"sail",
	"spare_oar",
	"horn",
	"pump",
	"perch",
	"bumpers",
	"tiller",
	"boathook",
	"drum",
	"ladder",
	"icebreaker",
]
## What the yard asked for a part up to 0.19, for voyages that were saved with them, and the kit it
## belongs to now. -1: every boat has it, or it is still sold as it was.
const OLD_COSTS: PackedInt32Array = [
	110, 90, 80, 100, 75, 80, 90, 130, 25, 85, 70, 70, 95, 60, 90, 55, 80
]
const OLD_KITS: PackedInt32Array = [
	Kit.TINKER,
	Kit.SMUGGLER,
	Kit.CIRCUS,
	Kit.RACER,
	Kit.SMUGGLER,
	Kit.ICEBREAKER,
	Kit.RACER,
	-1,
	Kit.CIRCUS,
	Kit.TINKER,
	-1,
	Kit.ICEBREAKER,
	-1,
	Kit.FISHER,
	Kit.RACER,
	Kit.FISHER,
	Kit.ICEBREAKER,
]


static func count() -> int:
	return IDS.size()


static func index_of(id: String) -> int:
	return IDS.find(id)


static func name_key(id: String) -> String:
	return "KIT_" + id.to_upper()


## What a step (1 to STEPS) does.
static func step_key(id: String, step: int) -> String:
	return "KIT_%s_%d" % [id.to_upper(), clampi(step, 1, STEPS)]


## Price of a step (1 to STEPS), 0 for none.
static func cost(step: int) -> int:
	return COSTS[step - 1] if step >= 1 and step <= STEPS else 0


## Two different kits, whatever was asked for: unknown ones and doubles are filled up.
static func pair(wanted: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for id: String in wanted + FIRST + IDS:
		if IDS.has(id) and not found.has(id) and found.size() < PACKED:
			found.append(id)
	return found


## The upgrades of a voyage that begins with these kits at this step.
static func pack(kits: PackedStringArray, step: int = 1) -> Dictionary:
	var upgrades: Dictionary = {}
	for id: String in pair(kits):
		upgrades[id] = step
	return upgrades


## The kits in the upgrades of a voyage, in the order of the table.
static func packed(upgrades: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for id: String in IDS:
		if step_of(upgrades, id) > 0:
			found.append(id)
	return found


static func step_of(upgrades: Dictionary, id: String) -> int:
	return clampi(Loose.number(upgrades, id), 0, STEPS)


## The parts that upgrades with kits stand for: part id to level.
static func parts(upgrades: Dictionary) -> Dictionary:
	var found: Dictionary = {}
	for id: String in PART_IDS:
		var level: int = Loose.number(upgrades, id)
		if level > 0:
			found[id] = level
	for kit: int in IDS.size():
		if kit == Kit.ICEBREAKER:
			# The kit has the name of the part it begins with.
			found.erase("icebreaker")
		for step: int in step_of(upgrades, IDS[kit]):
			for part: String in PARTS[kit][step]:
				found[part] = Loose.number(found, part) + 1
	return found


## Two kits with a number each, the same for every crew on a day.
static func of_day(day: int) -> PackedStringArray:
	var first: int = posmod(day * 5 + day / IDS.size(), IDS.size())
	var second: int = posmod(first + 1 + posmod(day, IDS.size() - 1), IDS.size())
	return [IDS[first], IDS[second]]


## A voyage saved before there were kits: the two kits that most was paid for, with the steps that
## were paid for, and the rest in coins. Returns the new upgrades, "coins" beside them.
static func from_old(old: Dictionary) -> Dictionary:
	var paid: PackedInt32Array = PackedInt32Array()
	paid.resize(IDS.size())
	var back: int = 0
	var upgrades: Dictionary = {}
	for index: int in PART_IDS.size():
		var id: String = PART_IDS[index]
		var level: int = clampi(Loose.number(old, id), 0, 2)
		if id == "spare_oar" and level > 0:
			upgrades[id] = level
		elif OLD_KITS[index] >= 0:
			paid[OLD_KITS[index]] += OLD_COSTS[index] * level
		else:
			back += OLD_COSTS[index] * level
	var order: PackedStringArray = PackedStringArray()
	for place: int in PACKED:
		var best: int = -1
		for kit: int in IDS.size():
			if paid[kit] > 0 and not order.has(IDS[kit]):
				best = kit if best < 0 or paid[kit] > paid[best] else best
		if best >= 0:
			order.append(IDS[best])
	order = pair(order)
	for kit: int in IDS.size():
		var left: int = paid[kit]
		if order.has(IDS[kit]):
			var step: int = 1
			while step < STEPS and left >= cost(step + 1):
				step += 1
				left -= cost(step)
			upgrades[IDS[kit]] = step
		back += left
	return {"upgrades": upgrades, "coins": back}
