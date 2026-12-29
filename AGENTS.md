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
   - **Requirements and UX** — Give each observable outcome an ID. Describe workflows, empty states, validation, cancellation, recovery and keyboard and VoiceOver behavior.
   - **Design and integration** — Specify calculations, data ownership, persistence, migrations, offline operation and safeguards. Identify affected components and sequence the changes.
   - **Verification** — Map every requirement to acceptance checks with inputs and expected results. Include synthetic boundary cases, automated tests and manual checks. Explain how to test a local branch without affecting the stable app or its data.
5. **Review and revise.** Share the draft with the owner. Carry corrections through the requirements, design and tests. Verify relative links, run `make test` and distinguish current coverage from checks that require implementation.
6. **Publish when authorized.** Commit and push the spec. Once it’s available on GitHub, add or update its link beside the intent in the issue body. Preserve the issue’s other content and verify both links.

# Testing

- Run `make test` from the repository root after changes. Report which checks ran and any gaps in coverage.
- When introducing app code, connect its tests to `make test` and GitHub Actions as described in [the testing guide](tests/README.md).
- Cover new or changed calculations with independently verified results and boundary cases. Run applicable [JSON examples](tests/examples.json) against the production code.
- For bug fixes, first reproduce the failure in a test and keep it as a regression test.
- Use only synthetic financial data in tests and fixtures.
