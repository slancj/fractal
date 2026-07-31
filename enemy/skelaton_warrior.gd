extends BaseEnemy  # "Copy all the code from BaseEnemy!"

func _ready():
	health = 250
	max_health = 250 # Custom Health for Warrior
	super._ready()   # Tells Godot: "Now run the base_enemy.gd ready setup!"
