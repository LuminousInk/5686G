"""Recover articulation timings from local dialogue. Requires PocketSphinx and FFmpeg."""
from pathlib import Path
import argparse
import json
import re
import subprocess

from pocketsphinx import Decoder

ROOT = Path(__file__).resolve().parents[3] / "src" / "afterstorm"
# Names in this script that are absent from the bundled US English dictionary.
READINGS = {
    "boneyard": "B OW N Y AA R D",
    "boneyard's": "B OW N Y AA R D Z",
    "corridor's": "K AO R AH D ER Z",
    "fev": "EH F IY V IY",
    "handoff": "HH AE N D AO F",
    "hephaestus": "HH AH F EY S T IH S",
    "hoist's": "HH OY S T S",
    "sayit": "S EY IH T",
    "tanker's": "T AE NG K ER Z",
}


def spoken(words):
    text = words.lower().replace("’", "'").replace("no. 6", "number six")
    text = text.replace("4:10", "four ten").replace("6:40", "six forty").replace("3", "three")
    # Ticket elides the word break on the end of the Temple line.
    # Group the pronunciation so neither short final phone is dropped.
    text = re.sub(r"\bsay it(?=[.?!]?$)", "sayit", text)
    if re.search(r"\d", text):
        raise ValueError(f"Unexpanded number in {text}")
    return re.findall(r"[a-z]+(?:'[a-z]+)?", text)


def align(pcm, words, padding):
    # Use a separate decoder per take. Otherwise speaker adaptation can move
    # boundaries in the next recording and make a partial rebuild differ.
    decoder = Decoder(lm=None, loglevel="FATAL")
    for name, pronunciation in READINGS.items():
        decoder.add_word(name, pronunciation, False)
    for token in words:
        if decoder.lookup_word(token) is None:
            raise ValueError(f"Missing pronunciation for {token}")
    decoder.set_align_text(" ".join(words))
    silence = bytes(padding * 320)
    for second_pass in (False, True):
        if second_pass:
            decoder.set_alignment()
        decoder.start_utt()
        decoder.process_raw(silence + pcm + silence, no_search=False, full_utt=True)
        decoder.end_utt()
    sequence = []
    end = round(len(pcm) / 320)
    recognized = []
    for word in decoder.get_alignment():
        if not word.name.startswith("<"):
            recognized.append(word.name.split("(")[0])
        for phone in word:
            until = min(end, phone.start + phone.duration - padding)
            if until <= 0 or sequence and until <= sequence[-1][0]:
                continue
            sequence.append([until, phone.name])
    if recognized != words or not sequence or abs(sequence[-1][0] - end) > 4:
        raise RuntimeError("Incomplete word or phoneme path")
    return sequence


def solve(path, text, levels):
    pcm = subprocess.check_output([
        "ffmpeg", "-v", "error", "-threads", "1", "-i", str(path),
        "-f", "s16le", "-ac", "1", "-ar", "16000", "-",
    ])
    if abs(len(pcm) / 640 - len(levels)) > 1:
        raise ValueError("Rebuild the audio levels before recording new timings")
    # A short margin helps the decoder on hard edits at the start or end.
    for padding in (0, 12, 28):
        try:
            sequence = align(pcm, spoken(text), padding)
        except RuntimeError:
            continue
        start = 0
        missed = 0
        for until, sound in sequence:
            if sound == "SIL":
                missed += sum(value > 45 for value in levels[start//2:until//2])
            start = until
        if missed <= max(2, len(levels)*.04):
            return [len(levels), sequence]
    raise RuntimeError(f"{path.name} could not be aligned")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--voices", type=Path, default=ROOT / "dialogue")
    parser.add_argument("--target", type=Path, default=ROOT / "cast" / "phones.json")
    args = parser.parse_args()
    source = json.loads((args.voices / "index.json").read_text())
    result = {}
    for speaker in sorted(source):
        for text, (name, levels) in sorted(source[speaker].items(), key=lambda item: item[1][0]):
            if text in result:
                raise ValueError("Duplicate dialogue requires a speaker-specific record")
            timed = solve(args.voices / name, text, levels)
            print(name, len(timed[1]), "segments", flush=True)
            result[text] = timed
    rows = [json.dumps(key) + ":" + json.dumps(value, separators=(",", ":")) for key, value in result.items()]
    args.target.write_text("{\n" + ",\n".join(rows) + "\n}\n")
    print("Aligned", len(result), "lines")


if __name__ == "__main__":
    main()
