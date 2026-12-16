# One prompt for the Aquarium team

Open the Aquarium project at its root and describe the change in your own words. The [coordinator instructions](../../AGENTS.md) handle assignments. You can mix gameplay, visuals, bugs and constraints in the same message. For a discussion, say “design only.” For a build, describe what you want changed.

> Let me drop three little rooms in a straight line with one tap. Actually I need to bend the last one around a corner too. Don't leave half a hallway if the bend won't fit. Make Pip hesitate at the turn. Also the duck needs a bubble trail.

## Pip’s idea book

Double-click [Open Idea Book.command](Open%20Idea%20Book.command) on the Mac. Keep its Terminal window open while using the [connected checklist](http://127.0.0.1:48271/). Check one idea, add notes, choose **Design only** or **Design & build**, then press **Send to agents**. Builds ask for confirmation. The Aquarium chat receives that item and coordinates the specialists. Read their combined reply there.

The [offline copy](Ideas.html) still supports **Copy brief**. Browsers store these two checklists separately. To bring existing notes across, click **Back up** on the old page, then **Restore** on the connected one. Checking, editing and restoring are local. Build choices reset on reload.

### Three prototypes per item

Each submitted design gets its own side-by-side comparison in the Aquarium chat. For example, “B01 B with C’s feet” combines two versions of the same chair. A follow-up selection continues that design without restarting the comparison.

- Show three actual visual mockups labeled A, B and C. Vary the silhouette, construction or arrangement enough to distinguish them even in grayscale. Keep the defining features and requested edits in all three.
- Use the same isometric angle, lighting, pixel scale and viewing size. Compare against the current scale lineup and show Pip or familiar furniture for scale. Keep decorative requests focused on appearance.
- The coordinator presents the comparison in chat using temporary previews. Leave the repository and game assets untouched during design. A shortlist check alone never requests prototypes.
- For **Design only**, return the comparison and keep any selection as design feedback. For **Design & build**, use the chosen direction or combination for implementation. If the user delegates the choice, show all three and build the recommended one. Keep approval and selections separate for each item.

### Delivery

**Queued** means Codex accepted the message. Chat replies confirm work. If the CLI cannot wake the chat, the launcher opens the chat for you. Check the queue there. If delivery is uncertain, check the chat before changing the notes. An identical submission checks the existing receipt. Changing the notes or mode creates a new submission.

The local helper uses the signed-in Codex CLI and a fixed chat ID in the ignored file `.build/idea-book-thread`. Only the coordinator should pair this checkout. If that file is missing, ask the coordinator in the intended Aquarium chat to recreate it with its own thread ID and restart the launcher. Keep one coordinator per checkout. Receipt files in `.build/idea-book-receipts` contain a delivery state keyed by a hash of the chat and brief. Clearing those files removes duplicate protection. Stop the helper with Control-C in its Terminal window.

### How the coordinator handles ideas

1. **New batch.** On a request like “more ideas” or “a batch about nighttime,” assign one read-only creative lead. Compare the current game, concept, abilities, prior batches and user feedback. Pitch distinct interactions with a visible payoff. Include a trigger and limit for perks, a tell and free counter for traps, and the scope of any practice experiment. Default to four objects, three traps, three outfits and two surprises unless the user gives a focus or count. Have a reviewer flag duplicates, hidden costs and impossible interactions. Append accepted pitches to `ideas` in `Ideas.html`. Use the next unused batch letter and two-digit numbers. Keep old IDs and pitches intact so saved notes and earlier briefs still resolve. Never place private notes into the catalog.
2. **One return.** Match the ID against the catalog, or match an unambiguous name. Keep the returned pitch and notes verbatim in the working brief. Include corrections from this chat. A repeat ID revises the same design. Isolate other selections, avoid duplicate builds and respect explicit changes of scope. Resolve contradictions under the coordinator rules. A design request stays read-only even if the pitch describes implementation.
3. **Parallel design.** Send the same ID, notes, mode and acceptance cases to independent read-only specialists. Gameplay covers the player's choice, Pip's agency, tradeoffs and counterplay. Art and animation cover silhouette, scale, contact, timing, interruption and Reduce Motion. Mechanics covers triggers, state, limits, save compatibility and tests. Add scene, level, editor, wardrobe, social, widget and verification roles where relevant. The coordinator settles overlaps and gives every consumer the same decisions. Present the three prototypes together using the comparison guide above. Check each against the user’s notes.
4. **Build.** For an authorized build with a chosen direction, continue with the planner below. Assign writers for assets, animation, mechanics and other affected areas. Recheck shared interfaces between waves. Keep practice trips deterministic and isolated from live saves, networking and wallets unless the request expands scope. Require an independent review, run relevant checks and report the ID, changes, results and any gaps. A later “build A03” in this chat uses the latest agreed A03 design.

For example, A06 needs a free bypass. Reject placement on the only route. Verify one two-second hug per run and the same outcome when repeating the same practice plan. A08 changes the minimum delay before algae regrows, not the exact moment it returns. The concept and abilities catalog propose different gear limits. A single outfit does not decide how many travel items a future visitor can pack.

Run `node Tests/IdeaChecks.js` with Playwright and Chrome available to check the offline and connected workflows. Tests use an isolated queue. To check the handoff, shortlist two IDs with different notes, return only the second for design, then correct it. Only the second should reach specialists. Verify its A, B and C previews honor the notes, all briefs include the correction and no game files change.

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
- **generate** lists any of `compile_wardrobe`, `objects`, `coastal` or `furniture`. The planner reserves their current inputs and outputs. Add new assets explicitly and update the inventory when changing a generator. Back up manual exports before regenerating. A single owner must reconcile manual and generated edits.

Two writers of the same file become one assignment, including indirect overlaps. Mutual file dependencies also become one assignment. The first listed member owns the whole group. Honor explicit `after` order inside it. Circular explicit prerequisites need a new plan. Run only as many groups concurrently as available slots permit.

## Shared memory and team board

Start every project chat with `ruby Tools/team.rb status` from the checkout root. It reads [Memory.md](Memory.md) at the latest local main commit, scans the actual Git worktrees and lists open tasks and the last eight handoffs. Use `ruby Tools/team.rb json` for full history. Both are read-only. If a branch is behind, compare its code to current memory. Explicit corrections take priority. Cite the relevant source when changing a decision. Keep product choices, current behavior and unresolved proposals separate. The main coordinator updates Memory.md with verified changes and confirmed preferences. Avoid copying task history into it.

Double-click [Open Team Board.command](Open%20Team%20Board.command) in Finder. Leave its Terminal window open for live Git and age updates. Control-C stops polling. No server or account is required. Each successful task change also republishes the shared local HTML. The board shows reported work and Git state, including changes that have no claim. It cannot observe unreported conversations or stop editors outside this workflow.

### Reserve before writing

Keep one coordinator per checkout. Check current assignments and uncommitted files before reserving a writer. Use the planner on the whole request, then claim each ready group in its assigned checkout using a unique ID. Include all writes and stable inputs, generators and shared rules. With no outputs or generators a task is read-only. Run each command below only for a real matching assignment, substituting its own details.

```sh
ruby Tools/team.rb claim <<'JSON'
{"id":"duck-trail-01","owner":"Gameplay / Pip","title":"Give the duck a bubble trail","writes":["App/PropActions.swift"],"reads":["Shared/Tank.swift"],"note":"Check both orientations."}
JSON
ruby Tools/team.rb update <<'JSON'
{"id":"duck-trail-01","owner":"Gameplay / Pip","revision":1,"phase":"review","note":"Both orientations checked. Waiting for tap review."}
JSON
```

Claims are serialized across linked checkouts. The board rejects two writers in one checkout, overlapping outputs, changing another group's stable input and inconsistent shared rules. A rejected claim reserves nothing. Recheck status before retrying. Keep pending groups out of dispatch until their dependencies are ready.

Updates require the same checkout, branch, exact owner and latest revision. The revision increments on each change. For a scope change, supply the entire replacement scope including reads, writes, generate and rules. Without any of those fields the reservation stays unchanged. Use active, blocked or review while holding scope. Use done after checking the result and recording the commit, or cancelled after preserving any unfinished work. These two phases release scope and capture the current branch tip. Never reuse a task ID.

After two hours without an update a task is flagged stale. Verify that the previous writer stopped, inspect edits and reconcile first. The coordinator can then close the old task from its original checkout with the recorded owner and revision, and issue a new ID. These checks prevent accidents. They do not authenticate people. If a board write reports an error, reread status before retrying. The update may have succeeded before HTML rendering failed.

All linked worktrees use the primary checkout's ignored `.build/team/` directory. Keep its state.json and board.lock intact. Never clear the directory to unblock work. A separate clone or machine has its own local board and receives committed memory through Git. For a missing or damaged board, reconcile open assignments and worktree changes before authorizing writes. Run `ruby Tests/TeamChecks.rb` and `ruby Tests/AgentPlanChecks.rb` to verify coordination.

## Worktrees and checkpoints

Use the main Aquarium checkout for coordination, integration, the Idea Book and device builds. Keep one active writer per checkout. The initial branches are `codex/gameplay` and `codex/visuals` in `~/.codex/worktrees/<name>/Aquarium`. Use them for independent work. Keep the planner's single owner for overlaps, even across branches.

1. Check `git worktree list --porcelain`, the current assignments, `git status --short --branch -uall` and `git rev-parse HEAD` in each checkout. Reserve a clean idle branch at the same verified commit as the other writers. If behind, fast-forward only when safe and idle. Preserve divergent branches. For additional capacity use a fresh name with `git worktree add -b codex/<name> ~/.codex/worktrees/<name>/Aquarium <verified-commit>` and attach it to the coordinating Codex chat.
2. Give each writer its absolute root and branch. Require confirmation of the root, branch and commit in that directory. Keep every command and edit there. Use separate temporary outputs. If a writer cannot access the assigned checkout, stop that assignment until it can. Never substitute the main checkout.
3. At each completed build wave the coordinator compares all paths, including generated outputs and new files, to the plan. With clean initial staging, stage only reviewed paths. Check the staged diff and `git diff --cached --check`, run the relevant checks on that exact version and confirm the index and inputs have not changed before committing locally. Preserve any unexpected changes and replan. Skip empty commits. Never push automatically.
4. Integrate one reviewed commit or branch at a time. Compare the actual changes since the common base with changes already integrated, including shared rules and tests. Recheck consumers when the base advances. Resolve conflicts on an integration branch before advancing main. Verify the combined result. Never auto-reset, force checkout, remove an active worktree or merge recovery history into main.

### Recovery between milestones

For builds the coordinator starts `ruby Tools/checkpoints.rb watch` in an interactive terminal at the checkout root before editing. Keep the terminal open. The [watcher](../../Tools/checkpoints.rb) saves on startup, every five minutes while the session is active, and once more on Return. From the primary checkout it covers all registered worktrees. From a linked checkout it covers just that checkout. Check the startup message and any errors. There is no always-on background job. For manual work start the same command, or use `ruby Tools/checkpoints.rb save` for a single snapshot and `ruby Tools/checkpoints.rb sweep` from the primary root for all of them.

Snapshots record working bytes and deletions of paths already in HEAD. This includes incomplete edits and any sensitive data typed into tracked files. New paths, even staged additions, wait for a reviewed commit. The real index and branch tips stay in place. Clean, unchanged, detached, sparse, conflicted and busy checkouts are skipped. Recovery history stays local under `refs/aquarium/checkpoints/<branch>` until deliberately removed. It is unverified and can grow with repeated binary edits. A normal push of main does not back it up.

To inspect and recover, list the refs and use a snapshot hash from the relevant branch. The example writes a separate copy for comparison. For a deleted file, pick an earlier snapshot or its recorded base.

```sh
git for-each-ref --format='%(refname) %(committerdate:iso8601)' refs/aquarium/checkpoints/
snapshot=refs/aquarium/checkpoints/codex/gameplay
git log --first-parent --oneline --grep='^Recovery for ' "$snapshot"
copy=$(mktemp -d) && git show "$snapshot:App/TankMotion.swift" > "$copy/TankMotion.swift"
```

### Commit protection

The local [post-commit hook](../../Tools/checkpoint-post-commit) saves a reference to each commit that runs it, including amendments, in all linked checkouts. A branch deletion leaves those commits recoverable. This also retains any accidentally committed data locally. A milestone records a commit, with no claim about tests. This command lists the most recent milestones first.

```sh
git for-each-ref --sort=-committerdate --format='%(objectname:short) %(committerdate:iso8601) %(subject)' refs/aquarium/milestones/
```

To inspect a commit without changing the current checkout, use `git show` with its hash. For a fresh clone, check `git config --get core.hooksPath` and existing hooks first. With default hooks and no existing post-commit hook, install from the primary checkout using `install -m 755 Tools/checkpoint-post-commit .git/hooks/post-commit`. The installed copy is independent of branch edits. To disable it, confirm it matches the supplied file and move it outside the hooks directory. Run `ruby Tests/CheckpointChecks.rb` for disposable recovery tests.

## Integration checks

Use the [README commands](../../README.md#verify-changes) for the affected areas. Check what changed together, including interactions between ideas.

| Area | What must still work unless intentionally changed |
| --- | --- |
| Level and save | 8 × 8 home, 3–12 squares, no room overlap, no corner traversal, offset joins, holes and connected removals. Keep Site IDs, object assignments and camera pins across migration. Check GeometryChecks and TankChecks. |
| Editor and scene | Shared 2:1 projection, continuous open-front floor, stable preview during slides, furniture overlap and turns, Cancel and Save. Check the expansion and relaunch UI tests. |
| Pip and art | Preserve learned habits through wardrobe edits. Verify 40 × 40 layers, 64 × 64 prop exports at (32, 46), both orientations and target membership. Use AppearanceChecks, TankChecks and the ability catalog check as applicable. |
| Widget | Compare both saved camera modes and all three sizes against the saved snapshot. Only the app runs continuous motion. Distinguish Simulator preview results from real device refresh and tint checks. |
| Future visits | For a local proof, replay the same inputs twice and compare events. A contact on the exit step favors the resident. Replaying cannot award a second prize. Keep proposed online rules separate from the current prototype. |
