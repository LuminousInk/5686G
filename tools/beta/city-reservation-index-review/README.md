# Current owner CityPlan reservation bins: native source review

**PASS, isolated native decision and full worker-output byte parity.** Owner base 83362f4fa230506856f134257d9965100212a708. Clean patch only `src/world/cities/plan.gd`. No owner merge, scene rendering, timing or device/FPS claim.

Original exact Git blob ef8c79badf322eddafa46bc067891ad9dc65f0b0, SHA256 2280652e22f6bc1c7f144fee3faaf8bfd2a86bd593f2641b2a748114420cdd9f. Clean candidate SHA256 fb9a612a38c434573f39daa93cce0cafd8fbc6ad3f28629e09615646fc20be95. Independently diffed; only setup reservation AABB-bin build and candidate selection in reserved(). Original circle expression, strict inequality, road proximity check, RNG and all worker lot/tile/queue generation remain unchanged.

Actual Godot 4.6.stable.official.89cea1439 native import/run exit0: import log SHA256 7d3c5b25ebc63a66af1e34eb59534d24b91c8ae237771488d52e01f0e896a2fc; native log SHA256 952a8ff7dfdd2e3a7e7b21357e52544536c43d4442cbd4b5149a87cd50ca6eae; staging receipt SHA256 406801d5b510fc4201a747caaebd1645e3bf8e1f48fc4d5f67d0834ba6d762a3; zero SCRIPT ERROR/ERROR/Parse Error lines in both logs. Real nine current owner Highway/Railway RoadLane and ProtonScatterPathShape lanes and exact 455 owner addon blobs. Exact owner data: city atlas blob22e6ee16c05b0247e44c484d82e7df9ee0eb8fa5, sector index blobedd12d1a257862acc7357dda34a284d26cbac987, route plan f66f8c197681cdc392b74da880a8d65a3bdd0fe8, relief63f5ff828e61706f3c81798c0ecfe91936cf4c06, DEM18f581ec44a2a993ab6411c98682b64225d4e5ec. Actual witness SHA256 ac87f0213d06c12e915fc30e0c1568b2e77b5745fd1d5d87120db92f765abc2b. Instrumented A SHA5046a270b3767c3a4001f41a0d2974991cb3fa39df4048fc01d04f0769e266cf and B SHA84887270db9491072f4751bce5ef51ec02c2276de62269f547a3ef050296af2e; independent diff confirms only identical declaration + two increments for circle checks/hits. Do not publish counters as production code.

## Actual native direct decisions
| City | Actual sites | Baseline circle checks | Candidate circle checks | Exact circle hits |
| --- | ---: | ---: | ---: | ---: |
| DFW | 3354 | 70138 | 741 | 201 |
| Austin | 1778 | 34770 | 432 | 185 |
| Waco | 916 | 18104 | 297 | 65 |
| Antone | 1586 | 32852 | 230 | 61 |
| Total | 7634 | 155864 | 1700 | 512 |

All 7634 native final reservation decisions and individual circle-hit outcomes exact. Actual index 75 buckets, 78 memberships, max bucket 2. Additional 361 independent boundary/fallback cases passed: 21 circles × (12 axis/radius perturbations + 5 bin edge probes) = 357, plus 4 finite out-of-range fallback queries (same original circle-check count). Nonfinite fallback branch retained, invalid nonfinite downstream road projection not tested.

## Actual native WorkerThreadPool generation
One sequential A and B generation task per city using first exact source-defined CENTRES focus (not an observed device route). Every full serialized output byte identical, independently compared by actual harness; output includes lot attributes, tile/queue ordering and seeded random choices. The native worker tasks reproduce the same per-city circle counts above.

| City / source focus | Lots | Tiles | Queue | Exact serialized bytes | Output SHA256 |
| --- | ---: | ---: | ---: | ---: | --- |
| DFW [-2570,-5890] | 2780 | 136 | 272 | 294228 | ef1ce94b5c697ab576c812e8ea0eb820b3e01b96bd208b752ccd41cc1c71f17a |
| Austin [100,3430] | 1400 | 88 | 176 | 151308 | 49c42cb902f86cabede39a7796d429197d9c511f7667acf97f37ec75f8770e35 |
| Waco [-92,-1840] | 700 | 50 | 100 | 76068 | 781ff13b12b4aa8740054ad50000867e438d0481425ebb253c69b30148e9afea |
| Antone [-915,7150] | 1380 | 87 | 174 | 148996 | 2b2a6453d45bfe6dff548e929f9348804bd817e60f67b3dd1037eec296e283a5 |
| Total | 6260 | 361 | 722 | 670600 | all exact |

154164 fewer sector-circle predicate evaluations, a 98.9093% reduction **within this specific substage**; no reduction claimed for road-bin tests, overall worker CPU time, city scene creation, runtime frame time or FPS. No timing measurement.

## Scope, risk, and adoption gate
Setup preindexes same static reserve Vector3 values into 256m bins with conservative +1m AABB margin at actual map scale, preserves source order within each bucket and original exact strict circle predicate. Only immutable read use after setup, same worker semantics; finite points outside +/-100000 use original reserve array. Future mutation of reserves/radii after setup requires index rebuild; same current owner setup once. Additional memory 75 buckets/78 references in actual witness. No source art, geometry, collision or worker scheduling changes. Actual isolation validates output of generate(), not whole CityDistricts publication lifecycle or concurrent overlapping worker interleaving. Existing `src/tests/city_tour.gd` owner blob 5e7583b969b5f3f99310a2fda0236634a72b788d requests all four city centers, checks native address uniqueness, exact census/70% ruins, material/asset bindings, crater profile and unload, so use existing full native verification including this test for final integration. No added production suite. Review-only clean patch suitable if these gates remain intact.
