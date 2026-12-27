# Hosted native ledger regression, exact owner 83362f4fa230506856f134257d9965100212a708.
# Run in a fresh dot-only branch checkout on the existing pinned Godot 4.6 CI setup.
# Existing source root + content sibling retained intentionally (no stage.py, no photos).
set -euo pipefail
test "$(git merge-base HEAD 83362f4fa230506856f134257d9965100212a708)" = 83362f4fa230506856f134257d9965100212a708
stage="$(mktemp -d "${RUNNER_TEMP:-/tmp}/ledger-native.XXXXXX")"
on_exit() {
 local rc=$?
 trap - EXIT
 if ((rc != 0)); then
  for f in "$stage/import.log" "$stage/witness.log"; do
   if [[ -f "$f" ]]; then
    printf '\n--- %s ---\n' "$f"
    grep -nE 'SCRIPT ERROR|Parse Error|ERROR:|LEDGER_TOUCH_WITNESS' "$f" || true
    tail -n 120 "$f"
   fi
  done
 fi
 exit "$rc"
}
trap on_exit EXIT
export LEDGER_STAGE="$stage"
mkdir "$stage/src" "$stage/content"
cp -a src/. "$stage/src/"
cp -a content/. "$stage/content/"
test ! -e "$stage/src/beta"
cp -a tools/beta/ui "$stage/src/beta"
python - <<'PY'
import hashlib,importlib.util,os,wave
from pathlib import Path
import numpy as np
source=Path("tools/beta/foley.py")
spec=importlib.util.spec_from_file_location("exact_foley",source)
foley=importlib.util.module_from_spec(spec);spec.loader.exec_module(foley)
folder=Path(os.environ["LEDGER_STAGE"])/"src/beta/sound"
folder.mkdir()
# Exact preexisting user-authorized original PCM source effects, no external audio.
# Only these two are used by the real desk host and courier dispatch setup.
for name in ("click","loot"):
    x,peak=foley.render(name)
    samples=np.rint(x*(peak*32767/np.max(np.abs(x)))).astype("<i2")
    file=folder/(name+".wav")
    with wave.open(str(file),"wb") as out:
        out.setparams((1,2,foley.RATE,0,"NONE","not compressed"))
        out.writeframes(samples.tobytes())
    print(name,hashlib.sha256(file.read_bytes()).hexdigest(),len(samples))
PY
export XDG_DATA_HOME="$stage/data" XDG_CACHE_HOME="$stage/cache" XDG_CONFIG_HOME="$stage/config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
godot --version
echo "IMPORT start"
timeout 180s godot --headless --path "$stage/src" --import > "$stage/import.log" 2>&1
echo "IMPORT complete; WITNESS start"
timeout 180s godot --headless --path "$stage/src" --script res://beta/ledger_touch_witness.gd > "$stage/witness.log" 2>&1
cat "$stage/witness.log"
grep -Fqx 'LEDGER_TOUCH_WITNESS PASS 36/36' "$stage/witness.log"
if grep -E 'SCRIPT ERROR|Parse Error|ERROR:' "$stage/witness.log"; then exit 1; fi
sha256sum "$stage"/{import,witness}.log
# Preserve logs as CI artifact (always); no model/audio binaries in Git.
# Run existing root tools/verify.sh separately (unmodified).
