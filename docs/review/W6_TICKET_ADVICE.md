# W6 Ticket salvage advice

Pinned W6 d925eb85; existing five source-backed salvage locations cover all six crafting resources. This one optional dialogue reply adds no quest state, reward, resource or new UI. The real Dialogue Manager and Ticket menu were exercised at level 1 and level 2; no inventory, progression, merchant or quest mutation. Godot 4.6 native full suite 163/0 and strict save, schema, UV, budget and unchanged render-input evidence passed. Native dialogue canary 23/23:

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

PASS actual main scene and Game
PASS live Dialogue Manager resource compiled
PASS unmodified level-one fixture
PASS Ticket menu -> existing advice route
PASS level-one existing guards and candidate option
PASS choose existing crossing reply
PASS existing crossing line ready
PASS unchanged crossing text
PASS unchanged crossing END
PASS crossing did not mutate game state
PASS reopen live advice
PASS select new salvage advice
PASS new terminal line ready
PASS exact advice and only Leave
PASS new advice END returns to game
PASS new advice no inventory/progress/quest changes
PASS existing level-two guard fixture
PASS level-two advice route
PASS all previous choices and guarded option retained
PASS choose original guarded reply
PASS original guarded line remains
PASS guarded cue END
PASS guarded dialogue did not mutate state
PASS_R046_NATIVE_TICKET_ADVICE checks=23
```
