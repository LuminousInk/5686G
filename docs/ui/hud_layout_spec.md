# Ashfall / Lone Star — original HUD concept

Status: **design specification only**, not implemented. Reference target: readable restrained retro-industrial wasteland interface, not copying Fallout 4 artwork, typography, icons or sounds.

## Normal exploration (desktop 1920 × 1080)
```
+---------------------------------------------------------------+
|                       W  ·  N  ·  E                           |
|                                                               |
|                       world / focus                           |
|                                                               |
| HP [───────]                            AP [────]              |
|                                             AMMO 12 | 38      |
+---------------------------------------------------------------+
```
* Compass centered top, sparse ticks, one nearest marked objective or cardinal. Labels never occlude action focus.
* HP and AP at lower corners, bars plus accessible numeric readout when low, changing, or requested. Ammo is read-only representation of the existing fictional game state, hidden when not applicable.
* One compact contextual action label at center-low only when usable. Avoid repeated explanatory text. All HUD data binds to approved public runtime state; no gameplay state writes.

## Build mode
```
+---------------------------------------------------------------+
|                           BUILD                               |
|                                                               |
|                   world / placement preview                   |
|             [ icon wood  4/6 | icon caps  18/12 ]             |
|                 [Place]             [Cancel]                  |
+---------------------------------------------------------------+
```
Use existing build cost and validation results, not client-computed authority. Shortage shows minus/icon/text, not color alone. Hide normal ammo row during placement when irrelevant; keep vital HP/AP. Preview remains unchanged by HUD; present only valid/unavailable state from existing rules. Place/cancel through approved action interface. New costs are illustrative, not actual balance data.

## Trade
```
+---------------------------------------------------------------+
|                         TRADE                                 |
| YOU                 |                 TRADER                  |
| Item          qty   | Item            qty                     |
| [row]         1     | [row]           2                       |
|                                                               |
|  Offer total   18   |   Request total  12                     |
| [Back]                         [Review]                        |
+---------------------------------------------------------------+
```
Confirm explicit reviewed exchange before commit; clear buy/sell direction, current caps and totals persist. Empty and insufficient states are concise. Preserve current trade authority; no assumed gift, automatic purchase or invented price. Keyboard/controller focus order left list, right list, review, back. On mobile switch between two tabs with pinned totals, review and back.

## G-key lighting debug overlay
Dev-only, initially hidden; proposed G key toggles an overlay of **existing read-only** telemetry only: renderer name, active lighting preset, sun time/intensity if exposed, FPS/frame-time and missing-data dash. Only show fields actually provided by the approved renderer. G should not fire while typing, trading or in a modal; mobile debug button only in dev settings. No Astra rendering implementation, toggle/update of lighting, exposure or project inputs. No PII/build secrets.

## Responsive/accessibility gate
Use Godot CanvasLayer + Control/Containers, safe-area-aware anchoring, stretch and text scaling; conceptual names only. Verify 1920×1080, 1280×720, 390×844 and 320×844 portrait, 844×390 landscape; no overlapping status, clipping or obscured context. Min 44×44 logical touch target for actual actions, safe margin 12 logical units; decorative icons need no hit region. Text contrast ≥4.5:1 when possible, visible bars/state icons independent of color, optional reduced motion and independent SFX/mute. Test keyboard, controller and touch activation with same outcome; screenshot before/after same state. No active debug on release builds. Keep text short by default; expand via deliberate interaction. Mobile can collapse normal ammo/AP into small status pill if readout remains available. No invented binding or state when repo absent.

References: [Godot 4.6 size and anchors](https://docs.godotengine.org/en/4.6/tutorials/ui/size_and_anchors.html), [audio buses](https://docs.godotengine.org/en/4.6/tutorials/audio/audio_buses.html). These are original wireframes and proposed assertions, not tested UI.
