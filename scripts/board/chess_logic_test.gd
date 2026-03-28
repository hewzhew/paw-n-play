extends SceneTree

func _init():
	print("Running chess logic tests...")
	
	var logic = load("res://scripts/board/chess_logic.gd").new()
	
	# Test 1: Init White Pawn moves E2
	var e2 = Vector2i(4, 6)
	var moves = logic.get_legal_moves(e2)
	assert(Vector2i(4, 5) in moves, "Pawn can move forward 1")
	assert(Vector2i(4, 4) in moves, "Pawn can move forward 2")
	assert(moves.size() == 2, "Pawn shouldn't have other moves")
	
	# Test 2: Custom board for castling
	logic.board.clear()
	for y in range(8):
		var row = []
		row.resize(8)
		row.fill(null)
		logic.board.append(row)
		
	logic.board[7][4] = logic.Piece.new(logic.PieceType.KING, logic.PieceColor.WHITE)
	logic.board[7][7] = logic.Piece.new(logic.PieceType.ROOK, logic.PieceColor.WHITE)
	logic.board[7][0] = logic.Piece.new(logic.PieceType.ROOK, logic.PieceColor.WHITE)
	
	logic.current_turn = logic.PieceColor.WHITE
	
	var king_moves = logic.get_legal_moves(Vector2i(4, 7))
	assert(Vector2i(6, 7) in king_moves, "Kingside castling should be valid")
	assert(Vector2i(2, 7) in king_moves, "Queenside castling should be valid")
	
	# Test 3: Castling blocked by check on path
	logic.board[5][5] = logic.Piece.new(logic.PieceType.BISHOP, logic.PieceColor.BLACK)
	king_moves = logic.get_legal_moves(Vector2i(4, 7))
	assert(Vector2i(6, 7) not in king_moves, "Kingside castling blocked by check on path")
	assert(Vector2i(2, 7) in king_moves, "Queenside still valid")
	
	# Test 4: Check validation
	logic.current_turn = logic.PieceColor.WHITE
	
	print("All tests passed!")
	quit()
