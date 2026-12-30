"""The desktop mix, kept separate from the optional full archive and its licensed tracks."""
import json
from pathlib import Path

BOOK = json.loads((Path(__file__).resolve().parents[2] / 'asset-pipeline/audio_recipe.json').read_text())
PACKS = BOOK['packs']

# The original pages added collision suffixes to some of the filenames.
ALIASES = {
    'troll-roars.ogg': 'troll-roars_0.ogg',
    'troll-idle-noises.ogg': 'troll-idle-noises_0.ogg',
    'siren.mp3': 'siren_0.mp3',
    'crickets-oneloop.mp3': 'crickets_1.mp3',
    'gregor_quendel_-_free_thunder_ambience_-_mp3.mp3': 'gregor_quendel_-_free_thunder_ambience_-_mp3_0.mp3',
}
EXCLUDE = {'fps-placeholder-sounds', 'rpg-sound-pack', 'frequency-static-sound-effects'}
COMMON = set("""
shot.rifle shot.shotgun shot.laser shot.laser_small shot.distant shot.sniper
gun.reload impact.flesh impact.metal impact.dirt impact.wood impact.glass
explosion.small explosion.big explosion.distant
engine.idle engine.low engine.mid engine.high engine.buggy engine.start engine.stop
vehicle.boost vehicle.boost_loop vehicle.crash vehicle.scrape vehicle.door vehicle.horn
train.whistle steam.hiss machine.press machine.hum machine.works alarm.short bell.hand speaker.click
ambience.night wind.gust thunder.far thunder.near
door.rail door.metal_open door.metal_close door.wood_open door.wood_close
caps paper pickup pickup.metal work.hammer work.wrench
ui.tick ui.click ui.confirm ui.back ui.error
""".split())

LEVELS = {
    'ambience.night': -5, 'train.whistle': -5, 'steam.hiss': -7, 'thunder.near': 3,
    'shot.rifle': -1, 'shot.shotgun': -1, 'shot.laser': -1, 'shot.laser_small': -2,
    'impact.metal': -5, 'engine.mid': -5, 'engine.high': -4,
    'step.gravel': -11, 'step.metal': -11, 'step.wood': -12, 'step.concrete': -12, 'step.sand': -13,
}
SOUND = 'Sound'
MECH = 'jc-sounds-mechanical-pack-vol-1:Single_Mechanical Pack Vol 1_'
METAL = '100-cc0-metal-and-wood-sfx:'
SWITCH = '100-cc0-sfx-2:sfx100v2_'
GEAR = '50-rpg-sound-effects:'


def permitted(source):
    slug = source.partition(':')[0]
    return slug not in EXCLUDE and PACKS[slug].get('licence') in ('CC0 1.0', 'CC-BY 3.0', 'CC-BY 4.0')


def library():
    output = {}
    for name, entry in BOOK['sounds'].items():
        if name not in COMMON and name.split('.')[0] not in ('step','creature','ghoul','mutant','human','robot'):
            continue
        takes = [s for s in entry['from'] if permitted(s)]
        if not takes:
            continue
        if name.startswith(('human.', 'ghoul.', 'mutant.', 'creature.', 'robot.', 'pickup', 'ui.')):
            takes = takes[:3]
        output[name] = {**entry, 'from': takes, 'gain': LEVELS.get(name, entry['gain'])}

    def add(name, gain, sources, **params):
        output[name] = {'from':sources, 'gain':gain, **params}

    for tag, file, db, seam in [('wind','caliche',-5,2.1), ('rain','downpour',-3,2.0),
                                ('shelter','eaves',-4,1.45), ('front','outflow',-2,1.9)]:
        add('ambience.'+tag, db, [f'{SOUND}:{file}.wav'], loop=True, bus='Ambience',
            channels=2, seam=seam, highpass=43 if tag in ('rain','shelter') else 30)
    # Natural variations are separated by clear rests. Omit a noisy sniff and a throat catch.
    add('body.exertion',-17,[SOUND+':exertion.wav@'+s for s in ('0+1.57','1.64+1.55','5.87+1.47','7.44+1.54','9.03+1.37')], spread=.025, fade=.075)
    add('body.canvas',-21,[GEAR+f'cloth{i}.ogg' for i in (1,2,3,4)])
    add('body.strap',-19,[GEAR+f'beltHandle{i}.ogg' for i in (1,2)])
    add('step.wet',-13,['footsteps:water/%d.ogg'%i for i in range(5)],reach=26)
    add('step.splash',-9,[SWITCH+f'footstep_wet_{i:02d}.ogg' for i in (1,2,3)],reach=27)
    add('bell.big',-1,[SOUND+':crossing.wav'],reach=232,spread=.014,low=7600)
    add('siren.raid',-8,[SOUND+':claxon.wav'],reach=244,spread=.02,low=4500)
    add('grid.toggle',-6,[MECH+f'Lock Mechanism_Lock_{i:02d}.wav' for i in (1,2)],reach=49)
    add('grid.breaker',-4,[MECH+f'Large Mechanical Press Hit_{i:02d}.wav' for i in (1,2,3)],reach=68)
    add('grid.relay',-12,[SWITCH+f'switch_{i:02d}.ogg' for i in (1,2)],reach=38)
    add('yard.shudder',-13,[METAL+f'metal_sheet_{i:02d}.ogg' for i in (2,4,5)],reach=69,bus='Ambience')
    add('yard.creak',-11,[GEAR+f'creak{i}.ogg' for i in (1,2,3)],reach=35,bus='Ambience')
    add('gun.empty',-13,['metal-interactions:metal_button_press1.wav','metal-interactions:metal_button_press2.wav'])
    add('gun.release',-10,[MECH+f'Misc Mechanical Device Lock_Open_{i:02d}.wav' for i in (1,2)])
    add('gun.seat',-7,[MECH+f'Misc Mechanical Device Lock_Close_{i:02d}.wav' for i in (1,2,3)])
    add('thunder.crack',1,[SOUND+':return_stroke.wav@0+3.26'],reach=182,spread=.028,highpass=42,fade=.77)
    add('drive.clutch',-14,[MECH+f'Misc Mechanical Device Lock_Close_{i:02d}.wav' for i in (2,3)],reach=25,low=1310)
    add('drive.spray',-7,[SOUND+':downpour.wav@5.9+7.2'],loop=True,reach=30,seam=1.65,highpass=256)
    add('drive.fan',-8,[SOUND+':outflow.wav@2+9.2'],loop=True,reach=41,seam=.81,low=1610,highpass=74)
    for cue, sample, level, distance in [('brass.fall','brass',-19,17),('impact.stone','spall',-6,54)]:
        takes = [f'{SOUND}:{sample}.wav@{span}' for span in ('0+2.13','2.13+2.18','4.31+2.24','6.55+2.05')]
        add(cue,level,takes,reach=distance,fade=.041,spread=.084)
    spans = ['0+1.87','2.23+1.8','4.4+2.05','6.64+1.96']
    add('birds.chack',-12,[f'{SOUND}:grackle.wav@{s}' for s in spans],reach=68,bus='Ambience',
        highpass=390,low=9500,spread=.083,fade=.05)
    for cue, db, at in [('leave',-6,0),('feet',-13,1),('flock',-5,2),('sweep',-3,3)]:
        add('birds.'+cue,db,[SOUND+':flush.wav@'+spans[at]],reach=41,bus='Ambience',
            highpass=91,spread=.094,fade=.22)
    output['engine.start']['from'] = output['engine.start']['from'][:1]
    add('shot.heavy',-1,output['shot.sniper']['from'][:3],reach=160)
    add('train.horn_far', -8, output['train.whistle']['from'],reach=620, low=1100,fade=.35)
    add('mutant.attack',-6,output['creature.large.attack']['from'][:2],reach=74)
    return output
