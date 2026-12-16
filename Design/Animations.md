# Finn’s movement and animation plan

Keep the resident the same size at a given camera zoom. The hands, legs and head change position within the cell. Breathing, reaching, climbing and settling into a seat all preserve the pixel pitch. The renderer places one 40 × 40 cell at the simulated center. The standing silhouette is 20 × 32. One floor step spans 12 horizontal pixels along either 2:1 diagonal. The projection supplies a single pixel pitch across rooms and levels.

[All poses and wardrobe samples](Art/Poses.png) · [Furniture contacts in both directions](Art/Contacts.png) · [Prop scale](Isometric/Scale.png)

## How the frames work

Every action has four frames in each of four screen directions. Down shows the face, up shows the back, and the two side views show a three-quarter profile. The left profile reflects the right profile after the joints and costume have been composed. The head, body, clothing, hair and fins keep their pixel scale throughout. Arm and leg anchors describe the motion in each frame. Frame numbers start at zero.

| Action | 0 | 1 | 2 | 3 |
|---|---|---|---|---|
| Stand | Planted | Lift shoulders | Lift head | Lower shoulders |
| Walk | First contact | Knee passes | Other foot lands | Opposite knee passes |
| Transition | Feet on floor | Open arms | Push away | First kick |
| Swim | Reach | Pull | Sweep | Recover |
| Reach | Relax | Raise | Extend | Touch |
| Climb | Reach up | Brace and bend | Bring knee over | Plant |
| Sit | Stand | Bend | Tuck | Hips on seat |
| Sleep | Climb in | Sit | Close eyes and lean | Head on pillow |

Use travel direction for strokes and steps. Walking advances with distance. A swimming ascent reaches overhead, a descent sweeps downward and a sideways stroke pulls from ahead with the feet trailing. Reverse the launch sequence to land. Hold the contact frame during a visit. Reduce Motion keeps a readable static pose at the same physical location. While standing, [Finn breathes](Art/Breathing.gif) once every 3.2 seconds. The shoulders rise one source pixel, the head follows, then the shoulders and head settle. The feet and shadow stay fixed. Blinking runs on a separate clock.

## Art and contact rules

Reference positions use the top left of the source cell as (0, 0). Grounded feet end at the bottom of row 35. The prop floor anchor is (32, 46) in a 64 × 64 cell.

| Surface | Target | Placement |
|---|---|---|
| Footstool | 8 px above the floor | Sit over the center tuft at (32, 38). |
| Sand dollar rug | 1 px above the floor | Recline for a sand angel without the sleep letters. |
| Couch, beanbag, armchair, nook and tub | 12 px above the floor | Hips at (20, 28) meet (32, 34). Face left before a turn. |
| Shell bed | 12 px above the floor | Center the sleeping cell on (32, 34). Pillow on the upper right before a turn. The quilt covers the legs. |
| Rock | 16 px above the floor | Brace and plant feet over the top. Center a nap at (32, 30). |
| Other objects | Accessible side of the footprint | Turn toward the object before extending the hand. A tall back can block travel even when a seat is usable. |

To add a seat or bed, draw its contact surface at 12 px, give it an approach side and check its turned view. For low steps use the same climb poses and the asset’s physical rise up to 16 px. Taller obstacles require a route around or a swim. Stairs and travel on ladders are deferred.

## Routing and interruption

1. Resolve a floor tap to a surface in world coordinates. For furniture, find a supported approach to its footprint. A second tap replaces the goal.
2. Prefer a connected floor path. Use the full grid columns touched by each turned footprint, including props on raised surfaces. Leave the height of the body clear above the feet. Allow a low step only if there is headroom. Walk across shared room edges without restarting the cycle.
3. If walking cannot reach the goal, walk toward a departure point, transition into strokes, swim to a usable landing and walk the remaining distance. Preserve the same sprite pitch when crossing levels. Check each segment against the same solids. Align the entire body with a clear column before crossing a floor. Try adjacent columns when the center is occupied. If the overlap is completely covered, look for another route through neighboring rooms.
4. At a visit, align with the target before playing its reaction. A requested visit records one widget moment on contact. Return to supported movement after the interaction.
5. Between commands, choose a random destination on the connected floor. Favor clear ground before low steps, including in adjoining rooms. Familiar objects influence the destination without starting an interaction. Swim only when no walking destination is available. Use the same route execution, poses and four-second pause as a tapped walk. Reserve the destination marker and arrival snapshot for player taps.

## Review on each art change

- Run the character and scale checks in the [README](../README.md). Check hair, fins and each outfit in all directions, including closed eyes. Compare contact sheets at one zoom.
- Test walking beside a shelf, climbing a rock, crossing a gap and changing direction mid-trip. Check a user tap and an idle trip. Watch for sliding feet, blank frames and sprites that jump in size.
- Turn the bed, couch and beanbag. Check both widget cameras, foreground occlusion and a raised floor. Save and reopen a room with a custom look.
