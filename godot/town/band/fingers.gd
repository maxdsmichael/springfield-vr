# All input is sounding MIDI. Bits 0..5 follow the fingers from left
# index to right ring. The remaining bits match the fittings in Keywork.
# Standard choices from Yamaha's fingering charts and the Woodwind
# Fingering Guide. Alternate and half-hole fingerings vary by player.
extends RefCounted

const T := 64
const EB := 128
const GS := 256
const CS := 512
const C := 1024
const TRILL := 2048
const HALF := 1 << 24
const FLUTE_LOW := [63 | CS | C, 63 | CS, 63, 63 | EB, 31 | EB, 15 | EB,
		39 | EB, 7 | EB, 7 | GS | EB, 3 | EB, 9 | EB, 1 | EB]
const FLUTE_TOP := [6 | T | EB, 63 | GS | T | EB, 27 | T | EB, 13 | T | EB,
		37 | T | EB, 7 | EB, 6 | GS | EB, 10 | T | EB, 8 | T | TRILL, 5 | T, 15 | GS]
const BOEHM_BB := 1 << 12
const BOEHM_FS := 1 << 13


static func flute(written: int) -> int:
	var touch: int
	match written:
		72, 84: touch = 1 | EB
		73, 85: touch = EB
		74: touch = 62 | T
		75: touch = 62 | T | EB
		_:
			if written >= 86:
				touch = FLUTE_TOP[mini(written - 86, FLUTE_TOP.size() - 1)]
			else:
				touch = T | FLUTE_LOW[written % 12]
	# Either hand can close the B-flat cup. F, E and D all work
	# the common F-sharp pad through a bridge over the lower stack.
	if touch & (2 | 8):
		touch |= BOEHM_BB
	if touch & (8 | 16 | 32):
		touch |= BOEHM_FS
	return touch


# Conservatoire oboe. Roll off the index vent for C#, D and Eb,
# then use the back octave key and finally the side octave key.
const OBOE_F := 1 << 11
const OCTAVE_II := 1 << 12
const OBOE := [63 | C, 63 | CS, 63, 63 | EB, 31, 31 | OBOE_F, 15, 7, 7 | GS, 3, 11, 1]


static func oboe(written: int) -> int:
	if written == 72 or written == 84:
		return 9 | (OCTAVE_II if written == 84 else 0)
	var mask: int = OBOE[written % 12]
	if written >= 81:
		return mask | OCTAVE_II
	if written >= 76:
		return mask | T
	return mask | HALF if written >= 73 else mask


# Boehm B-flat clarinet. The register lever is independent of the
# thumb hole. The throat notes lead back to the long B fingering.
const REG := 1 << 7
const AB := 1 << 8
const A := 1 << 9
const LOW_E := 1 << 10
const LOW_F := 1 << 11
const LOW_FS := 1 << 12
const LOW_AB := 1 << 13
const LEFT_CS := 1 << 14
const SIDE := 1 << 15
const CHALUMEAU := [63 | LOW_E, 63 | LOW_F, 63 | LOW_FS, 63, 63 | LOW_AB,
		31, 15, 23, 7, 7 | LEFT_CS, 3, 3 | SIDE, 1, 0]
const THROAT := [1, 0, AB, A, A | REG]
# Altissimo C sharp uses left 2-3 and right 1-2. D and E
# flat vent at the right little finger. E flat adds the fork key.
const FORK := 1 << 16
const ALTISSIMO := [30, 14 | LOW_AB, 14 | FORK | LOW_AB, 6 | LOW_AB]


static func clarinet(written: int) -> int:
	if written >= 85:
		return T | REG | ALTISSIMO[mini(written - 85, ALTISSIMO.size() - 1)]
	if written >= 71:
		return T | REG | CHALUMEAU[written - 71]
	if written >= 66:
		return THROAT[written - 66]
	return T | CHALUMEAU[maxi(0, written - 52)]


# German-system bassoon, C2 through Ab4. The whisper key and
# the brief left-thumb speaker flick have different jobs.
const WHISPER := 1 << 6
const B_D := 1 << 7
const B_C := 1 << 8
const B_CS := 1 << 9
const B_EB := 1 << 10
const B_E := 1 << 11
const B_F := 1 << 12
const B_FS := 1 << 13
const B_GS := 1 << 14
const B_BB := 1 << 15
const B_VENT := 1 << 16
const B_FLICK := 1 << 17
const LONG := 63 | B_F | B_E | B_D
const BASSOON := [
		LONG | B_C, LONG | B_C | B_CS, LONG, LONG | B_EB,
		63 | B_E | B_F | WHISPER, 63 | B_F | WHISPER, 63 | B_F | B_FS | WHISPER,
		63 | WHISPER, 63 | B_GS | WHISPER, 31 | WHISPER, 31 | B_BB | WHISPER, 15 | WHISPER,
		7 | WHISPER, 7 | B_D | B_VENT | WHISPER, 3 | WHISPER, 5 | WHISPER,
		1 | WHISPER, WHISPER, 63 | HALF | B_FS | B_F | WHISPER, 63 | HALF | B_EB | WHISPER,
		63 | HALF | B_GS | WHISPER, 31, 31 | B_BB, 15,
		7, 7 | B_D | B_VENT, 3, 59, 61 | B_EB, 29 | B_EB,
		30 | B_EB | B_BB, 15 | HALF | WHISPER | B_EB | B_F, 39 | HALF | WHISPER | B_EB]


static func bassoon(key: int) -> int:
	return BASSOON[clampi(key - 36, 0, BASSOON.size() - 1)]


# Index, middle and ring valves respectively. The open fifth
# harmonic changes the combinations above the middle C partial.
const BRASS_LOW := [0, 7, 5, 6, 3, 1, 2, 0, 6, 3, 1, 2]
const BRASS_HIGH := [0, 3, 1, 2, 0, 1, 2, 0, 6, 3, 1, 2]
const BELOW_C := [7, 5, 6, 3, 1, 2]


static func piston(written: int) -> int:
	if written < 60:
		return BELOW_C[clampi(written - 54, 0, 5)]
	return BRASS_HIGH[written % 12] if written >= 72 else BRASS_LOW[written % 12]
