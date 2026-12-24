"""Edit already-downloaded Freesound high-quality previews. A file name starts with the sound's ID.

    python tools/sounds/recordings/house_foley.py <source folder>

The game ships the edits. Players and builders need no source downloads.
See godot/sounds/CREDITS.md for each recording and license.
"""
import argparse
import array
import math
import random
from pathlib import Path

if __package__:
    from .prepare import RATE, SOUNDS, decoded, save
else:
    from prepare import RATE, SOUNDS, decoded, save


# Output, Freesound ID, first and last seconds, peak dBFS, overlap at the loop seam.
CUTS = [
    # Interior doors. Keep the bolt and wood together on closure, with no loop during travel.
    ('door_unlatch.wav', 265006, 3.671, 3.96, -8, 0, .07),
    ('door_unlatch_take2.wav', 265006, 7.849, 8.21, -8, 0, .08),
    ('door_latch.wav', 265006, 5.397, 5.83, -5, 0, .10),
    ('door_latch_take2.wav', 736902, 4.189, 4.75, -5, 0, .10),
    ('door_latch_take3.wav', 736902, 24.616, 25.22, -5, 0, .12),
    ('door_slam.wav', 265006, 8.611, 9.37, -4, 0, .15),
    ('door_slam_take2.wav', 736902, 15.572, 16.41, -4, 0, .16),
    ('door_rattle.wav', 736902, 6.806, 7.49, -9, 0, .10),
    # The cradle stays where the handset was. Keep its small mechanical release
    # separate from the harder sound of the receiver going back down.
    ('phone_lift.ogg', 467199, .086, .478, -6, 0, .07),
    ('phone_seat.ogg', 467200, .184, .602, -5, 0, .085),
    ('wall_on_1.ogg', 361371, 1.001, 1.176, -6, 0, .055),
    ('wall_off_1.ogg', 361371, 2.286, 2.468, -6, 0, .055),
    ('wall_on_2.ogg', 361371, 7.605, 7.782, -6, 0, .055),
    ('wall_off_2.ogg', 361371, 10.467, 10.67, -6, 0, .06),
    ('lamp_click.wav', 503135, 1.038, 1.285, -9, 0, .07),
    ('lamp_off.ogg', 503135, 3.018, 3.242, -9, 0, .07),
    # A small detent and a heavier radio selector. Leave the detent short enough
    # for adjacent steps of a dial and keep the resonance of the radio housing.
    ('knob_click.wav', 693942, .202, .290, -4, 0, .025),
    ('knob_chunk.wav', 369964, .872, 1.086, -6, 0, .065),
    ('alarm_clock_click.wav', 218296, 2.669, 2.84, -6, 0, .045),
    ('mirror_cabinet_open.wav', 509112, .155, .578, -10, 0, .085),
    # Lisa's saxophone (behaviours/saxophone.gd): totalaj's alto sax C4 at concert pitch, from 5 ms before its
    # attack, at its recorded pitch. Her blues line plays it higher and lower, no note for longer than 0.6 s,
    # so 1.5 s of it is plenty. As loud as the made note it replaced would put it above -1.5 dBFS: held there.
    ('sax_note.ogg', 584382, .012, 1.512, -1.5, 0),
    ('knock_concrete_1.ogg', 369123, .084, .47, -11, 0),
    ('knock_concrete_2.ogg', 369080, .023, .42, -11, 0),
    ('toaster_ding.wav', 265022, 50.255, 52.86, -8, 0),
    ('microwave_ding.wav', 185883, 5.196, 5.95, -9, 0),
    ('microwave_key.wav', 457029, 25.54, 25.89, -13, 0),
    ('microwave_hum.wav', 457029, 8.0, 24.9, -12, .24),
    # The two latch movements after the last beep, without the dish sliding out.
    ('microwave_open.wav', 457029, 29.031, 29.64, -8, 0, .095),
    ('microwave_shut.wav', 457029, 31.663, 32.38, -7, 0, .12),
    # Three separate splashes. The floor contact provides its own impact.
    ('puddle_splash_1.ogg', 390006, .376, .975, -5, 0, .12),
    ('puddle_splash_2.ogg', 390006, 1.229, 2.025, -4, 0, .15),
    ('puddle_splash_3.ogg', 390006, 7.018, 7.91, -3, 0, .19),
    ('leaf_blower.wav', 594138, 2.35, 9.65, -6, .30),
    ('hood_fan.wav', 214354, 2.5, 22.7, -12, .35),
    ('blender_run.wav', 809281, 5.0, 29.0, -9, .3),
    ('stove_burn.wav', 264990, 6.5, 19.1, -15, .24),
    ('skateboard_roll.wav', 836284, 100.8, 122.7, -11, .1),
    ('drill_whir.wav', 799512, 15.05, 21.45, -9, .2),
    ('fire_crackle.wav', 707262, 1.5, 37.1, -11, .45),
    ('water_run.ogg', 171377, 2.3, 19.4, -12, .35),
    ('knock_metal_1.ogg', 863059, .132, .46, -10, 0),
    ('knock_metal_2.ogg', 863059, 1.1, 1.43, -10, 0),
    ('knock_metal_3.ogg', 863059, 7.409, 7.74, -10, 0),
    ('knock_cloth_1.ogg', 648514, .212, .52, -17, 0),
    ('knock_cloth_2.ogg', 648514, 2.501, 2.82, -17, 0),
    ('knock_cloth_3.ogg', 648514, 7.277, 7.59, -17, 0),
    # Free drops have a second contact as the rim settles. Keep light taps separate.
    ('drop_glass_1.ogg', 829240, 10.696, 11.22, -5, 0, .08),
    ('drop_glass_2.ogg', 829240, 14.463, 14.99, -5, 0, .08),
    ('drop_glass_3.ogg', 829240, 18.554, 19.08, -5, 0, .08),
    ('break_ceramic.ogg', 524999, .182, 1.82, -5, 0, .15),
    ('knock_ceramic_1.ogg', 849319, 1.691, 1.91, -13, 0),
    ('knock_ceramic_2.ogg', 849319, .637, .875, -13, 0),
    ('knock_ceramic_3.ogg', 849319, 3.156, 3.4, -13, 0),
    ('knock_plastic_1.ogg', 707823, .004, .208, -13, 0),
    ('knock_plastic_2.ogg', 707823, .249, .42, -13, 0),
    ('knock_plastic_3.ogg', 844254, .031, .31, -13, 0),
    ('fluid_ignite.ogg', 2016, 0.0, .145, -8, 0),
    ('fluid_squirt_1.ogg', 537919, .068, .42, -9, 0),
    ('fluid_squirt_2.ogg', 537919, .49, .855, -9, 0),
    ('fluid_squirt_3.ogg', 537919, 1.445, 1.8, -9, 0),
    ('fluid_squirt_loop.wav', 537919, .6, 3.18, -10, .24),
    ('fluid_glug_1.ogg', 537919, 3.385, 4.255, -9, 0),
    ('fluid_glug_2.ogg', 537919, 3.39, 3.97, -9, 0),
    ('fluid_empty_1.ogg', 193819, 6.165, 6.53, -9, 0),
    ('fluid_empty_2.ogg', 193819, 24.355, 24.785, -9, 0),
    ('fluid_empty_3.ogg', 193819, 36.935, 37.43, -9, 0),
    ('fluid_empty_4.ogg', 193819, 38.22, 38.68, -9, 0),
] + [
    # These replaced synthesized effects (AGENTS.md rule 9). Each starts 5 ms before its transient. Its
    # peak gives the loudest 0.1 s of the made sound it replaced, so the game's balance holds, but never
    # above -1.5 dBFS. A seventh number is a fade-out in seconds, for a cut from a longer sound.
    # The front-door knocker: four full knocks of TRP's brass knocker, each the last of its group, so
    # its ring dies away uninterrupted. All at one peak: the game sets how loud a knock is.
    ('door_knocker_1.ogg', 570995, 1.193, 1.62, -2.5, 0),
    ('door_knocker_2.ogg', 570995, 4.002, 4.42, -2.5, 0),
    ('door_knocker_3.ogg', 570995, 8.558, 8.98, -2.5, 0),
    ('door_knocker_4.ogg', 570995, 12.11, 12.53, -2.5, 0),
    ('beanbag_plop_1.ogg', 340067, 1.095, 1.9, -3, 0, .2),
    ('beanbag_plop_2.ogg', 340067, 14.809, 15.86, -1.5, 0, .2),
    ('bop_hit_1.ogg', 532130, .026, .62, -1.5, 0),
    ('bop_hit_2.ogg', 532140, 0, .75, -2, 0),
    ('bop_hit_3.ogg', 656884, 31.756, 32.3, -1.5, 0),
    ('reflex_hit_1.ogg', 816827, .87, 1.125, -7, 0),
    ('reflex_hit_2.ogg', 816827, 1.62, 1.99, -5, 0),
    ('duck_plop_1.ogg', 272392, .487, 1.05, -1.5, 0),
    ('duck_plop_2.ogg', 240278, 1.048, 1.6, -2, 0),
    # The spark alone, each at the made tick's peak: a click is judged by its peak.
    ('stove_tick_1.ogg', 697229, 6.494, 6.56, -6, 0),
    ('stove_tick_2.ogg', 697229, 7.416, 7.48, -6, 0),
    ('stove_tick_3.ogg', 697229, .912, .975, -6, 0),
    ('stove_ignite_1.ogg', 689189, 21.936, 22.6, -7, 0, .1),
    ('stove_ignite_2.ogg', 689189, 37.933, 38.5, -8.5, 0, .1),
    ('soap_slip_1.ogg', 583831, 1.134, 1.6, -1.5, 0),
    ('soap_slip_2.ogg', 583831, 1.787, 2.05, -1.5, 0),
    ('soap_slip_3.ogg', 583831, 2.281, 2.62, -1.5, 0),
    ('slingshot_twang_1.ogg', 355041, 23.17, 23.6, -4, 0),
    ('slingshot_twang_2.ogg', 355041, 12.261, 12.7, -1.5, 0),
    ('slingshot_twang_3.ogg', 355041, 3.698, 4.2, -1.5, 0),
    ('revolver_shot_1.ogg', 541818, 1.001, 1.9, -8.5, 0, .1),
    ('revolver_shot_2.ogg', 541818, 1.943, 2.9, -8.5, 0, .1),
    ('revolver_shot_3.ogg', 541818, 4.961, 5.95, -7.5, 0, .1),
    ('paper_tear_1.ogg', 561500, .603, .8, -3, 0),
    ('paper_tear_2.ogg', 404497, 4.477, 5.36, -1.5, 0),
    ('toilet_flush.ogg', 400394, .15, 4, -1.5, 0, .4),
    ('toilet_refill.ogg', 348807, 2, 5.6, -7, 0, .5),
    ('drain_gurgle.ogg', 184304, 16.3, 19.3, -1.5, 0, .3),
    # The steady burble between two gusts in the drain recording.
    ('sump_inflow.ogg', 841983, 13.25, 27.90, -6, .35),
    # The intake draws air, then a pair of drops falls down the pipe.
    ('sump_tail.ogg', 223050, 0, 2.31, -6, 0, 1.97),
    # The washer and dryer play one six-second run (behaviours/laundry.gd), not a loop.
    ('washer_run.ogg', 845412, 6, 12.4, -2.5, 0, .3),
    ('dryer_run.ogg', 117423, 100, 106.4, -7, 0, .3),
    # The flying cap is a separate body. Stop before the recorded cap hits the floor.
    ('crown_cap_1.ogg', 329806, 1.29, 1.84, -5, 0, .095),
    ('crown_cap_2.ogg', 708205, 1.279, 1.64, -5, 0, .095),
    ('bottle_fizz.ogg', 238564, .9, 2.4, -2.5, 0, .6),
    ('hand_sizzle_1.ogg', 81205, .186, .9, -4, 0, .25),
    ('hand_sizzle_2.ogg', 382313, 1.024, 1.36, -3.5, 0),
    ('fireball_boom_1.ogg', 45809, .65, 1.4, -2, 0, .15),
    ('fireball_boom_2.ogg', 457209, .826, 2.6, -7, 0, .3),
    ('spray_mist_1.ogg', 536410, .034, .35, -5.5, 0),
    ('spray_mist_2.ogg', 669919, 1.37, 1.9, -6, 0),
    ('spray_mist_3.ogg', 669919, 2.484, 3.05, -3.5, 0),
    ('pacifier_squeak.ogg', 439520, .022, .58, -1.5, 0),
    # Tuned notes, at their recorded pitch. The xylophone's written C5 sounds C6, as a xylophone's does.
    ('xylophone_c5.ogg', 374700, 0, 1.88, -4, 0, .2),
    ('note_music_box.ogg', 177951, .004, 2.3, -2, 0, .3),
] + [
    # The thing itself, in place of a stand-in. CLEAN has their filters. Each starts 4.5 ms before its first
    # contact, when save()'s fade-in is over, and is about as loud as the stand-in was (loudest 0.1 s, A-weighted).
    # An upright piano's lid. It squeaks down, is let go at 4.75 s and slams at 5.05 s.
    ('piano_lid_shut.ogg', 528280, 5.0471, 7.45, -2.5, 0, 2.1),
    # The same lid, let down by hand all the way.
    ('piano_lid_shut_soft.ogg', 528280, 13.8954, 16.2, -3.9, 0, 2.1),
    # Curtain rings on a rod (behaviours/shower_curtain.gd plays one for each bit of way a ring slides). One hand draws a
    # bathroom curtain along its rod, slowly and once, and all thirteen are from that one drag. Each starts 3 to 5 ms
    # before its tick, has the soft scrape that follows it, and fades out before the next tick, after 0.08 s at most: at
    # a fast pull longer ones run together into a hiss. Shorter than a tenth of a second, a WAV is smaller than an Ogg
    # and loses nothing.
    ('curtain_ring_slide_1.wav', 740460, .8190, .8990, -6.1, 0, .068),
    ('curtain_ring_slide_2.wav', 740460, 1.1880, 1.2450, -6.3, 0, .048),
    # Here the scrape comes first and the tick 15 ms later.
    ('curtain_ring_slide_3.wav', 740460, 1.2475, 1.3275, -11.0, 0, .068),
    ('curtain_ring_slide_4.wav', 740460, 1.6545, 1.7220, -6.1, 0, .057),
    ('curtain_ring_slide_5.wav', 740460, 1.3575, 1.4375, -7.3, 0, .068),
    ('curtain_ring_slide_6.wav', 740460, 1.5520, 1.6075, -8.6, 0, .047),
    ('curtain_ring_slide_7.wav', 740460, 2.1200, 2.2000, -7.5, 0, .068),
    ('curtain_ring_slide_8.wav', 740460, 1.6085, 1.6540, -8.4, 0, .038),
    ('curtain_ring_slide_9.wav', 740460, 2.3185, 2.3985, -8.6, 0, .068),
    # Four hard single knocks of the drag. That two rings meet there is a guess. The second ends before the fourth,
    # which comes 35 ms after it.
    ('curtain_ring_clink_1.wav', 740460, .9645, 1.0370, -7.1, 0, .060),
    ('curtain_ring_clink_2.wav', 740460, 1.7920, 1.8285, -4.1, 0, .025),
    ('curtain_ring_clink_3.wav', 740460, 2.7830, 2.8630, -6.5, 0, .068),
    ('curtain_ring_clink_4.wav', 740460, 1.8285, 1.8885, -8.7, 0, .050),
    # An old metal lamp struck with a wooden handle, from a tap to a hard blow. BRASS has what is laid under it.
    ('chandelier_knock_1.ogg', 434331, 14.8169, 15.26, -10.4, 0, .25),
    ('chandelier_knock_2.ogg', 434331, 12.9530, 13.65, -7.7, 0, .35),
    ('chandelier_knock_3.ogg', 434331, 11.4042, 12.15, -12.9, 0, .35),
    ('chandelier_knock_4.ogg', 434331, 2.1025, 2.90, -9.0, 0, .35),
    # The rattle after the knock: a few small ticks of a lamp between two silences, no scraping.
    ('chandelier_sway_1.ogg', 280249, 41.6960, 42.220, -20.6, 0, .12),
    ('chandelier_sway_2.ogg', 280249, 47.7286, 48.420, -21.2, 0, .10),
    ('chandelier_sway_3.ogg', 280249, 12.0094, 12.450, -22.7, 0, .10),
    # The wood lands and the door settles against it, with a small rattle.
    ('hutch_glass_shut_1.ogg', 452214, 6.6856, 7.16, -11, 0, .16),
    ('hutch_glass_shut_2.ogg', 452214, 14.4896, 15.0, -13, 0, .16),
    ('hutch_glass_shut_3.ogg', 452214, 11.8465, 12.245, -10, 0, .16),
    # The door touches its frame, and the magnet pulls it home.
    ('mirror_cabinet_shut.ogg', 119843, 3.6345, 4.25, -14, 0, .35),
    ('spin_click_1.ogg', 417637, 72.7736, 72.863, -2.9, 0, .05),
    ('spin_click_2.ogg', 417637, 72.4872, 72.577, -1.7, 0, .05),
    ('spin_click_3.ogg', 417637, 73.0715, 73.161, -2.1, 0, .05),
    ('spin_click_4.ogg', 417637, 73.6905, 73.780, -2.6, 0, .05),
    ('spin_click_5.ogg', 417637, 74.3656, 74.455, -2.1, 0, .05),
    # Two neighbouring beats of an antique clock, before it strikes.
    ('mantel_clock_tick_1.ogg', 646411, 4.5669, 4.642, -5, 0, .045),
    ('mantel_clock_tick_2.ogg', 646411, 3.7684, 3.843, -5.5, 0, .045),
]

# High-pass and more filters for each of those recordings: rumble, a lamp's hum, or one microphone of a pair that
# stood apart. They are short, dry and heard alone, so they are also saved at the higher quality.
CLEAN = {
    528280: (40, ''), 683413: (80, ''), 740460: (300, 'highpass=f=300,pan=mono|c0=c0'),
    # The lamp hums at 50 Hz. The brass lies under it, so its highs are taken away.
    434331: (180, ''), 280249: (180, ''), 617601: (250, 'lowpass=f=2200,lowpass=f=2200'),
    452214: (45, ''), 119843: (90, ''), 417637: (250, 'highpass=f=250'),
    646411: (180, 'pan=mono|c0=c1'),
}

# Real squelches, squeaks and plops are far peakier than the made sounds they replaced. These are held
# down by a limiter (prepare.save) by this many decibels, so they are about as loud. The soap is held
# 8 dB, not the 12 it would need: more would flatten the squelch. Up close Godot caps every sound at
# +3 dB, so there the file's own energy decides: held down 8 dB, the knocker has as much as a knuckle rap.
SQUEEZE = {
    'sump_tail.ogg': 2,
    'knob_click.wav': 4, 'knob_chunk.wav': 1.5,
    'leaf_blower.wav': 3,
    'phone_lift.ogg': 2, 'phone_seat.ogg': 3,
    'wall_on_1.ogg': 2, 'wall_on_2.ogg': 2, 'wall_off_1.ogg': 2, 'wall_off_2.ogg': 2,
    'crown_cap_1.ogg': 3, 'crown_cap_2.ogg': 3,
    'door_knocker_1.ogg': 8, 'door_knocker_2.ogg': 8, 'door_knocker_3.ogg': 8, 'door_knocker_4.ogg': 8,
    'beanbag_plop_2.ogg': 5, 'duck_plop_1.ogg': 4, 'duck_plop_2.ogg': 5,
    'piano_lid_shut.ogg': 3,
    'spin_click_1.ogg': 2, 'spin_click_2.ogg': 7, 'spin_click_3.ogg': 4, 'spin_click_4.ogg': 7, 'spin_click_5.ogg': 6,
    'pacifier_squeak.ogg': 7, 'soap_slip_1.ogg': 8, 'soap_slip_2.ogg': 8, 'soap_slip_3.ogg': 8,
}

# The piano's strings after the clap of its lid: the same recording again, louder and without its highs (hiss and a
# small tick). First and last second of the crossfade to it, first and last second of the lift, decibels, low-pass.
# The lift starts while the clap still falls. Later, the hum would sink first and then swell again.
STRINGS = {
    'piano_lid_shut.ogg': (.08, .30, .02, .12, 8, 650),
    'piano_lid_shut_soft.ogg': (.08, .30, .08, .30, 4, 650),
}

# The soft scrape that goes on under the ticks of the curtain rings' drag, as a loop: the stretches of it without a
# tick, end to end. First and last seconds.
SCRAPE_ID = 740460
SCRAPE = [(.850, .965), (1.400, 1.545), (1.712, 1.792), (1.905, 2.120), (2.225, 2.315), (2.345, 2.425), (2.665, 2.783),
          (2.835, 3.003), (3.034, 3.140)]

# Lisa's books: a book dragged over wood, as a loop. The recording rubs evenly for only .37 s, and a loop as short as that
# would beat. So pieces of it lie end to end, each of another length and from another place than the one before. The small
# catches of the book are left in as recorded: three pieces of their own, once each, after so many of the others.
BOOK_ID = 683413
BOOK_RUB = (.333, .700)          # first and last second of the even rub
BOOK_CATCH = (.500, .508)        # a catch in the middle of it, which the other pieces leave out
BOOK_CATCHES = {5: (.470, .545), 20: (.680, .740), 27: (.288, .340)}
BOOK_PIECES = 36

# Semitones, for the size of the chandelier.
TRANSPOSE = {434331: -3, 280249: -3, 617601: -3}

# A mallet on a real brass lamp (617601), laid under a knock on the chandelier 6 dB softer than it: first and last second.
BRASS = {
    'chandelier_knock_1.ogg': (.0652, .8152), 'chandelier_knock_2.ogg': (1.7397, 2.4897),
    'chandelier_knock_3.ogg': (10.3658, 10.6958), 'chandelier_knock_4.ogg': (3.0548, 3.6548),
}


# Filename, gain in dB relative to the first contact, and delay in seconds.
MIXES = {
    'toilet_clack.wav': (-11, [('knock_plastic_2.ogg', 0, 0), ('knock_ceramic_3.ogg', -11, .011)]),
}


# The front hall's door chime: both notes from wjauch's recording of a real two-bar wall chime (610096),
# each bar alone, at its own recorded pitch. Bar 1 (G5, 796 Hz) is struck at 0.087 s; bar 2 (E5, 646 Hz)
# at 1.594 s, while bar 1 still rings, as it goes on doing to the end. Bar 1's ring is a nearly pure tone
# by then, so:
#   ding: bar 1's strike as recorded, then, crossfaded in before bar 2 is struck, the rest of bar 1's
#         own ring picked out of the recording by two narrow band-passes at its pitch
#   dong: bar 2's strike and ring, with bar 1's ring notched out the same way
# Each stays under the 5 s that Sounds decodes ahead (lib/sounds.gd, QUICK_UP_TO).
CHIME_ID = 610096
CHIME_BAR_1 = 'bandpass=f=796:width_type=h:width=20,bandpass=f=796:width_type=h:width=20'
CHIME_NOT_BAR_1 = 'bandreject=f=796:width_type=h:width=24,bandreject=f=796:width_type=h:width=24'
CHIME = ['doorbell_ding.ogg', 'doorbell_dong.ogg']


def preview(sources, sound_id):
    """Freesound names its previews <ID>.mp3 or <ID>_<author>.mp3 (or .ogg)."""
    return next(sources.glob(f'{sound_id}[._]*'))


def exact_cut(sources, sound_id, start, end, more_filters=''):
    """Cut by counting samples: a seek in an Ogg can land 9 ms off, and mostly just before an attack."""
    highpass, filters = CLEAN[sound_id]
    semitones = TRANSPOSE.get(sound_id, 0)
    pcm = decoded(preview(sources, sound_id), 0, None, semitones, highpass, f'{filters},{more_filters}'.strip(','))
    rate = RATE * RATE / round(RATE * 2 ** (semitones / 12))   # played lower, the same seconds last longer
    return pcm[round(start * rate):round(end * rate)]


def with_strings(pcm, ring, begin, full, rise, top, gain):
    for i, sample in enumerate(ring):
        second = i / RATE
        dry = 1 - min(1, max(0, (second - begin) / (full - begin)))
        loud = 10 ** (gain / 20 * min(1, max(0, (second - rise) / (top - rise))))
        pcm[i] = pcm[i] * dry + sample * (loud - dry)


def with_brass(pcm, brass):
    level = 10 ** (-6 / 20) * max(map(abs, pcm)) / max(map(abs, brass))
    end = round(.3 * RATE)   # both fade out
    for i in range(end):
        brass[-i - 1] *= i / end
        pcm[-i - 1] *= (i + 1) / end
    out = pcm + array.array('f', [0]) * (len(brass) - len(pcm))
    for i, sample in enumerate(brass):
        out[i] += sample * level
    return out


def ring_scrape(sources, output):
    join = round(.015 * RATE)
    parts = [exact_cut(sources, SCRAPE_ID, start, end) for start, end in SCRAPE]
    loop = array.array('f', [0]) * sum(len(part) - join for part in parts)
    at = 0
    for part in parts:   # each as loud as the next, with equal-power joins, the last one's over the first
        power = math.sqrt(sum(sample * sample for sample in part) / len(part))
        for i, sample in enumerate(part):
            edge = min(1, i / join, (len(part) - 1 - i) / join)
            loop[(at + i) % len(loop)] += sample / power * math.sin(math.pi / 2 * edge)
        at += len(part) - join
    # So soft that the ticks stand some 18 dB over it when the game plays both, as they do in the drag (15 to 25 dB).
    save(output / 'curtain_ring_scrape.wav', loop + loop[:64], -32, 64 / RATE)   # the join is made already: no fades


def book_scrape(sources, output):
    chance = random.Random(BOOK_ID)   # the same pieces each time
    pieces, begin = [], 0
    while len(pieces) < BOOK_PIECES:
        length = chance.uniform(.06, .13)
        start = chance.uniform(BOOK_RUB[0], BOOK_RUB[1] - length)
        if abs(start - begin) > .06 and (start > BOOK_CATCH[1] or start + length < BOOK_CATCH[0]):
            pieces.append((start, start + length))
            begin = start
    for after in sorted(BOOK_CATCHES, reverse=True):
        pieces.insert(after, BOOK_CATCHES[after])

    whole = exact_cut(sources, BOOK_ID, 0, 1)

    def level(second):   # of the rub there: by the middle sample of .06 s, so that a catch does not count
        around = sorted(map(abs, whole[round((second - .03) * RATE):round((second + .03) * RATE)]))
        return around[len(around) // 2]

    join = round(.015 * RATE)
    parts = [whole[round(start * RATE):round(end * RATE)] for start, end in pieces]
    loop = array.array('f', [0]) * sum(len(part) - join for part in parts)
    at = 0
    for part, (start, end) in zip(parts, pieces):   # all as loud as each other, from end to end. The last one's end lies over the first
        first, last = level(start), level(end)
        for i, sample in enumerate(part):
            edge = min(1, i / join, (len(part) - 1 - i) / join)
            loop[(at + i) % len(loop)] += sample / (first + (last - first) * i / len(part)) * math.sin(math.pi / 2 * edge)
        at += len(part) - join
    save(output / 'lisa_book_slide.wav', loop + loop[:64], -6, 64 / RATE)   # the join is made already: no fades


def door_chime(sources, output):
    source = preview(sources, CHIME_ID)
    start, length, fade = .080, 4.9, (1.25, 1.45)   # seconds into the ding: the crossfade, before bar 2's strike at 1.514
    strike = decoded(source, start, length, highpass_hz=250)   # below that is the room's rumble
    ring = decoded(source, start, length, highpass_hz=250, more_filters=CHIME_BAR_1)
    a, b = round(fade[0] * RATE), round(fade[1] * RATE)
    ding = strike[:a] + array.array('f', (strike[i] + (ring[i] - strike[i]) * (i - a) / (b - a) for i in range(a, b))) + ring[b:]
    save(output / CHIME[0], ding, -8, fade_out=.6)
    dong = decoded(source, 1.587, 3.9, highpass_hz=250, more_filters=CHIME_NOT_BAR_1)
    save(output / CHIME[1], dong, -8, fade_out=.6)


def mix_contacts(output):
    for name, (peak, layers) in MIXES.items():
        mixed = array.array('f')
        for filename, db, delay in layers:
            source = output / filename
            pcm = decoded(source if source.is_file() else SOUNDS / filename)
            start = round(RATE * delay)
            gain = 10 ** (db / 20) / max(map(abs, pcm))
            extra = start + len(pcm) - len(mixed)
            if extra > 0:
                mixed.extend(array.array('f', [0]) * extra)
            for i, sample in enumerate(pcm, start):
                mixed[i] += sample * gain
        save(output / name, mixed, peak)


def fireball(output):
    """Build the big flare from the shipped recordings. Small flames keep the dry takes."""
    for take in (1, 2):
        mix = array.array('f', [0]) * round(RATE * 3.05)

        def layer(file, start, length, pitch, delay, db, attack, decay, filters=''):
            source = output / file
            pcm = decoded(source if source.is_file() else SOUNDS / file, start, length, pitch,
                          more_filters=filters)
            gain = 10 ** (db / 20) / max(map(abs, pcm))
            offset = round(RATE * delay)
            for i in range(min(len(pcm), len(mix) - offset)):
                envelope = min(1, i / (attack * RATE), (len(pcm) - i) / (decay * RATE))
                mix[offset + i] += pcm[i] * gain * envelope

        # A short catch, then the same gas rolling much lower as the cap opens.
        # Keep some bite in the first few tenths for small headset speakers.
        layer('fireball_boom_1.ogg', 0, .65, 1 if take == 1 else -1, .024, 0, .005, .23,
              'equalizer=f=520:t=q:w=0.65:g=6')
        layer('fireball_boom_1.ogg', .018, 1.4, -12 if take == 1 else -14, .115, -3, .085, .65)
        layer('fireball_boom_2.ogg', .04, 1.8, -10 if take == 1 else -8, .045, -10, .10, .8)
        # Gas rush and falling embers continue through the change from flame to smoke.
        layer('stove_burn.wav', take * 2, 2.65, -16, .05, -7, .16, 2.15,
              'highpass=f=110,lowpass=f=3200')
        layer('fire_crackle.wav', 10.6 if take == 1 else 17.8, 2.5, -4, .43, -11, .22, 1.2,
              'highpass=f=450')
        save(output / f'fireball_surge_{take}.ogg', mix, -4.5, fade_out=.36, squeeze=4)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sources', type=Path)
    parser.add_argument('--output', type=Path, default=SOUNDS)
    parser.add_argument('--only', type=int, nargs='*', help='render only cuts from these Freesound IDs')
    args = parser.parse_args()
    args.output.mkdir(exist_ok=True, parents=True)
    only = set(args.only) if args.only else None
    for name, sound_id, start, end, peak, overlap, *fade in CUTS:
        if only is not None and sound_id not in only:
            continue
        # Eirikr's bell rings over the motor winding down. Keep the metal ring clear.
        highpass, filters = CLEAN.get(sound_id, (550 if name == 'microwave_ding.wav' else 28, ''))
        if name == 'sump_tail.ogg':
            # Remove the mic rumble and soften the bright tub resonance below the iron grate.
            highpass = 68
            filters = 'lowpass=f=3000,afade=t=in:d=0.06'
        if sound_id in CLEAN:
            pcm = exact_cut(args.sources, sound_id, start, end)
        else:
            pcm = decoded(preview(args.sources, sound_id), start, end - start, highpass_hz=highpass, more_filters=filters)
        if name in STRINGS:
            *lift, lowpass = STRINGS[name]
            with_strings(pcm, exact_cut(args.sources, sound_id, start, end, f'lowpass=f={lowpass},lowpass=f={lowpass}'), *lift)
        if name in BRASS:
            pcm = with_brass(pcm, exact_cut(args.sources, 617601, *BRASS[name]))
        if name == 'crown_cap_1.ogg':
            # Keep the real puff of air but close the pause before the cap pops.
            cut, resume, join = round(.072 * RATE), round(.184 * RATE), round(.004 * RATE)
            for i in range(join):
                pcm[cut - join + i] += (pcm[resume + i] - pcm[cut - join + i]) * i / join
            del pcm[cut:resume + join]
        save(args.output / name, pcm, peak, overlap, *fade, squeeze=SQUEEZE.get(name, 0),
             quality=9 if sound_id in CLEAN else 5)
    if only is None or SCRAPE_ID in only:
        ring_scrape(args.sources, args.output)
    if only is None or BOOK_ID in only:
        book_scrape(args.sources, args.output)
    if only is None or CHIME_ID in only:
        door_chime(args.sources, args.output)
    if only is None:
        mix_contacts(args.output)
        fireball(args.output)


if __name__ == '__main__':
    main()
