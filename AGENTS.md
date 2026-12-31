# Dev loop

## Capturing product intent

Use the [Claude Academy intent guide](https://academy.claude.com/courses/ai-native-sdlc-playbook/capture-intent#what-it-looks-like) and [Abacus’s first intent brief](docs/intent/001-net-worth-fire-and-tax-planning.md) as references.

1. **Check existing intent.** Read the [README](README.md) and relevant [intent briefs](docs/intent/). Update the existing brief when clarifying the same goal. For a new goal, use the next number in `docs/intent/NNN-short-description.md`.
2. **Interview the project owner one question at a time.** Start with how they do the work today and what makes it difficult. Use each answer to choose the next question. Skip anything already answered.
3. **Clarify the outcome.** Find out who is affected, what they want to see or do, how they’ll know it works, and which constraints matter. Separate the immediate scope from future ideas. Use concrete examples to clarify ambiguous rules, such as how missing months affect a spending total.
4. **Draft in the owner’s words.** Give the brief a title and author, omit the status field, and use the headings below. Keep technical choices in [decisions](docs/decisions/) and detailed acceptance criteria in [specs](docs/specs/).
   - **Problem** — Describe the current workflow and why it needs to change.
   - **Proposed outcome** — Describe the desired workflow and what success looks like.
   - **Affected users and systems** — Identify who uses the feature and which tools or data it touches.
   - **Constraints** — Record requirements, exclusions, and deferred work.
   - **Open questions** — Record unresolved choices without guessing. Say when none remain.
5. **Review and revise.** Share the draft with the owner, follow up on open questions one at a time, and incorporate corrections. Confirm the brief reflects their intent and add or update its link in the README’s Documentation section.

## Writing a requirements and design spec

Use [issue #1](https://github.com/mingyexia/abacus/issues/1) and its [snapshot spec](docs/specs/001-full-account-snapshots-and-current-net-worth.md) as a worked example.

1. **Establish scope.** Read the GitHub issue, comments, linked or attached intent, dependencies and related issues. Check the [README](README.md), [decisions](docs/decisions/), existing specs, code and tests. Use the issue’s acceptance criteria to bound the work. Identify what already exists and what belongs in later issues.
2. **Check constraints.** Apply relevant skills and project guidance for brand, UX, accessibility, privacy and security. Flag missing guidance. If requirements conflict, explain which promises cannot both hold, the consequences and who can resolve the conflict. Distinguish confirmed decisions from proposed defaults.
3. **Interview the owner one question at a time.** Skip settled choices. Use concrete examples to expose decisions that change behavior or risk, such as saving a second snapshot for the same date. Explain the tradeoffs and use each answer to choose the next question. Record unresolved choices and what they block.
4. **Write the engineering handoff.** Update the issue’s existing spec or create `docs/specs/NNN-short-description.md` using the zero-padded issue number. Link the issue, intent and relevant decisions. Cover the following where applicable.
   - **Requirements and UX** — Give each observable outcome an ID. Describe workflows, empty states, validation, cancellation, recovery and relevant shortcuts. Full keyboard navigation and VoiceOver are optional unless the issue requires them.
   - **Design and integration** — Specify calculations, data ownership, persistence, migrations, offline operation and safeguards. Identify affected components and sequence the changes.
   - **Verification** — Map every requirement to acceptance checks with inputs and expected results. Include synthetic boundary cases, automated tests and manual checks. Explain how to test a local branch without affecting the stable app or its data.
5. **Review and revise.** Share the draft with the owner. Carry corrections through the requirements, design and tests. Verify relative links, run `make test` and distinguish current coverage from checks that require implementation.
6. **Publish when authorized.** Commit and push the spec. Once it’s available on GitHub, add or update its link beside the intent in the issue body. Preserve the issue’s other content and verify both links.

## Planning an implementation

Start every issue implementation with a plan, even when the owner simply says “Implement #2.” Do this in the current conversation without asking the owner to switch to Plan Mode or send a separate planning prompt.

1. **Inspect before editing.** Read the issue, comments, dependencies, linked intent, existing spec and relevant decisions. Check the current code and tests against the acceptance criteria. Identify what already works and what belongs in later issues.
2. **Resolve material gaps.** Reuse settled decisions. If an unresolved choice affects user behavior, data safety or scope, explain the tradeoff and ask the owner one question at a time. State reasonable assumptions for routine implementation details.
3. **Share the plan before changing files.** Describe the outcome, ordered changes, risks and how each acceptance criterion will be verified. Cover UI behavior, calculations and storage changes where relevant. Keep small fixes brief. Reuse an existing plan when it still fits.
4. **Continue through implementation.** When the owner requested implementation and the scope is clear, proceed without waiting for a second instruction. Stop after the plan if the owner requested planning only or wants to review it first. If new evidence changes the approach, update the plan and flag any decision the owner needs to make.

## Implementing an issue

1. **Start on a branch.** Inspect the working tree, including untracked files. Preserve unrelated work. For a new issue, fetch the latest changes, fast-forward `main` and create a feature branch before editing. Continue work on an existing PR on its branch.
2. **Follow the plan.** Work through the changes in order, adding tests alongside the affected code. Check each result against the issue’s acceptance criteria.
3. **Reuse the design system.** Check the [design system](docs/decisions/design-system.md) and existing components before adding UI. Apply shared styles across empty, populated, editing, validation and review states.
4. **Carry decisions through.** When owner feedback changes a requirement, update the implementation, spec and tests together. Record broader design or technical changes in [decisions](docs/decisions/) and update the README when a user workflow changes.

## Verifying an implementation

1. **Keep regression coverage.** For a bug, first reproduce the failure in a test and keep that test after the fix. Exercise the layer where the failure occurred. For example, a calendar crash calls for opening the native picker and changing the date mid-edit, even when the form logic passes its tests.
2. **Run the automated checks.** Run `make verify` from the repository root before handoff. Keep noninteractive checks in `make test` and native regressions in `make test-ui`. Run both and `make test-visual` in GitHub Actions as described in the [testing guide](tests/README.md). Cover changed calculations with independently verified results, boundary cases and applicable [JSON examples](tests/examples.json) run against production code.
3. **Exercise the workflow.** For app changes, follow the relevant spec checks using only synthetic financial data. Use temporary stores or a disposable Mac profile for tests that write data. Try the normal path, interruptions, corrections and cancellation. For persistence changes, quit and reopen the app to verify the saved result.
4. **Inspect the UI and diagnostics.** Open the current visual report and inspect every state in light and dark appearances at narrow and wide sizes. Capture any additional changed states. Compare them with the design system. Review both processes’ diagnostic logs and any app-specific crashes or runtime warnings. Investigate failures and rerun affected checks after fixes.

`make test` builds both apps without launching them. Screenshot generation alone does not complete visual review. Record what you inspected, any warnings, skipped or failed checks and the report path before handoff. A missing GUI session or unavailable runner leaves verification incomplete.

## Handing off for owner review

1. **Open the current build.** After UI changes, run `make dev` and verify that Abacus Dev launched from the checkout. Respect unsaved edits. If quitting is cancelled or times out, leave the running app alone and tell the owner that it still shows the previous build.
2. **Make review easy.** Summarize what changed, share relevant screenshots and give a short checklist with expected results. Distinguish passed, failed and unverified checks. Call out unresolved warnings and limits of the test environment.
3. **Follow up on feedback.** Reproduce reported defects, add regression coverage and repeat the affected checks before returning the build for review.

## Publishing and merging

1. **Review the diff.** Inspect tracked, staged and untracked files before committing. Stage only intended changes and run `git diff --cached --check`. Keep personal data, databases and sidecars, generated reports, build products and temporary scripts out of Git.
2. **Publish when authorized.** Commit and push the branch. Link the PR to the issue and include review steps, verification results and remaining gaps. Verify the PR targets the intended branch and contains the reviewed commit.
3. **Wait for CI.** Require a successful **Abacus tests** check on the latest PR commit. Queued, cancelled, skipped or unavailable jobs do not count as passing. Investigate failures, retry transient runner failures and wait for successful checks before merging.
4. **Merge only when authorized.** Verify the merge on GitHub and confirm that any issue the PR resolves closed as intended. Preserve local work, switch back to `main` and fast-forward it to the merged revision. Confirm the working tree and report any remaining local changes.
