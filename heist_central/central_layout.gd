extends RefCounted

const SITE := Rect2(-640,-665,250,140)
const FLOOR := 4.5
const BUILDING := Rect2(-533,-618,36,28)
const TOWER := Rect2(-506,-618,9,9)
const PIT := Rect2(7,7,19,14)
const GALLERY := 3.6
const DIRECTOR := 7.2
const ROOF := 11.2
const CELLAR := -4.6
const CHAMBER := 22.0
## Bühne der Boss-Vorstellung: Ostende des Bodenstreifens zwischen Räderwerk (Zahnräder bei z 3.4/5.6)
## und Treppenauge (Boden fehlt bei x 28.3–34.8, z 6.98–8.47). Die Kameras stehen über dem Treppenauge,
## also nie im Uhrwerk, und Kranich steht auf festem Boden.
const TOWER_DUEL := Vector3(34.3,CHAMBER,6.35)
const ROOF_ARENA := Rect2(1.0,16.0,34.0,11.0)
const ROOF_BOSS := Vector3(30.0,ROOF,17.4)
const ROOF_EXIT := Vector3(3.2,ROOF,25.4)
const ROOF_COVER := [Vector2(7.5,20.0),Vector2(16.0,24.5),Vector2(21.0,18.3),Vector2(27.5,23.2)]
const ROOF_DODGE_POINTS := [Vector2(4,17.8),Vector2(11.5,25),Vector2(15,18),Vector2(22,25),Vector2(26,17.6),Vector2(33,24.3)]


static func roof_landing(index: int) -> Vector3:
	return Vector3(31.3-float(index)*2.1,ROOF,25.2)
const DESKS := [Vector2(10,10),Vector2(13.5,10.5),Vector2(19.5,10),Vector2(23,10.5),
	Vector2(9.5,14),Vector2(13,14.5),Vector2(20,14),Vector2(23.5,14.5),
	Vector2(10,18),Vector2(13.5,18.5),Vector2(19.5,18),Vector2(23,18.5)]
const MAIN_GATE := Vector2(-628,-525)
const SERVICE_GATE := Vector2(-470,-525)
const HILL := Vector2(-360,-700)
const ACCESS := [Vector2(-760,-350), Vector2(-715,-420), Vector2(-668,-482), Vector2(-636,-515), MAIN_GATE]
const SERVICE := [Vector2(-636,-515), Vector2(-560,-512), Vector2(-470,-512), SERVICE_GATE]

static func point(at: Vector2, height := 0.0) -> Vector3:
	return Vector3(at.x,FLOOR+height,at.y)

# Hand-authored fittings. Only the occupation of these anchors changes between runs.
const CAMERA_ANCHORS := {
	"saal":[[7.25,3.15,7.20,19,15],[25.75,3.22,7.26,14,19],[7.24,3.18,20.78,22,10],
		[25.78,3.12,20.72,12,10],[0.31,3.20,16.0,12,16],[35.69,3.20,16.75,21,15]],
	"empfang":[[0.29,3.27,26.8,11,21],[14.60,3.12,27.75,5,23],[21.5,3.15,27.75,26,22],
		[35.71,3.12,26.74,16,24],[0.30,3.14,18.3,14,25]],
	"galerie":[[0.30,6.70,18.05,12,13],[15.20,6.72,0.30,18,6],[24.8,6.76,0.30,11,6],
		[27.24,6.82,8.35,31,16],[35.71,6.77,14.04,28,21],[35.71,6.79,24.3,28,11]],
	"direktion":[[0.30,10.43,7.6,14,2],[9.9,10.37,0.30,4,8],[26.78,10.36,0.30,18,3]],
	"gewölbe":[[0.87,-1.47,6.5,6.7,3.6],[12,-1.68,2.22,17,3.5],[21.55,-1.65,2.24,11,3.5],
		[18.23,-1.40,11.8,27,9],[29.75,-1.38,6.1,22,12],[23.25,-1.42,14.74,29,8]]
}
const LASER_ANCHORS := [
	[Vector3(10.3,CELLAR,2.20),Vector3(10.3,CELLAR,4.78)],
	[Vector3(14.8,CELLAR,2.20),Vector3(14.8,CELLAR,4.79)],
	[Vector3(19.15,CELLAR,2.19),Vector3(19.15,CELLAR,4.82)],
	[Vector3(24.2,CELLAR,5.25),Vector3(24.2,CELLAR,14.78)],
	[Vector3(26.55,CELLAR,5.25),Vector3(26.55,CELLAR,14.77)],
	[Vector3(28.67,CELLAR,5.25),Vector3(28.67,CELLAR,14.77)],
	[Vector3(23.05,DIRECTOR,0.27),Vector3(23.05,DIRECTOR,3.32)]
]
const PLATE_ANCHORS := [Vector3(9.4,CELLAR,3.35),Vector3(11.9,CELLAR,3.94),Vector3(13.5,CELLAR,3.12),
	Vector3(15.6,CELLAR,4.03),Vector3(17.1,CELLAR,2.92),Vector3(19.8,CELLAR,4.18),
	Vector3(25.2,CELLAR,9.3),Vector3(27.5,CELLAR,10.5),Vector3(28.8,CELLAR,8.8)]
const LOCKS := {"cellar":["card_blue","keypad","lockpick"],"tower":["keypad"],"service":["card_blue","keypad"],"archive":["lockpick","card_blue"]}
const POST_ANCHORS := [
	Vector3(12.4,0,24),Vector3(4.95,0,7.1),Vector3(29.1,GALLERY,10.19),
	Vector3(24.93,GALLERY,2.05),Vector3(7.5,CELLAR,5.33),Vector3(22.8,CELLAR,8.10),
	Vector3(25.75,DIRECTOR,2.1),Vector3(13.8,0,6.18),Vector3(34.15,0,23.05)]
const WORK_ANCHORS := [Vector3(1.47,0,19.7),Vector3(6.6,0,1.64),Vector3(18.9,0,1.53),
	Vector3(32.0,GALLERY,15.2),Vector3(15.7,DIRECTOR,3.9)]
const PATROL_NODES := {
	"yard_door":Vector3(18,0,31.0),"yard_south":Vector3(18,-0.65,46),
	"yard_gate":Vector3(-94,-0.65,79.5),"yard_lane":Vector3(18,-0.65,84),
	# Um den Brunnen im Hof herum (der gerade Weg Hof-Süd → Hofgasse lief mitten hindurch).
	"yard_fountain_s":Vector3(12.5,-0.65,45.5),"yard_fountain_n":Vector3(12.5,-0.65,53.5),
	"yard_service":Vector3(63,-0.65,84),"yard_east":Vector3(133,-0.65,84),
	"yard_ne":Vector3(133,-0.65,-39),"yard_nw":Vector3(-99,-0.65,-39),"yard_sw":Vector3(-99,-0.65,84),
	"south":Vector3(18,0,27.0),"west_south":Vector3(12.2,0,22.0),"west":Vector3(5.83,0,19.6),
	"west_mid":Vector3(5.83,0,13.4),"west_north":Vector3(5.83,0,6.75),
	"cellar_up":Vector3(2.5,0,6.95),"cellar_down":Vector3(2.5,CELLAR,0.91),
	"foyer":Vector3(4.58,CELLAR,3.55),"hallway":Vector3(20.3,CELLAR,3.55),"vault":Vector3(21.3,CELLAR,9.65),
	"drill":Vector3(26.9,CELLAR,10.0),"escape_hall":Vector3(27.0,CELLAR,13.8),"escape_low":Vector3(27.0,CELLAR,21.0),
	"escape_foot":Vector3(28.4,CELLAR,24.0),"escape_top":Vector3(35.2,0,24.0),"service_out":Vector3(38.6,-0.65,24.0),
	"east":Vector3(28.75,0,23.0),"east_mid":Vector3(28.35,0,15.7),"east_north":Vector3(26.0,0,7.0),
	"north":Vector3(16,0,5.42),"north_west":Vector3(6.25,0,5.45),
	"hall_south":Vector3(16.5,-0.6,19.3),"hall_stairs":Vector3(16.5,-0.6,13.72),
	"gallery":Vector3(16.5,GALLERY,6.65),"gallery_west":Vector3(5.65,GALLERY,5.8),
	"gallery_east":Vector3(26.6,GALLERY,6.4),"office":Vector3(27.90,DIRECTOR,2.05),
	"office_west":Vector3(5.12,DIRECTOR,14.4),"west_stair":Vector3(1.28,GALLERY,19.56),
	"roof":Vector3(28.15,CHAMBER,8.09),"garden":Vector3(13.2,0,1.76),
	"director_turn":Vector3(5.3,DIRECTOR,3.6),"office_turn":Vector3(18.5,DIRECTOR,2.3),
	"west_a":Vector3(1.28,4.8,14.4),"west_b":Vector3(3.2,4.8,14.4),
	"west_c":Vector3(3.2,6.0,19.51),"west_d":Vector3(5.12,6.0,19.51),
	"t0":Vector3(28.28,DIRECTOR,1.95),"t1":Vector3(35.08,9.6667,1.95),"t2":Vector3(35.08,9.6667,3.14),
	"t3":Vector3(27.90,12.1333,3.14),"t4":Vector3(27.90,12.1333,4.33),
	"t5":Vector3(35.08,14.6,4.33),"t6":Vector3(35.08,14.6,5.52),
	"t7":Vector3(27.90,17.0667,5.52),"t8":Vector3(27.90,17.0667,6.71),
	"t9":Vector3(35.08,19.5333,6.71),"t10":Vector3(35.08,19.5333,7.90)
}
const PATROL_EDGES := [
	["south","yard_door"],["yard_door","yard_south"],["yard_south","yard_fountain_s"],["yard_fountain_s","yard_fountain_n"],["yard_fountain_n","yard_lane"],
	["yard_lane","yard_gate"],["yard_gate","yard_sw"],["yard_sw","yard_nw"],["yard_nw","yard_ne"],
	["yard_ne","yard_east"],["yard_east","yard_service"],["yard_service","yard_lane"],
	["south","west_south"],["west_south","west"],["west","west_mid"],["west_mid","west_north"],
	["west_north","cellar_up"],["cellar_up","cellar_down"],["cellar_down","foyer"],["foyer","hallway"],["hallway","vault"],
	["vault","drill"],["drill","escape_hall"],["escape_hall","escape_low"],["escape_low","escape_foot"],
	["escape_foot","escape_top"],["escape_top","service_out"],["service_out","yard_service"],
	["south","east"],["east","east_mid"],["east_mid","east_north"],["east_north","north"],
	["north","north_west"],["north_west","west_north"],["garden","north"],
	["south","hall_south"],["hall_south","hall_stairs"],["hall_stairs","gallery"],
	["gallery","gallery_west"],["gallery","gallery_east"],["gallery_west","west_stair"],
	["west_stair","west_a"],["west_a","west_b"],["west_b","west_c"],["west_c","west_d"],["west_d","office_west"],
	["office_west","director_turn"],["director_turn","office_turn"],["office_turn","office"],
	["office","t0"],["t0","t1"],["t1","t2"],["t2","t3"],["t3","t4"],["t4","t5"],["t5","t6"],
	["t6","t7"],["t7","t8"],["t8","t9"],["t9","t10"],["t10","roof"]
]
const ENTRY_NODES := {"a":"east","b":"garden","c":"gallery_west","d":"roof","e":"south"}

const DRAIN_ENTRANCE := Rect2(-670.6,-611.03,7.23,2.06)
const DRAIN_EXIT := Rect2(-608.10,-611.03,6.85,2.06)
const WEAK_Z := -644.0
const OUTER_FENCE := Vector3(-640,FLOOR,WEAK_Z)
const INNER_FENCE := Vector3(-637,FLOOR,WEAK_Z)
## Seilrutsche: Das Seil endet hinter dem nördlichen Zifferblatt (das in der Szene aufklappt),
## gelandet wird auf dem Umgang der Uhrenkammer.
const SLIDE_CABLE := Vector3(30.4,27.3,1.4)
const SLIDE_LAND := Vector3(31.5,25.5,1.0)
