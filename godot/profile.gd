extends RefCounted

# Each stage points at its prerequisite. Rescue missions are optional branches.
const PREVIOUS = [-1,0,0,2,3,3,5,5,7,8,8,10,10]
const HERO_COST := 1000
var cleared := 0
var medals := 0
var essence := 0
var trial_used := false

func trial_ready() -> bool:
	return done(3) and not trial_used and essence < HERO_COST

func read(config:ConfigFile):
	# Versions through 0.2 saved a count of consecutive victories.
	var legacy := clampi(config.get_value("profile","cleared",0),0,Colony.LEVELS.size())
	cleared = config.get_value("profile","missions",(1 << legacy)-1)
	if legacy == 12 and not config.has_section_key("profile","missions"):
		cleared = (cleared & ~(1 << 11)) | (1 << 12)
	medals = config.get_value("profile","flawless",0)
	trial_used = config.get_value("profile","trial_used",false)
	essence = config.get_value("profile","essence",0)

func write(config:ConfigFile):
	config.set_value("profile","trial_used",trial_used)
	config.set_value("profile","missions",cleared)
	config.set_value("profile","flawless",medals)
	config.set_value("profile","essence",essence)

func done(i:int) -> bool:
	return (cleared & (1 << i)) != 0

func open(i:int) -> bool:
	return PREVIOUS[i] < 0 or done(PREVIOUS[i])

func total(bits:int) -> int:
	var count := 0
	for i in PREVIOUS.size():
		if bits & (1 << i):
			count += 1
	return count

func rescued_bugs() -> int:
	var mask := 7
	for i in PREVIOUS.size():
		if done(i) and Colony.LEVELS[i][1] == "rescue":
			mask |= 1 << Colony.LEVELS[i][3]
	return mask

func setup(game:Colony):
	if not game.skirmish:
		game.rescued = rescued_bugs()
		game.available = Colony.BUGS.size()
		game.trial = trial_ready()
		game.hero = game.trial or essence >= HERO_COST

func record(game:Colony) -> int:
	if game.skirmish or game.result != 1:
		return 0
	var reward := game.defeated
	cleared |= 1 << game.level
	if game.trial and game.created > 0:
		trial_used = true
	if game.medal_earned():
		medals |= 1 << game.level
		reward += 10
	essence += reward
	return reward
