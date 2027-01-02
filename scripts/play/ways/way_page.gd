class_name WayPage
extends MenuPage
## Asks one question of the way-finding game while the world stands still: how hard, or which goal next.

const COLUMN: float = 1000.0

var _title: String
var _lines: Array
var _first: int
var _then: Callable
## After this question comes another one: next(which) gives its page. Going back leads here again.
var next: Callable


## lines: [name, what is told about it]; then(which) is called when the menu has closed; first: this one is offered first.
func _init(title: String, lines: Array, then: Callable, first: int = 0) -> void:
	super()
	_title = title
	_lines = lines
	_then = then
	_first = first


func _fill() -> void:
	column.offset_right = LEFT + COLUMN
	push_down()
	heading(_title)
	for i: int in _lines.size():
		var line: MenuChoice = choice(_lines[i][0], _take.bind(i))
		if i == _first:
			last_focus = line
		text_block(_lines[i][1]).custom_minimum_size.x = COLUMN
		space(18.0)
	push_down()


func _take(which: int) -> void:
	if next.is_valid():
		asked.emit(next.call(which))
		return
	_tell_when_closed(_then.bind(which))


## Static: the page is gone when the menu has closed.
static func _tell_when_closed(then: Callable) -> void:
	await Pause.close()
	if then.is_valid():
		then.call()
