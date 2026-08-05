extends OmniLight3D

@export var base_energy: float = 1.8
@export var flicker_speed: float = 10.0
@export var flicker_amount: float = 0.35

var noise = FastNoiseLite.new()
var time: float = 0.0

func _ready() -> void:
	noise.seed = randi()
	noise.frequency = 0.08

func _process(delta: float) -> void:
	time += delta * flicker_speed
	var n = noise.get_noise_1d(time)
	light_energy = base_energy + (n * flicker_amount)
