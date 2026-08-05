extends BaseEnemy  # "Copy all the code from BaseEnemy!"

func _ready():
	health = 250
	max_health = 250 # Custom Health for Warrior
	stagger_max = 52.5 # Lower threshold: easier to break, rewarding sustained melee pressure against a tank!
	stagger_decay_rate = 20.0 # Slower decay rate
	super._ready()   # Tells Godot: "Now run the base_enemy.gd ready setup!"
