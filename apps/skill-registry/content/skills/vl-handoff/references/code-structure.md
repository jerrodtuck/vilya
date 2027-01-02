# Code structure: vertical slices and size limits (#481)

Each crucible applies these rules. The crucibles link this file and keep no copy of the numbers.

These rules apply from 2027-01-01. Review a PR that was open before that date by the rule that it started with.
The earlier crucible text is at commit `a2b6b75` of `jerrodtuck/vilya`.
Run the audit on its repository after that PR.

## Vertical slices

Each repository uses vertical slices from the first commit.
One feature in one package or folder is a correct slice.
A small project needs no added layers.
A small command and a single script get no exemption.

Two exemptions stay:

- Generated code. The generator owns its layout.
- A Go library whose package layout is its public import path. The reviewer confirms this at each review.
  The Repo config cannot confirm it for all reviews.

## The two limits

| Limit | Value |
| --- | --- |
| File length | 400 lines |
| Function length | 60 body lines |

A file above the file limit is a 🔴 Blocker. A function above 60 body lines is a 🔴 Blocker.
Each limit applies to what a PR changes or adds. The ratchet below gives the result.

## What the limits count

| Term | Rule |
| --- | --- |
| File length | The lines of the file at the PR head, as `wc -l` gives them. Blank lines and comment lines count. |
| Function length | The lines from the first line of the body to the last line of the body. The signature line and the closing line do not count. Blank lines and comment lines count. A Python docstring counts. |
| Function | Each named function, method, closure and handler. A nested function counts in its parent and also alone. |
| Notebook length | The source lines of the code cells. |
| Changed | A file is changed if the PR diff has a line in it. A function is changed if the diff has a line in its body or signature. |

A reviewer can count with no tool.

## What is not counted

The limits apply to code files: programs, scripts, queries, notebooks and `.razor` files.
Prose, such as a Markdown document or a skill file, is not code. Stylesheets, HTML templates and configuration files are not code.
For all stacks, these files are not counted: test files, generated files, lock files and files that hold only data.
A generated file says that it is generated, or a tool wrote it.

| Crucible | Test files | Generated | Only data |
| --- | --- | --- | --- |
| go | `*_test.go` | a file with the `// Code generated ... DO NOT EDIT.` line | tables of literals with no logic, `testdata/`, embedded assets |
| python, ml | `test_*.py`, `*_test.py`, `conftest.py`, `tests/` | generated clients and protocol stubs | fixtures, constant tables, output cells of notebooks |
| django | as python, and `tests.py` | migrations that `makemigrations` wrote and nobody changed | fixtures |
| fastapi | as python | generated clients; Alembic migrations that a tool wrote and nobody changed | fixtures |
| nextjs | `*.test.*`, `*.spec.*`, `__tests__/`, `tests/` | generated API clients and type files, the build output | text and prompt tables, route maps, JSON |
| blazor | test projects | `*.g.cs`, `*.designer.cs`, EF migrations that a tool wrote and nobody changed, the scaffolded model snapshot | `.resx`, seed tables, `.sql` files that are data |

Apply these rules also:

- A `.razor` file is one file. Markup lines and `@code` lines count together.
- A method in `@code` or in a code-behind file is a function.
- A hand-written SQL query or procedure file is code, so the file limit applies. A procedure is a function.
- A migration that a person wrote or changed is code.
- A file that mixes a data table with logic is code. Move the table to its own file.

### Components with markup (React and Razor)

For a component, the function limit counts the logic only.
The returned markup is not counted in the function. It counts in the file limit.
For Razor, the `@code` block and the code-behind are the logic.

Logic inside a markup expression is a finding: a condition chain, a data transform or a handler body
that is written in the markup. Do not move code into the markup to pass the count.

Each function that is not a component has the limit of 60 body lines.

## The ratchet

| The file or function at the PR base | At the PR head | Result |
| --- | --- | --- |
| Does not exist, or is at or under the limit | At or under the limit | Pass |
| Does not exist, or is at or under the limit | Above the limit | Blocker, unless the per-file exception is given and the reviewer accepts it |
| Above the limit | At or under the limit | Pass |
| Above the limit | Shorter than at the base, still above the limit | Pass. The review names it as remaining debt. |
| Above the limit | The same length or longer | Blocker, unless the per-file exception is given and the reviewer accepts it |
| Above the limit | Not changed by the PR | No finding |

Compare a moved or renamed file or function with its old path.
Code that the PR does not change is not a finding of that PR.

## No mechanical split

A split follows a use case or a responsibility.
A file such as `part2`, or a function that is cut at an arbitrary line, is a finding and not a repair.

## The per-file exception

An exception is for one file or one function. No exception is for a whole repository.

1. Put a comment at the top of the file, or at the function.
2. Start the comment with `vilya-size-exception:` and give the reason.
3. Give the same reason in the PR description.

The reviewer accepts the exception or gives the Blocker.
The reviewer does not accept an exception with no reason, or with a reason that says only "large file".

## The Repo config row

The `Crucible variant` row holds the variant name only.
A row with other text, such as exemption text, is a finding for the orchestrator of that repository.
Report the row. Do not apply its exemption.

## The audit mode

The argument `audit` runs the whole-repository mode of the crucible.
With no argument, the crucible reviews a PR.

| Host | Invocation | Verified |
| --- | --- | --- |
| Claude Code | `/vl-crucible-<stack> audit` | Not yet run |
| Cursor | `/vl-crucible-<stack> audit` | Not verified |
| Codex | `$vl-crucible-<stack> audit` | Not verified |

Read the tracked files at the default branch.
Give one list in this order:

1. Files above the file limit, with the path and the line count.
2. Functions above the function limit, with the path, the name and the line count.
3. Feature logic outside a slice, with the path.
4. The proposed slices.

Change no file, issue, label or PR.
The orchestrator copies the list to one restructure issue on the board of that repository. The audit does not file it.
The restructure moves one slice in one PR, with no behavior change in that PR.
A restructure PR and a feature PR do not change the same files at the same time. The orchestrator orders them.

## Results

Each crucible links this table and states no result rule of its own.
The crucible gives findings and one result. It does not give a score. The callers use the result as a gate.

| Open at the end of the review | Result |
| --- | --- |
| No 🔴 and no unresolved check. Each 🟠 is repaired, or has a reason in the PR that the reviewer accepts. | `Ready` |
| One or more 🔴, a 🟠 with no accepted reason, or an unresolved check. Each one has a bounded repair inside this PR. | `Repair first` |
| The structure of the change is wrong, and repairs item by item do not make it `Ready`. | `Needs rework` |

- Give exactly one result. If the last row applies, it wins.
- In each other case with an open 🔴, a 🟠 with no accepted reason or an unresolved check, the result is `Repair first`.
- A check is unresolved when a crucible says to keep it unresolved, or to resolve it before acceptance.
- A 🟡 finding never changes the result.
- A merge waits for `Ready`.
- Before the PR opens, the reason for a 🟠 is the text that the PR description will carry.
- The earlier name of `Repair first` is `Ready after blockers`. It is not a form of `Ready`.

## Rules for each stack with a database

A change to an applied migration is a 🔴 Blocker. Make a new migration.
