# Brazos road-layer reservations (reference only)

Base: `b660afa6eec0349d1b17e271ec54cdc5dc0c4b61`. This contribution is planning data, not a loaded world layer. It does not change the existing Cutout route, terrain, rail, pavement, vehicle physics, save state or render inputs.

- Access road: simulation anchors (63,35), (125,35), (224,35); existing 10 m width. The authored lane's baked curve, not the planning polyline, remains authoritative.
- I-35 and both nearby rail reservations are the original plan points translated by the existing depot origin. The clearance in the manifest is a planning exclusion; do not build collision from these references.
- Preserve the existing drive path from (51,35) through brake at x93 and park at x127, and the established walking route via (107,20), (88,20) and (88,35). Continue using the existing Cutout steep-contact regression.
- Two archived road visuals have distinct source groups: A two meshes/20 triangles; B five meshes/3,948 triangles. Their envelope is represented with centered **unscaled** local bounds and a prospective uniform scale of 0.30. These are diagnostic reference candidates, not installed visuals or rights-cleared source.

## Native result

The first private attempt at (95,60) and second at (100,60) both rejected the A source on the existing live ground/collision grade check. The second moved away from the known apron edge but did not pass. B was not reached. The test stopped before accepting the candidate drive; there is no graphical or road-layer traversal PASS for either reference. Do not weaken the ground gate or retry these placements in this contribution. Source identifiers, exact source hashes and files remain in the private intake receipts. No source assets or native helper are included here.

The original base already contains the playable Cutout road. The new manifest has a file-specific schema, excludes every reference from production placement, and adds no runtime code or collision.
