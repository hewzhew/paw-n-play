class_name UCIEngine
extends RefCounted

var pipe: Dictionary
var is_running: bool = false
var is_ready: bool = false
var io_thread: Thread
var mutex: Mutex = Mutex.new()

var move_ready: bool = false
var best_move_found: String = ""
var multi_pv_results: Array = []
var current_turn_is_white: bool = true

var engine_state: int = 0

func start(engine_path: String) -> bool:
	var global_path = ProjectSettings.globalize_path(engine_path)
	if not FileAccess.file_exists(global_path):
		var base_dir = OS.get_executable_path().get_base_dir()
		global_path = base_dir + "/" + engine_path.replace("res://", "")
		if not FileAccess.file_exists(global_path):
			print("UCI Engine not found at: ", global_path)
			return false
			
	pipe = OS.execute_with_pipe(global_path, [])
	if not pipe.has("stdio"): return false
	
	is_running = true
	io_thread = Thread.new()
	io_thread.start(_read_thread_func)
	
	send_command("uci")
	return true

func stop():
	if pipe.has("stdio"):
		send_command("quit")
	is_running = false
	if io_thread and io_thread.is_started():
		io_thread.wait_to_finish()

func send_command(cmd: String):
	if is_running and pipe.has("stdio"):
		pipe["stdio"].store_string(cmd + "\n")
		pipe["stdio"].flush()

func _read_thread_func():
	var stdio = pipe["stdio"]
	while is_running:
		if not stdio.is_open():
			break
			
		var line = stdio.get_line().strip_edges()
		if line == "":
			OS.delay_msec(5)
			continue
			
		# State Machine for initialization
		if engine_state == 0 and line == "uciok":
			send_command("setoption name MultiPV value 5")
			send_command("isready")
			engine_state = 1
		elif engine_state == 1 and line == "readyok":
			is_ready = true
			engine_state = 2
			
		# Parse actual evaluation output
		if line.begins_with("info "):
			parse_info_line(line)
		elif line.begins_with("bestmove"):
			var parts = line.split(" ")
			if parts.size() >= 2:
				mutex.lock()
				best_move_found = parts[1]
				move_ready = true
				mutex.unlock()

func parse_info_line(line: String):
	var multipv = -1
	var cp_score = 0.0
	var is_mate = false
	var mate_in = 0
	var first_move = ""
	
	var tokens = line.split(" ", false)
	for i in range(tokens.size()):
		if tokens[i] == "multipv" and i + 1 < tokens.size():
			multipv = tokens[i+1].to_int()
		elif tokens[i] == "score" and i + 2 < tokens.size():
			if tokens[i+1] == "cp":
				cp_score = tokens[i+2].to_float()
			elif tokens[i+1] == "mate":
				is_mate = true
				mate_in = tokens[i+2].to_int()
		elif tokens[i] == "pv" and i + 1 < tokens.size():
			first_move = tokens[i+1]
			break # PV is followed by target moves
			
	if multipv == -1 or first_move == "": return
	
	var eval = cp_score
	if is_mate:
		var sign = 1.0 if mate_in > 0 else -1.0
		# Standardize huge score for mates
		eval = sign * (999000.0 + (50 - abs(mate_in)) * 1000.0) 
		
	# Match our SimpleEngine: evaluations are standardized to White's perspective (+ = white winning)
	if not current_turn_is_white:
		eval = -eval
		
	var move_dict = parse_uci_move(first_move)
	if move_dict.is_empty(): return
	move_dict["eval"] = eval
	
	mutex.lock()
	var updated = false
	for i in range(multi_pv_results.size()):
		if multi_pv_results[i].multipv == multipv:
			multi_pv_results[i] = {"multipv": multipv, "move": move_dict}
			updated = true
			break
	if not updated:
		multi_pv_results.append({"multipv": multipv, "move": move_dict})
	mutex.unlock()

func get_evaluated_moves_from_results() -> Array:
	mutex.lock()
	var raw_results = multi_pv_results.duplicate()
	mutex.unlock()
	
	var final_moves = []
	for res in raw_results:
		final_moves.append(res.move)
		
	if current_turn_is_white:
		final_moves.sort_custom(func(a,b): return a.eval > b.eval)
	else:
		final_moves.sort_custom(func(a,b): return a.eval < b.eval)
		
	return final_moves

func compute_best_move(fen: String, turn_is_white: bool, think_time_ms: int = 1000):
	mutex.lock()
	move_ready = false
	best_move_found = ""
	multi_pv_results.clear()
	current_turn_is_white = turn_is_white
	mutex.unlock()
	
	send_command("position fen " + fen)
	send_command("go movetime " + str(think_time_ms))
	
func parse_uci_move(uci_move: String) -> Dictionary:
	if uci_move.length() < 4: return {}
	
	var file_from = uci_move.unicode_at(0) - "a".unicode_at(0)
	var rank_from = 8 - uci_move.substr(1, 1).to_int()
	var file_to = uci_move.unicode_at(2) - "a".unicode_at(0)
	var rank_to = 8 - uci_move.substr(3, 1).to_int()
	
	var promo = ChessLogic.PieceType.QUEEN
	if uci_move.length() == 5:
		var p = uci_move.substr(4, 1).to_lower()
		if p == "q": promo = ChessLogic.PieceType.QUEEN
		elif p == "r": promo = ChessLogic.PieceType.ROOK
		elif p == "b": promo = ChessLogic.PieceType.BISHOP
		elif p == "n": promo = ChessLogic.PieceType.KNIGHT
		
	return {
		"from": Vector2i(file_from, rank_from),
		"to": Vector2i(file_to, rank_to),
		"promo": promo
	}
