---
name: vl-update
description: Update all linked Vilya skills on this machine from any project, including newly published skills. Use when asked to refresh or sync the installed Vilya catalog.
codex-support: "shared-compatible"
codex-notes: "Runs against the linked Vilya checkout from any working directory."
codex-invocation: "$vl-update"
codex-prerequisites: "Git, Node.js 18+, GitHub read access and a linked Vilya master checkout."
---

# Update Vilya skills

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.


## Update this machine

Run once on each machine. Use the absolute path of this installed skill folder
(the directory containing this SKILL.md). Keep the user's working directory.

1. Run `node "<absolute skill folder>/update.cjs"`. For an additional custom
   install root, append `--root "<absolute skills root>"` for each such root.
   Standard Claude, Codex and Cursor roots linked to this checkout are detected.
2. Report the checkout, old and new revisions, verified links, each removed
   link and any conflicts. If a removal failed, give the link name and the
   command that the helper printed. A nonzero exit can mean the pull succeeded but some links need attention.
   Preserve local work, copies and other checkouts. Never reset, stash, switch
   branches or run the migrating installer to clear a conflict automatically.
3. Ask the user to open a fresh session to discover new skills. Verify the
   resolved skill path before claiming the host has loaded the update.

The helper only fast-forwards master from jerrodtuck/vilya. After the pull, it
removes the link of a retired skill. It removes an entry only if all of these
are true:

- The entry is a link (a junction or a symbolic link).
- Its name starts with `vl-`.
- It is in a skill root that the helper detects or that `--root` gives.
- Its target is in this Vilya checkout.
- The target does not exist.

The helper never removes a real folder or a copy. It keeps a link that it cannot
resolve, and it reports that link. If the pull fails, it removes nothing.

The pull does not change the helper that already runs. If the old and new
revisions are different, run the command one more time. A copied manifest cannot locate the source. For first installation,
follow [Setup](https://vilya.jerrodtuck.com/setup) in a trusted Vilya clone.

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
