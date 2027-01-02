---
name: vl-crucible-go
description: Unusually strict, refactor-oriented code-quality review for Go services, commands and libraries — one package per feature, small exported surfaces, internal/ boundaries, consumer-side interfaces and outcome-oriented SOLID. Use for PR review or "crucible" on a Go repo. Select one variant per repo.
codex-support: "shared-compatible"
codex-notes: "Go architecture, quality and remediation contract; read and apply directly."
codex-invocation: "$vl-crucible-go"
codex-prerequisites: "Matching stack source/diff and test toolchain; review authority does not grant implementation or merge authority."
---

# Crucible Code Quality Review — Go

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.


## Codex invocation

Use $vl-crucible-go when discovered, or explicitly read and apply this SKILL.md.
Slash examples below name companion skills; in Codex use their $vl-* invocation
or read/apply source. This does not activate another seat or expand authority.
The shared procedure and quality bar below apply unchanged.

Strict, **refactor-oriented** review of the current branch's changes. Every finding names a concrete
refactor. Be **ambitious** about structure: hunt for code-judo moves
that preserve behavior while making the implementation dramatically simpler.

This is the **Go instance** of the crucible method. Across all variants the
**byte-identical core** is the core prompt and the severity/reporting contract. Four pieces are
**stack-tuned**: the two stack sections — *VSA for Go* and *Go execution and IO* — the examples
in the SOLID and structural-non-negotiables rules, and the brownfield clause's examples (the rules
are shared everywhere; the examples speak this stack's language).

**Method lineage:** the crucible method is inspired by Cursor's "thermonuclear code review" prompt.

---

## The crucible method (shared across every stack variant)

### Core prompt

> Deep code-quality audit of the current branch's changes.
> Rethink structure to improve quality without changing behavior.
> Improve abstractions and modularity; reduce spaghetti; improve succinctness.
> Prefer deleting complexity over rearranging it. **For every problem, propose the refactor.**

### How to report — severity, then the refactor

The crucible gives findings and one result. It does not give a score. The callers use the result as a gate.
Emit **findings**, each tagged by severity and each carrying a concrete fix:

- 🔴 **Blocker** — structural / VSA regression, or a boundary / type-contract break.
- 🟠 **Should-fix** — a visible dramatic simplification was missed, or spaghetti / branching grew.
- 🟡 **Consider** — UI-layer guidance, modularity, legibility. Non-blocking; author's call.

Each finding carries: **where** (file:line) · **the smell** · **why it costs later** · **the
refactor** (the code-judo move — ideally deleting a branch/helper/mode rather than relocating it).

If the change has migrations, apply the [rules for each stack with a database](../vl-handoff/references/code-structure.md#rules-for-each-stack-with-a-database).

Close with a **merge-readiness signal**: one result from the [result table](../vl-handoff/references/code-structure.md#results). Add
the **top 1–3 refactors by leverage** (biggest complexity delete first). The deliverable is the
*direction of the refactor*, not a stamp.

**Tests:** apply the [test rule](../vl-handoff/references/test-rule.md) to each test that the change adds or that a finding asks for.

### SOLID — outcome-oriented (reinforces VSA, does not fight it)

Judge SOLID by outcomes, not ceremony. Do **not** reward wrappers or one-implementation abstractions
for their own sake — that collides with the anti-wrapper rule. Real SOLID reduces reasons-to-change
and isolates what varies; fake SOLID just adds indirection.

- **SRP** — one reason to change. A package parsing flags *and* applying business rules *and*
  writing reports is the smell; split along the seam, keep feature behavior in its slice.
- **OCP** — new cases arrive as new slices / handlers / strategies, not new `switch` / `if` arms
  grafted onto a shared function.
- **LSP** — a type must honor the contract of the interface it satisfies; an implementation that
  panics or returns an error on valid input is the flag.
- **ISP / DIP** — depend on abstractions **at the boundaries that actually vary** (file source,
  external service, clock), not everywhere. An interface with one implementation and
  no seam of change is not DIP — it's indirection. Abstract the boundary; call concrete code inside
  the slice.

### Structural non-negotiables (shared rules, stack-tuned examples)

0. Prefer the solution that makes the code feel inevitable — delete whole branches/helpers/modes.
1. Apply the [code structure rules](../vl-handoff/references/code-structure.md): vertical slices and size limits, from 2027-01-01.
   (Split a growing slice package into files by use case, never into a module-wide `util` package.)
   One feature in one package or folder is a correct slice, so a small project needs no added layers.
   A `Crucible variant` row with text other than the variant name is a finding for the orchestrator of that repository.
   With the argument `audit`, run the audit mode of those rules and change nothing.
2. No random spaghetti growth — special cases earn their own abstraction.
3. Bias toward cleaning the design, not accepting "it works."
4. Prefer direct, boring code over magic.
5. **Thin wrappers / one-implementation interfaces** that add indirection without clarity are a smell.
6. **`any` / unchecked type assertions / `//nolint` without a reason / a discarded error (`_ =`)**
   papering over an unclear boundary is a smell.

---

## Automated checks and Crucible judgment

Use three groups within the existing review method:

1. **Enforced checks:** run configured dependency-boundary, unsafe-type and recognized async checks through established tools. Also enforce the file length and function length limits of the [code structure rules](../vl-handoff/references/code-structure.md); a reviewer can count them with no tool. Record actual commands and results. Preserve allowed public contracts and acyclic direction. Keep relevant indirect paths, aliases and type-only dependencies in graph checks.
2. **Advisory signals:** broad catches, silent defaults, casts/double assertions, direct IO, lifetime smells and component duplication need context. Keep justified exceptions. A signal blocks only when a concrete defect independently warrants it. Do not convert advisory warnings into errors with blanket zero-warning settings.
3. **Crucible judgment:** assess slice ownership, cohesion, useful abstractions, genuinely shared code, policy/handler extraction, state placement and refactor cost. Implementation count, route line limits and complexity scores do not replace this judgment. This is about all judgment other than the two size limits. Keep the existing severity and concrete-refactor contract.

Run tools before broad cleanup. Baseline legacy debt by exact site/rule or source/target/reason; retain enforcement for new violations. Keep tests as source-scoped consumers, and forbid production imports of tests. Exclude generated output without hiding handwritten adapters or production graph paths. Treat generation parity, migration history and affected workflow evidence as separate gates.

Lint success does not prove dependency-injection completeness, deployed provider identity or successful runtime interaction. Exercise affected integration paths separately. During skill installation or sync, inspect and preserve deliberate repo-local extensions; do not replace product invariants with the generic variant.

Run these commands in each affected module, and record each command and its result:

- `go build ./...`
- `go vet ./...`
- `go test ./...`
- `golangci-lint run`, only if the repo has a golangci-lint config file.

`./...` does not enter a directory that has its own `go.mod`, and it skips `vendor` and `testdata`
([package patterns](https://pkg.go.dev/cmd/go#hdr-Package_lists_and_patterns)). A repo with more
than one module needs one run for each affected module. This skill installs no tool. If a tool is
absent, report the check as not run.

The compiler enforces two boundaries: it refuses an import cycle, and it refuses an import of an
`internal` package from outside its tree. A successful build proves those two boundaries only.
It does not prove that a slice uses only the exported surface of another slice.

For the other import directions, use the repo's lint rule if one exists.
[`depguard`](https://golangci-lint.run/docs/linters/configuration/) in golangci-lint checks imports
against allow and deny lists, and a rule can apply to a file glob. It is not enabled by default.
With no rule of its own, it allows the standard library only, so give it explicit rules.
The golangci-lint linter list names no linter for import cycles or architecture layers.
This shape follows the golangci-lint version 2 documentation. Vilya has not run it:

```yaml
version: "2"
linters:
  enable:
    - depguard
  settings:
    depguard:
      rules:
        orders-uses-billing-surface:
          files:
            - "**/internal/orders/**"
          deny:
            - pkg: example.com/shop/internal/billing/store
              desc: use the exported surface of billing
```

---

## Selection and proportionality

Use this variant for Go services, commands, daemons and libraries.
Select **one variant per repo**; do not stack reviews or inherit another variant's scaffolding.

Review each Go module as its own unit. A repo can hold more than one module.

The slice rules below are Vilya design intent, not a Go standard. The go.dev pages do not use the
terms "vertical slice" or "package by feature". [Organizing a Go module](https://go.dev/doc/modules/layout)
gives the layouts that Go recommends: one package for a basic command or library, supporting
packages in `internal/`, and commands in `cmd/`.

The slice rules apply to each module, a one-command program and a library included. One package for
one feature is a correct slice. Do not manufacture packages or layers.

Do not demand slices from these two:

- **A generated package.** The generator owns its layout.
- **A library whose package layout is its public import path.** Confirm this at each review. The
  Repo config cannot confirm it for all reviews.

For these, keep clear responsibilities and apply the shared method.

## VSA for Go — presumptive 🔴 blockers (stack-specific)

Blockers unless the author justifies clearly. Each rule names its source. A rule marked
**Vilya convention** has no go.dev source. Do not cite it as a Go rule in a finding.

1. **Feature logic outside its slice** — one package for each feature. That package holds the
   feature's handlers, logic, queries and types. A feature can have sub-packages below it.
   New feature logic in the package of another feature, or in a shared package, is the finding.
   *Vilya convention.*
2. **Layer packages** — a package that groups the code of many features by technical layer is the
   finding: `handlers`, `services`, `models`, `repositories`. A file named `handler.go` inside a
   feature package is not a finding. Name a package for what it provides.
   *Source:* go.dev calls `util`, `common`, `misc`, `api`, `types` and `interfaces` meaningless
   names ([package names](https://go.dev/wiki/CodeReviewComments#package-names)). It does not
   name the layer packages; that part is a *Vilya convention*.
3. **Reach into the hidden parts of another slice** — a slice exports a small surface, and another
   slice uses that surface only. Four findings: an import of a package that the owning slice does
   not offer as its surface; a query on the tables of another slice; a read of the files of
   another slice by path, also from a test; an exported identifier that exists only to let another
   slice reach inside. Hide the parts in `<feature>/internal/`.
   Code can import a package below an `internal` directory only if it shares the import path above
   that directory ([internal packages](https://pkg.go.dev/cmd/go#hdr-Internal_packages)).
   So `internal/` at the module root does not separate slices: each package below the module root
   can still import it. The compiler refuses an import cycle
   ([spec](https://go.dev/ref/spec#Import_declarations)), so a cycle is never a finding.
   The finding is the workaround: a shared package or an interface that exists only to break a
   cycle between two slices. *The mechanism is Go. The small-surface rule is a Vilya convention.*
4. **Interface on the wrong side** — the package that uses an interface defines it and keeps it
   small. Two findings are 🔴: a shared `interfaces` or `contracts` package that slices import to
   reach each other, and an interface that the implementing slice exports only for mocks.
   An interface with one implementation and no test or boundary need is 🟠 under non-negotiable 5.
   *Source:* [interfaces](https://go.dev/wiki/CodeReviewComments#interfaces). That page is a list of
   common review comments, not a complete style guide. Accept a justified exception.
5. **Feature logic in `main`** — in a program with more than one feature, `main` reads the
   configuration, constructs the slices, connects them and starts them. Feature rules in `main` are
   the finding. *Vilya convention.* go.dev says that `package main` is
   often larger than other packages, so judge the feature logic, not the size.
6. **Shared packages with feature logic or reversed imports** — a shared package holds real shared
   needs only, such as the database pool, logs and sign-in. It holds no feature rule and no
   feature-specific IO, and it imports no slice. Lift code into shared only when more than one slice
   needs it and it is feature-agnostic. *Vilya convention.*
7. **Applicable boundaries unenforced** — the compiler enforces `internal` and refuses cycles.
   For the other import directions, use the lint rule of the repo, such as `depguard`.
   Check the actual import paths and the declared exceptions. A real violation is 🔴;
   a missing lint rule alone is 🟠, not proof of a violation. When both exist, report the violation
   and the missing rule separately, each with a concrete fix.

A test file in an external `_test` package is compiled as a separate package
([test packages](https://pkg.go.dev/cmd/go#hdr-Test_packages)). Such a test can import more than
one slice for an integration test. It uses the exported surfaces. The `internal` rule names no
exemption for a test file.

### Boundary examples — review the imports, not the folder names

The examples use the invented module `example.com/shop`.

Permitted composition in `cmd/shopd/main.go`:

```go
package main

import (
	"example.com/shop/internal/billing"
	"example.com/shop/internal/orders"
	"example.com/shop/internal/platform/db"
)

func main() {
	pool := db.Open()
	// main connects two slices through their exported surfaces.
	// orders declares the small interface that billing.Service satisfies.
	orders.NewService(pool, billing.NewService(pool)).Run()
}
```

Prohibited inside `internal/orders/place.go` (a slice):

```go
import "example.com/shop/internal/billing/store" // the storage of another slice
```

Refactor the second example in two steps. First, move the package to
`internal/billing/internal/store`, so that the compiler refuses the import. Second, let `orders`
declare a small interface for the one call that it needs, and let `main` supply `billing.Service`.
A query on the billing tables from `orders`, or a read of a billing file by its path, is the same
fault without an import. The compiler and the lint rule do not show it, so read the queries and
the file paths.

---

## Go execution and IO — guidance, not blockers (stack-specific)

Non-blocking 🟡 review questions. Escalate to 🔴 only for an actual security, data/resource or
contract break, not for a preferred style:

- **Context** — most functions that use a `context.Context` accept it as the first parameter,
  and an IO call receives the context of its caller. Do not keep a `Context` in a struct type.
  Two exceptions are documented: a method whose signature must match an interface of the standard
  library or a third party, and a rare case of backward compatibility
  ([contexts](https://go.dev/wiki/CodeReviewComments#contexts),
  [Contexts and structs](https://go.dev/blog/context-and-structs)).
- **Errors** — add context to an error at the boundary that knows it. Use `%w` when the caller
  must examine the cause, and examine it with `errors.Is` or `errors.As`. Do not wrap an error when
  that exposes an implementation detail: a wrapped error becomes part of the API of the package
  ([Working with Errors in Go 1.13](https://go.dev/blog/go1.13-errors#whether-to-wrap)).
  Do not discard an error with `_`.
- **Goroutines** — each goroutine has an owner and an end. Make it clear when, or whether, it exits
  ([goroutine lifetimes](https://go.dev/wiki/CodeReviewComments#goroutine-lifetimes)). Check the
  cancellation and the shutdown path of each new goroutine. Do not require concurrency where
  sequential code meets the use case.
- **Package-level state** — avoid a package-level variable that changes after start. Pass the
  dependency in a parameter or keep it in a struct that `main` constructs. *Vilya convention*;
  go.dev does not prohibit globals. Escalate only for an actual data race or a hidden dependency
  between slices.
- **Build constraints** — code for one operating system needs a constraint. Two forms are correct:
  a `//go:build windows` line before the package clause, or a file name with a suffix such as
  `_windows.go`, which is an implicit constraint
  ([build constraints](https://pkg.go.dev/cmd/go#hdr-Build_constraints)). Verify that the package
  still builds for each supported operating system, and report each one that was not built.
- **Configuration** — read the environment and flags in `main`, validate once, and pass typed
  settings to the slices. Avoid scattered `os.Getenv` calls and secrets in logs.
- **Resources** — the creator or the caller owns the lifetime of a file, connection, transaction
  or timer. Check `Close`, `defer` order and timeouts on external calls.
- **Generated code** — a generated file has a line that matches `^// Code generated .* DO NOT EDIT\.$`
  before the first code ([go generate](https://pkg.go.dev/cmd/go#hdr-Generate_Go_files_by_processing_source)).
  Regenerate it from its source. A hand edit that hides a broken generator is 🔴.
- **Tests** — keep the tests of a feature in its package. Cover the affected boundary, the IO
  failures and the command outcome. Prefer a test through the exported surface.

---

## Brownfield clause — repos mid-migration to feature packages

In a repo that did **not** start sliced (one large `main` package, or module-wide
`handlers/` + `services/` + `models/`) and is being migrated incrementally:

- The size limits of the code structure rules apply to legacy code too, through their ratchet.
  [The ratchet](../vl-handoff/references/code-structure.md#the-ratchet) gives the result for the size of a file or function that the PR changes.
- Judge the diff, not the repo.
- **Pre-existing layer packages are legacy, not a regression** — flag them 🟡 as a *migration
  candidate* ("this touched `services/invoice.go`; when you next own this flow, move it into the
  `billing` package"), never 🔴 merely for their existing structure.
- The one hard rule that still bites: growing a legacy layer package or a large `main` package
  for a **new** feature is 🔴 — new feature work belongs in its slice even while the old core is
  layered.
- Move old code one slice at a time. Do not demand a full rewrite, and do not make one in a
  feature PR.
- Actual security, data/resource and type-contract breaks are **never** downgraded, brownfield or not.
- Track broader migration as an Epic + per-feature sub-issues, not a ride-along feature rewrite.

---

## Component baseline — review the repo policy

This check applies only to actual UI, such as rendered templates and embedded web components.
For a Go change with no UI, report **not applicable — no UI changed**. For a change with UI, read
**Component baseline** and **Custom component policy** in the repo's
`docs/project-tracking/GITHUB-PROJECTS.md`, compare each new custom primitive with the configured
library, and treat a missing required approval as a blocker for that primitive.
Blank/missing means **unknown**, not `none` or `n/a`: report the missing config and resolve it before accepting affected custom primitives.

---

## Primary review questions

- Is there a code-judo move that deletes a whole *category* of complexity?
- Does this belong in an existing feature package?
- Does `main` connect the slices, or does one slice reach into the parts of another?
- Does a slice hide its parts in `<feature>/internal/`, or does it only trust the folder name?
- Does a package or an interface exist only to break an import cycle?
- Did a shared package grow feature logic, feature IO or an import of a slice?
- Does the package that uses an interface define it, and is the interface small?
- Does each new goroutine have an owner, a cancellation path and an end?
- Does each IO call receive the context of its caller?
- Is the change inside the exemption for generated code or for a public import-path layout?

## Output order

1. 🔴 Security, data/resource and import boundary breaks
2. 🔴 Structural regressions / VSA violations (new & modified features)
3. 🟠 Missed dramatic simplification
4. 🟠 Spaghetti / branching growth
5. 🔴/🟠 Type-contract problems (unsafe casts, unvalidated input)
6. 🔴/🟠 File-size / decomposition and missing boundary enforcement
7. 🟡 Go execution and IO guidance
8. 🟡 Legacy migration candidates (brownfield repos)
9. **Merge-readiness signal + top refactors by leverage**

## The bar (refactor lens, not a rubber stamp)

Correct behavior is not enough. These are examples of 🔴 and 🟠 findings. The [result table](../vl-handoff/references/code-structure.md#results) gives their effect:

- an actual security, data/resource or type-contract break
- a clear structural / VSA regression in new or modified features
- a cross-feature import of hidden parts, a reverse import or a package that only breaks a cycle
- a shared interface package that connects slices
- a hand-edited generated artifact
- an obvious missed simplification on a visible path
- a size blocker from the [code structure rules](../vl-handoff/references/code-structure.md)
- feature logic or feature-specific IO in shared
- **new** feature work added to a legacy layer package or a large `main` package instead of a slice

Good phrases:

- `connect these slices in main; keep the storage package in its owning slice`
- `move this package below <feature>/internal/ so that the compiler refuses the import`
- `missing enforcement is a separate should-fix; show the actual violating import`
- `declare this interface in the package that uses it; keep one method`
- `this package exists only to break a cycle; merge the two slices or invert the call in main`
- `regenerate this file from its source; keep the adapter in the feature`
- `code-judo: can these branches collapse behind one handler/policy?`
- `legacy layer package — migration candidate when you next own this feature`

## New-model recalibration

Apply this section only when the operator asks about a newly released model or a
routing recalibration. Route execution to the Vilya Codex orchestrator and require
it to read the full model routing and repair contract at `../vl-orch-codex/references/model-routing.md` in full.
This skill keeps its normal lane and grants no paid API, deployment or publication
authority.

Screen current independent benchmark evidence and official model capabilities and
pricing before running Vilya tests. Challenge the lowest applicable proven seat first.
Run only the smallest matched fixture needed to test what external data cannot show:
skill adherence, repair rate, accepted workflow cost or native Codex transfer. Promote
only after accepted evidence and focused native confirmation; ties, incomplete runs
and exhausted limits keep the incumbent.

The website is the evidence and policy surface, not a paid-execution control. Keep
credentials and launches operator-only. Publish the sanitized result, limitations and
routing change on `/evaluation`; update affected skills only when evidence changes the
route. This avoids repeating a full model tournament for every release.
