"""Render the garden's contact sounds, signals or score offline. Requires Python 3 and NumPy."""
import argparse
from pathlib import Path
import subprocess
import wave

import numpy as np


OUT = Path(__file__).resolve().parents[1] / "assets" / "return" / "contact"
RATE = 44100
rng = np.random.default_rng(1284)


def render(name, duration, peak, layers, folder=OUT):
    mix = np.zeros(round(RATE * duration))
    for delay, layer in layers:
        start = round(delay * RATE)
        dst = mix[start:start + len(layer)]
        dst += layer[:len(dst)]
    mix = np.tanh(mix * 1.25)
    mix[-512:] *= np.linspace(1, 0, 512)
    mix *= peak / np.max(np.abs(mix))
    with wave.open(str(folder / (name + ".wav")), "wb") as track:
        track.setparams((1, 2, RATE, 0, "NONE", "PCM"))
        track.writeframes(np.rint(mix * 32767).astype("<i2").tobytes())
    print(name, "RMS %.3f, peak %.3f" % (np.mean(mix**2)**0.5, peak))


def mode(gain, start, end, decay, sweep, attack=.0008):
    # A damped resonant mode whose pitch settles exponentially.
    t = np.arange(round(6 * decay * RATE)) / RATE
    cycles = end*t + (start-end)*sweep*(1-np.exp(-t/sweep))
    return gain * np.sin(2*np.pi*cycles) * np.exp(-t/decay) * (1-np.exp(-t/attack))


def rustle(gain, low, high, decay, attack=.0006):
    t = np.arange(round(7 * decay * RATE)) / RATE
    f = np.fft.rfftfreq(len(t), 1/RATE)
    band = (1 - np.exp(-(f/low)**2)) * np.exp(-(f/high)**2)
    air = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t))) * band, n=len(t))
    return air/np.std(air) * gain * np.exp(-t/decay) * (1-np.exp(-t/attack))


def drops(count, span, gain):
    for _ in range(count):
        u = rng.random()
        pitch = rng.uniform(340, 1490)
        yield .012+span*u, mode(gain*(1-.83*u), pitch, pitch*rng.uniform(1.3, 2.2),
                                rng.uniform(.002, .010), .008)


def grains(count, span, gain, low=800, high=5600, delay=0, rising=False):
    """Irregular grit, foliage or droplets. Vary the size of each grain."""
    for u in rng.uniform(0, 1, count):
        size = rng.uniform(.54, 1.68)
        strength = gain * (.12 + .88 * (u if rising else 1-u)) / size**.4
        yield delay+span*u, rustle(strength, low/size, high/size, .006*size)


def swell(seconds, level, low, high, release=.05):
    # A rush of air which opens into brighter harmonics towards the tip.
    n = round(seconds*RATE)
    u = np.linspace(0, 1, n)
    env = np.sin(np.minimum(1, (1-u)*seconds/release)*np.pi/2)**2
    body = rustle(level, low, high, seconds)[:n]
    edge = rustle(level*.55, high*.75, high*2, seconds)[:n]
    return (body*u + edge*u**3)*np.exp(u)*env


def shell(broken, wet):
    # A loose shell on a soft body. Let the initial contact carry the force,
    # then scatter fragments or leave a short sizzling tail.
    yield 0, rustle(.22, 370, 3400, .009)
    yield .001, mode(.49, 194, 97 if broken else 132, .051, .012)
    yield .004, rustle(.17, 93, 545, .037)
    yield .012, mode(.13, 484, 362, .017, .007)
    if wet:
        yield .003, rustle(.12, 1180, 5300, .052)
        yield .024, rustle(.063, 3100, 8800, .096, .022)
        yield from drops(29, .211, .082)
        yield from grains(31, .245, .058)
    else:
        yield .002, mode(.19, 804, 721, .011, .005)
        yield .017, rustle(.11, 460, 1620, .015)
        yield from grains(11, .13, .079)
    if broken:
        yield .031, mode(.32, 132, 71, .073, .021)
        yield .042, rustle(.17, 265, 1500, .039)
        yield from grains(35, .29, .126, 570, 3600, delay=.019)
        for t in (.064, .104, .16, .225, .304):
            f = rng.uniform(490, 1200)
            yield t, mode(.22*np.exp(-6*t), f, f*.87, .014, .009)


def render_all():
    OUT.mkdir(parents=True, exist_ok=True)
    # Whip contact is 110 ms after input. The tip cuts through first.
    render("lash", .195, .28, [
        (0, swell(.104, .19, 155, 970, .026)),
        (.031, swell(.064, .092, 1300, 3720, .014)),
        (.079, rustle(.073, 190, 700, .024)),
        *grains(9, .044, .044, delay=.067),
    ])
    for name, broken, wet in (("carapace", False, False), ("split", True, False),
                              ("etch", False, True), ("rupture", True, True)):
        render(name, .45 if broken else .32, .48 if broken else .39, shell(broken, wet))
    render("bramble", .55, .395, [
        (0, mode(.48, 242, 122, .036, .01)),
        (.002, rustle(.18, 490, 3900, .028)),
        (.041, rustle(.084, 1190, 5200, .127, .043)),
        *grains(34, .39, .16, 290, 2490), *drops(19, .29, .079),
    ])
    render("bruise", .425, .53, [
        (0, rustle(.25, 300, 2340, .018)),
        (0, mode(.71, 212, 72, .084, .019)),
        (.004, mode(.17, 469, 144, .037, .014)),
        (.014, rustle(.104, 720, 4290, .04)),
        (.058, rustle(.13, 97, 530, .063, .014)),
        (.075, mode(.17, 104, 176, .051, .033, .013)),
        *drops(16, .184, .082),
    ])
    # The spitter draws in water. Two throat clicks precede the locked aim.
    render("enemy_charge", .846, .235, [
        (0, rustle(.09, 420, 1160, .042)),
        (.015, mode(.2, 307, 216, .038, .01)),
        (.115, mode(.13, 325, 186, .029, .008)),
        (.096, swell(.699, .105, 185, 840, .13)),
        *grains(57, .608, .056, 390, 2080, delay=.054, rising=True),
        (.63, mode(.117, 256, 387, .033, .013)),
        (.659, rustle(.054, 1130, 3900, .032)),
    ])
    render("enemy_spit", .315, .34, [
        (0, rustle(.24, 305, 1620, .036)),
        (.001, mode(.48, 174, 280, .021, .008)),
        (.018, mode(.34, 221, 88, .048, .02)),
        (.024, rustle(.11, 340, 4200, .039, .01)),
        *drops(19, .165, .132),
    ])
    render("player_spit", .235, .297, [
        (0, mode(.44, 361, 125, .026, .012)),
        (.004, rustle(.18, 740, 3770, .023)),
        (.009, mode(.24, 236, 478, .019, .019)),
        (.019, rustle(.13, 350, 2400, .032, .006)),
        *drops(21, .134, .105),
    ])
    render("impact_acid", .31, .226, [
        (0, rustle(.19, 490, 3150, .019)),
        (.013, rustle(.094, 2030, 7600, .057, .013)),
        *drops(27, .165, .096), *grains(17, .216, .069),
    ])
    render_stone()
    render_weather()
    render_slime()


def render_stone():
    # 650 ms wind-ups. Roots crack upward in sequence, a shell rolls back
    # before charging, and its radial stomp starts with two heavy knocks.
    render("thorn_warn", .627, .227, [
        (0, swell(.57, .064, 310, 1870, .08)),
        *grains(45, .47, .064, 1200, 5400, rising=True),
        *((t, mode(.14, f*.84, f, .032, .012))
          for t, f in ((0, 470), (.207, 599), (.354, 830), (.457, 1112))),
        *((t, rustle(.11, 710, 3770, .014)) for t in (.01, .212, .357, .462)),
    ])
    render("wave_warn", .627, .222, [
        *((t, mode(.36, 210, 133, .067, .009)) for t in (0, .181)),
        *((t, rustle(.12, 480, 1640, .024)) for t in (.003, .189)),
        (.083, swell(.496, .095, 140, 540, .099)),
        *grains(32, .485, .059, 470, 2110),
    ])
    render("rush_warn", .631, .236, [
        (0, mode(.29, 186, 98, .055, .016)),
        (0, rustle(.16, 112, 730, .055)),
        (.06, swell(.53, .096, 420, 1470, .068)),
        *grains(58, .453, .096, 355, 1670, delay=.048, rising=True),
        (.474, mode(.13, 419, 348, .029, .014)),
    ])
    render("rush", .446, .285, [
        (0, mode(.23, 158, 69, .069, .019)),
        (.008, rustle(.17, 131, 840, .113, .015)),
        (.017, rustle(.07, 830, 3800, .052)),
        *grains(18, .27, .046, 300, 1230),
    ])
    render("skid", .342, .19, [
        (0, rustle(.14, 310, 1430, .088, .014)),
        *grains(32, .233, .071, 1300, 5780),
    ])
    render("stomp", .59, .387, [
        (0, mode(.6, 164, 64, .102, .017)),
        (.004, rustle(.24, 145, 910, .055)),
        (.042, rustle(.125, 70, 430, .115, .022)),
        *grains(35, .332, .084, 370, 2340, delay=.047),
    ])
    render("thorn_cast", .317, .177, [
        (0, swell(.292, .13, 387, 1690)), *grains(16, .217, .107, 920, 4280),
    ])
    for name, peak in (("stone", .274), ("thorns", .327), ("combo", .435)):
        bursts = []
        for i, t in enumerate((0, .042, .102, .154, .223)):
            a = .85**i
            bursts += [(t, rustle(.17*a, 315, 1750, .026)),
                       (t+.003, mode(.247*a, 265+i*56, 122+i*21, .036, .009))]
        if name == "combo":
            bursts += [(.036+t, layer) for t, layer in shell(False, True)][:5]
            bursts += [(.05, rustle(.09, 1540, 6260, .128, .02)), *drops(46, .326, .108)]
        render(name, .49, peak, [*bursts, *grains(43, .32, .124, 610, 4730)])


def render_weather():
    # Keep the hiss high above the rounder wind and water warnings.
    sparks = []
    for u in rng.uniform(0, 1, 49):
        t = .85*(1-u*u)
        sparks.append((t, rustle(.063+.15*t, 2200, 8340, rng.uniform(.0015, .006))))
    render("storm_warn", .93, .219, [
        (0, swell(.893, .068, 1110, 3520, .079)), *sparks,
        (.023, rustle(.14, 1470, 6700, .036)),
        (.36, mode(.049, 324, 722, .241, .79, .124)),
    ])
    render("thunder", .98, .44, [
        (0, rustle(.37, 1350, 7890, .015)),
        (.011, rustle(.28, 180, 2140, .049)),
        (.029, mode(.29, 158, 53, .123, .027)),
        (.061, rustle(.197, 50, 374, .194, .026)),
        (.182, rustle(.118, 47, 253, .227, .065)),
        *grains(34, .163, .16, 490, 5700),
    ])
    render("flower_warn", 1.11, .219, [
        (0, swell(1.054, .115, 215, 730, .175)),
        (.11, swell(.86, .054, 760, 2150, .176)),
        (.112, mode(.082, 174, 257, .236, .53, .127)),
        *grains(92, .874, .054, 980, 3680, rising=True),
        *((t, rustle(.119, 365, 1850, .052, .027)) for t in (0, .153, .255)),
    ])
    render("gust", .87, .327, [
        (0, rustle(.146, 115, 760, .085, .014)),
        (.037, rustle(.134, 60, 410, .193, .061)),
        (.126, rustle(.063, 420, 1900, .164, .055)),
        *grains(102, .672, .074, 900, 4190, delay=.019),
    ])
    render("petal", .449, .397, [
        (0, mode(.39, 273, 113, .045, .011)),
        (.001, rustle(.21, 220, 2800, .023)),
        (.019, rustle(.114, 1100, 3890, .069, .017)),
        *grains(45, .304, .114, 520, 2760), *drops(17, .18, .109),
    ])
    render("blossom", 1.65, .433, [
        *shell(True, True), (.073, rustle(.197, 87, 427, .226, .034)),
        (.211, rustle(.104, 330, 1980, .298, .156)),
        *grains(123, 1.31, .092, 790, 3670, delay=.118),
        *drops(55, 1.42, .067),
    ])


def render_slime():
    plates = []
    for t, f in ((0, 670), (.032, 515), (.089, 372)):
        plates += [(t, mode(.198, f*1.14, f, .022, .007)),
                   (t, rustle(.124, 658, 2530, .017))]
    render("guard", .317, .248, [*plates, (.084, mode(.27, 170, 142, .059, .019))])
    render("block", .43, .458, [
        (0, rustle(.21, 275, 4090, .019)),
        (.003, mode(.38, 206, 118, .068, .013)),
        (.004, mode(.26, 932, 877, .046, .003)),
        (.011, mode(.148, 1575, 1510, .043, .005)),
        *grains(11, .14, .059, 1030, 6400),
    ])
    render("deflect", .242, .276, [
        (0, mode(.33, 387, 273, .033, .011)),
        (.002, rustle(.151, 798, 3870, .018)),
        (.013, mode(.157, 630, 989, .017, .014)), *drops(11, .093, .082),
    ])
    render("siphon", .622, .132, [
        (0, swell(.604, .045, 180, 693, .09)),
        *((t, mode(.154, f, f*1.64, .022, .017, .004)) for t, f in
          ((.016, 153), (.159, 192), (.267, 261), (.38, 239), (.451, 320), (.52, 382))),
        *grains(47, .536, .026, 650, 2000, rising=True),
        *((.53-t, layer) for t, layer in drops(29, .46, .077)),
    ])
    render("absorb", .337, .296, [
        (0, mode(.39, 129, 351, .029, .028)),
        (.015, rustle(.117, 207, 1510, .047)),
        (.038, mode(.182, 337, 211, .043, .009)), *drops(14, .137, .07),
    ])
    render("return", .799, .249, [
        (0, swell(.416, .104, 327, 1350, .08)), *drops(46, .61, .09),
        (.342, mode(.274, 113, 236, .061, .041)),
        (.357, rustle(.13, 118, 860, .082)), *grains(36, .51, .074),
    ])
    render("change", .154, .152, [
        (0, rustle(.112, 338, 2130, .014)),
        (.017, mode(.23, 397, 566, .021, .009)), *drops(7, .069, .077),
    ])
    render("coil", .443, .113, [
        (0, swell(.419, .113, 174, 662, .09)),
        (.019, mode(.104, 192, 106, .076, .068, .027)),
    ])
    render("leap", .269, .362, [
        (0, mode(.321, 153, 324, .038, .024)),
        (.008, rustle(.19, 195, 1760, .048, .008)), *drops(12, .131, .094),
    ])
    render("land", .336, .413, [
        (0, mode(.463, 149, 71, .073, .013)),
        (.002, rustle(.209, 147, 1230, .026)),
        (.012, rustle(.078, 790, 3130, .033, .009)), *drops(16, .109, .114),
    ])
    render("unguard", .226, .151, [
        (0, rustle(.114, 546, 2640, .036)),
        (.012, mode(.151, 482, 354, .021, .011)),
        (.074, mode(.11, 316, 243, .028, .009)), *drops(6, .134, .071),
    ])
    render("ripple", 1.12, .165, [
        (0, swell(1.09, .088, 250, 990, .11)),
        (.19, swell(.87, .072, 570, 2330, .111)),
        *drops(51, 1.032, .10), *grains(63, 1.017, .052, 840, 3220, rising=True),
    ])
    render("foam", .51, .195, [
        (0, rustle(.15, 170, 680, .082, .016)),
        (.027, rustle(.081, 490, 3330, .118, .02)), *drops(27, .322, .094),
    ])


def bud(at, semitones, amplitude, decay):
    # A hollow, felted tap with a trace of water at the attack. Keep the
    # upper partials short enough to leave the glass melody of the score clear.
    f = 220 * 2**(semitones/12)
    yield at, mode(.38*amplitude, .94*f, f, decay, .007, .009)
    yield at+.003, mode(.104*amplitude, 2.04*f, 2*f, decay*.50, .013, .006)
    yield at, mode(.051*amplitude, 3.2*f, 3*f, .032, .009, .002)
    yield at, rustle(.034*amplitude, 580, 2800, .018, .003)


def render_signals(folder):
    # Each phrase is a single sample. Even the last answer after a seed's
    # 720 ms flight keeps time when rendering stalls or the game pauses.
    folder.mkdir(parents=True, exist_ok=True)
    render("bud", .50, .096, bud(0, 12, 1, .088), folder)
    render("crossing", 1.24, .108, [
        (0, rustle(.036, 250, 1400, .12, .028)),
        *bud(.016, 7, .82, .15), *bud(.274, 12, 1, .19),
        (.28, mode(.09, 220, 220, .16, .01, .043)),
    ], folder)
    render("seed", 1.10, .090, [
        *bud(0, 12, .76, .081),
        (.013, mode(.084, 353, 656, .15, .12, .080)),
        (.28, rustle(.017, 700, 3200, .065, .012)[::-1]),
        *bud(.707, 19, 1, .068),
    ], folder)
    # Leave the initial hit to the absorption sound.
    render("learn", 1.24, .105, [
        *bud(.150, 9, .74, .11), *bud(.317, 12, .80, .115),
        *bud(.536, 16, 1, .148),
    ], folder)
    # Resolve into the first chord of Dawn as the last flowers open.
    render("home", 3.28, .113, [
        *bud(.005, 0, 1, .27), *bud(.24, 7, .81, .22),
        *bud(.63, 14, .75, .21), *bud(1.02, 16, .85, .26),
        *bud(1.52, 7, .58, .24), *bud(1.58, 12, .75, .31),
        *bud(2.15, 19, .71, .25),
    ], folder)
    # One half of the two-note crossing. The west spire plays it a fourth lower.
    render("spire", .94, .102, [
        (0, rustle(.032, 250, 1400, .10, .018)),
        *bud(.03, 12, 1, .19),
        (.042, mode(.09, 220, 220, .16, .01, .043)),
    ], folder)


# The score lives in the same key as the in-game signals, in 4/4 and 6/8.
# A bar is written in eighth notes, lower case starts at A4, + means A5.
# The seven strings of each chord are voiced by hand (A3 = 0 semitones).
# A pattern number plucks that string. x and / are frame drum and seeds.
SCORE_RATE = 24000
NOTES = dict(zip("ABCDEFGabcdefg+", (0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24)))
CHORDS = {
    "A": (0, 7, 12, 16, 19, 21, 24),  "D": (-7, 0, 5, 9, 12, 19, 21),
    "E": (-5, 2, 7, 11, 14, 19, 23), "F": (-3, 4, 9, 12, 16, 19, 21),
    "B": (2, 9, 14, 17, 21, 24, 26), "C": (4, 7, 11, 16, 19, 23, 28),
    "G": (-1, 2, 7, 11, 14, 19, 23),
}

# Name, quarter-note pulse, swing delay in eighths, three lead colours,
# accompaniment, two alternating arp and drum patterns, chords and tune.
# The last eight bars answer the first phrase with different orchestration.
PIECES = [
    ("window", 72, .00, ("harp", "wind", "felt"), "harp",
     "0.1.3... 0..12..3", "", "AFDE BDEA DCFE BDEA",
     "A.E.c.ba F...a..E D.F.a..b G...E... b.c.d..F a...F..D E..bGa.b a....... "
     "....Fa.e c...b..E Fa.c..a. b...E... F.b.d.cb a...E..D BEGb..d. c..ba..."),
    ("sprout", 86, .10, ("wood", "wind", "harp"), "pizz",
     "0..21.3. 0.1..2..", ".../../. x.././/.", "ADAE FDBE DAFG BDEA",
     "a..EF.a. ..b.a..F E..CE.ab b....... c..ac.e. d...a..F b.d..b.F E...Gb.. "
     "d..aF..a c.b.a..E F..ECA.. B..EG.b. d.c.b... a.F..E.D EGb..a.G a......."),
    ("belfry", 76, .00, ("glass", "felt", "wind"), "harp",
     "01.3.. 0.12.4", "", "DAFB DECA FDBC DEGA",
     "d..a.F E..ab. c..... b..Fa. d.c.a. b..G.. E..b.c a..... "
     "CF.a.c d..ed. b..F.B E..... F.a.ed b.G.E. bca.bG a....."),
    ("sundial", 103, .06, ("lute", "wind", "wood"), "harp",
     "0.21..32 012.3.41", "x../.x./ x./.x.//", "AEFD BDAE FCDG BDEA",
     "E.aca..E Gb.b..EG ac.e..c. d..aF... F..ba.F. DFa..da. c.b.a.E. b....... "
     "c..a.Fac e..b.G.. a..d.c.d b.E.G.b. d..b.Fb. a..FE.D. B.EGb..G a......."),
    ("nursery", 88, .04, ("wind", "wood", "lute"), "felt",
     "0..12. 0.13.2", "..//.. ...x./", "BDAE FDGE DAEB DBEA",
     "b.F.d. F..a.. E.ac.b G..E.. c.e.ca F..... B.E.Gb E..... "
     "a..DFa c..EC. b..EG. Fb.d.. Fa..d. b..Fd. bGa.bG a....."),
    ("tide", 69, .00, ("felt", "glass", "wind"), "harp",
     "0.123. 01.321", "", "FDEA BCFD BDAE FDGE",
     "C..F.. a...FD E.Gb.. a..... b..F.. E..c.b a..F.. D..... "
     "F.b.d. a...FE E..a.c b..... c..ac. d.a.F. E..b.. G....."),
    ("crown", 100, .00, ("wind", "lute", "glass"), "pizz",
     "0.102.13 01.20.21", "x..x../. x./x./x/", "FCDB DFGE BDAE DFGE",
     "F..CF.a. b..E..c. d..Fa.d. b....... a..DF.a. c..Ea.c. b.G..E.B E....... "
     "b.Fd..b. a.F.a.de c..EC.a. G..bE... F..a..d. c..aF.a. b.EG..b. E......."),
    ("thunderflower", 119, .00, ("lute", "wind", "felt"), "pizz",
     "010.21 01.320", "x./x./ x/xx./", "FDFE BCDE FDAC BDEG",
     "F.c.aF D.a..D F.a.ca EG.b.. b.d.bF Ec.b.. a.F.da b..... "
     "c..aF. d..aF. e.c.a. b..GE. F.b.d. dFa.d. b.G.b. E....."),
    ("dawn", 77, .00, ("felt", "wind", "glass"), "harp",
     "012.3... 0.1..32.", "", "ADEA FDGA BDFC BDEA",
     "A.E.c.ba D.F.a.de b..EGB.. a....... c.e.f..a d..a.F.. b.G.E..G a....... "
     "F.b.d.cb a...F... c..E.F.a b..E..b. d..b.a.F a..F..D. EGb..e.b a......."),
]


def synth_note(timbre, step, frames, rng):
    """Single dry note. Inharmonic partials, soundboard, hammer and breath."""
    t = np.arange(frames) / SCORE_RATE
    hz = 220 * 2 ** (step / 12)
    ph = 2*np.pi*hz*t
    air = rng.standard_normal(frames)
    texture = np.diff(air, prepend=0)
    if timbre == "wind":
        # A breath starts slightly under pitch, vibrato blooms after the attack.
        ph += .58*np.exp(-30*t) + .24*np.sin(32*t)*(1-np.exp(-6*t))
        pipe = np.sin(ph) + .16*np.sin(2*ph+.42) + .081*np.sin(3*ph+.12)
        breath = np.convolve(air, [.2, .5, .55, .25, -.2, -.5, -.55, -.25], "same")
        note = (.50*pipe + .012*breath) * (.78 + .22*np.sin(4*t))
        note *= (1 - np.exp(-27*t))**2 * np.minimum(1, (t[-1]-t)/.155)**1.4
        return note
    if timbre == "brush":
        return .25*texture * (1-np.exp(-500*t)) * np.exp(-39*t)
    if timbre == "drum":
        ph += 3*(1-np.exp(-86*t))
        note = np.sin(ph) + .46*np.sin(1.59*ph) + .19*np.sin(2.16*ph)
        return (.84*note*np.exp(-16*t) + .13*air*np.exp(-46*t))*(1-np.exp(-330*t))

    # Each partial has independent damping. Vary attack shapes for plucked,
    # felted and mallet instruments, shorten the highest strings naturally.
    decay, onset, partials = {
        "wood": (.29, .003, ((1, 1, 1), (4.01, .22, 4.7), (9.31, .12, 8))),
        "glass": (.68, .009, ((1, .63, 1), (1.002, .32, .94), (2.71, .15, 2), (5.17, .08, 3))),
        "pizz": (.16, .005, ((1, .9, 1), (2, .57, 1.6), (3, .46, 1.4), (5, .28, 2.7), (7, .14, 3))),
        "lute": (.31, .004, ((1, .84, 1), (1.003, .26, 1), (2, .46, 1.5), (3, .3, 1.3),
                              (4.01, .21, 2.4), (6.02, .13, 3.1), (8, .075, 3.6))),
        "felt": (.59, .012, ((1, .6, 1), (.998, .38, 1.2), (2.003, .36, 1.5),
                              (3.01, .11, 1.7), (4.015, .07, 2.5))),
        "harp": (.45, .006, ((1, .97, 1), (2.001, .33, 1.45), (3.006, .19, 2.2), (5.01, .07, 3.5))),
    }[timbre]
    decay *= (440/hz)**.35
    note = .062*air*np.exp(-120*t)
    for ratio, gain, damping in partials:
        note += gain*np.sin(ph*ratio)*np.exp((-damping/decay)*t)
    return note * (1-np.exp(-t/onset)) * np.minimum(1, (t[-1]-t)/.08)


def score(piece, number):
    name, bpm, swing, leads, harp, strings, pulse, chords, tune = piece
    beat = 30/bpm
    tune = tune.split()
    chords = chords.replace(" ", "")
    width = len(tune[0])
    assert len(tune) == len(chords) == 16 and all(len(bar) == width for bar in tune), name
    assert all(len(bar) == width for bar in (strings+" "+pulse).split()), name
    rng = np.random.default_rng(4110+number)
    cache = {}
    frames = round(24*width*beat*SCORE_RATE)
    mix = np.zeros((frames, 2))

    def strike(tone, pitch, at, level, pan, sustain=1):
        # Reuse notes offline, but let each attack fall just to one side of the pulse.
        length = {"wind": min(1.54, sustain*beat*.97), "pizz": 1.18, "drum": .55,
                  "brush": .24, "wood": 1.91}.get(tone, 3.32)
        key = (tone, pitch, round(length*SCORE_RATE))
        if key not in cache:
            cache[key] = synth_note(*key, rng)
        wave = cache[key]
        start = round((at*beat + rng.uniform(.002, .024))*SCORE_RATE)
        level *= rng.uniform(.88, 1.04) * 2**(-max(0, pitch-8)/42)
        angle = (1 + pan + rng.uniform(-.07, .07))*np.pi/4
        for channel, gain in enumerate((np.cos(angle), np.sin(angle))):
            tail = min(len(wave), frames-start)
            mix[start:start+tail, channel] += wave[:tail] * (level*gain)
            if tail < len(wave):
                mix[:len(wave)-tail, channel] += wave[tail:] * (level*gain)

    for bar in range(24):
        part = bar//8
        chord = CHORDS[chords[bar % 16]]
        melody = tune[bar % 16]
        leader = leads[part]
        arp = strings.split()[(bar+part) % 2]
        rhythm = pulse.split()[(bar+part) % 2] if pulse else ""
        for i, letter in enumerate(melody):
            when = bar*width + i + swing*(i % 2)
            if letter != ".":
                hold = 1
                while i+hold < width and melody[i+hold]==".":
                    hold += 1
                strike(leader, NOTES[letter], when, .68 if i else .77, -.1, hold)
                if part == 2 and hold >= 3 and NOTES[letter] >= 12:
                    strike("harp", NOTES[letter]-12, when+.06, .30, .39)
            # Let the phrases breathe. The tiny high answer enters in verse two.
            if bar % 8 == 7 and i > 1:
                continue
            if arp[i] != ".":
                step = chord[int(arp[i])]
                strike(harp, step, when, .42 if i == 0 else .30, .37)
            if part and bar % 2 and i in (width-3, width-2):
                strike("glass" if leader != "glass" else "wood", chord[4+i-(width-3)],
                       when+.08, .20, -.54)
            if part == 2 and i == width//2:
                strike("felt", chord[2], when, .25, -.42)
                strike("felt", chord[3], when+.07, .22, -.39)
            if rhythm and (bar >= 2 or name in ("crown", "thunderflower")):
                if rhythm[i] == "x":
                    strike("drum", -7 if i == 0 else -2, when, .42 if i == 0 else .27, -.29)
                if rhythm[i] == "/":
                    strike("brush", 0, when, .23, .48)

    # Circular convolution carries the room tail over the loop seam.
    # No sustained bass or drone. Roll off even the hand-drum transients.
    freq = np.fft.rfftfreq(frames, 1/SCORE_RATE)
    t = np.arange(SCORE_RATE*2)/SCORE_RATE
    mono = np.fft.rfft(mix.mean(axis=1))
    rolloff = 1/np.sqrt(1 + (116/np.maximum(freq, .01))**16)
    for channel in (0, 1):
        room = rng.standard_normal(len(t))*np.exp(-4.6*t)
        room[:round(.059*SCORE_RATE)] = 0
        room *= .6/np.linalg.norm(room)
        room[round((.037+.016*channel)*SCORE_RATE)] = .19
        room[round((.114-.023*channel)*SCORE_RATE)] = -.13
        wet = mono * np.fft.rfft(room, frames) / (1 + (freq/3600)**2)
        mix[:, channel] = np.fft.irfft((np.fft.rfft(mix[:, channel])+wet)*rolloff, frames)
    # Leave space for the cue on the other player and the real-time effects.
    mix *= min(.67/np.max(np.abs(mix)), .069/np.mean(mix**2)**.5)
    return mix


def render_score(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for number, piece in enumerate(PIECES):
        name = piece[0]
        stereo = score(piece, number)
        path = folder / (name+".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2",
                        "-ar", str(SCORE_RATE), "-i", "pipe:0", "-map_metadata", "-1",
                        "-c:a", "libvorbis", "-q:a", "3", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", str(path)],
                       input=stereo.astype("<f4").tobytes(), check=True)
        print(f"{name:16s} {len(stereo)/SCORE_RATE:6.2f}s {path.stat().st_size:7d} bytes", flush=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    group = cli.add_mutually_exclusive_group()
    group.add_argument("--score", type=Path, nargs="?", const=OUT.parent/"score",
                       help="render music only (requires FFmpeg with libvorbis)")
    group.add_argument("--signals", type=Path, nargs="?", const=OUT.parent/"signals",
                       help="render interaction cues only")
    args = cli.parse_args()
    if args.score:
        render_score(args.score)
    elif args.signals:
        render_signals(args.signals)
    else:
        render_all()
