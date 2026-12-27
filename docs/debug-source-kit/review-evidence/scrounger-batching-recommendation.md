# Scrounger batching-neutral choice (review-only)

**Do not apply this as an automatic owner or Claude edit.** Existing source behavior is confirmed in the accompanying native witness. If the owner intends per-collected-pickup reward, one-line change against owner 6ea819b7 FieldPad blob 0563b384078e198bd69dd7c9843b2ea546c7f6f2 lines 59–63:

```diff
- if not game.bag.scrap(junk.map(func(id): return items[id].yields),game.progress.bonus("metal")):
+ if not game.bag.scrap(junk.map(func(id): return items[id].yields),game.progress.bonus("metal") * junk.size()):
```

Same two authored pickups: no-perk 43 metal in either ordering; with Scrounger grouped currently 48 versus separate 53; proposed 53 in both. This preserves the already-obtainable maximum, leaves all other five resource yields, capacity atomicity, perk amount and save schema untouched. Alternative is explicit per-scrap-action UI label; that retains incentive for repetitive actions. Intended semantics remain a design decision.

Before adoption, one actual integration witness: with Scrounger, collect toolbox and supply crate, compare grouped/separate and reversed order exact 6 resources, pending junk cleared, looted IDs and no double collect. Check no-perk control, empty scrap rejected, capacity fail remains atomic, and save/reload pending and already-scrapped states. Source-only proposal; not run against game, no edits applied.
