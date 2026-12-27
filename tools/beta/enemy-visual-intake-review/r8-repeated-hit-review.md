# Private R8 authored hit-react replay: source-only review

Exact private v0.1.7 source candidate, not owner runtime. The existing populated Quaternius-derived ghoul, hardened ghoul and mutant grunt all resolve Idle/Walk/Run/HitReact/Death authored aliases; no model or animation source changes. Brain previously reset the existing ghoul stagger timer on a repeated nonfatal hurt but same-state enter() did not replay the visual event. This tiny private-only proposal replays the authored existing animation on the actual repeated event, not every stagger tick.

Actual isolated Godot 4.6 native A/B:
- Baseline **65 pass / 2 fail**; only the expected ghoul and hardened repeated-HitReact replay assertions. SHA256 `cc74648a9194b57afbd21dd8f170a40789ffcb7184ddb8fc3b0673fe6b7b5e93`.
- Candidate **67/0**, exit0, no new warnings/errors. SHA256 `8541e9b0e6e144ab041b065ca74fe61b2f03dab231f89a76e24228e8f8a4e6da`.
- Exact HP, timer, XP, position, ordinary 11 stagger ticks and return to original locomotion unaffected. No player firing or new mechanics. Death alias checked, not a new death event. Mutant grunt actual alias checks only.
- Private brain source before SHA `b63f5e009ab34055bf5d7c21dd66b02baf65c3595168d518bd6ea8d1f0c080e2`; candidate `cef7c93ef6c623e9faa7719ec79c305c520e32dc72f9e6987ee58c827fb02781`.

**Do not blindly apply to current owner83362f4**: owner brain git blob76dab1b2a9204201627b41fda62c60be46a19e07 and owner Humanoid blob e8cfcd2b6f04a70fcf6650356d0a09a6fe478f7b are older/different (owner animate has only two parameters). Reviewer adaptation required. No binaries, owner source changes, full derivative gate or APK release claim.

```diff
--- a/src/actors/brain.gd
+++ b/src/actors/brain.gd
@@ -69,7 +69,10 @@
 		enter("dead")
 	elif spec.archetype in ["ghoul","deathclaw"]:
 		stagger = 11
-		enter("stagger")
+		if get_active_state()==states["stagger"]:
+			Rig.animate(actor,"hit",true)
+		else:
+			enter("stagger")
 		if actor.has_meta("rag"):
 			actor.get_meta("rag").stagger(&"UpperChest",actor.basis.z*7)
 	else:
```

Correction to earlier inventory note: unique live Paluxy apex uses the resolver's tagged box proxy, not the direct enemy mannequin fallback. Already clarified in Issue #1 comment 8123763466. Keep fallback behavior and current collision until a properly fitting, licensed source is proven.
