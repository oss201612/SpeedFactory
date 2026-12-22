extends Control

## Tutorial: goal, controls, buildings, recipes and upgrades.
## Building prices, recipes and upgrades are generated from the config lists, so the text
## never gets out of date.

const MAIN_MENU_SCENE := "res://scripts/levels/main_menu.tscn"

## Building name -> short description, in the order of the build menu.
const BUILDING_INFO := [
	["core-shard", "Turns every item it receives into points. Only one per world."],
	["conveyor", "Moves items forward. Items enter from the back."],
	["splitter", "One input at the back, gives items in turn to the left, front and right."],
	["bridge", "Crossing: an item leaves on the opposite side it came from."],
	["drill", "Mines copper, iron or charcoal (click it to choose)."],
	["sawmill", "Produces wood."],
	["smelter", "Bars, charcoal from wood and copper-iron alloy."],
	["press", "Presses bars into sheets."],
	["workshop", "Tools, wire, parts, circuitry, mechanisms and machinery."],
	["refinary", "Refines any item. Refined items are worth more in the core."],
]


func _ready() -> void:
	%BackButton.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	%Text.text = _build_text()


func _build_text() -> String:
	var t := ""
	t += "[font_size=26][b]Goal[/b][/font_size]\n"
	var targets: Array[String] = []
	for difficulty in Config.DIFFICULTIES:
		targets.append(str(int(difficulty["target"] / 1000000.0)))
	t += "Reach the target score (%s million points) as fast as possible.\n" % " / ".join(targets)
	t += "Mine resources, process them into more valuable items and deliver them to the core. "
	t += "Points are also your money: buildings and upgrades are paid with them. "
	t += "You start with %d points.\n\n" % int(Config.STARTING_POINTS)

	t += "[font_size=26][b]Controls[/b][/font_size]\n"
	t += "[b]WASD[/b] – move\n"
	t += "[b]Click a slot[/b] in the build menu (bottom right) – pick a building, click again to cancel\n"
	t += "[b]E[/b] – place the building    [b]R[/b] – rotate it\n"
	t += "[b]Right click[/b] – cancel placing / remove a building (full refund)\n"
	t += "[b]Left click a building[/b] – choose what it produces (drill, smelter, press, workshop)\n"
	t += "[b]Mouse over a building[/b] – status, recipe, stored items and items per minute\n"
	t += "[b]Tab[/b] – upgrades    [b]Esc[/b] – pause menu (save, load, exit)    [b]F11[/b] – fullscreen\n\n"

	t += "[font_size=26][b]How it works[/b][/font_size]\n"
	t += "Buildings never pass items to each other directly – always connect them with conveyors, "
	t += "splitters or bridges. Production buildings take inputs from and give outputs to every side. "
	t += "A building only accepts the inputs of its chosen recipe. Changing the recipe empties it.\n"
	t += "Basic resources are worth %.0f point. A crafted item is worth the sum of its inputs +%d %%.\n" \
		% [Recipes.BASE_POINTS, int(round((Recipes.PRICE_MARKUP - 1.0) * 100.0))]
	t += "The game saves itself every %d minutes.\n\n" % int(SaveManager.AUTOSAVE_SECONDS / 60.0)

	t += "[font_size=26][b]Buildings[/b][/font_size]\n"
	for info in BUILDING_INFO:
		t += "[b]%s[/b] (%d points) – %s\n" % [info[0], Config.building_cost(info[0]), info[1]]
	t += "\n"

	t += "[font_size=26][b]Recipes[/b][/font_size]\n"
	t += "[table=4]"
	for header in ["Item", "Made from", "Building / time", "Points"]:
		t += "[cell][b]%s[/b]   [/cell]" % header
	for recipe in Recipes.LIST:
		var inputs: Dictionary = recipe["inputs"]
		var parts: Array[String] = []
		for input in inputs:
			parts.append(input)
		t += "[cell]%s   [/cell]" % recipe["output"]
		t += "[cell]%s   [/cell]" % (" + ".join(parts) if not parts.is_empty() else "–")
		t += "[cell]%s, %.2f s   [/cell]" % [recipe["building"], float(recipe["time"])]
		t += "[cell]%.2f[/cell]" % Recipes.base_points(recipe["output"])
	t += "[/table]\n\n"

	t += "[font_size=26][b]Upgrades (Tab)[/b][/font_size]\n"
	for upgrade in Upgrades.LIST:
		var id: String = upgrade["id"]
		var max_text := "max level %d" % int(upgrade["max_level"]) if int(upgrade["max_level"]) > 0 else "no limit"
		t += "[b]%s[/b] – %s → %s per level, %s, first level %d points\n" % [
			upgrade["name"], Upgrades.format_value(id, 0), Upgrades.format_value(id, 1),
			max_text, Upgrades.cost(id, 0)]
	return t
