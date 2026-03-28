class_name ChessLogic
extends RefCounted

enum PieceType { NONE, PAWN, KNIGHT, BISHOP, ROOK, QUEEN, KING }
enum PieceColor { WHITE, BLACK, NONE }

class Piece:
	var type: int
	var color: int
	var has_moved: bool = false
	
	func _init(p_type: int = PieceType.NONE, p_color: int = PieceColor.NONE):
		type = p_type
		color = p_color
		
	func duplicate() -> Piece:
		var p = Piece.new(type, color)
		p.has_moved = has_moved
		return p

var board: Array = []
var current_turn: int = PieceColor.WHITE
var en_passant_target: Vector2i = Vector2i(-1, -1)

func _init():
	setup_board()

func setup_board():
	board.clear()
	for y in range(8):
		var row = []
		for x in range(8):
			row.append(null)
		board.append(row)
		
	# Setup Black (y=0, 1)
	board[0][0] = Piece.new(PieceType.ROOK, PieceColor.BLACK)
	board[0][1] = Piece.new(PieceType.KNIGHT, PieceColor.BLACK)
	board[0][2] = Piece.new(PieceType.BISHOP, PieceColor.BLACK)
	board[0][3] = Piece.new(PieceType.QUEEN, PieceColor.BLACK)
	board[0][4] = Piece.new(PieceType.KING, PieceColor.BLACK)
	board[0][5] = Piece.new(PieceType.BISHOP, PieceColor.BLACK)
	board[0][6] = Piece.new(PieceType.KNIGHT, PieceColor.BLACK)
	board[0][7] = Piece.new(PieceType.ROOK, PieceColor.BLACK)
	for x in range(8):
		board[1][x] = Piece.new(PieceType.PAWN, PieceColor.BLACK)
		
	# Setup White (y=6, 7)
	for x in range(8):
		board[6][x] = Piece.new(PieceType.PAWN, PieceColor.WHITE)
	board[7][0] = Piece.new(PieceType.ROOK, PieceColor.WHITE)
	board[7][1] = Piece.new(PieceType.KNIGHT, PieceColor.WHITE)
	board[7][2] = Piece.new(PieceType.BISHOP, PieceColor.WHITE)
	board[7][3] = Piece.new(PieceType.QUEEN, PieceColor.WHITE)
	board[7][4] = Piece.new(PieceType.KING, PieceColor.WHITE)
	board[7][5] = Piece.new(PieceType.BISHOP, PieceColor.WHITE)
	board[7][6] = Piece.new(PieceType.KNIGHT, PieceColor.WHITE)
	board[7][7] = Piece.new(PieceType.ROOK, PieceColor.WHITE)
	
	current_turn = PieceColor.WHITE
	en_passant_target = Vector2i(-1, -1)

func clone() -> ChessLogic:
	var copy = ChessLogic.new()
	copy.current_turn = current_turn
	copy.en_passant_target = en_passant_target
	for y in range(8):
		for x in range(8):
			if board[y][x]:
				copy.board[y][x] = board[y][x].duplicate()
			else:
				copy.board[y][x] = null
	return copy

func is_valid_pos(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < 8 and pos.y >= 0 and pos.y < 8

func get_piece_at(pos: Vector2i) -> Piece:
	if not is_valid_pos(pos): return null
	return board[pos.y][pos.x]

func get_opposite_color(color: int) -> int:
	return PieceColor.BLACK if color == PieceColor.WHITE else PieceColor.WHITE

func get_legal_moves(pos: Vector2i) -> Array[Vector2i]:
	var moves: Array[Vector2i] = []
	var piece = get_piece_at(pos)
	if not piece or piece.color != current_turn:
		return moves
		
	var pseudo_moves = get_pseudo_legal_moves(pos)
	
	for move in pseudo_moves:
		if not causes_check(pos, move):
			moves.append(move)
			
	# Castling rules
	if piece.type == PieceType.KING and not piece.has_moved and not is_in_check(current_turn):
		var y = pos.y
		# Kingside (right side, x=7)
		var right_rook = get_piece_at(Vector2i(7, y))
		if right_rook and right_rook.type == PieceType.ROOK and not right_rook.has_moved:
			if not get_piece_at(Vector2i(5, y)) and not get_piece_at(Vector2i(6, y)):
				if not is_square_attacked(Vector2i(5, y), get_opposite_color(current_turn)) and not is_square_attacked(Vector2i(6, y), get_opposite_color(current_turn)):
					moves.append(Vector2i(6, y))
		# Queenside (left side, x=0)
		var left_rook = get_piece_at(Vector2i(0, y))
		if left_rook and left_rook.type == PieceType.ROOK and not left_rook.has_moved:
			if not get_piece_at(Vector2i(1, y)) and not get_piece_at(Vector2i(2, y)) and not get_piece_at(Vector2i(3, y)):
				if not is_square_attacked(Vector2i(2, y), get_opposite_color(current_turn)) and not is_square_attacked(Vector2i(3, y), get_opposite_color(current_turn)):
					moves.append(Vector2i(2, y))
					
	return moves

func get_pseudo_legal_moves(pos: Vector2i) -> Array[Vector2i]:
	var piece = get_piece_at(pos)
	var moves: Array[Vector2i] = []
	if not piece: return moves
	
	if piece.type == PieceType.PAWN:
		var dir = -1 if piece.color == PieceColor.WHITE else 1
		var start_rank = 6 if piece.color == PieceColor.WHITE else 1
		
		var f1 = Vector2i(pos.x, pos.y + dir)
		if is_valid_pos(f1) and not get_piece_at(f1):
			moves.append(f1)
			if pos.y == start_rank:
				var f2 = Vector2i(pos.x, pos.y + 2 * dir)
				if not get_piece_at(f2):
					moves.append(f2)
					
		for dx in [-1, 1]:
			var cap_pos = Vector2i(pos.x + dx, pos.y + dir)
			if is_valid_pos(cap_pos):
				var target = get_piece_at(cap_pos)
				if target and target.color != piece.color:
					moves.append(cap_pos)
				elif cap_pos == en_passant_target:
					moves.append(cap_pos)
					
	elif piece.type == PieceType.KNIGHT:
		var offsets = [Vector2i(1,2), Vector2i(2,1), Vector2i(2,-1), Vector2i(1,-2), Vector2i(-1,-2), Vector2i(-2,-1), Vector2i(-2,1), Vector2i(-1,2)]
		for offset in offsets:
			var target = pos + offset
			if is_valid_pos(target):
				var p = get_piece_at(target)
				if not p or p.color != piece.color:
					moves.append(target)
					
	elif piece.type == PieceType.BISHOP or piece.type == PieceType.ROOK or piece.type == PieceType.QUEEN:
		var dirs = []
		if piece.type == PieceType.BISHOP or piece.type == PieceType.QUEEN:
			dirs.append_array([Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)])
		if piece.type == PieceType.ROOK or piece.type == PieceType.QUEEN:
			dirs.append_array([Vector2i(0,1), Vector2i(0,-1), Vector2i(1,0), Vector2i(-1,0)])
			
		for d in dirs:
			var current = pos + d
			while is_valid_pos(current):
				var p = get_piece_at(current)
				if not p:
					moves.append(current)
				else:
					if p.color != piece.color:
						moves.append(current)
					break
				current += d
				
	elif piece.type == PieceType.KING:
		var offsets = [Vector2i(0,1), Vector2i(1,1), Vector2i(1,0), Vector2i(1,-1), Vector2i(0,-1), Vector2i(-1,-1), Vector2i(-1,0), Vector2i(-1,1)]
		for offset in offsets:
			var target = pos + offset
			if is_valid_pos(target):
				var p = get_piece_at(target)
				if not p or p.color != piece.color:
					moves.append(target)
					
	return moves

func causes_check(from: Vector2i, to: Vector2i) -> bool:
	var piece = board[from.y][from.x]
	var target_piece = board[to.y][to.x]
	
	var ep_cap_pos = Vector2i(-1, -1)
	var ep_cap_piece = null
	if piece.type == PieceType.PAWN and to == en_passant_target:
		ep_cap_pos = Vector2i(to.x, from.y)
		ep_cap_piece = board[ep_cap_pos.y][ep_cap_pos.x]
		board[ep_cap_pos.y][ep_cap_pos.x] = null
		
	board[to.y][to.x] = piece
	board[from.y][from.x] = null
	
	var in_check = is_in_check(piece.color)
	
	board[from.y][from.x] = piece
	board[to.y][to.x] = target_piece
	if ep_cap_pos != Vector2i(-1, -1):
		board[ep_cap_pos.y][ep_cap_pos.x] = ep_cap_piece
		
	return in_check

func find_king(color: int) -> Vector2i:
	for y in range(8):
		for x in range(8):
			var p = board[y][x]
			if p and p.type == PieceType.KING and p.color == color:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func is_in_check(color: int) -> bool:
	var king_pos = find_king(color)
	if king_pos == Vector2i(-1, -1): return false
	return is_square_attacked(king_pos, get_opposite_color(color))

func is_square_attacked(pos: Vector2i, attacker_color: int) -> bool:
	# Check Knights
	var knight_offsets = [Vector2i(1,2), Vector2i(2,1), Vector2i(2,-1), Vector2i(1,-2), Vector2i(-1,-2), Vector2i(-2,-1), Vector2i(-2,1), Vector2i(-1,2)]
	for offset in knight_offsets:
		var p = get_piece_at(pos + offset)
		if p and p.color == attacker_color and p.type == PieceType.KNIGHT:
			return true
			
	# Check line pieces
	var straights = [Vector2i(0,1), Vector2i(0,-1), Vector2i(1,0), Vector2i(-1,0)]
	if check_rays(pos, attacker_color, straights, [PieceType.ROOK, PieceType.QUEEN]): return true
	
	var diags = [Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)]
	if check_rays(pos, attacker_color, diags, [PieceType.BISHOP, PieceType.QUEEN]): return true
	
	# Check Pawns
	var pawn_dir = 1 if attacker_color == PieceColor.BLACK else -1
	var pawn_y = pos.y - pawn_dir
	for dx in [-1, 1]:
		var p = get_piece_at(Vector2i(pos.x + dx, pawn_y))
		if p and p.color == attacker_color and p.type == PieceType.PAWN: return true
		
	# Check King
	var king_offsets = [Vector2i(0,1), Vector2i(1,1), Vector2i(1,0), Vector2i(1,-1), Vector2i(0,-1), Vector2i(-1,-1), Vector2i(-1,0), Vector2i(-1,1)]
	for offset in king_offsets:
		var p = get_piece_at(pos + offset)
		if p and p.color == attacker_color and p.type == PieceType.KING: return true
		
	return false

func check_rays(pos: Vector2i, attacker_color: int, dirs: Array, types: Array) -> bool:
	for d in dirs:
		var current = pos + d
		while is_valid_pos(current):
			var p = get_piece_at(current)
			if p:
				if p.color == attacker_color and p.type in types: return true
				break
			current += d
	return false

func make_move(from: Vector2i, to: Vector2i, promotion_type: int = PieceType.QUEEN) -> bool:
	var moves = get_legal_moves(from)
	if not to in moves: return false
	
	var piece = board[from.y][from.x]
	var next_ep_target = Vector2i(-1, -1)
	
	# En passant capture
	if piece.type == PieceType.PAWN and to == en_passant_target:
		board[from.y][to.x] = null
		
	# Double pawn push
	if piece.type == PieceType.PAWN and abs(to.y - from.y) == 2:
		next_ep_target = Vector2i(from.x, (from.y + to.y) / 2)
		
	# Castling
	if piece.type == PieceType.KING and abs(to.x - from.x) == 2:
		if to.x == 6: # Kingside
			var rook = board[from.y][7]
			board[from.y][5] = rook
			board[from.y][7] = null
			if rook: rook.has_moved = true
		elif to.x == 2: # Queenside
			var rook = board[from.y][0]
			board[from.y][3] = rook
			board[from.y][0] = null
			if rook: rook.has_moved = true
			
	# Execute
	board[to.y][to.x] = piece
	board[from.y][from.x] = null
	piece.has_moved = true
	
	if piece.type == PieceType.PAWN and (to.y == 0 or to.y == 7):
		piece.type = promotion_type
		
	en_passant_target = next_ep_target
	current_turn = get_opposite_color(current_turn)
	return true

func get_fen() -> String:
	var fen = ""
	
	# 1. Piece Placement
	for y in range(8):
		var empty_count = 0
		for x in range(8):
			var p = board[y][x]
			if p == null:
				empty_count += 1
			else:
				if empty_count > 0:
					fen += str(empty_count)
					empty_count = 0
				
				var c = ""
				if p.type == PieceType.PAWN: c = "p"
				elif p.type == PieceType.KNIGHT: c = "n"
				elif p.type == PieceType.BISHOP: c = "b"
				elif p.type == PieceType.ROOK: c = "r"
				elif p.type == PieceType.QUEEN: c = "q"
				elif p.type == PieceType.KING: c = "k"
				
				if p.color == PieceColor.WHITE:
					c = c.to_upper()
				fen += c
				
		if empty_count > 0:
			fen += str(empty_count)
		if y < 7:
			fen += "/"
			
	# 2. Active Color
	fen += " w " if current_turn == PieceColor.WHITE else " b "
	
	# 3. Castling availability
	var castling = ""
	var wk = board[7][4]
	var wkr = board[7][7]
	var wqr = board[7][0]
	if wk and wk.type == PieceType.KING and not wk.has_moved:
		if wkr and wkr.type == PieceType.ROOK and not wkr.has_moved: castling += "K"
		if wqr and wqr.type == PieceType.ROOK and not wqr.has_moved: castling += "Q"
		
	var bk = board[0][4]
	var bkr = board[0][7]
	var bqr = board[0][0]
	if bk and bk.type == PieceType.KING and not bk.has_moved:
		if bkr and bkr.type == PieceType.ROOK and not bkr.has_moved: castling += "k"
		if bqr and bqr.type == PieceType.ROOK and not bqr.has_moved: castling += "q"
		
	if castling == "": castling = "-"
	fen += castling + " "
	
	# 4. En Passant target square
	if en_passant_target == Vector2i(-1, -1):
		fen += "-"
	else:
		# Convert to algebraic notation (a-h, 1-8). 
		# y=0->8, y=1->7, etc.
		var file = String.chr("a".unicode_at(0) + en_passant_target.x)
		var rank = str(8 - en_passant_target.y)
		fen += file + rank
		
	# 5 & 6. Halfmove / Fullmove (placeholder for now)
	fen += " 0 1"
	
	return fen
	
func get_all_moves_with_source(color: int) -> Array:
	var all_moves = []
	for y in range(8):
		for x in range(8):
			var p = board[y][x]
			if p and p.color == color:
				var from_pos = Vector2i(x, y)
				var moves = get_legal_moves(from_pos)
				for to_pos in moves:
					all_moves.append({"from": from_pos, "to": to_pos, "promo": PieceType.QUEEN})
					if p.type == PieceType.PAWN and (to_pos.y == 0 or to_pos.y == 7):
						# Actually, we should evaluate all promotion piece types, but Queen is generally best.
						# For a basic engine, assume Queen promotion to save branching factor.
						pass
	return all_moves

func has_legal_moves(color: int) -> bool:
	for y in range(8):
		for x in range(8):
			var p = board[y][x]
			if p and p.color == color:
				if get_legal_moves(Vector2i(x,y)).size() > 0:
					return true
	return false

func is_checkmate(color: int) -> bool:
	if not is_in_check(color): return false
	return not has_legal_moves(color)

func is_stalemate(color: int) -> bool:
	if is_in_check(color): return false
	return not has_legal_moves(color)
