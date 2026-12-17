"""Rebuild the sky whale cues with Python, NumPy and FFmpeg/libvorbis."""
from pathlib import Path
import subprocess

import numpy as np

from render_return_audio import RATE, drops, grains, mode, rng, rustle

OUT = Path(__file__).resolve().parents[1] / "assets" / "return" / "whale"
TAU = np.pi * 2


def times(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def smooth(u):
    u = np.clip(u, 0, 1)
    return u * u * (3 - 2 * u)


def call(seconds, base, gain, grit):
    """Two linked bends with moving vowel and a slowly beating undertone."""
    t = times(seconds)
    u = t / seconds
    breath = smooth(u / .21) * smooth((1-u) / .38)
    bend = .73 + .59*smooth(u/.39) - .36*smooth((u-.35)/.32)
    bend += .105*smooth((u-.62)/.12) - .39*smooth((u-.75)/.25)
    bend *= 1 + .013*np.sin(26*t + 1.8*np.sin(5.1*t)) + .007*np.sin(15*t)
    phase = TAU*np.cumsum(base*bend) / RATE
    phase += grit * (.18*np.sin(.51*phase) + .11*np.sin(52*t + 2*np.sin(12*t)))
    mouth = smooth(u/.5) * smooth((.91-u)/.39)
    voice = .4*np.sin(.5*phase) + .53*np.sin(phase)
    for k in range(2, 13):
        vowel = np.exp(-((k*bend - (2.1 + mouth*1.6)) / 1.32)**2)
        weight = (2.05*vowel + grit*.35 + .08) / k
        voice += weight*np.sin(phase*k + np.sin(t*5+k)*.24)
    voice *= 1 + grit*(.12*np.sin(76*t) + .09*np.sin(92*t + np.sin(17*t)))
    return gain * breath * voice


def cry(seconds, base, gain):
    """Airy upper register. Slide up into the fifth, break, fall back."""
    t = times(seconds)
    u = t / seconds
    throat = smooth(u/.28) * smooth((1-u)/.48)
    pitch = .68 + .46*smooth(u/.15) - .24*smooth((u-.22)/.17)
    pitch += .59*smooth((u-.34)/.27) - .78*smooth((u-.63)/.32)
    pitch *= 1 + .014*np.sin(33*t + np.cos(8*t)) + .005*np.sin(61*t)
    flutter = rustle(.15, 16, 45, seconds)[:len(t)]
    phase = TAU*np.cumsum(base*pitch) / RATE + flutter
    tone = np.sin(phase) + .19*np.sin(phase*2 + 1.) + .13*np.sin(phase*3)
    throat *= .63 + .37*smooth((u-.31)/.22)
    return gain * throat * (1 + flutter) * tone


class Cue:
    def __init__(self, seconds):
        self.mix = np.zeros((round(RATE * seconds), 2))

    def add(self, at, layer, pan=0.):
        start = round(at * RATE)
        dest = self.mix[start:start+len(layer)]
        if isinstance(pan, tuple):
            pan = np.linspace(*pan, len(dest))
        angle = np.pi/4 * (1+pan)
        dest[:, 0] += layer[:len(dest)] * np.cos(angle)
        dest[:, 1] += layer[:len(dest)] * np.sin(angle)

    def wind(self, at, rise, decay, gain, low, high, pan):
        # Wide, turbulent edges over a heavier centre. The hiss arrives last.
        t = times(rise + decay)
        amp = smooth(t/rise) * smooth((rise+decay-t)/decay)
        for side in (-1, 1):
            body = rustle(1., low, high, rise+decay)[:len(t)]
            air = rustle(1., high, 4400, rise+decay)[:len(t)]
            air *= .16 * amp**2 * (1 + .22*np.sin(51*t+side))
            self.add(at, (body+air) * amp * gain * np.exp(t/(rise+decay)),
                     tuple(p+.33*side for p in pan))

    def spray(self, at, seconds, gain, count):
        for delay, layer in drops(count, seconds, gain):
            self.add(at+delay, layer, rng.uniform(-.48, .48))

    def save(self, name, peak, space):
        # Diffuse reflections with unequal first echoes off the other islands.
        # Zero-pad the convolution so no reverb leaks into the attack.
        frames = len(self.mix)
        length = 1 << (frames+RATE*2).bit_length()
        freq = np.fft.rfftfreq(length, 1/RATE)
        dry = np.fft.rfft(self.mix.mean(axis=1), length)
        t = times(2)
        for channel in (0, 1):
            sky = rng.normal(size=len(t))*np.exp(-3.65*t)*smooth((t-.05)/.12)
            sky /= np.linalg.norm(sky)
            sky[round((.157 + channel*.039)*RATE)] = .58
            sky[round((.372 - channel*.056)*RATE)] = -.27
            wet = dry*np.fft.rfft(sky, length) / (1 + (freq/1850)**2)
            signal = np.fft.rfft(self.mix[:, channel], length) + wet*space
            signal *= 1 / np.sqrt(1 + (36/np.maximum(freq, .1))**12)
            self.mix[:, channel] = np.fft.irfft(signal)[:frames]
        self.mix[:128] *= np.linspace(0, 1, 128)[:, None]
        self.mix[-8820:] *= np.linspace(1, 0, 8820)[:, None]
        pcm = np.tanh(1.3*self.mix)
        pcm *= peak / np.max(np.abs(pcm))
        path = OUT / (name + ".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2",
                        "-ar", str(RATE), "-i", "pipe:0", "-map_metadata", "-1",
                        "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", str(path)],
                       input=pcm.astype("<f4").tobytes(), check=True)
        print(f"{name}: {frames/RATE:.2f}s, RMS {np.mean(pcm**2)**.5:.3f}, peak {peak}")


def shadow(distant=False):
    cue = Cue(4.4)
    cue.wind(0, .54, 2.45, .05, 42, 139, (.37, -.5))
    cue.add(.13, call(3.21, 111., .16, .29), (.23, -.45))
    cue.add(.23, cry(2.94, 401., .083), (.09, -.38))
    if not distant:
        for delay, layer in grains(24, .69, .031, 1160, 5400):
            cue.add(delay, layer, .54 - delay*1.6)
        cue.add(.08, mode(.17, 114, 44, .47, .12, .09))
        cue.wind(1.45, 1.28, 1.39, .061, 48, 195, (-.12, -.58))
    cue.save("echo" if distant else "shadow", .099 if distant else .167, .69)


def dive():
    cue = Cue(4.31)
    cue.wind(0, 1.22, 1.26, .12, 49, 283, (.12, -.46))
    cue.add(1.1, mode(.35, 162, 51, .29, .094, .04), -.22)
    cue.add(.73, call(3.13, 74., .28, 1.12), (-.57, .13))
    cue.add(.79, cry(2.45, 271., .092), (-.49, .15))
    cue.wind(1.46, 2.18, .46, .218, 48, 490, (-.51, .24))
    cue.wind(2.84, .93, .26, .083, 420, 1520, (-.43, .49))
    # Wet stretch and a tiny rising chirp as the drop tears loose, then a gap.
    cue.add(3.63, mode(.24, 117, 549, .156, .22, .074))
    cue.add(3.89, mode(.42, 418, 1253, .04, .022))
    cue.spray(3.901, .114, .15, 23)
    cue.save("dive", .375, .17)


def jaws():
    cue = Cue(4.03)
    cue.add(0, mode(.63, 225, 59, .25, .033))
    cue.add(.014, mode(.29, 91, 44, .37, .1))
    cue.add(.003, rustle(.22, 175, 1309, .042))
    cue.add(.031, rustle(.139, 280, 3380, .037))
    cue.spray(.008, .135, .12, 17)
    cue.wind(.24, .62, 1.85, .119, 56, 263, (-.31, .49))
    cue.add(.41, call(2.85, 92., .132, .58), (.12, .55))
    cue.add(.59, cry(2.3, 322., .081), (.06, .48))
    cue.wind(1.38, .56, 1.4, .061, 50, 619, (.22, .56))
    cue.save("jaws", .46, .36)


def fall():
    cue = Cue(3.4)
    cue.wind(0, 2.8, .59, .115, 145, 891, (.28, -.16))
    for i, at in enumerate((.45, 1.52, 2.37, 3.01)):
        side = (-1)**i
        cue.wind(at, .21, .18, .052, 401, 1870, (.3*side, -.32*side))
        cue.add(at+.18, mode(.08, 613-57*i, 917-80*i, .044, .034), .24*side)
    cue.save("fall", .106, .09)
    cue = Cue(1.08)
    cue.add(.002, mode(.43, 272, 88, .068, .025))
    cue.add(.029, mode(.24, 375, 804, .063, .035))
    cue.add(.113, mode(.12, 625, 1127, .049, .03))
    cue.add(0, rustle(.147, 153, 2225, .033))
    cue.spray(.011, .28, .102, 27)
    cue.save("drop", .27, .16)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    shadow()
    dive()
    jaws()
    fall()
    shadow(distant=True)
