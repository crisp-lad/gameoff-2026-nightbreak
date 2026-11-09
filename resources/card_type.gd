class_name CardType extends Resource

enum Type { CREATURE, MODIFIER, INSTANCE }

@export var type : Type
@export var day_stat : int = 0
@export var day_ability : Ability
@export var night_stat : int = 0
@export var night_ability : Ability
