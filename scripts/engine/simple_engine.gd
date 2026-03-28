class_name SimpleEngine
extends RefCounted

var use_random: bool = false
var search_depth: int = 2 # Reduced to 2 so GDScript runs instantly for the playable MVP
var use_pst: bool = true 

const PIECE_VALUES = {
	ChessLogic.PieceType.PAWN: 100,
	ChessLogic.PieceType.KNIGHT: 320,
	ChessLogic.PieceType.BISHOP: 330,
	ChessLogic.PieceType.ROOK: 500,
	ChessLogic.PieceType.QUEEN: 900,
	ChessLogic.PieceType.KING: 20000
}

const PAWN_PST = [
	[ 0,  0,  0,  0,  0,  0,  0,  0],
	[50, 50, 50, 50, 50, 50, 50, 50],
	[10, 10, 20, 30, 30, 20, 10, 10],
	[ 5,  5, 10, 25, 25, 10,  5,  5],
	[ 0,  0,  0, 20, 20,  0,  0,  0],
	[ 5, -5,-10,  0,  0,-10, -5,  5],
	[ 5, 10, 10,-20,-20, 10, 10,  5],
	[ 0,  0,  0,  0,  0,  0,  0,  0]
]

const KNIGHT_PST = [
	[-50,-40,-30,-30,-30,-30,-40,-50],
	[-40,-20,  0,  0,  0,  0,-20,-40],
	[-30,  0, 10, 15, 15, 10,  0,-30],
	[-30,  5, 15, 20, 20, 15,  5,-30],
	[-30,  0, 15, 20, 20, 15,  0,-30],
	[-30,  5, 10, 15, 15, 10,  5,-30],
	[-40,-20,  0,  5,  5,  0,-20,-40],
	[-50,-40,-30,-30,-30,-30,-40,-50]
]

const BISHOP_PST = [
	[-20,-10,-10,-10,-10,-10,-10,-20],
	[-10,  0,  0,  0,  0,  0,  0,-10],
	[-10,  0,  5, 10, 10,  5,  0,-10],
	[-10,  5,  5, 10, 10,  5,  5,-10],
	[-10,  0, 10, 10, 10, 10,  0,-10],
	[-10, 10, 10, 10, 10, 10, 10,-10],
	[-10,  5,  0,  0,  0,  0,  5,-10],
	[-20,-10,-10,-10,-10,-10,-10,-20]
]

const ROOK_PST = [
	[ 0,  0,  0,  0,  0,  0,  0,  0],
	[ 5, 10, 10, 10, 10, 10, 10,  5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[-5,  0,  0,  0,  0,  0,  0, -5],
	[ 0,  0,  0,  5,  5,  0,  0,  0]
]

const QUEEN_PST = [
	[-20,-10,-10, -5, -5,-10,-10,-20],
	[-10,  0,  0,  0,  0,  0,  0,-10],
	[-10,  0,  5,  5,  5,  5,  0,-10],
	[ -5,  0,  5,  5,  5,  5,  0, -5],
	[  0,  0,  5,  5,  5,  5,  0, -5],
	[-10,  5,  5,  5,  5,  5,  0,-10],
	[-10,  0,  5,  0,  0,  0,  0,-10],
	[-20,-10,-10, -5, -5,-10,-10,-20]
]

const KING_PST = [
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-30,-40,-40,-50,-50,-40,-40,-30],
	[-20,-30,-30,-40,-40,-30,-30,-20],
	[-10,-20,-20,-20,-20,-20,-20,-10],
	[ 20, 20,  0,  0,  0,  0, 20, 20],
	[ 20, 30, 10,  0,  0, 10, 30, 20]
]

func get_pst(type: int) -> Array:
	if type == ChessLogic.PieceType.PAWN: return PAWN_PST
	if type == ChessLogic.PieceType.KNIGHT: return KNIGHT_PST
	if type == ChessLogic.PieceType.BISHOP: return BISHOP_PST
	if type == ChessLogic.PieceType.ROOK: return ROOK_PST
	if type == ChessLogic.PieceType.QUEEN: return QUEEN_PST
	return KING_PST

func evaluate(logic: ChessLogic, depth: int) -> float:
	if logic.is_checkmate(logic.current_turn):
		var mate_score = 999000.0 + (depth * 1000.0)
		return -mate_score if logic.current_turn == ChessLogic.PieceColor.WHITE else mate_score
	if logic.is_stalemate(logic.current_turn):
		return 0.0
		
	var score = 0.0
	for y in range(8):
		for x in range(8):
			var p = logic.board[y][x]
			if p:
				var val = PIECE_VALUES[p.type]
				if use_pst:
					var pst = get_pst(p.type)
					var pst_y = y if p.color == ChessLogic.PieceColor.BLACK else 7 - y
					val += pst[pst_y][x]
				
				if p.color == ChessLogic.PieceColor.WHITE:
					score += val
				else:
					score -= val
					
	return score

func minimax(logic: ChessLogic, depth: int, alpha: float, beta: float, maximizing: bool) -> float:
	if depth == 0 or logic.is_checkmate(logic.current_turn) or logic.is_stalemate(logic.current_turn):
		return evaluate(logic, depth)
		
	var moves = logic.get_all_moves_with_source(logic.current_turn)
	
	if maximizing:
		var max_eval = -9999999.0
		for move in moves:
			var new_logic = logic.clone()
			new_logic.make_move(move.from, move.to, move.promo)
			var eval = minimax(new_logic, depth - 1, alpha, beta, false)
			max_eval = max(max_eval, eval)
			alpha = max(alpha, eval)
			if beta <= alpha:
				break
		return max_eval
	else:
		var min_eval = 9999999.0
		for move in moves:
			var new_logic = logic.clone()
			new_logic.make_move(move.from, move.to, move.promo)
			var eval = minimax(new_logic, depth - 1, alpha, beta, true)
			min_eval = min(min_eval, eval)
			beta = min(beta, eval)
			if beta <= alpha:
				break
		return min_eval

func get_evaluated_moves(logic: ChessLogic) -> Array:
	var moves = logic.get_all_moves_with_source(logic.current_turn)
	if moves.size() == 0: return []
	
	moves.shuffle()
	
	var is_maximizing = (logic.current_turn == ChessLogic.PieceColor.WHITE)
	var evaluated_moves = []
	
	for move in moves:
		var new_logic = logic.clone()
		new_logic.make_move(move.from, move.to, move.promo)
		var eval = minimax(new_logic, search_depth - 1, -9999999.0, 9999999.0, not is_maximizing)
		
		# Build dict
		var em = {"from": move.from, "to": move.to, "promo": move.promo, "eval": eval}
		evaluated_moves.append(em)
		
	if is_maximizing:
		evaluated_moves.sort_custom(func(a,b): return a.eval > b.eval)
	else:
		evaluated_moves.sort_custom(func(a,b): return a.eval < b.eval)
		
	return evaluated_moves
