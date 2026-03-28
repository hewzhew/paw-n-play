extends Control

var logic: ChessLogic
var tile_size := 80.0
var board_offset := Vector2()

var selected_pos: Vector2i = Vector2i(-1, -1)
var valid_moves: Array[Vector2i] = []

var dragging_piece_pos: Vector2i = Vector2i(-1, -1)
var drag_mouse_pos: Vector2 = Vector2()

var pending_promotion_move = null

signal move_requested(from_pos, to_pos, promo_type)
var interactable: bool = true

# UI Nodes
var ui_layer: CanvasLayer
var status_label: Label
var promotion_panel: PanelContainer

var piece_chars = {
	ChessLogic.PieceColor.WHITE: {
		ChessLogic.PieceType.KING: "♔",
		ChessLogic.PieceType.QUEEN: "♕",
		ChessLogic.PieceType.ROOK: "♖",
		ChessLogic.PieceType.BISHOP: "♗",
		ChessLogic.PieceType.KNIGHT: "♘",
		ChessLogic.PieceType.PAWN: "♙"
	},
	ChessLogic.PieceColor.BLACK: {
		ChessLogic.PieceType.KING: "♚",
		ChessLogic.PieceType.QUEEN: "♛",
		ChessLogic.PieceType.ROOK: "♜",
		ChessLogic.PieceType.BISHOP: "♝",
		ChessLogic.PieceType.KNIGHT: "♞",
		ChessLogic.PieceType.PAWN: "♙"
	}
}

func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	setup_ui()
	queue_redraw()

func setup_ui():
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	
	# Status Label (Check / Checkmate)
	status_label = Label.new()
	status_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 40)
	status_label.add_theme_color_override("font_color", Color(1, 0.2, 0.2))
	status_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	status_label.add_theme_constant_override("outline_size", 4)
	status_label.text = ""
	ui_layer.add_child(status_label)
	
	# Promotion Panel
	promotion_panel = PanelContainer.new()
	promotion_panel.set_anchors_preset(Control.PRESET_CENTER)
	promotion_panel.hide()
	
	var vbox = VBoxContainer.new()
	var title = Label.new()
	title.text = "Choose Promotion"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	var hbox = HBoxContainer.new()
	vbox.add_child(hbox)
	
	var pieces = [ChessLogic.PieceType.QUEEN, ChessLogic.PieceType.ROOK, ChessLogic.PieceType.BISHOP, ChessLogic.PieceType.KNIGHT]
	var names = ["Queen", "Rook", "Bishop", "Knight"]
	for i in range(4):
		var btn = Button.new()
		btn.text = names[i]
		btn.custom_minimum_size = Vector2(80, 40)
		btn.pressed.connect(self._on_promotion_selected.bind(pieces[i]))
		hbox.add_child(btn)
		
	promotion_panel.add_child(vbox)
	ui_layer.add_child(promotion_panel)

func _draw():
	if size.x == 0 or size.y == 0:
		return
		
	var min_dim = min(size.x, size.y)
	if min_dim < 100: min_dim = 640
	tile_size = floor(min_dim * 0.95 / 8.0)
	board_offset = Vector2(floor((size.x - tile_size * 8) / 2.0), floor((size.y - tile_size * 8) / 2.0))
	
	for y in range(8):
		for x in range(8):
			var rect = Rect2(board_offset.x + x * tile_size, board_offset.y + y * tile_size, tile_size, tile_size)
			var color = Color(0.92, 0.86, 0.76) if (x + y) % 2 == 0 else Color(0.46, 0.58, 0.33)
			draw_rect(rect, color)
			draw_rect(rect, Color(0, 0, 0, 0.2), false)
			
	if selected_pos != Vector2i(-1, -1):
		var sel_rect = Rect2(board_offset.x + selected_pos.x * tile_size, board_offset.y + selected_pos.y * tile_size, tile_size, tile_size)
		draw_rect(sel_rect, Color(1, 1, 0, 0.4))
		
	for move in valid_moves:
		var center = board_offset + Vector2(move.x * tile_size + tile_size / 2.0, move.y * tile_size + tile_size / 2.0)
		draw_circle(center, tile_size * 0.15, Color(0, 0, 0, 0.3))

	var dragged_piece = null

	for y in range(8):
		for x in range(8):
			var piece = logic.board[y][x]
			if piece:
				if Vector2i(x, y) == dragging_piece_pos:
					dragged_piece = piece
					continue
				draw_piece(piece, board_offset + Vector2(x * tile_size, y * tile_size))
				
	if dragged_piece:
		draw_piece(dragged_piece, drag_mouse_pos - Vector2(tile_size / 2.0, tile_size / 2.0))

func draw_piece(piece, pos: Vector2):
	var char_str = piece_chars[piece.color][piece.type]
	var default_font = ThemeDB.fallback_font
	var text_pos = pos + Vector2(0, tile_size * 0.75)
	var text_color = Color.WHITE if piece.color == ChessLogic.PieceColor.WHITE else Color.BLACK
	
	draw_string(default_font, text_pos + Vector2(2,2), char_str, HORIZONTAL_ALIGNMENT_CENTER, tile_size, int(tile_size * 0.8), Color(0,0,0,0.5))
	draw_string(default_font, text_pos, char_str, HORIZONTAL_ALIGNMENT_CENTER, tile_size, int(tile_size * 0.8), text_color)

func _gui_input(event):
	if not interactable or not logic: return
	# Block input if waiting for promotion choice
	if pending_promotion_move != null: return

	var local_pos = event.position - board_offset
	var grid_x = floor(local_pos.x / tile_size)
	var grid_y = floor(local_pos.y / tile_size)
	var pos = Vector2i(grid_x, grid_y)
	var valid_grid = local_pos.x >= 0 and local_pos.x < tile_size * 8 and local_pos.y >= 0 and local_pos.y < tile_size * 8

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if valid_grid:
				if selected_pos != Vector2i(-1, -1) and pos in valid_moves:
					execute_move(selected_pos, pos)
				else:
					var piece = logic.get_piece_at(pos)
					if piece and piece.color == logic.current_turn:
						selected_pos = pos
						dragging_piece_pos = pos
						drag_mouse_pos = event.position
						valid_moves = logic.get_legal_moves(pos)
					else:
						selected_pos = Vector2i(-1, -1)
						dragging_piece_pos = Vector2i(-1, -1)
						valid_moves.clear()
		else:
			if dragging_piece_pos != Vector2i(-1, -1):
				if valid_grid and pos != dragging_piece_pos and pos in valid_moves:
					execute_move(dragging_piece_pos, pos)
				dragging_piece_pos = Vector2i(-1, -1)
				
		queue_redraw()
		
	elif event is InputEventMouseMotion:
		if dragging_piece_pos != Vector2i(-1, -1):
			drag_mouse_pos = event.position
			queue_redraw()

func execute_move(from: Vector2i, to: Vector2i):
	var piece = logic.get_piece_at(from)
	if piece and piece.type == ChessLogic.PieceType.PAWN and (to.y == 0 or to.y == 7):
		pending_promotion_move = {"from": from, "to": to}
		promotion_panel.show()
		# Clear visual selection state while promoting
		selected_pos = Vector2i(-1, -1)
		dragging_piece_pos = Vector2i(-1, -1)
		valid_moves.clear()
		queue_redraw()
		return
		
	finalize_move(from, to, ChessLogic.PieceType.QUEEN)

func _on_promotion_selected(p_type: int):
	promotion_panel.hide()
	if pending_promotion_move:
		finalize_move(pending_promotion_move.from, pending_promotion_move.to, p_type)
		pending_promotion_move = null

func finalize_move(from: Vector2i, to: Vector2i, promo_type: int):
	selected_pos = Vector2i(-1, -1)
	dragging_piece_pos = Vector2i(-1, -1)
	valid_moves.clear()
	queue_redraw()
	
	move_requested.emit(from, to, promo_type)
	
func update_status():
	status_label.text = ""
	if logic.is_checkmate(logic.current_turn):
		status_label.text = "Checkmate! " + ("White" if logic.current_turn == ChessLogic.PieceColor.BLACK else "Black") + " wins!"
	elif logic.is_stalemate(logic.current_turn):
		status_label.text = "Stalemate!"
	elif logic.is_in_check(logic.current_turn):
		status_label.text = "Check!"
