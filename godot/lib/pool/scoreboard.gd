# One screen shared by all four sides of the overhead light. Only game events redraw it.
extends Control

const Game := preload("res://lib/pool/game.gd")
const GOLD := Color("#ffca56")
const WHITE := Color("#fff4d5")
const GREEN := Color("#70f5c2")
const DARK := Color("#10202a")
var game: Game
var hint := ""
var status := ""
var title := ""
var font := ThemeDB.fallback_font


func refresh(match_state: Game, heading: String, state: String, instruction: String) -> void:
	game = match_state
	title = heading
	status = state
	hint = instruction
	queue_redraw()
	(get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


func _line(s: String, y: int, height: int, colour: Color, x := 0, width := 1280) -> void:
	var extent := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	var pixels := mini(height, int(height * (width - 18) / maxf(extent, 1)))
	draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_CENTER, width, pixels, colour)


func _draw() -> void:
	if not game:
		return
	draw_rect(Rect2(0, 0, 1280, 352), DARK)
	draw_rect(Rect2(6, 6, 1268, 340), Color("#a67040"), false, 3)
	draw_rect(Rect2(18, 17, 1244, 68), Color("#59263a"))
	_line("MOE'S", 68, 48, GOLD, 16, 220)
	_line(title, 66, 41, WHITE, 236, 605)
	_line(status, 66, 42, GREEN, 842, 416)
	if game.mode == Game.BOWLS:
		_line(game.score(), 134, 43, WHITE)
		for f in 10:
			var x := 30 + f * 122
			var b := game.bowling
			var current := f == b.frames.size() - 1
			draw_rect(Rect2(x, 145, 118, 49), Color("#2b5c55") if current else Color("#223848"))
			_line(str(f + 1), 179, 23, GOLD, x, 40)
			_line(b.marks(f), 182, 34, WHITE, x + 30, 88)
	else:
		_line(game.score(), 169, 62, WHITE)
	draw_line(Vector2(35, 208), Vector2(1245, 208), Color("#456265"), 3)
	_line(game.event, 263, 50, GOLD)
	_line(hint, 321, 42, GREEN)
