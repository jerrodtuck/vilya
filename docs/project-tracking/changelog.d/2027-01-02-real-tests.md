### Changed (#506: tests and CI runs must show that something works)

- Tests that only compare the words of a skill, a document, a prompt or a page are removed. Four checks of text stay, each with a comment that names what it guards.
- The test rule is one file, `skills/vl-handoff/references/test-rule.md`. The planner contract, the dispatch and finish skills and each crucible link to it.
- A push to `master` runs no job when the latest Registry lint run of its one merged PR tested the same content and passed.
