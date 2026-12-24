# Local wall frames put +Z toward the viewer. All artwork is cut from flat
# colours at startup, with no picture files, lights or runtime updates.
extends "res://town/office/office.gd"

const OAK := Color("865039")
const CREAM := Color("fff2d2")
const JADE := Color("427665")
const SAGE := Color("a2bc78")
const DENIM := Color("34558a")
const NAVY := Color("253656")
const TEAL := Color("39a9ab")
const CORAL := Color("ec6846")
const LEMON := Color("f9c747")
const SKY := Color("92cdec")
const MAUVE := Color("a474be")
# What each colour is painted on (docs/materials.md): frames, trim and signs first, then what uses the same colours
# for something else.
const MADE_HOME := {OAK: "oak", WOOD: "oak", WALNUT: "mahogany", GILT: "brass", BRASS: "brass", INK: "painted_metal",
		CREAM: "painted_wood", IVORY: "painted_wood", JADE: "painted_wood", SAGE: "painted_wood", DENIM: "painted_wood",
		NAVY: "painted_wood", TEAL: "painted_wood", CORAL: "painted_wood", LEMON: "painted_wood",
		Color("66332d"): "oak", Color("d69b47"): "pine", Color("327e45"): "painted_wood", Color("873d39"): "painted_wood",
		Color("8966a0"): "carpet", Color("608dd7"): "linen", Color("bf213b"): "linen", Color("e23d53"): "linen",
		Color("c22b45"): "linen", Color("d22944"): "linen"}
const MADE_CLOTH := {LEMON: "linen", TEAL: "linen", MAUVE: "linen", DENIM: "linen", JADE: "linen", CREAM: "linen",
		IVORY: "linen", GILT: "brass", BRASS: "brass"}
const MADE_PRINT := {CREAM: "paper", SKY: "paper", LEMON: "paper", TEAL: "paper", CORAL: "paper", MAUVE: "paper",
		SAGE: "paper", OAK: "paper", DENIM: "paper", JADE: "paper", NAVY: "paper", SCARLET: "paper", INK: "paper",
		Color("ffc489"): "paper", Color("67869a"): "paper"}
const MADE_BOARDS := {Color("b77d49"): "cork", JADE: "slate", OAK: "oak", CREAM: "paper", LEMON: "paper", CORAL: "plastic"}
const MADE_CHINA := {TEAL: "china", SAGE: "china", CREAM: "china", DENIM: "china", JADE: "china", LEMON: "china", CORAL: "china"}
const MADE_PENNANT := {NAVY: "velvet", CORAL: "velvet", LEMON: "velvet"}    # felt
const TUBE := Color("587678")      # a picture tube that is switched off
# Its thin gold lines have no lacquer. From across the room they are three pixels wide, and lacquered brass glitters there.
const TRIM := Color("e6ab49")
const MADE_SET := {OAK: "oak", WALNUT: "mahogany", GILT: "brass", TRIM: "copper", INK: "dull_plastic", CREAM: "dull_plastic",
		SCARLET: "dull_plastic", TUBE: "glass"}
const MADE_BOOKS := {JADE: "leather", RUBY: "leather", DENIM: "leather", BRASS: "leather", WALNUT: "leather",
		TEAL: "leather", IVORY: "paper"}
const MADE_BOOKCASE := {OAK: "oak", BRASS: "oak", WALNUT: "mahogany", IVORY: "painted_wood"}    # the dentils are wood too


func setup(_app: Node, lots: Array) -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .94
	for lot: Dictionary in lots:
		if lot.id not in ["milhouse","flanders"]:
			continue
		var root := Node3D.new()
		var rect: Rect2 = lot.rect
		root.position = Vector3(rect.position.x,lot.floor,rect.end.y)
		root.name = str(lot.id) + " furnishings"
		add_child(root)
		_b.made = MADE_HOME
		if lot.id == "milhouse":
			_ranch()
		else:
			_cottage()
		_b.bake(root,"Family gallery",paint,34)
		_b = Batch.new()


func _wall(x: float, north: float, yaw := 0.0) -> void:
	_b.frame = Transform3D(Basis(Vector3.UP,yaw),Vector3(x,0,-north))


func _disc(x: float, y: float, z: float, w: float, h: float, color: Color, n := 18) -> void:
	var center := Vector3(x,y,z)
	var a := center+Vector3.RIGHT*w
	for i in range(1,n+1):
		var t := TAU*i/n
		var b := center + Vector3(w*cos(t),h*sin(t),0)
		_b.face(center,a,b,color)
		a = b


func _pennant(x: float, y: float, z: float, w: float, h: float, tint: Color) -> void:
	_b.face(Vector3(x-w/2,y,z),Vector3(x+w/2,y,z),Vector3(x,y+h,z),tint)


# Small framed prints. The window openings themselves look out onto the street.
func _landscape(w: float, h: float, style: int) -> void:
	var warm := style == 1
	var grove := style == 2
	var c := Color("ffc489") if warm else SKY
	# The strips of the sky are mixed colours. They join this copy of the table as they come.
	var sheet := MADE_PRINT.duplicate()
	_b.made = sheet
	_b.panel(0,0,.008,w,h,c)
	for j in 8:
		var strip := c.lerp(CREAM,.1*j)
		sheet[strip] = "paper"
		_b.panel(0,-h*(.03125+j*.0625),.010,w,h*.0627,strip)
	_disc(-.243*w,.192*h,.012,.105*h,.105*h,LEMON if not warm else CREAM,28)
	for x: float in [-.38,.187]:
		_disc(x*w,h*.305,.014,.103*w,.028*h,CREAM)
		_disc((x+.018)*w,h*.329,.014,.046*w,.051*h,CREAM)
	for i in 4:
		var x := (i*.25-.375)*w
		_pennant(x,-.24*h,.016,w*.25,h*(.315+.093*sin(i*2.1+style)),MAUVE if warm else Color("67869a"))
	_b.panel(0,-h*.326,.018,w,h*.348,SAGE if grove else TEAL)
	if grove:
		_b.panel(.14*w,-h*.18,.019,.245*w,.224*h,CREAM)
		_pennant(.14*w,-h*.069,.021,w*.289,h*.16,CORAL)
		_b.panel(.126*w,-h*.223,.022,.044*w,.137*h,OAK)
		_b.panel(.208*w,-h*.18,.023,.047*w,.062*h,DENIM)
		for x: float in [-.377,-.191,.362]:
			var crown := h*(.025+.089*sin(26*x))
			_b.panel(x*w,-h*.18,.024,.022*w,.329*h,OAK)
			_disc(x*w,crown,.026,.083*w,.157*h,JADE)
			for i in 5:
				_disc((x+.047*sin(5*i))*w,crown+.085*h*cos(5*i),.027,h*.014,h*.014,CORAL,8)
	else:
		var boat := -.136 if warm else .194
		_b.panel(boat*w,-.15*h,.02,.01*w,.302*h,NAVY)
		_b.panel(boat*w,-.303*h,.022,.214*w,.038*h,CORAL)
		_b.face(Vector3(boat*w,-.242*h,.024),Vector3((boat+.09)*w,-.242*h,.024),
				Vector3(boat*w,-.022*h,.024),CREAM)
		_b.face(Vector3((boat-.08)*w,-.242*h,.024),Vector3((boat-.01)*w,-.242*h,.024),
				Vector3((boat-.01)*w,-.05*h,.024),LEMON)
		for j in 7:
			_b.panel(w*.298*sin(j*2.02),h*(-.356-.018*j),.026,.113*w,h*.009,CREAM)
		for i in 3:
			var x := (.308+i*.059)*w
			var y := (.243+.051*sin(i*2.1))*h
			for s: int in [-1,1]:
				_line(Vector3(x,y,.021),Vector3(x+s*.022*w,y+.023*h,.021),.007,NAVY)


func _photo(x: float, y: float, w: float, h: float, style: int, wood := OAK) -> void:
	var prev := _b.frame
	_b.frame = prev.translated_local(Vector3(x,y,.006))
	# Rebate the backing inside the moulding so their edges never share a face.
	_box(0,0,.016,w-.012,h-.012,.026,wood)
	_frame(0,0,.041,w,h,.031,wood)
	_b.made = MADE_PRINT
	_b.panel(0,0,.031,w-.052,h-.052,CREAM)
	_b.frame = _b.frame.translated_local(Vector3(0,0,.027))
	_landscape(w-.119,h-.119,style)
	_b.frame = prev
	_b.made = MADE_HOME


func _window(x: float, y: float, w: float, h: float, fabric: Color, divided := true) -> void:
	var prev := _b.frame
	var base := prev.translated_local(Vector3(x,y,0))
	_b.frame = base
	_frame(0,0,.053,w+.126,h+.126,.067,OAK)
	_frame(0,0,.074,w+.039,h+.039,.036,CREAM)
	_box(0,-h*.5-.072,.096,w+.292,.066,.177,IVORY)
	if divided:
		_box(0,0,.079,.033,h,.046,CREAM)
		_box(0,h*.168,.069,w,.033,.042,CREAM)
	_b.made = MADE_CLOTH
	_box(0,h*.5+.093,.125,w+.409,.034,.032,BRASS)
	for s: int in [-1,1]:
		_oval(Vector3(s*(w*.5+.209),h*.5+.093,.125),Vector3(.047,.047,.047),GILT,8,4)
		for j in 5:
			var edge := s*(w*.5+.085-.046*j)
			var color := fabric.lightened(.075*j) if j%2 else fabric
			_box(edge,.023,.123+.015*(j%2),.05,h+.09,.042,color)
			_oval(Vector3(edge,h*.5+.077,.125),Vector3(.018,.032,.016),GILT,8,4)
			_box(edge,-h*.425,.163,.046,.024,.009,IVORY)
		_box(s*w*.5,-h*.175,.179,.249,.055,.032,LEMON)
		_oval(Vector3(s*w*.5,-h*.22,.189),Vector3(.029,.065,.022),BRASS,8,4)
	_b.frame = prev
	_b.made = MADE_HOME


func _sign(words: String, x: float, y: float, w: float, h: float, color: Color) -> void:
	_box(x,y,.026,w,h,.044,color)
	_frame(x,y,.052,w-.048,h-.048,.012,CREAM)
	_b.lettering(words,Vector3(x,y,.06),w-.126,h-.119,CREAM)
	for s: int in [-1,1]:
		_disc(x+s*(w/2-.043),y,.058,.011,.011,BRASS,8)


func _tiles(start: float, finish: float, tint: Color, z: float) -> void:
	_b.made = MADE_CHINA
	var n := ceili((finish-start)/.139)
	var pitch := (finish-start)/n
	for j in n:
		for row in 4:
			var color := tint.lightened(.15*((j+row)%3))
			var x := start+(j+.5)*pitch
			_b.panel(x,.981+.115*row,z,pitch-.006,.109,color)
			if (j+2*row)%5 == 0:
				_disc(x,.981+.115*row,z+.002,.021,.024,CREAM,4)
	_b.made = MADE_HOME


func _ranch() -> void:
	# South faces inward here, so local x runs east to west. Both planter
	# windows share one curtain rod. The exterior sashes carry the muntins.
	_wall(10,0,PI)
	_window(8.205,1.62,2.16,1.31,LEMON,false)
	_box(8.205,1.62,.041,.26,1.272,.065,OAK)
	for i in 5:
		_box(8.205,2.23-.041*i,.102,1.837,.034,.023,Color("d69b47"))
	# The landing pier ends between the two openings behind the bay.
	# Leave solid plaster below its west light for the working light switch.
	_frame(3.605,1.775,.018,.668,.828,.032,OAK)
	_frame(2.73,1.60,.018,.798,1.178,.032,OAK)
	_box(3.605,1.36,.052,.676,.048,.10,IVORY)
	_box(2.73,1.01,.052,.806,.048,.10,IVORY)
	for x: float in [6.27,6.38,6.49]:
		_box(x,.704,.139,.022,.502,.026,OAK)
	_photo(1.69,1.462,.819,.597,1,TEAL)
	_wall(10,10,-PI/2)
	_b.made = MADE_BOARDS
	_box(8.69,1.587,.023,1.008,.598,.034,Color("b77d49"))
	_frame(8.69,1.587,.054,1.039,.627,.038,OAK)
	for j in 3:
		var x := 8.395+j*.29
		var y := 1.543+.048*sin(2*j)
		_b.panel(x,y,.052,.228,.282,CREAM if j != 1 else LEMON)
		_disc(x,y+.122,.058,.017,.017,CORAL,10)
		for row in 4:
			_b.panel(x,y+.063-.046*row,.06,.144-.021*(row%2),.008,DENIM)
	_b.made = MADE_HOME
	# The wall beside the bedroom door is visible from the street entrance.
	_wall(5.4,10,-PI/2)
	_photo(6.912,1.715,.851,.646,1,NAVY)
	_photo(6.737,1.102,.502,.383,0,CORAL)
	_photo(7.214,1.106,.352,.384,2,TEAL)
	_sign("MILHOUSE",5.4,2.541,1.022,.26,DENIM)
	_photo(3.927,1.59,.858,1.054,2,TEAL)
	_photo(2.927,1.75,.835,.663,0,CORAL)
	_photo(2.94,1.068,.653,.515,1,NAVY)
	_b.made = MADE_BOARDS
	_box(1.378,1.433,.026,1.141,.751,.045,JADE)
	_frame(1.378,1.433,.061,1.16,.784,.049,OAK)
	_b.made = MADE_HOME
	_b.lettering("Shopping",Vector3(1.378,1.616,.063),.836,.12,IVORY)
	_b.lettering("Eggs and milk",Vector3(1.378,1.435,.063),.82,.114,LEMON)
	_b.lettering("Orange juice",Vector3(1.378,1.251,.063),.842,.105,CREAM)
	_wall(0,0,PI/2)
	_window(7.898,1.694,1.956,1.085,TEAL)
	_photo(1.432,1.706,.925,.726,0,NAVY)
	# The TV's original removable landscape sits between the two circular prints.
	_b.made = MADE_PRINT
	for x: float in [3.192,5.302]:
		_disc(x,1.797,.016,.242,.242,LEMON)
		_disc(x,1.797,.019,.206,.206,TEAL)
		_star(x,1.797,.022,.172,CREAM)
	_b.made = MADE_HOME
	_wall(0,10)
	_window(1.865,1.979,2.175,.832,LEMON)
	_tiles(.413,4.875,TEAL,.032)
	_wall(0,6.5)
	for i in 17:
		_box(.105+i*.196,.448,.007,.033,.806,.027,OAK)
	_box(1.68,.866,.02,3.345,.053,.041,DENIM)
	_bedroom()


func _star(x: float, y: float, z: float, radius: float, col: Color) -> void:
	var center := Vector3(x,y,z)
	var a := center+Vector3.UP*radius
	for i in range(1,11):
		var b := center+Vector3.UP.rotated(Vector3.BACK,i*TAU/10)*radius*(.43 if i%2 else 1.0)
		_b.face(center,a,b,col)
		a = b


func _bedroom() -> void:
	_wall(0,10)
	_window(8.497,1.734,1.402,1.05,DENIM)
	# Keep the constellation mural and working clock unobstructed.
	_frame(6.7,1.62,.026,1.435,.83,.045,LEMON)
	_box(6.7,1.115,.099,1.286,.043,.121,Color("327e45"))
	_wall(0,9.42)
	_sign("TOYS",8.603,.282,.532,.211,CORAL)
	# A pennant above the desk, just clear of the lamp and wall-mounted card board.
	_wall(10,10,-PI/2)
	_b.made = MADE_PENNANT
	_box(4.132,2.27,.021,1.305,.447,.029,NAVY)
	_frame(4.132,2.27,.044,1.341,.474,.022,CORAL)
	_b.lettering("SPACE CLUB",Vector3(4.249,2.269,.048),.834,.157,CREAM)
	_star(3.637,2.27,.047,.138,LEMON)
	_b.made = MADE_HOME
	_photo(1.75,1.798,.98,.687,0,TEAL)
	# Scoreboard sits above the bowling mat, away from the return ball and reflex post.
	_box(2.108,1.123,.024,1.351,.491,.035,DENIM)
	_frame(2.108,1.123,.052,1.375,.513,.032,CREAM)
	_b.lettering("PERSONAL BEST",Vector3(2.108,1.224,.058),.975,.082,LIGHT)
	_b.lettering("1 4 7",Vector3(2.108,1.037,.058),.681,.155,CREAM)
	_wall(10,2.48,PI)
	_photo(.552,1.549,.589,.877,1,NAVY)
	_racing_print()
	# Powder-blue room, violet carpet and a red comforter below the star mural.
	# Inset the colour faces so they cannot peek through the other side of a wall.
	_b.frame = Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(7.76,.0016,-6.24))
	_b.panel(0,0,0,4.47,7.51,Color("8966a0"))
	_wall(0,0)
	_b.pierced(7.76,1.53,-9.997,4.47,2.93,Color("a8c4e6"),[Rect2(7.796,1.209,1.402,1.05)])
	_oval(Vector3(6.7,.626,-9.617),Vector3(.473,.091,.219),Color("608dd7"),16,8)
	_box(6.7,.552,-8.957,1.162,.028,.809,Color("bf213b"))
	_box(6.7,.569,-9.264,1.168,.029,.19,Color("e23d53"))
	_box(6.7,.568,-8.244,1.165,.018,.591,Color("c22b45"))
	for j in 7:
		_oval(Vector3(6.21+j*.163,.558,-8.571),Vector3(.088,.048,.625),Color("d22944"),12,6)
	# Clip-on reading light is mounted at the far end from the clock and glass.
	_box(6.143,1.083,-9.889,.107,.102,.143,INK)
	var last := Vector3(6.143,1.128,-9.861)
	for i in range(1,13):
		var t := float(i)/12
		var next := Vector3(6.143+.271*t,1.128+.18*t+.121*sin(PI*t),-9.861+.33*t)
		_line(last,next,.022,INK)
		last = next
	_oval(last,Vector3(.096,.085,.094),INK)
	_oval(last-Vector3.UP*.063,Vector3(.083,.032,.081),LIGHT)
	_b.made = {}    # stars painted on the ceiling
	for j in 21:
		_b.frame = Transform3D(Basis(Vector3.RIGHT,PI/2),
				Vector3(5.83+fmod(j*1.697,3.86),2.987,-3.03-fmod(j*2.73,6.57)))
		_star(0,0,0,.051+.027*(j%3),CREAM if j%2 else LEMON)
	_b.made = MADE_HOME
	_wall(0,0)


func _racing_print() -> void:
	# Over the wardrobe, above the sweep of both doors.
	_box(1.915,2.457,.029,1.473,.574,.044,NAVY)
	_frame(1.915,2.457,.055,1.474,.577,.023,OAK)
	_b.made = MADE_PRINT
	_b.panel(1.915,2.442,.054,1.405,.481,LEMON)
	_b.panel(1.915,2.313,.058,1.401,.176,DENIM)
	_b.panel(1.896,2.399,.061,.962,.134,SCARLET)
	_disc(1.927,2.456,.064,.291,.132,SCARLET)
	_disc(1.918,2.473,.067,.237,.093,NAVY)
	_b.panel(1.924,2.406,.070,.876,.084,SCARLET)
	_b.panel(1.925,2.436,.073,.019,.282,CORAL)
	for x: float in [1.596,2.221]:
		_disc(x,2.345,.074,.103,.103,INK)
		_disc(x,2.345,.076,.062,.062,CREAM)
		_disc(x,2.345,.078,.038,.038,NAVY)
	_b.lettering("27",Vector3(1.922,2.387,.081),.139,.088,CREAM)
	for j in 5:
		_b.panel(2.486,2.384+.041*j,.063,.196-.026*(j%3),.014,CREAM)
	_b.made = MADE_HOME


# The set under the window and the chest below it. The room owns both wooden cases. On the PC these are drawn in
# tools/blender/pc_props/neighbour_tv.py. Here x runs to the right of who looks at the screen, and z towards him, from
# the face of the case.
func _television() -> void:
	var s := OfficeSolids.new()
	s.made = MADE_SET
	_picture_tube(s,Vector3(.076,.7275,0))
	# The controls: a cream plate in a gold rim, two dials, the power button and the loudspeaker.
	PlantWorks.mould(s,Vector3(-.218,.7275,0),Vector2(.14,.365),.014,[TRIM,Vector2(0,0),Vector2(0,.0065),Vector2(-.001,.008),
			Vector2(-.003,.0086),Vector2(-.005,.008),Vector2(-.006,.0055),CREAM,Vector2(-.0065,.005),Vector2(-9,.005)],5)
	_dial(s,Vector3(-.218,.846,.005),.62)
	_dial(s,Vector3(-.218,.738,.005),-.35)
	s.turn(Vector3(-.218,.667,.005),Vector3.BACK,[GILT,Vector2(.0135,0),Vector2(.0135,.003),Vector2(.0125,.0043),
			Vector2(.0108,.0043),Vector2(.0098,.003),SCARLET,Vector2(.0094,.002),Vector2(.0094,.0065),Vector2(.0083,.0085),
			Vector2(.0055,.0096),Vector2(0,.01)],20)
	PlantWorks.mould(s,Vector3(-.218,.596,.005),Vector2(.104,.078),.008,[TRIM,Vector2(.0028,0),Vector2(.0028,.0022),
			Vector2(.0014,.0038),Vector2(-.0008,.0038),Vector2(-.0022,.0022),INK,Vector2(-.0024,.0005),Vector2(-9,.0005)],4)
	# Four broad slats, flat domes from edge to edge: a small round edge would glitter from across the room.
	for i in 4:
		PlantWorks.mould(s,Vector3(-.218,.596+(i-1.5)*.018,.0055),Vector2(.0985,.0125),0,[CREAM,Vector2(0,0),Vector2(-.0016,.0011),
				Vector2(-.0036,.0019),Vector2(-.00625,.0022)])
	# Its cable leaves the back cover and goes down between the chest and the panelling.
	s.turn(Vector3(.17,.63,-.36),Vector3.FORWARD,[INK,Vector2(.009,-.004),Vector2(.009,.004),Vector2(.0065,.016),Vector2(.004,.018)],10)
	s.pipe(OfficeSolids.bend([Vector3(.17,.63,-.36),Vector3(.17,.63,-.411),Vector3(.18,.52,-.4455),Vector3(.18,.36,-.4455)],[.03,.05]),
			.0036,.0036,INK,8)
	# The board on the chest, and two doors with a raised field in a gold bead.
	PlantWorks.lay(s,Vector3(0,.456,-.183),Vector2(.906,.501),.014,[WALNUT,Vector2(-.03,0),Vector2(-.0085,0),Vector2(-.0085,.0135),
			Vector2(0,.0135),Vector2(0,.028),Vector2(-.0011,.0334),Vector2(-.0041,.0379),Vector2(-.0086,.0409),Vector2(-.014,.042),
			Vector2(-9,.042)],4)
	for side: int in [-1,1]:
		PlantWorks.mould(s,Vector3(side*.2045,.2515,.048),Vector2(.399,.37),0,[OAK,Vector2(0,0),Vector2(0,.013),Vector2(-.0025,.0168),
				Vector2(-.0075,.0185),Vector2(-.045,.0185),TRIM,Vector2(-.0455,.0185),Vector2(-.047,.0208),Vector2(-.0495,.0217),
				Vector2(-.052,.0208),Vector2(-.0535,.012),OAK,Vector2(-.0545,.0105),Vector2(-.063,.0105),Vector2(-.083,.0165),
				Vector2(-9,.0165)])
		s.turn(Vector3(side*.029,.29,.0665),Vector3.BACK,[GILT,Vector2(.0135,0),Vector2(.013,.0022),Vector2(.0062,.004),
				Vector2(.0056,.0095),Vector2(.011,.0135),Vector2(.0162,.0175),Vector2(.0176,.022),Vector2(.0152,.027),Vector2(.0088,.03),
				Vector2(0,.031)],18)
		for y: float in [.128,.375]:
			s.rod(Vector3(side*.4075,y-.021,.063),Vector3(side*.4075,y+.021,.063),.0046,GILT,8)
	s.stamp(_b,Transform3D(Basis(Vector3.UP,PI),Vector3(1.458,0,-.47)))


# The glass with its dark mask and a gold line. The outline is that of a real tube: round corners and sides that bow a
# little. Each stop is half its width, half its height, and how far it stands out.
func _picture_tube(s: OfficeSolids, at: Vector3) -> void:
	var stops := [INK,Vector3(.212,.1825,0),Vector3(.212,.1825,.01),Vector3(.2105,.181,.0145),Vector3(.206,.1765,.0168),
			Vector3(.2,.1705,.0168),Vector3(.1962,.1667,.0148),TRIM,Vector3(.1955,.166,.0148),Vector3(.1945,.165,.0163),
			Vector3(.1925,.163,.0169),Vector3(.1905,.161,.016),Vector3(.1896,.1601,.0135),INK,Vector3(.1885,.159,.0122),
			Vector3(.182,.1525,.0085),Vector3(.1765,.147,.0055),Vector3(.1735,.144,.0025),TUBE]
	for t: float in [1.0,.97,.92,.85,.74,.6,.42,.22,0.0]:
		stops.append(Vector3(.1765*t,.147*t,-1))
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := INK
	for stop: Variant in stops:
		if stop is Color:
			tint = stop
			continue
		var ring := PackedVector3Array()
		for i in 56:
			var d := Vector2.from_angle(TAU*i/56)
			var p := Vector2(stop.x*signf(d.x)*pow(absf(d.x),.3),stop.y*signf(d.y)*pow(absf(d.y),.3))
			ring.append(at+Vector3(p.x,p.y,stop.z if stop.z >= 0 else _bulge(p)))
		rings.append(ring)
		tints.append(tint)
	var first := s._points.size()
	s.skin(rings,tints)
	# It mirrors the pale ceiling above and the dark floor below, and the mask throws a soft shadow on its rim.
	for i in range(first,s._points.size()):
		if s._colors[i] == TUBE:
			var u := (s._points[i].x-at.x)/.1765
			var v := (s._points[i].y-at.y)/.147
			var rim := pow(pow(absf(u),6.0)+pow(absf(v),6.0),1.0/6.0)
			s._colors[i] = _tube_light(v).darkened(.4*smoothstep(.8,1.0,rim))
	# The window of the kitchen shows in it, small and bent by the glass, as in the other sets.
	for pane in 4:
		var corner := Vector2(.066+.026*(pane%2),.046+.031*(pane/2))
		var from := s._points.size()
		PlantWorks.cloth(s,3,3,func(u: float, v: float) -> Vector3:
			var p := corner+Vector2(u*.0235,v*.0285)
			p.x -= .9*p.y*p.y
			return at+Vector3(p.x,p.y,_bulge(p)+.0006),TUBE)
		for i in range(from,s._points.size()):
			var v := (s._points[i].y-at.y)/.147
			s._colors[i] = _tube_light(v).lightened(lerpf(.05,.3,smoothstep(.28,.72,v)))


# How far the glass stands out at this place, seen from its middle.
func _bulge(p: Vector2) -> float:
	return .0042+.0195*(1-pow(p.x/.1765,2))*(1-pow(p.y/.147,2))


func _tube_light(v: float) -> Color:
	return TUBE.darkened(.2-.24*v)


# A gold ring, a ribbed knob for three fingers with a gold cap and a cream pointer, and marks around it.
func _dial(s: OfficeSolids, hub: Vector3, turned: float) -> void:
	s.turn(hub,Vector3.BACK,[GILT,Vector2(.037,0),Vector2(.037,.0028),Vector2(.0357,.0042),Vector2(.0335,.0042),Vector2(.0315,.003),Vector2(.026,.003)],30)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector2 in [Vector2(.0312,.002),Vector2(.0304,.0185),Vector2(.0294,.0215),Vector2(.0272,.0234),Vector2(.024,.024),
			Vector2(0,.024)]:
		var ring := PackedVector3Array()
		for i in 84:
			var a := TAU*i/84
			var r := stop.x*(1-.036*(1+cos(14*a)))
			ring.append(hub+Vector3(r*cos(a),r*sin(a),stop.y))
		rings.append(ring)
		tints.append(INK)
	s.skin(rings,tints)
	s.turn(hub+Vector3.BACK*.024,Vector3.BACK,[GILT,Vector2(.0155,-.001),Vector2(.0155,.0008),Vector2(.0145,.0018),Vector2(.012,.0018),
			Vector2(.0112,.0012),Vector2(0,.0012)],24)
	PlantWorks.stroke(s,hub+Vector3.BACK*.0245,turned,.0168,.0268,.0042,.0034,CREAM)
	for i in 11:
		PlantWorks.stroke(s,hub+Vector3.BACK*.0005,(i-5)*.488,.0405,.0505 if i%5 == 0 else .0465,.0024,.0024,INK)


func _shelves() -> void:
	# Finish the static encyclopedia rows and leave the separate books exposed.
	_b.made = MADE_BOOKS
	var covers := [JADE,RUBY,DENIM,BRASS,WALNUT,TEAL]
	for row: Array in [[.92,1.52,.79],[.50,.84,1.64],[4.18,4.54,.79],[3.76,4.66,1.64]]:
		var span: float = row[1]-row[0]
		var count := floori(span/.056)
		for i in count:
			var x: float = row[0] + span*(i+.5)/count
			var height := .281+.024*sin(i*4.17)
			var tint: Color = covers[(i*5+count)%covers.size()]
			_box(x,row[2]+height*.5,.247,span/count-.004,height,.105,tint)
			_b.panel(x,row[2]+height-.048,.302,.037,.009,LIGHT)
			_b.panel(x,row[2]+.028,.302,.037,.009,BRASS)
			_b.panel(x,row[2]+.15,.302,.026,.039,IVORY)


func _cottage() -> void:
	_wall(.2,0)
	_television()
	_wall(7,0,PI)
	_sign("BLESS THIS HOME",3.5,2.558,1.808,.317,JADE)
	_window(5.61,1.69,1.08,1.20,MAUVE,false)
	# Wainscot on the entry wall, offset from the existing rail.
	for j in 3:
		_frame(4.974+j*.721,.517,.028,.615,.621,.024,OAK)
	_wall(7,9,-PI/2)
	_photo(7.405,1.61,.573,.464,0,OAK)
	_photo(8.085,1.558,.583,.59,2,OAK)
	# Inset details leave the clock and the teacups on the china rack untouched.
	_box(5.592,2.517,.043,1.334,.055,.081,OAK)
	_b.made = MADE_CHINA
	for j in 4:
		var x := 5.102+j*.331
		_disc(x,2.357,.029,.139,.139,CREAM)
		_disc(x,2.357,.033,.116,.116,DENIM)
		_disc(x,2.357,.036,.103,.103,CREAM)
		_flower(x,2.357,.04,.065,JADE)
	_b.made = MADE_HOME
	_wall(0,5.2)
	_box(1.438,.497,.014,2.067,.788,.027,Color("66332d"))
	_box(1.438,.891,.023,2.078,.069,.045,OAK)
	for j in 11:
		_box(.484+.19*j,.487,.03,.019,.732,.019,WOOD)
	_photo(.654,1.712,.575,.726,2,JADE)
	_photo(1.312,1.712,.609,.486,1,OAK)
	_photo(1.279,1.204,.499,.39,0,OAK)
	_photo(1.949,1.676,.536,.697,0,JADE)
	# Oak dentils accent the hearth and the two banks of bookcases.
	_wall(0,0,PI/2)
	_shelves()
	_b.made = MADE_BOOKCASE
	for x: float in [1.03,4.261]:
		_box(x,2.196,.189,1.449,.058,.407,OAK)
		_box(x,2.228,.202,1.463,.021,.419,BRASS)
		for j in 10:
			_box(x+(j-4.5)*.127,2.089,.373,.052,.075,.061,BRASS)
	for x: float in [2.086,3.217]:
		_frame(x,.561,.448,.244,.831,.029,WALNUT)
		_box(x,.119,.455,.365,.12,.052,OAK)
	_box(2.65,1.185,.561,1.741,.042,.033,OAK)
	_box(2.65,1.126,.455,1.466,.05,.045,BRASS)
	for j in 11:
		_box(2.65+(j-5)*.126,1.061,.455,.072,.089,.048,IVORY)
	_box(2.65,2.36,.296,1.036,.06,.081,OAK)
	_b.made = MADE_HOME
	# Tea nook and kitchen, seen through the arch from the street.
	_wall(0,9)
	_window(1.266,1.769,1.778,1.195,MAUVE,false)
	for j in 3:
		_box(.835+j*.431,1.769,.118,.036,1.191,.023,Color("873d39"))
	_box(1.266,1.969,.119,1.547,.036,.024,Color("873d39"))
	_window(4.063,1.976,1.261,.835,JADE)
	_tiles(3.122,6.962,SAGE,.032)
	_wall(7,9,-PI/2)
	_tiles(.064,3.125,SAGE,.032)
	_wall(7,5.32,PI)
	_photo(5.327,1.532,.806,.67,2,OAK)
	_photo(6.234,1.53,.807,.664,1,OAK)
	# Chair rail under the hatch and four ceramic accents above it.
	_frame(1.32,.52,.019,.984,.586,.035,SAGE)
	_b.made = MADE_CHINA
	for i in 4:
		_flower(.861+i*.304,2.207,.046,.079,CORAL)
	_b.made = MADE_HOME
	_wall(0,0)
	for j in 7:
		_box(.129,.686,-6.53-j*.267,.019,.348,.012,CREAM)
	for j in 6:
		_box(.682+j*.269,.686,-8.841,.014,.348,.022,CREAM)
	# Linen fits in the millimetre of clearance below the breakfast setting.
	_b.made = MADE_CLOTH
	_box(1.44,.76024,-7.35,1.357,.00046,1.593,CREAM)
	for side: int in [-1,1]:
		_box(1.44+side*.675,.715,-7.35,.034,.092,1.611,CREAM)
		_box(1.44,.715,-7.35+side*.793,1.39,.092,.032,CREAM)


func _flower(x: float, y: float, z: float, r: float, tint: Color) -> void:
	for i in 6:
		var a := TAU*i/6
		_disc(x+cos(a)*r*.615,y+sin(a)*r*.615,z,r*.346,r*.346,tint,10)
	_disc(x,y,z+.002,r*.342,r*.342,LEMON,12)
