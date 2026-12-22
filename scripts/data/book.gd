class_name Book
extends Resource
## A book you can read: its title and its pages, in order. Read in the
## [BookView], two pages at a time. A book can be a .tres file of its own, or
## made up as it's opened (the recipe book writes a page per recipe).

## What the book is called.
@export var title: String = ""
## The pages, first to last.
@export var pages: Array[BookPage] = []
## The page it falls open at, counting from 0: a page someone marked. It opens
## at the pair of pages holding it.
@export var opens_at: int = 0

## The first page of the journal's Recipes section, or -1 if it has none.
var recipes_at: int = -1
## Whether that section has a page the player hasn't seen.
var new_recipe: bool = false
