"""Bake original PCM effects into a staged Godot project. Requires NumPy."""

import argparse
import hashlib
import json
from pathlib import Path
import wave

import numpy as np


RATE = 24000
TAU = 2 * np.pi


def clock(seconds):
    return np.arange(round(RATE * seconds)) / RATE


def band(rng, t, low, high):
    """Periodic filtered air or friction noise with unit RMS."""
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    spectrum = np.fft.rfft(rng.standard_normal(len(t)))
    spectrum *= (1 - np.exp(-(f / low) ** 4)) * np.exp(-(f / high) ** 4)
    x = np.fft.irfft(spectrum, n=len(t))
    return x / x.std()


def envelope(t, decay, attack=.0006):
    return -np.expm1(-t / attack) * np.exp(-t / decay)


STATIONS = ["mission","river_walk","capitol","stockyards","dealey"]


def station(id, rng):
    # Seamless local field beds with intermittent one-shot details.
    t = clock(19)
    phase = TAU*t/19
    x = .018*band(rng,t,64,270)*(.6+.27*np.sin(3*phase))
    def strike(at, frequency, decay, gain, spread):
        u = np.maximum(0,t-at)
        partial = sum(np.sin(TAU*frequency*u*f)/f for f in (1,1.61,2.91,4.24))
        x[:] += gain*(partial+spread*rng.normal(size=len(t)))*envelope(u,decay)
    if id == "mission":
        # A loose bell in the crosswind. Slowly beating inharmonic overtones.
        for at in (1.6,10.1,10.86):
            strike(at,364,1.2,.14,.006)
            strike(at+.002,362,.96,.11,.008)
    elif id == "river_walk":
        x += band(rng,t,350,3300)*(.052+.025*np.sin(11*phase)+.008*np.sin(61*phase))
        for at in rng.uniform(.25,18,44):
            strike(at,rng.uniform(400,1050),.019,.042,.2)
    elif id == "stockyards":
        for at in (1.3,6.8,10.1,15.6):
            for j in range(5):
                strike(at+j*.088,rng.uniform(900,1140),.045,.08,.19)
    elif id == "capitol":
        for at in (1.9,6.55,13.54):
            u = np.maximum(t-at,0)
            x += band(rng,t,600,2500)*envelope(u,.3)*.18
            strike(at,707,.048,.15,.05)
            strike(at+.63,321,.037,.24,.16)
    else:
        x += .08*band(rng,t,29,65)*(.5+.44*np.sin(5*phase))
        for at in rng.uniform(.1,18.9,115):
            strike(at,1770,.0015,.13,.4)
    return x,.18


def render(name):
    # Key each generator independently so manifest ordering cannot change the sound.
    rng = np.random.default_rng(list(name.encode()))
    if name in STATIONS:
        return station(name,rng)
    if name == 'wind':
        t = clock(16)
        p = TAU * t / 16
        gust = .6 + .18 * np.sin(3*p) + .12 * np.cos(5*p) + .07 * np.sin(11*p)
        x = gust * band(rng, t, 65, 400)
        x += gust**2 * .4 * band(rng, t, 360, 1450)
        return x, .083

    if name == 'engine':
        t = clock(5)
        p = TAU * t / 5
        # Uneven combustion pulses, with periodic drift in the crankshaft speed.
        shaft = 69*p + .47*np.sin(3*p) + .11*np.sin(8*p)
        pulse = (.5 + .5*np.cos(4*shaft))**7
        x = np.sin(4*shaft) + .35*np.sin(8*shaft) + .34*np.sin(2*shaft)
        x += (.2 + pulse) * band(rng, t, 100, 610)
        x += .14*pulse * band(rng, t, 850, 2400)
        return x, .19

    x = np.zeros(3 * RATE)
    end = 0

    def add(offset, sound):
        nonlocal end
        start = round(offset * RATE)
        end = max(end, start + len(sound))
        x[start:start+len(sound)] += sound

    def scrape(offset, decay, low, high, gain, attack=.001):
        t = clock(decay * 6)
        add(offset, gain * band(rng, t, low, high) * envelope(t, decay, attack))

    def knock(offset, hz, decay, gain, drop=.3):
        t = clock(decay * 6)
        phase = hz * (t + drop * .009 * (1 - np.exp(-t / .009)))
        add(offset, gain * np.sin(TAU * phase) * envelope(t, decay))

    def latch(offset, hz, gain):
        scrape(offset, .006, 800, 7500, gain * .45)
        knock(offset, hz, .014, gain, .07)
        knock(offset, hz * 2.84, .019, gain * .26, .01)
        knock(offset+.002, hz * .31, .023, gain * .6)

    peak = .53
    if name == 'combat.gunshot':
        scrape(0, .013, 440, 9200, 1.25, .00015)
        knock(.001, 79, .045, 1.55, 2.6)
        scrape(.003, .062, 90, 1100, .89)
        # Scattered reflections followed by a small mechanical return.
        for delay, weight in [(.046, .35), (.121, .21), (.205, .12)]:
            scrape(delay, .093, 120, 2300, weight, .005)
        latch(.089, 1450, .25)
        peak = .77
    elif name == 'combat.reload':
        latch(0, 1010, .75)
        scrape(.03, .085, 315, 3100, .21, .028)
        latch(.155, 740, .45)
        scrape(.34, .069, 640, 2800, .24, .017)
        latch(.452, 550, 1)
        knock(.46, 124, .033, .71)
        scrape(.668, .035, 920, 5100, .26)
        latch(.702, 1190, .68)
        latch(.814, 650, .95)
    elif name == 'combat.hit_confirm':
        knock(0, 158, .025, .91, 1.4)
        scrape(0, .017, 230, 3350, .62)
        latch(.009, 1090, .51)
    elif name == 'build.snap':
        knock(0, 104, .062, 1.1, .67)
        scrape(0, .041, 65, 1310, .46)
        latch(.026, 382, .86)
        latch(.117, 1015, .37)
    elif name == 'combat.turret_spinup':
        latch(0, 425, .8)
        t = clock(.86)
        ramp = np.sin(np.pi*t/.86)**.6
        phase = TAU * (45*t + 153*t*t)
        add(.043, ramp * (.42*np.sin(phase) + .13*np.sin(phase*4)
                          + .18*band(rng, t, 220, 1400)))
        latch(.835, 728, .65)
    elif name == 'locomotive.no6.steam_hiss':
        latch(0, 420, .5)
        scrape(.041, .47, 850, 6250, .52, .048)
        scrape(.056, .34, 155, 820, .43, .083)
    elif name.startswith('footstep.'):
        knock(0, 94, .042, .92, .87)
        scrape(.007, .036, 74, 510, .42)
        scrape(.078, .028, 240, 1160, .19, .009)
        if name == 'footstep.metal':
            knock(.007, 362, .094, .29, .01)
            knock(.009, 827, .076, .13, .01)
        elif name == 'footstep.caliche':
            for offset in rng.uniform(.005, .155, 22):
                scrape(offset, .006, 480, 4900, rng.uniform(.06, .2))
    elif name in ('trade.cap', 'loot'):
        if name == 'loot':
            scrape(0, .082, 205, 1800, .25, .017)
        for offset, gain in [(.023, .8), (.089, .54), (.134, .3)]:
            latch(offset, 1450, gain)
            knock(offset, 3217, .047, gain * .25, 0)
    elif name == 'combat.enemy_shot':
        # Somebody else's rifle, some way off: a crack, then the body of it.
        scrape(0, .05, 700, 7200, .95, .001)
        knock(.002, 118, .09, .8, .6)
        scrape(.03, .3, 120, 900, .3, .01)
    elif name == 'click':
        latch(0, 810, .55)
        latch(.023, 422, .33)
        peak = .115
    else:
        raise ValueError(f'No synthesis recipe for {name}')

    x = np.tanh(x[:end])
    x[-240:] *= np.linspace(1, 0, 240)
    return x, peak


def bake(root):
    manifest = root / 'content/audio/sfx_manifest.json'
    original = Path(__file__).resolve().parents[2] / 'content/audio/sfx_manifest.json'
    if manifest.resolve() == original.resolve():
        raise ValueError('Run against a staged project with a copied manifest.')
    data = json.loads(manifest.read_text(encoding='utf8'))
    folder = root / 'beta/sound'
    folder.mkdir(parents=True, exist_ok=True)
    for name in [s['id'] for s in data['assets']] + ['click', 'wind', 'engine', 'loot'] + STATIONS:
        x, peak = render(name)
        samples = np.rint(x * (peak * 32767 / np.max(np.abs(x)))).astype('<i2')
        with wave.open(str(folder / f'{name}.wav'), 'wb') as output:
            output.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
            output.writeframes(samples.tobytes())

    for slot in data['assets']:
        file = folder / (slot['id'] + '.wav')
        slot['asset']['local_path'] = 'res://beta/sound/' + file.name
        slot['asset']['sha256'] = hashlib.sha256(file.read_bytes()).hexdigest()
        slot['status'] = 'SYNTHESIZED'
        slot['variant_count'] = 1
    data['status'] = 'SYNTHESIZED'
    manifest.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf8')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('staged_src', type=Path)
    bake(parser.parse_args().staged_src)
