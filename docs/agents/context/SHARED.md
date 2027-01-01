# Shared contracts / integration and QA

Thin cross-domain layer, not another feature silo. Owns runtime entrypoints, canonical data schemas, state/save interfaces, package verification, build configuration, CI and source reconciliation. Read only the exact shared contract required by a lane and its nearest regression. A shared change affecting multiple lanes needs explicit handoff and focused tests for each affected contract. Preserve existing interfaces, old saves, original resource paths and independent branch work.

Use `git status -sb` first, exact source hashes and existing `tools/validate.py` / `tools/verify.sh`. Keep historical reports immutable and use source branches/commit IDs for provenance. No broad asset deletion, no force pushes, no export-package changes passed off as source edits. Keep private owner material outside public reports. Verify actual scope and real native/render outcomes, not stale evidence.
