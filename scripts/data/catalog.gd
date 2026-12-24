class_name Catalog
extends Resource
## Every item, element, reaction, tool and townsperson in the game, so other
## code doesn't need to know file paths. The game's catalog is res://data/catalog.tres.

const PATH: String = "res://data/catalog.tres"

@export var items: Array[Item] = []
@export var elements: Array[Element] = []
## Tried in this order when two reactions with the same number of inputs compete.
@export var reactions: Array[Reaction] = []
@export var tools: Array[HandTool] = []
@export var people: Array[Person] = []
## The ship's crew and company: people you talk to rather than serve. Kept
## apart from [member people], who are the old restaurant's townsfolk.
@export var crew: Array[Person] = []
## The recipes written in the galley's recipe book.
@export var recipes: Array[Recipe] = []


## Loads the game's catalog.
static func load_default() -> Catalog:
	return load(PATH) as Catalog


## The item with [param id], or null if there isn't one.
func find_item(id: StringName) -> Item:
	for item: Item in items:
		if item.id == id:
			return item
	return null


## Whether [param item] is a dish: something a recipe makes.
func is_dish(item: Item) -> bool:
	return recipes.any(func(recipe: Recipe) -> bool:
		return recipe.dish != null and recipe.dish.id == item.id)


## The element with [param id], or null if there isn't one.
func find_element(id: StringName) -> Element:
	for element: Element in elements:
		if element.id == id:
			return element
	return null


## The tool with [param id], or null if there isn't one.
func find_tool(id: StringName) -> HandTool:
	for tool: HandTool in tools:
		if tool.id == id:
			return tool
	return null


## The townsperson or crew member with [param id], or null if there isn't one.
func find_person(id: StringName) -> Person:
	for person: Person in people:
		if person.id == id:
			return person
	for person: Person in crew:
		if person.id == id:
			return person
	return null
