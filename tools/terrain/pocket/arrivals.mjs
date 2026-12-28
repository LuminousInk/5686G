// Keep the native build, Web Assembly and Quick drive at the same entrances.
// The three Ranger posts share New Austin's sector. Camera heights are
// relative to local terrain. Each driving gate is [start X,Z, target X,Z].
// Reset still returns to the nearest through road anywhere on the map.
import locations from '../../../src/ui/debug_stops.json' with {type:'json'}
export const {posts,arrivals,gates}=locations
