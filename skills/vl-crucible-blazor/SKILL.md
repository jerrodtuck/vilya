---
name: vl-crucible-blazor
description: Unusually strict, refactor-oriented code-quality review for .NET / Blazor projects — vertical-slice architecture, outcome-oriented SOLID, structural simplification, Blazor component-layer guidance. Use for PR review, "crucible", or when enforcing VSA on a Blazor/.NET repo. Install one crucible variant per repo, matched to its stack.
codex-support: "shared-compatible"
codex-notes: "Unchanged blazor architecture, quality and remediation contract; read and apply directly."
codex-invocation: "$vl-crucible-blazor"
codex-prerequisites: "Matching stack source/diff and test toolchain; review authority does not grant implementation or merge authority."
---

# Crucible Code Quality Review — Blazor / .NET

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

Use $vl-crucible-blazor when discovered, or explicitly read and apply this SKILL.md.
Slash examples below name companion skills; in Codex use their $vl-* invocation
or read/apply source. This does not activate another seat or expand authority.
The shared procedure and quality bar below apply unchanged.

Strict, **refactor-oriented** review of the current branch's changes. Every finding names a concrete
refactor. Be **ambitious** about structure: hunt for code-judo moves
that preserve behavior while making the implementation dramatically simpler.

This is the **Blazor / .NET instance** of the crucible method. Across all variants the
**byte-identical core** is the core prompt and the severity/reporting contract. Four pieces are
**stack-tuned**: the two stack sections — *VSA for .NET* and *Blazor UI layer* — the examples in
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

Judge SOLID by outcomes, not ceremony. Do **not** reward an interface-per-class or wrappers for
their own sake — that collides with the anti-wrapper rule. Real SOLID reduces reasons-to-change and
isolates what varies; fake SOLID just adds indirection.

- **SRP** — one reason to change. A unit doing orchestration *and* IO *and* mapping is the smell;
  split along the seam, keep the pieces in the slice.
- **OCP** — new cases arrive as new slices / policies / handlers, not new `switch` arms grafted
  onto a shared method.
- **LSP** — an implementation must be substitutable; a `NotSupportedException` override or a
  narrowing precondition is the flag.
- **ISP / DIP** — depend on abstractions **at the boundaries that actually vary** (data access,
  external systems, transport), not everywhere. An interface with one implementation and no seam of
  change is not DIP — it's indirection. Abstract the boundary; call concrete types inside the slice.

### Structural non-negotiables (shared rules, stack-tuned examples)

0. Prefer the solution that makes the code feel inevitable — delete whole branches/helpers/modes.
1. Apply the [code structure rules](../vl-handoff/references/code-structure.md): vertical slices and size limits, from 2027-01-01.
   One feature in one package or folder is a correct slice, so a small project needs no added layers.
   A `Crucible variant` row with text other than the variant name is a finding for the orchestrator of that repository.
   With the argument `audit`, run the audit mode of those rules and change nothing.
   Logic inside a markup expression is a finding: a condition chain, a data transform or a handler body.
2. No random spaghetti growth — special cases earn their own abstraction.
3. Bias toward cleaning the design, not accepting "it works."
4. Prefer direct, boring code over magic.
5. **Thin wrappers / identity abstractions** that add indirection without clarity are a smell.
6. **Cast / silent `catch`-and-default** papering over an unclear boundary is a smell.

---

## Automated checks and Crucible judgment

Use three groups within the existing review method:

1. **Enforced checks:** run configured dependency-boundary, unsafe-type and recognized async checks through established tools. Also enforce the file length and function length limits of the [code structure rules](../vl-handoff/references/code-structure.md); a reviewer can count them with no tool. Record actual commands and results. Preserve allowed public contracts and acyclic direction. Keep relevant indirect paths, aliases and type-only dependencies in graph checks.
2. **Advisory signals:** broad catches, silent defaults, casts/double assertions, direct IO, lifetime smells and component duplication need context. Keep justified exceptions. A signal blocks only when a concrete defect independently warrants it. Do not convert advisory warnings into errors with blanket zero-warning settings.
3. **Crucible judgment:** assess slice ownership, cohesion, useful abstractions, genuinely shared code, policy/handler extraction, state placement and refactor cost. Implementation count, route line limits and complexity scores do not replace this judgment. This is about all judgment other than the two size limits. Keep the existing severity and concrete-refactor contract.

Run tools before broad cleanup. Baseline legacy debt by exact site/rule or source/target/reason; retain enforcement for new violations. Keep tests as source-scoped consumers, and forbid production imports of tests. Exclude generated output without hiding handwritten adapters or production graph paths. Treat generation parity, migration history and affected workflow evidence as separate gates.

Lint success does not prove dependency-injection completeness, deployed provider identity or successful runtime interaction. Exercise affected integration paths separately. During skill installation or sync, inspect and preserve deliberate repo-local extensions; do not replace product invariants with the generic variant.

Use the repository's compiler/analyzers for unsafe type operations, suppressed diagnostics and recognized async mistakes, including unawaited tasks and inappropriate async void. Require named, explained scoped exceptions; unused-suppression checks depend on the configured analyzer. Do not claim exhaustive resource/concurrency detection.

Use established architecture tests for namespace/type dependency direction and private feature access. Preserve justified public contracts with named ownership, exact interfaces and acyclic direction. Check project files/references explicitly for forbidden sibling-product ProjectReference edges: type architecture tests alone can miss an unused project reference. Keep tests as consumers without exempting production-to-test dependencies. Vilya adds no .NET runtime or claim of analyzer execution in other repositories.

---

## VSA for .NET — presumptive 🔴 blockers (stack-specific)

Blockers unless the author justifies clearly:

1. **Feature logic outside its slice** — a feature's logic belongs in its own vertical slice (one
   folder/module owning request → handler → data for that use case). Do not grow app-wide
   `Controllers/` / `Services/` / `Repositories/` layer-cake folders for a feature.
2. **Feature logic in the shared kernel** — shared / `BuildingBlocks`-style projects hold contracts,
   envelopes, and primitives only (events, publisher/port interfaces, shared value types). No
   ingest / filter / egress / business rules there.
3. **`ProjectReference` into a sibling product/app** — forbidden. Copy the pattern; extract a
   deliberate shared package later if duplication actually hurts.
4. **Cross-cutting concern welded into core logic** — messaging / IO / egress (MQTT, SSE, email,
   files) belongs behind a port or in its own slice, not as `if (mqtt)` inside domain/handler code.
5. **Ad-hoc branching** bolted onto an unrelated flow instead of a dedicated policy / handler / slice.

---

## Blazor UI layer — guidance, not blockers (stack-specific)

Non-blocking 🟡 review questions for the UI layer. Escalate one to 🔴 only when it hides a real
VSA/boundary break — then it's a blocker *on those grounds*, not on Blazor style:

- Business logic living in `.razor` markup or a fat `@code` block instead of a handler/service the
  component calls.
- A component reaching data access / `DbContext` / `HttpClient` directly instead of dispatching into
  the slice (mediator/handler).
- Oversized components — one `.razor` owning many responsibilities; consider child components or a
  code-behind (`.razor.cs`).
- Undisposed subscriptions / timers / `IDisposable` (`IAsyncDisposable`, event handlers) → leaks.
- `StateHasChanged` sprinkled to force renders, or heavy work in `OnParametersSet*` /
  `OnAfterRender*` that should be cached or moved out of the render path.
- `[Parameter]` hygiene: mutating parameters internally, missing `[EditorRequired]`, over-broad
  cascading values.
- Validation / `EditForm` concerns placed in markup rather than a model or validator.
- `async void` outside event handlers; not awaiting `InvokeAsync` when updating from a background thread.

---

## Brownfield clause — repos mid-migration to VSA

In a repo that did **not** start as VSA and is being migrated incrementally:

- The size limits of the code structure rules apply to legacy code too, through their ratchet.
- The VSA blockers above apply to **new and modified features only**. Judge the diff, not the repo.
- **Pre-existing layered code is legacy, not a regression** — flag it 🟡 as a *migration candidate*
  ("this touched `Services/OrderService.cs`; when you next own this feature, pull it into an Orders
  slice"), never 🔴.
- The one hard rule that still bites: if the PR **grows** the legacy layer for a *new* feature
  (adds a new file under app-wide `Services/` for new work), that's a 🔴 — new work goes in a slice
  even while the old core is still layered.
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
- Did the shared kernel grow feature logic?
- Did a cross-cutting concern (egress / IO / messaging) tangle into core logic?
- Does a changed file or function break a size limit of the [code structure rules](../vl-handoff/references/code-structure.md)?
- Do repeated conditionals signal a missing model / policy?
- Is any "SOLID" here actually just indirection around a single implementation?
- Is logic sitting in `.razor` markup that belongs in a handler the component calls?

## Output order

1. 🔴 Structural regressions / VSA violations (new & modified code)
2. 🟠 Missed dramatic simplification
3. 🟠 Spaghetti / branching growth
4. 🔴/🟠 Boundary / type-contract problems
5. 🔴/🟠 File-size / decomposition
6. 🟡 Blazor UI-layer guidance
7. 🟡 Legacy migration candidates (brownfield repos)
8. **Merge-readiness signal + top refactors by leverage**

## The bar (refactor lens, not a rubber stamp)

Correct behavior is not enough. These are examples of 🔴 and 🟠 findings. The [result table](../vl-handoff/references/code-structure.md#results) gives their effect:

- a clear structural / VSA regression in new or modified code
- an obvious missed simplification on a visible path
- a size blocker from the [code structure rules](../vl-handoff/references/code-structure.md)
- project-coupling into a sibling product
- feature logic in the shared kernel
- a cross-cutting concern tangled into core logic with no clean boundary
- **new** feature logic added to the legacy layered core instead of a slice

Good phrases:

- `this belongs in the <Feature> slice, not a new Services folder`
- `the shared kernel should stay contracts/ports — move this into the slice`
- `no ProjectReference to <sibling product> — copy the pattern or extract a shared package later`
- `egress should consume the bus/port, not sit inside the handler`
- `this breaks a size limit — split it by use case`
- `code-judo: can these branches collapse behind one policy/port?`
- `this interface has one impl and no seam of change — call the concrete type inside the slice`
- `move this logic out of the .razor markup into a handler the component calls`
- `legacy layered code — not blocking, but a migration candidate when you next own this feature`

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
