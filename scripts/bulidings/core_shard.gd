extends Node2D


func accept_item(type: String) -> bool:
	Autoload.add_score(type)
	return true
