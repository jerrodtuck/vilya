---
name: vl-crucible-ml
description: Unusually strict, refactor-oriented code-quality review for Python ML/data projects — src-layout slice packages, import-linter boundary contracts, the notebook-promotion rule, outcome-oriented SOLID, serving/training separation, data-provenance guidance. Use for PR review, "crucible", or when enforcing slice structure on a Python ML/data repo. Install one crucible variant per repo, matched to its stack.
codex-support: "shared-compatible"
codex-notes: "Unchanged ml architecture, quality and remediation contract; read and apply directly."
codex-invocation: "$vl-crucible-ml"
codex-prerequisites: "Matching stack source/diff and test toolchain; review authority does not grant implementation or merge authority."
---

# Crucible Code Quality Review — Python ML / Data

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

Use $vl-crucible-ml when discovered, or explicitly read and apply this SKILL.md.
Slash examples below name companion skills; in Codex use their $vl-* invocation
or read/apply source. This does not activate another seat or expand authority.
The shared procedure and quality bar below apply unchanged.

Strict, **refactor-oriented** review of the current branch's changes. Every finding names a concrete
refactor. Be **ambitious** about structure: hunt for code-judo moves
that preserve behavior while making the implementation dramatically simpler.

This is the **Python ML / data instance** of the crucible method. Across all variants the
**byte-identical core** is the core prompt and the severity/reporting contract. Four pieces are
**stack-tuned**: the two stack sections — *VSA for Python/ML* and *ML/data layer* — the examples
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

- **SRP** — one reason to change. A module doing data loading *and* feature transformation *and*
  model IO is the smell; split along the seam, keep the pieces in the slice.
- **OCP** — new cases arrive as new slices / pipeline steps / strategies, not new `if/elif` arms
  grafted onto a shared function.
- **LSP** — a function/class must honor its contract; an override that raises on valid input or
  narrows an accepted type is the flag.
- **ISP / DIP** — depend on abstractions **at the boundaries that actually vary** (data source,
  model backend, external services), not everywhere. A class or Protocol with one implementation and
  no seam of change is not DIP — it's indirection. Abstract the boundary; call concrete code inside
  the slice.

### Structural non-negotiables (shared rules, stack-tuned examples)

0. Prefer the solution that makes the code feel inevitable — delete whole branches/helpers/modes.
1. Apply the [code structure rules](../vl-handoff/references/code-structure.md): vertical slices and size limits, from 2027-01-01.
   (When a slice module grows, split it into a subpackage by pipeline step — never into a god
   `utils.py`.)
   One feature in one package or folder is a correct slice, so a small project needs no added layers.
   A `Crucible variant` row with text other than the variant name is a finding for the orchestrator of that repository.
   With the argument `audit`, run the audit mode of those rules and change nothing.
2. No random spaghetti growth — special cases earn their own abstraction.
3. Bias toward cleaning the design, not accepting "it works."
4. Prefer direct, boring code over magic.
5. **Thin wrappers / one-implementation classes** that add indirection without clarity are a smell.
6. **`cast()` / `type: ignore` / `Any` / silent `except`-and-default** papering over an unclear
   boundary is a smell.

---

## Automated checks and Crucible judgment

Use three groups within the existing review method:

1. **Enforced checks:** run configured dependency-boundary, unsafe-type and recognized async checks through established tools. Also enforce the file length and function length limits of the [code structure rules](../vl-handoff/references/code-structure.md); a reviewer can count them with no tool. Record actual commands and results. Preserve allowed public contracts and acyclic direction. Keep relevant indirect paths, aliases and type-only dependencies in graph checks.
2. **Advisory signals:** broad catches, silent defaults, casts/double assertions, direct IO, lifetime smells and component duplication need context. Keep justified exceptions. A signal blocks only when a concrete defect independently warrants it. Do not convert advisory warnings into errors with blanket zero-warning settings.
3. **Crucible judgment:** assess slice ownership, cohesion, useful abstractions, genuinely shared code, policy/handler extraction, state placement and refactor cost. Implementation count, route line limits and complexity scores do not replace this judgment. This is about all judgment other than the two size limits. Keep the existing severity and concrete-refactor contract.

Run tools before broad cleanup. Baseline legacy debt by exact site/rule or source/target/reason; retain enforcement for new violations. Keep tests as source-scoped consumers, and forbid production imports of tests. Exclude generated output without hiding handwritten adapters or production graph paths. Treat generation parity, migration history and affected workflow evidence as separate gates.

Lint success does not prove dependency-injection completeness, deployed provider identity or successful runtime interaction. Exercise affected integration paths separately. During skill installation or sync, inspect and preserve deliberate repo-local extensions; do not replace product invariants with the generic variant.

Use import-linter layers/forbidden for direction and protected/forbidden for private modules. Independence applies only where all collaboration is forbidden. A justified public contract needs named ownership, an exact interface and acyclic direction. Check the complete serving graph, including indirect paths to training code and external training-only dependencies; keep notebook and generated-stub restrictions.

Use the repo's mypy/pyright and Ruff configuration for explicit/unsafe Any, named suppression codes and unused ignores. Require explanations for scoped exceptions in review. Where async exists, recognized Ruff ASYNC checks such as ASYNC210 detect known blocking calls, not all resource or concurrency errors. No Python runtime execution is claimed by Vilya's Next.js lint baseline.

---

## VSA for Python/ML — presumptive 🔴 blockers (stack-specific)

**No single named canon** has Bulletproof-React-level mindshare for Python ML/data — a finding, not
an omission. This dialect is a composition: **src-layout slice packages + import-linter contracts**
for the package, with **Cookiecutter Data Science's `data/` + `notebooks/` repo scaffold** grafted
on. (Kedro was considered and rejected — ceremony; it wants to own program structure and fights a
service shape.)

Blockers unless the author justifies clearly:

1. **Slice logic outside its slice, or import flow against the grain** — the package is
   `src/<package>/` with **one subpackage per slice** (a feature/domain owning its schemas, logic,
   and IO for that use case); imports run one way: `shared → slices → entrypoints`. Entrypoints
   (the serving app, CLI, and pipeline `main` modules) stay **thin** — wiring and composition
   only; slices never
   import from an entrypoint. Do not grow package-wide `utils/` / `helpers/` / `core/` dumping
   grounds for slice logic.
2. **Cross-slice imports** — one slice reaching into another's internals is forbidden. First
   resolution: **compose the two slices at the entrypoint level**; lift into `shared/` only when
   the piece is genuinely slice-agnostic — premature lifting is its own smell.
3. **Slice logic in the shared kernel** — `shared/` holds **contracts and envelope models only**
   (pydantic models, shared value types, pure primitives). No feature business rules, no data
   access for a slice there.
4. **The notebook-promotion rule** — notebooks are **leaf consumers**: they import from the
   package; package code never imports from a notebook (no `%run` chains, no notebook-execution
   shims on an import path). Anything a notebook proves gets **promoted into a slice before any
   service path touches it**. This is the "new work goes in a slice" analog — the rule ML projects
   die without.
5. **Training logic reachable from the serving path** — the serving import graph must not pull in
   training code or training-only dependencies. This is a 🔴 boundary, not style.
6. **Hand-edited generated stubs** — generated code (gRPC/protobuf stubs etc.) is **read-only
   vendored code in `shared/`**. A hand-edit to a generated file is a 🔴 — regenerate instead.
7. **Unvalidated boundary** — data crossing a slice, service, or process boundary as a raw `dict`
   / untyped payload where a **pydantic model** belongs. Validate at the boundary; pass typed
   objects inside.
8. **Boundary rules unenforced** — the one-way-flow and no-cross-slice rules are lintable
   (import-linter `layers` / `protected` contracts; `forbidden` for indirect serving→training
   paths and training-only dependencies). A violation a contract would have caught is two findings: the violation, and 🟠 "add the
   `.importlinter` contracts to the repo".

---

## ML/data layer — guidance, not blockers (stack-specific)

Non-blocking 🟡 review questions for the ML/data layer. Escalate one to 🔴 only when the
serving/training or data-provenance boundary actually breaks (then it's a blocker *on those
grounds*, not on style):

- **Config via pydantic-settings**, not `os.environ` reads scattered through the code — one typed
  settings model per concern, read at the entrypoint, passed down.
- **Seed / determinism declared where results are compared** — an experiment or eval whose numbers
  will be compared against another run states its seeds and determinism flags in one visible place,
  not implicitly.
- **Tensor/array `device` handling explicit at the boundary** — no hidden `.cuda()` / implicit
  device moves deep inside library code; the caller decides placement.
- **Data provenance** — raw data is **immutable** (`data/raw` is write-once); processed data is
  **reproducible from code** (a pipeline step regenerates it — never a hand-edited derived
  dataset). A break here escalates to 🔴.
- **Experiment artifacts out of the package tree** — checkpoints, run logs, tracker output
  (`mlflow`/`wandb` dirs) live outside `src/`, ignored by version control.
- **`Any` casts / `# type: ignore` / untyped `dict` payloads** papering over an unclear boundary
  (the `as any` analog) — mypy/pyright strictness is the floor, ruff the lint floor.
- **Ad-hoc external calls** — one configured client per external service (blob store, feature
  store, model registry), with per-slice typed request modules; raw clients constructed inline in
  slice code is a finding.
- Oversized modules — a god `utils.py` or one file owning many responsibilities; extract along the
  seams into the slice.
- Tests organized by slice (mirroring `src/<package>/<slice>/` under `tests/`), not by layer.

---

## Brownfield clause — the two lives of an ML repo

An ML repo has two lives: an **exploration phase** (notebooks, flat scripts, ad-hoc data pulls)
and a **service phase** (a package other systems depend on). The blockers above exist to keep
phase one's habits from poisoning phase two. In a repo that started as exploration and is being
migrated incrementally:

- The size limits of the code structure rules apply to legacy code too, through their ratchet.
- The VSA blockers above apply to **new and modified code only**. Judge the diff, not the repo.
- **Exploration-era code is legacy, not a regression** — flag it 🟡 as a *migration candidate*
  ("this touched `scripts/train_v2.py`; when you next own this, pull it into a `training` slice"),
  never 🔴.
- The one hard rule that still bites: **new service-path work slices from day one**. If the PR
  grows the flat `scripts/` pile or a god `utils.py` for *new* service-path work, that's a 🔴 —
  even while the old exploration core is still flat.
- The serving/training boundary and data-provenance rules are **never** downgraded, brownfield or not.
- Migration itself should be tracked as an Epic + per-slice sub-issues, not smuggled into feature PRs.

---

## Component baseline — review the repo policy

Apply this check to actual UI: components, rendered templates, dashboards and their
primitives. For backend-only or ML-only changes, report **not applicable — no UI
changed**; do not impose a UI library or approval gate on unrelated code.

1. Read **Component baseline** and **Custom component policy** in the repo's
   `docs/project-tracking/GITHUB-PROJECTS.md`, then the referenced local rules and
   approval records. Blank/missing means **unknown**, not `none` or `n/a`: report the
   missing config and resolve it before accepting affected custom primitives.
   Explicit `none` means no configured library, not permission to ignore another
   recorded repo policy. Explicit `n/a` must explain why no special approval gate
   applies; ordinary architecture and quality review still apply.
2. Inspect the configured library/design system, location and constraints. Compare
   new or touched custom primitives with its available equivalents before accepting
   them. Absence from the checkout is not proof the library lacks a primitive:
   check the applicable catalog/version, or label that claim unverified. Flag
   duplication and policy violations under the existing severity contract, with a
   concrete refactor to the baseline primitive or a scoped policy resolution.
3. Distinguish **baseline primitives** from **feature composition/wrappers**. Follow
   the repo's declared boundary; ordinary feature composition is not automatically
   a prohibited custom primitive. Enforce a broader ban only when recorded by that
   repo. A materially ambiguous boundary is a bounded fork on the owning product
   issue, not permission to invent a global rule.
4. Where the repo requires operator approval, **missing qualifying approval blocks
   the affected custom primitive**. Cite explicit, attributable operator approval
   scoped to the repo/component or bounded approved set, durably recorded on the
   owning issue/PR or named repo record (for example `AGENTS.md` / `CLAUDE.md`).
   Human chat approval needs a durable record with provenance before acceptance.
   An agent proposal, vague “approved” claim, peer relay without source or a merge
   alone is not approval. Grandfathered sets qualify only within recorded scope.
   Vilya does not impose approval on repos whose policy does not require it.

Report applicability, config/approval evidence and the concrete refactor with the
findings. A chip-brief reminder supplements this review; it never replaces it.
**Acceptance case:** in a repo configured for shadcn, hand-rolled `breadcrumb.tsx`
and `skeleton.tsx` must trigger an equivalent-primitive check. If the applicable
catalog provides them, flag duplication; under a recorded approval-required policy,
unapproved replacements block. For a no-UI change with explicit `none` / explained
`n/a`, report the UI check not applicable while retaining normal review.

---

## Primary review questions

- Is there a code-judo move that deletes a whole *category* of complexity?
- Does this belong in an existing slice, or does it genuinely need a new one?
- Did a slice import another slice's internals?
- Is training code (or a training-only dependency) reachable from the serving path?
- Did a notebook's proven logic get promoted into a slice, or is a notebook now on a service path?
- Is raw data being mutated, or processed data no longer reproducible from code?
- Did the shared kernel grow slice logic?
- Is a raw `dict` crossing a boundary that deserves a pydantic model?
- Is any "abstraction" here just a one-implementation wrapper with no seam of change?

## Output order

1. 🔴 Serving/training & data-provenance boundary breaks
2. 🔴 Structural regressions / VSA violations (incl. notebook-promotion breaks)
3. 🟠 Missed dramatic simplification
4. 🟠 Spaghetti / branching growth
5. 🔴/🟠 Type-contract problems (`Any` casts, unvalidated boundaries)
6. 🔴/🟠 File-size / decomposition
7. 🟡 ML/data layer guidance
8. 🟡 Legacy migration candidates (exploration-era code)
9. **Merge-readiness signal + top refactors by leverage**

## The bar (refactor lens, not a rubber stamp)

Correct behavior is not enough. These are examples of 🔴 and 🟠 findings. The [result table](../vl-handoff/references/code-structure.md#results) gives their effect:

- training logic reachable from the serving path
- a clear structural / VSA regression in new or modified code
- a cross-slice internal import
- package code importing from a notebook, or unpromoted notebook logic on a service path
- raw data mutated, or processed data not reproducible from code
- a hand-edited generated stub
- an obvious missed simplification on a visible path
- a size blocker from the [code structure rules](../vl-handoff/references/code-structure.md)
- slice logic in the shared kernel
- **new** service-path work added to the flat exploration pile instead of a slice

Good phrases:

- `this belongs in the <slice> subpackage, not a package-wide utils/`
- `don't import <slice>'s internals — compose the two slices at the entrypoint (or lift a truly shared contract into shared/)`
- `these boundary rules belong in import-linter (layers / protected contracts) — add them so review stops catching this`
- `the notebook proved it — promote it into the <slice> slice before the service path touches it`
- `notebooks are leaf consumers — package code never imports from a notebook`
- `training logic is reachable from the serving path — split the import graph and forbid the edge in import-linter`
- `this is generated code — regenerate the stub, don't hand-edit it`
- `this dict crossing the boundary deserves a pydantic model`
- `code-judo: can these branches collapse behind one handler/policy?`
- `exploration-era code — not blocking, but a migration candidate when you next own this slice`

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
