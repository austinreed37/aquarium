# One prompt for the Aquarium team

Open the Aquarium project at its root and describe the change in your own words. The [coordinator instructions](../../AGENTS.md) handle assignments. You can mix gameplay, visuals, bugs and constraints in the same message. For a discussion, say “design only.” For a build, describe what you want changed.

> Let me drop three little rooms in a straight line with one tap. Actually I need to bend the last one around a corner too. Don't leave half a hallway if the bend won't fit. Make Pip hesitate at the turn. Also the duck needs a bubble trail.

## How this prompt gets split

The coordinator keeps four outcomes in view. A straight hallway is quick to place, the last room can turn, Pip reacts to the turn, and the duck has a trail. The “no half hallway” constraint applies to both layouts. The following is a worked design, not a shipped feature.

**First, compare the two layout ideas without editing.** The straight-hallway specialist suggests repeating the existing Add operation. The bend specialist points out that the third square can overlap a neighbor even when the first two fit. The level lead proposes one preview using a copy of the current draft. Each of three 3 × 3 squares attaches to the previous one. Straight is the default. A turn changes only the last attachment. Use the same candidate for preview and commit. A blocked third square leaves the original draft, selection and undo history intact. A valid hallway gets one undo entry.

**Then, assign one writer per file.** The coordinator passes both proposals to one level agent. The other specialist can challenge the result with a blocked-corner case. The editor agent consumes the approved geometry and never recreates the placement math.

| Stage | Work that can happen together | Handoff |
| --- | --- | --- |
| 1 | Level owns both layouts in `Shared/Habitat.swift`. Effects owns the duck in `App/PropActions.swift`. | Share how the draft and last selected site are returned on success and how invalid previews are represented. |
| 2 | Editor owns `App/ExpansionTools.swift`. Pip owns `App/TankMotion.swift`. Verification owns `Tests/GeometryChecks.swift`. | Confirm one undo, one pause per turn and no partial placement. Keep the straight route moving normally. |
| 3 | A read-only reviewer checks the combined experience. The coordinator runs the integrated checks. | Try a blocked turn, a successful turn, undo, save, relaunch, a swim and a whole-tank preview. Check the duck trail independently. |

If the editor needs an extra toolbar hook in `App/Aquarium.swift`, it tells the coordinator before touching it. The coordinator checks for a camera editor change in the same file. If another agent owns it, that agent receives the requested hook and implements both edits. Otherwise the coordinator expands the editor brief. Replan with active assignments included.

## When different ideas really disagree

| What came in | How the coordinator resolves it |
| --- | --- |
| “Always center the preview” and “let me slide it off center” | Center the initial preview and respect a manual slide. Test the initial state and the state after dragging. Tell the user this interpretation. |
| “Keep the two-unit attachment limit” and “let Pip swim through a one-unit side opening” | These already coexist. The selected face in `Habitat.proposal` needs two shared units. A secondary contact with another room can create a shorter portal. Verify a one-unit contact and a corner-only negative case before deciding changes are needed. |
| “Reject every one-unit attachment” and “allow a one-unit attachment on that same face” | If neither is a correction, the same gesture has incompatible outcomes. Hold only that decision. Ask “Should a room with just one shared tile snap into place or show a blocked preview?” Continue unrelated work. |
| “Let friends steal pearls” and “protect my savings” | For an experiment, propose a visible oyster with savings untouched. Distinguish the protected bonus and split bonus variants in Concept. Avoid creating a wallet or network service unless requested. |

## Coordinator reference

The user never has to fill out a form. Keep an internal list of each original outcome, its decision, owner, acceptance case and final status. Include the same rule names and values in every affected brief. A compact assignment for the example might read as follows.

> **Level design, straight + bend.** Own only `Shared/Habitat.swift`. Keep two units on the selected face and make the three additions atomic. Reuse the existing Room, Site and Habitat types. Return the preview interface, failure behavior and a blocked-turn fixture to the editor and test owners through the coordinator. Leave UI, tests, art and Git untouched.

Run the example from the project root.

```sh
ruby Tools/agent_plan.rb Design/Agents/hallway.json
ruby Tests/AgentPlanChecks.rb
```

For a real prompt, send a fresh JSON array on stdin to `ruby Tools/agent_plan.rb`. See [hallway.json](hallway.json). The coordinator interprets language and dispatches agents. The Ruby tool checks the declared plan and prints an array of stages. It does not launch agents, lock files or inspect other chats.

- **id** is a unique lower-case task name. Place the preferred owner first when tasks share files.
- **writes** lists exact project-relative output files. Include tests, previews, deleted paths and both ends of renames. Use canonical paths without globs or aliases. An empty list means read-only unless a generator is declared.
- **reads** lists files that must be stable before work starts. Two readers can proceed together. Readers wait for writers. **after** names prerequisite task IDs for dependencies beyond files.
- **rules** maps a shared decision key to a short string. Use the same key for the same question, even across different files. Conflicting values halt that plan with both task names. Resolve the meaning before revising the plan. If a decision is pending, schedule the independent subset separately.
- **generate** lists any of `compile_wardrobe`, `objects` or `furniture`. The planner reserves their current inputs and outputs. Add new assets explicitly and update the inventory when changing a generator. Back up manual exports before regenerating. A single owner must reconcile manual and generated edits.

Two writers of the same file become one assignment, including indirect overlaps. Mutual file dependencies also become one assignment. The first listed member owns the whole group. Honor explicit `after` order inside it. Circular explicit prerequisites need a new plan. Run only as many groups concurrently as available slots permit.

**Keep one coordinator per checkout.** Separate chats cannot see each other's schedules. Fold new requests into the active chat when possible. If an independent checkout is needed, coordinate the integration base first. Check `git status --short --branch` and preserve existing changes. Before the first commit, untracked files have no Git baseline. Copy affected files to a temporary directory before edits and compare them afterward. A plan alone cannot protect undeclared changes.

## Integration checks

Use the [README commands](../../README.md#verify-changes) for the affected areas. Check what changed together, including interactions between ideas.

| Area | What must still work unless intentionally changed |
| --- | --- |
| Level and save | 8 × 8 home, 3–12 squares, no room overlap, no corner traversal, offset joins, holes and connected removals. Keep Site IDs, object assignments and camera pins across migration. Check GeometryChecks and TankChecks. |
| Editor and scene | Shared 2:1 projection, continuous open-front floor, stable preview during slides, furniture overlap and turns, Cancel and Save. Check the expansion and relaunch UI tests. |
| Pip and art | Preserve learned habits through wardrobe edits. Verify 40 × 40 layers, 64 × 64 prop exports at (32, 46), both orientations and target membership. Use AppearanceChecks, TankChecks and the ability catalog check as applicable. |
| Widget | Compare both saved camera modes and all three sizes against the saved snapshot. Only the app runs continuous motion. Distinguish Simulator preview results from real device refresh and tint checks. |
| Future visits | For a local proof, replay the same inputs twice and compare events. A contact on the exit step favors the resident. Replaying cannot award a second prize. Keep proposed online rules separate from the current prototype. |
