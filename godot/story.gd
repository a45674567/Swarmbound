extends RefCounted

const CHAPTER = [0,1,1,1,2,2,2,2,3,3,3,3,4]
const TITLES = ["A Beautiful Morning","The Invasion","Beyond the Meadow","The Lost Colony","Queen of Thorns"]
const KIND = {"gather":"Harvest","attack":"Raid","survive":"Defense","rescue":"Rescue","boss":"Finale"}
const LINES = [
	"Pip found a drop bigger than her head.\nCan she fill the pantry before the red scouts arrive?",
	"Our fastest scout is missing. Pip spots his blue shell\nbeyond the guards. Can we slip past them?",
	"Red beetles tore a thorn-shaped hole in the leaves.\nTheir new hive is still soft. Now is our chance.",
	"The scouts are back with reinforcements.\nHold the entrances until the sun goes down.",
	"Someone is buzzing for help behind the cactus.\nThe Wild Bee knows a way over the rocks.",
	"Pip finds the same thorn mark beneath a mushroom.\nThe trail leads straight through a red outpost.",
	"Those moving stones are a trapped Rhino!\nFree her and she will charge the next hive.",
	"The grove opens onto a field of flowers.\nWe need a full pantry to reach the lake.",
	"The lake has swallowed half the trail.\nOnly bees can gather from the pink water lilies.",
	"A Ladybird stayed behind to guard the reeds.\nPip can see her spots through the mist.",
	"Beyond the reeds Pip sees a line of red lanterns.\nTake the outpost to reach the Queen’s valley.",
	"“I just want to swim again!” A beetle calls from the sand.\nHe knows a shortcut through the Queen’s stream.",
	"The Queen has blocked the valley.\nTake the dry trail around the southern rocks."
]
const THREATS = [
	"Red scouts", "Stationary guards", "An unfinished hive", "Two lanes at once",
	"Cactus guards", "Narrow passes", "A guarded clearing", "Hungry raiders",
	"Raids along both banks", "Marsh guards", "Night raids", "A guarded canyon", "The Queen and her guard"
]

static func line(i:int,profile) -> String:
	if i == 5 and profile.done(1):
		return "“The Queen’s mark!” The Militant lifts a torn leaf.\n“Use the low trail, Pip. I’ll cover you.”"
	if i == 12 and profile.done(11):
		return "“Race you across!” The Water Beetle knows the stream.\nSend him from the top exit to flank the Queen."
	return LINES[i]

static func goal(i:int) -> String:
	var m:Array = Colony.LEVELS[i]
	match m[1]:
		"rescue": return "Free the %s in %d minutes" % [Colony.BUGS[m[3]][0],8 if i == 11 else 10]
		"gather": return "Store %d nectar" % m[3]
		"survive": return "Protect the hive for %d minutes" % (m[3]/60)
		"boss": return "Defeat the Queen and destroy her hive"
	return "Destroy the red hive  ·  %d%% health" % m[3]

static func reward(i:int) -> String:
	var m:Array = Colony.LEVELS[i]
	if m[1] == "rescue":
		return Colony.BUGS[m[3]][0]+" joins the colony"
	return {0:"Two new paths",2:"Sunset Patrol",3:"A hero trial and the nursery",5:"The meadow harvest",7:"The lake crossing",8:"The lost colony",10:"The Queen’s valley",12:"Peace in the garden"}.get(i,"New paths")
