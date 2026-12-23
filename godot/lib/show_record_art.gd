# The sleeve and the label of the record with the show's songs (behaviours/record_player.gd), in our own
# drawing: a stage with its curtain, a microphone in the light, and "SHOW TUNES" in letters of our own. They are
# drawn as SVG while the house loads, and then lie on the card as a picture of yours would.
extends RefCounted

const GROUND := Color("#3B3478")
const PAPER := Color("#BFE3C8")
const INK := "#1A1010"
const RED := "#C8452F"
const DARK_RED := "#96302B"
const GOLD := "#F2B632"
const CREAM := "#F6EBCB"

# Each letter is a line of the brush on a field 10 wide and 14 high.
const LETTERS := {
	"S": "M9 2Q7 0 5 0Q1 0 1 3.5Q1 6.5 5 7Q9 7.5 9 10.5Q9 14 5 14Q2.5 14 1 12",
	"H": "M1 0V14M9 0V14M1 7H9",
	"O": "M5 0C-1 0 -1 14 5 14C11 14 11 0 5 0Z",
	"W": "M0 0L2.5 14L5 4L7.5 14L10 0",
	"T": "M0 0H10M5 0V14",
	"U": "M1 0V9C1 15.7 9 15.7 9 9V0",
	"N": "M1 14V0L9 14V0",
	"E": "M9 0H1V14H9M1 7H7",
	"I": "M5 0V14",
	"D": "M1 0V14H3.5C11 14 11 0 3.5 0Z",
	"1": "M2 3L5 0V14",
	"2": "M1 3C2 -1 9 -1 9 4C9 7.5 1 10 1 14H9",
}


static func front() -> Texture2D:
	var curtain := ""
	for side in ["", "translate(315 0) scale(-1 1)"]:
		curtain += '<g transform="%s" stroke="%s" stroke-width="3" stroke-linejoin="round">' % [side, INK]
		curtain += '<path fill="%s" d="M-5 -5H84C80 90 66 150 30 196C34 226 36 246 34 262H-5Z"/>' % RED
		curtain += '<path fill="%s" stroke="none" d="M22 30C22 110 16 160 4 196V30ZM50 30C48 100 40 146 18 190C34 150 40 100 38 30ZM74 30C70 90 60 134 40 172C56 134 62 90 62 30Z"/>' % DARK_RED
		curtain += '<path fill="%s" d="M-5 190L34 188L30 204L-5 206Z"/></g>' % GOLD
	var valance := ""
	var lamps := ""
	for i in 7:
		var x := 45 * i
		valance += '<path fill="%s" d="M%d -5H%dV26Q%d 58 %d 26Z"/>' % [RED if i % 2 == 0 else DARK_RED, x, x + 45, x + 22, x]
		valance += '<path fill="none" stroke="%s" stroke-width="4" d="M%d 28Q%d 59 %d 28"/>' % [GOLD, x + 2, x + 22, x + 43]
		lamps += '<path fill="%s" d="M%d 300A11 11 0 0 1 %d 300Z"/>' % [GOLD, x + 11, x + 33]
	return _picture(315, 512, '<rect width="315" height="315" fill="#%s"/>' % GROUND.to_html(false)
			+ '<path fill="#5A53A0" d="M140 0H176L250 262H64Z"/>'
			+ '<rect y="250" width="315" height="70" fill="#B9763F"/><rect y="250" width="315" height="3" fill="%s"/>' % INK
			+ '<ellipse cx="157" cy="272" rx="82" ry="14" fill="%s"/>' % CREAM
			# the microphone
			+ '<g stroke="%s" stroke-width="3" stroke-linejoin="round"><path fill="#C3C9D0" d="M154 206H160V270H154Z"/>' % INK
			+ '<path fill="#C3C9D0" d="M136 276Q157 260 178 276Z"/><rect x="146" y="188" width="22" height="20" rx="4" fill="#C3C9D0"/>'
			+ '<rect x="139" y="146" width="36" height="46" rx="17" fill="%s"/>' % GOLD
			+ '<path fill="none" d="M139 164H175M139 175H175M151 147V191M163 147V191"/></g>'
			+ curtain
			+ '<g stroke="%s" stroke-width="3" stroke-linejoin="round">' % INK + valance + lamps
			+ '<rect x="-5" y="300" width="325" height="20" fill="%s"/></g>' % DARK_RED
			+ _words("SHOW", 157, 60, 34, CREAM) + _words("TUNES", 157, 102, 34, GOLD))


static func back() -> Texture2D:
	var lists := ""
	for side in 2:   # the songs, without words
		var x := 28 + 138 * side
		lists += _words("SIDE %d" % (side + 1), x + 60, 84, 18, GOLD)
		for row in 6:
			var y := 128 + 24 * row
			var long: int = [82, 60, 96, 74, 88, 66, 70, 94, 58, 86, 78, 64][side * 6 + row]
			lists += '<rect x="%d" y="%d" width="9" height="7" rx="3" fill="%s"/>' % [x, y, RED]
			lists += '<rect x="%d" y="%d" width="%d" height="7" rx="3" fill="%s"/>' % [x + 16, y, long, CREAM]
	return _picture(315, 512, '<rect width="315" height="315" fill="#%s"/>' % GROUND.to_html(false)
			+ '<path fill="none" stroke="%s" stroke-width="3" d="M14 14H301V301H14Z"/>' % GOLD
			+ _words("SHOW TUNES", 157, 34, 24, CREAM) + lists)


# A round label, 10 cm wide.
static func label(side: int) -> Texture2D:
	return _picture(100, 384, '<circle cx="50" cy="50" r="50" fill="#%s"/>' % PAPER.to_html(false)
			+ '<circle cx="50" cy="50" r="45" fill="none" stroke="#3B3478" stroke-width="1.4"/>'
			+ '<path fill="%s" d="M9 50A41 41 0 0 1 91 50Z"/>' % RED
			+ '<path fill="%s" d="M9 50A41 41 0 0 1 15 28Q22 40 12 50ZM91 50A41 41 0 0 0 85 28Q78 40 88 50Z"/>' % DARK_RED
			+ _words("SHOW", 50, 14, 11, CREAM) + _words("TUNES", 50, 29, 11, GOLD) + _words("SIDE %d" % side, 50, 62, 12, CREAM)
			+ '<circle cx="50" cy="50" r="3.6" fill="%s"/>' % INK)


# A line of letters with its middle at x and its top at y.
static func _words(words: String, x: float, y: float, high: float, colour: String) -> String:
	var strokes := ""
	for i in words.length():
		if LETTERS.has(words[i]):
			strokes += '<path transform="translate(%.1f 0)" d="%s"/>' % [i * 14.0, LETTERS[words[i]]]
	var big := high / 14.0
	var at := '<g transform="translate(%.2f %.2f) scale(%.3f)" fill="none" stroke-linecap="round" stroke-linejoin="round" ' % [
			x - (words.length() * 14.0 - 4.0) * 0.5 * big, y, big]
	return at + 'stroke="%s" stroke-width="5.6">%s</g>' % [INK, strokes] + at + 'stroke="%s" stroke-width="3">%s</g>' % [colour, strokes]


static func _picture(wide: float, pixels: int, drawing: String) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' % [wide, wide, drawing], pixels / wide)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
