# One recording read on a worker thread, for a thing whose wish may change before the reading is done: the
# needle that is still over the record, the dial that is still turning. It reads one file at a time, and
# nobody waits for the disk.
#
#   const ReadAhead := preload("res://lib/read_ahead.gd")
#   var ahead := ReadAhead.new()
#   ahead.want(path)                                  # as soon as you can guess it, as often as you like
#   if ahead.done(): player.stream = ahead.stream     # each frame, while you wait for it
#
# Call let_go() in _exit_tree.
extends RefCounted

var stream: AudioStream   # the recording you want, once done() says so. Null if its file is broken
var _wanted := ""
var _read := ""           # the file that `stream` came from
var _reader: Media.Ahead


func want(path: String) -> void:
	_wanted = path
	done()


func done() -> bool:
	if _reader and _reader.done():
		_read = _reader.path
		stream = _reader.take()
		_reader = null
	if _reader == null and _read != _wanted:
		stream = null
		_reader = Media.Ahead.new(_wanted)
	return _read == _wanted


func let_go() -> void:   # a worker's task is always waited for, even when the house goes
	if _reader:
		_reader.take()
		_reader = null
