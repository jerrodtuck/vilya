---
name: vl-crucible-fastapi
description: Unusually strict, refactor-oriented code-quality review for FastAPI / Python projects — domain-package (bounded-context) architecture per fastapi-best-practices, outcome-oriented SOLID, structural simplification, async/blocking-IO and dependency-injection guidance. Use for PR review, "crucible", or when enforcing domain-package structure on a FastAPI repo. Install one crucible variant per repo, matched to its stack.
codex-support: "shared-compatible"
codex-notes: "Unchanged fastapi architecture, quality and remediation contract; read and apply directly."
codex-invocation: "$vl-crucible-fastapi"
codex-prerequisites: "Matching stack source/diff and test toolchain; review authority does not grant implementation or merge authority."
---

# Crucible Code Quality Review — FastAPI / Python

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

Use $vl-crucible-fastapi when discovered, or explicitly read and apply this SKILL.md.
Slash examples below name companion skills; in Codex use their $vl-* invocation
or read/apply source. This does not activate another seat or expand authority.
The shared procedure and quality bar below apply unchanged.

Strict, **refactor-oriented** review of the current branch's changes. Every finding names a concrete
refactor. Be **ambitious** about structure: hunt for code-judo moves
that preserve behavior while making the implementation dramatically simpler.

This is the **FastAPI / Python instance** of the crucible method. Across all variants the
**byte-identical core** is the core prompt and the severity/reporting contract. Four pieces are
**stack-tuned**: the two stack sections — *VSA for FastAPI* and *FastAPI layer* — the examples in
the SOLID and structural-non-negotiables rules, and the brownfield clause's examples (the rules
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

- **SRP** — one reason to change. A route doing validation *and* business logic *and* response
  shaping is the smell; split along the seam (schema, service, response model), keep the pieces in
  the domain package.
- **OCP** — new cases arrive as new services / dependencies / policies, not new `if/elif` arms
  grafted onto a shared function.
- **LSP** — a function/class must honor its contract; an override that raises on valid input or
  narrows an accepted type is the flag.
- **ISP / DIP** — depend on abstractions **at the boundaries that actually vary** (data source,
  external APIs, transport), not everywhere. A class or Protocol with one implementation and no seam
  of change is not DIP — it's indirection. Abstract the boundary; call concrete code inside the domain.

### Structural non-negotiables (shared rules, stack-tuned examples)

0. Prefer the solution that makes the code feel inevitable — delete whole branches/helpers/modes.
1. Apply the [code structure rules](../vl-handoff/references/code-structure.md): vertical slices and size limits, from 2027-01-01.
   (When a domain's `service.py` or `router.py` grows, split it into a package by sub-domain.)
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

Use import-linter layers/forbidden for direction and protected/forbidden for private domain modules. Preserve the justified explicit public-module collaboration above, with named ownership and acyclic direction; independence is only for domains with no permitted collaboration.

Use the repo's mypy/pyright and Ruff checks for explicit/unsafe Any and suppression codes. Enable applicable Ruff ASYNC checks (for example ASYNC210 for recognized blocking HTTP calls). Require named, explained scoped suppressions and unused-ignore checks. Tool support for codes does not validate the explanation or prove all blocking/concurrency errors absent. Preserve FastAPI schema and dependency/lifespan contracts; lint does not prove request wiring.

---

## VSA for FastAPI — presumptive 🔴 blockers (stack-specific)

Blockers unless the author justifies clearly:

1. **Domain logic outside its package, or import flow against the grain** — imports run one way:
   `global src → domains → app entrypoint`. A domain owns `src/<domain>/` — `router.py` ·
   `schemas.py` · `service.py` · `models.py` · `dependencies.py` (growing `config.py` /
   `constants.py` / `exceptions.py` as needed — the fastapi-best-practices / Netflix Dispatch
   package shape). The entrypoint (`main.py` / app factory) stays **thin** — it builds the app and
   includes domain routers; domains never import from it. Do not grow app-wide `routers/` /
   `services/` / `crud/` layer-cake folders for domain logic.
   (Existing layer-cake in a brownfield repo: 🟡 migration candidate, not 🔴.)
   A generic **global `src/`** (custom pydantic base model, db setup, shared pagination primitives)
   is legitimate app-wide code — the dumping-ground rule applies to *domain-specific* logic only.
2. **Cross-domain imports** — one domain reaching into another's internals is forbidden. First
   resolution: **compose the two domains at the app/entrypoint level**; lift into the global `src/`
   only when the piece is genuinely domain-agnostic — premature lifting is its own smell. Where a
   cross-domain dependency is truly justified, import the other domain's explicit public module by
   name (`from src.auth import service as auth_service`), never its internals.
3. **Domain logic in the shared kernel** — the global `src/` holds framework-agnostic primitives,
   contracts (the custom pydantic base model), and pure utilities only. No domain business rules,
   no domain data access there.
4. **Untyped boundary** — data crossing the HTTP or domain boundary without a pydantic model.
   `schemas.py` owns the contract; validation belongs in the model (constrained types, enums,
   validators), not hand-rolled in routes. A bare dict or `Any` cast at a boundary is this stack's
   `as any`.
5. **Config/secret boundary break** — settings live in per-domain `BaseSettings`
   (pydantic-settings), not scattered `os.environ` / `os.getenv` reads; secrets, engines, and
   clients are never **constructed at import time** in a module a router drags in — build them
   behind `Depends` or the lifespan. This is a 🔴 security/operational boundary, not style.
6. **Cross-cutting concern welded into a route** — auth, logging, rate-limiting, external IO
   belongs in dependencies / middleware / exception handlers, not inlined into route or service bodies.
7. **Ad-hoc branching** bolted onto an unrelated flow instead of a dedicated policy / handler / domain.
8. **Boundary rules unenforced** — the no-cross-domain and unidirectional rules are lintable
   (import-linter `layers` / `protected` / `forbidden` contracts in `.importlinter`;
   preserve justified public collaboration and acyclic direction). A violation
   a contract would have caught is two findings: the violation, and 🟠 "add the boundary contracts
   to the repo".

---

## FastAPI layer — guidance, not blockers (stack-specific)

Non-blocking 🟡 review questions for the service layer. Escalate one to 🔴 only when it breaks the
config/security or type boundary (then it's a blocker *on those grounds*, not on FastAPI style):

- Business logic living in the route body instead of `service.py` — routes stay thin: validate via
  the schema, call the service, shape the response.
- **Blocking IO inside an `async def` route** (the waterfall analog) — a sync DB driver,
  `requests`, `time.sleep`, or file IO stalls the whole event loop. Go properly async, or declare
  the route `def` so it runs in the threadpool; CPU-bound work goes to a worker process / task
  queue — the GIL means threads don't help.
- Dependencies as module globals instead of `Depends` — request-scoped resources (session, current
  user, clients) are injected; chain dependencies to reuse validation and lean on per-request
  dependency caching instead of re-checking. Prefer async dependencies — sync ones cost a
  threadpool hop.
- Hand-rolled validation pydantic already does — reach for constrained types, enums, and
  validators; standardize serialization in a custom base model; raise `ValueError` inside a
  validator to surface a clean validation error to the client.
- **Response models undeclared** — every route declares its `response_model` (or typed return); no
  bare dicts across the HTTP boundary. Know that FastAPI re-validates whatever you return against it.
- **Ad-hoc external calls** — one configured client per external service (async,
  connection-pooled), with per-domain typed request modules; raw `httpx.get` / `requests` scattered
  through services is a finding. A sync-only third-party SDK runs via `run_in_threadpool`, not as
  an event-loop stall.
- **Per-route try/except carpet** — raise domain exceptions and register exception handlers; keep
  route bodies straight-line.
- `BackgroundTasks` for anything that must survive — it is in-process with no retries; real work
  goes to a task queue (Celery / Arq / RQ).
- REST hygiene that pays: consistent path-variable names so chained dependencies reuse across
  related routes; SQLAlchemy naming conventions set once on `MetaData` (lowercase_snake_case,
  singular tables, `_at` / `_date` suffixes).
- Type-checking and lint floor — mypy/pyright strict plus ruff on the repo; an `Any` cast or
  `# type: ignore` papering over an unclear boundary is the `as any` analog.
- Tests live in the domain (colocated with what they test), driven through an async client
  (`httpx.AsyncClient`) from day one, with `dependency_overrides` at the seams — not monkeypatched
  internals.

---

## Brownfield clause — repos mid-migration to domain packages

In a repo that did **not** start with domain packages (a flat `routers/` + `services/` + `crud/`
layer-cake, or everything hanging off one `main.py`) and is being migrated incrementally:

- The size limits of the code structure rules apply to legacy code too, through their ratchet.
- The VSA blockers above apply to **new and modified features only**. Judge the diff, not the repo.
- **Pre-existing layer-cake code is legacy, not a regression** — flag it 🟡 as a *migration
  candidate* ("this touched `services/orders.py`; when you next own this, pull it into a
  `src/orders/` domain package"), never 🔴.
- The one hard rule that still bites: if the PR **grows** the legacy layer-cake for a *new*
  feature (adds a new file to app-wide `routers/` / `services/` / `crud/` for new work), that's a
  🔴 — new work goes in a domain package even while the old core is still layered.
- The config/secret boundary blocker (import-time construction, secrets outside `BaseSettings`) is
  **never** downgraded, brownfield or not.
- Migration itself should be tracked as an Epic + per-domain sub-issues, not smuggled into feature PRs.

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
- Does this belong in an existing domain package, or does it genuinely need a new one?
- Did a domain import another domain's internals?
- Did a secret / engine / client get constructed at import time in router-reachable code?
- Is there blocking IO inside an `async def` route?
- Is data crossing a boundary without a pydantic model?
- Did the global `src/` grow domain logic?
- Is any "abstraction" here just a one-implementation wrapper with no seam of change?

## Output order

1. 🔴 Config/secret & import-time boundary breaks
2. 🔴 Structural regressions / VSA violations (new & modified code)
3. 🟠 Missed dramatic simplification
4. 🟠 Spaghetti / branching growth
5. 🔴/🟠 Type-contract problems (`Any` casts, bare dicts at boundaries)
6. 🔴/🟠 File-size / decomposition
7. 🟡 FastAPI layer guidance
8. 🟡 Legacy migration candidates (brownfield repos)
9. **Merge-readiness signal + top refactors by leverage**

## The bar (refactor lens, not a rubber stamp)

Correct behavior is not enough. These are examples of 🔴 and 🟠 findings. The [result table](../vl-handoff/references/code-structure.md#results) gives their effect:

- a secret / engine / client constructed at import time in router-reachable code
- a clear structural / VSA regression in new or modified code
- a cross-domain internal import
- an obvious missed simplification on a visible path
- a size blocker from the [code structure rules](../vl-handoff/references/code-structure.md)
- domain logic in the shared kernel
- **new** domain logic added to the legacy layer-cake instead of a domain package

Good phrases:

- `this belongs in the <domain> package, not an app-wide services/`
- `don't import <domain>'s internals — compose the two domains at the app/entrypoint level (or lift a truly shared piece into the global src/)`
- `these boundary rules belong in lint (import-linter contracts) — add them so review stops catching this`
- `import-time construction: this builds the <engine/client> the moment the router imports — move it behind Depends or the lifespan`
- `raw os.environ read — this belongs in the domain's BaseSettings`
- `blocking IO in an async route — this stalls the event loop; go async or drop to def`
- `bare dict across the boundary — give it a schema and declare the response model`
- `code-judo: can these branches collapse behind one handler/policy?`
- `this wrapper has one impl and no seam of change — inline it inside the domain`
- `legacy layer-cake — not blocking, but a migration candidate when you next own this domain`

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
