class_name DifficultySystem
extends RefCounted

var target_strength: float = 0.5
var moves_since_weakness: int = 0
var weakness_interval: int = 0
var last_move_was_intentional_weakness: bool = false
var last_optimal_eval: float = 0.0

var player_eval_history: Array = []

func _init(start_strength: float = 0.5):
	target_strength = start_strength
	weakness_interval = randi_range(8, 15)

func choose_move(evaluated_moves: Array, is_white: bool) -> Dictionary:
	if evaluated_moves.size() == 0: return {}
	
	var best_eval = evaluated_moves[0].eval
	
	moves_since_weakness += 1
	if moves_since_weakness >= weakness_interval:
		for i in range(1, evaluated_moves.size()):
			var diff = abs(best_eval - evaluated_moves[i].eval)
			if diff >= 80.0 and diff <= 200.0:
				var m = evaluated_moves[i]
				m["intentional_weakness"] = true
				moves_since_weakness = 0
				weakness_interval = randi_range(8, 15)
				last_move_was_intentional_weakness = true
				last_optimal_eval = best_eval
				print("DEBUG: Generated intentional weakness! Loss: ", diff)
				return m
	
	last_move_was_intentional_weakness = false
	
	# Target strength scaling
	# temp = 0.01 (strict) to 2.0 (loose)
	var temp = lerp(2.0, 0.01, target_strength)
	var weights = []
	var total_weight = 0.0
	for i in range(min(evaluated_moves.size(), 5)):
		var w = exp(-i / temp)
		weights.append(w)
		total_weight += w
		
	var rand_val = randf() * total_weight
	var current_sum = 0.0
	for i in range(weights.size()):
		current_sum += weights[i]
		if rand_val <= current_sum:
			var m = evaluated_moves[i]
			m["intentional_weakness"] = false
			return m
			
	var m = evaluated_moves[0]
	m["intentional_weakness"] = false
	return m

func update_player_quality(eval_diff: float):
	player_eval_history.append(eval_diff)
	if player_eval_history.size() > 20:
		player_eval_history.pop_front()
		
	var avg = 0.0
	for e in player_eval_history: avg += e
	avg /= player_eval_history.size()
	
	if avg > 20: 
		target_strength = min(1.0, float(target_strength) + 0.05)
	elif avg < -20: 
		target_strength = max(0.1, float(target_strength) - 0.05)
