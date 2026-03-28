extends Node

@onready var board_view = $VBox/ChessBoard
@onready var char_ui = $VBox/CharacterUI

var logic: ChessLogic
var engine: SimpleEngine
var dialog_sys: DialogSystem
var diff_sys: DifficultySystem
var uci: UCIEngine

# Configuration
var ai_color = ChessLogic.PieceColor.BLACK
var delay_timer: Timer

var last_eval: float = 0.0
var move_count_since_dialog: int = 0

func _ready():
	randomize()
	logic = ChessLogic.new()
	engine = SimpleEngine.new()
	dialog_sys = DialogSystem.new()
	diff_sys = DifficultySystem.new(0.6) # Starting strength 0.6
	
	uci = UCIEngine.new()
	var ok = uci.start("res://bin/stockfish/stockfish-windows-x86-64-avx2.exe")
	if not ok:
		print("WARNING: Stockfish not found, falling back to SimpleEngine")
	else:
		print("SUCCESS: Engine connected!")
	
	# Connect UI
	board_view.logic = logic
	board_view.move_requested.connect(_on_human_move)
	
	# AI Delay timer
	delay_timer = Timer.new()
	delay_timer.one_shot = true
	add_child(delay_timer)
	
	# Wait for UCI Initialization if used
	if uci and uci.is_running:
		while not uci.is_ready:
			await get_tree().process_frame
			
	board_view.queue_redraw()
	
	last_eval = get_current_eval()
	
	trigger_dialog("game_start", true)
	check_turn()

func _exit_tree():
	if uci:
		uci.stop()

func get_current_eval() -> float:
	if uci and uci.is_running:
		var results = uci.get_evaluated_moves_from_results()
		if results.size() > 0:
			return results[0].eval
	return engine.evaluate(logic, 0)

func _on_human_move(from: Vector2i, to: Vector2i, promo: int):
	# Security check
	if logic.current_turn == ai_color:
		return
		
	logic.make_move(from, to, promo)
	move_count_since_dialog += 1
	board_view.update_status()
	board_view.queue_redraw()
	
	# Evaluate Human Move
	var current_eval = get_current_eval()
	var eval_diff = current_eval - last_eval
	diff_sys.update_player_quality(eval_diff)
	
	if diff_sys.last_move_was_intentional_weakness:
		# If the player improved their position noticeably after the AI's blunder, they spotted it.
		if eval_diff > 50:
			trigger_dialog("caught_weakness", true)
		else:
			trigger_dialog("missed_weakness", true)
		diff_sys.last_move_was_intentional_weakness = false
	else:
		if move_count_since_dialog >= 3:
			if eval_diff < -150: # White blundered, eval drops heavily
				trigger_dialog("player_blunder")
			elif eval_diff > 100: # White played a great move
				trigger_dialog("player_good_move")
			
	last_eval = current_eval
	
	if check_game_over(): return
	check_turn()

func check_turn():
	if logic.current_turn == ai_color:
		board_view.interactable = false
		schedule_ai_move()
	else:
		board_view.interactable = true

func schedule_ai_move():
	var delay = randf_range(0.2, 0.5)
	delay_timer.start(delay)
	await delay_timer.timeout
	
	var evaluated_moves = []
	
	if uci and uci.is_running:
		var fen = logic.get_fen()
		print("Stockfish is evaluating (MultiPV)...")
		uci.compute_best_move(fen, logic.current_turn == ChessLogic.PieceColor.WHITE, 500)
		
		while not uci.move_ready:
			await get_tree().process_frame
			
		evaluated_moves = uci.get_evaluated_moves_from_results()
	else:
		print("SimpleEngine is evaluating options...")
		evaluated_moves = engine.get_evaluated_moves(logic)
		
	var best_move = diff_sys.choose_move(evaluated_moves, logic.current_turn == ChessLogic.PieceColor.WHITE)
	
	if best_move.has("from") and best_move.has("to"):
		logic.make_move(best_move.from, best_move.to, best_move.promo)
		move_count_since_dialog += 1
		board_view.update_status()
		board_view.queue_redraw()
		
		# Evaluate AI Situation
		var current_eval = get_current_eval()
		if move_count_since_dialog >= 3 and not check_game_over(true):
			# Negative means Black is winning
			if current_eval < -300: 
				trigger_dialog("she_winning")
			elif current_eval > 300:
				trigger_dialog("she_losing")
				
		last_eval = current_eval
		
	if check_game_over(): return
	check_turn()

func check_game_over(silent: bool = false) -> bool:
	if logic.is_checkmate(logic.current_turn):
		if not silent:
			if logic.current_turn == ai_color:
				trigger_dialog("she_loses", true)
			else:
				trigger_dialog("she_wins", true)
		return true
		
	if logic.is_stalemate(logic.current_turn):
		if not silent: trigger_dialog("draw", true)
		return true
		
	return false

func trigger_dialog(category: String, force: bool = false):
	if not force and move_count_since_dialog < 3:
		return
		
	var text = dialog_sys.get_dialog(category)
	if text != "":
		char_ui.show_dialog(text)
		move_count_since_dialog = 0
