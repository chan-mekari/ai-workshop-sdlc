---
name: feature-lifecycle
description: >
  Invoke this skill to execute a complete feature development lifecycle — from
  requirements analysis through design, implementation, testing, security review,
  and Pull Request creation — using a coordinated pipeline of six specialized
  subagents. Use whenever a developer provides a Jira ticket ID and wants to
  ship a feature end-to-end without manually switching contexts between
  Confluence, the codebase, Jira, and Bitbucket.
tools:
  - mcp: confluence
  - mcp: jira
  - mcp: bitbucket
hooks:
  - pre-session
  - post-approval
  - post-test
  - post-pr
agents:
  - system-analyst
  - system-designer
  - developer
  - self-tester
  - security-code-reviewer
  - pr-creator
---

# Feature Lifecycle Skill

## Purpose

This master skill orchestrates a pipeline of six specialized subagents that
collectively carry a feature from raw requirements all the way to a merged-ready
Pull Request. The developer provides three inputs and supervises one mandatory
checkpoint; every other handoff, context transfer, and tool call is handled
automatically.

## Required Inputs

The developer must supply all three of the following when invoking this skill:

| Input | Description | Example |
|---|---|---|
| `JIRA_TICKET_ID` | The Jira issue key for the feature | `PROJ-1042` |
| `CONFLUENCE_PRD_URL` | Full URL of the Confluence PRD page | `https://wiki.company.com/pages/123` |
| `CODEBASE_DIR` | Absolute path to the local repository root | `/home/dev/repos/my-service` |

## Execution Model

The pipeline is **mostly sequential** because each phase depends on the verified
output of the previous phase. The one exception is the planning stage, where
the System Analyst and System Designer can begin operating as soon as the seed
context from Jira is available, with the Designer blocking only on the Analyst's
`context-summary.md` output rather than waiting for the full sequential queue.

```
[Pre-Session Hook]
        │
        ▼
[1] System Analyst  ──────────────────────────────────► context-summary.md
        │
        ▼
[2] System Designer (reads context-summary.md)  ──────► design-plan.md
        │
        ▼
[CHECKPOINT] Developer reviews design-plan.md
  → APPROVED: [Post-Approval Hook] → continue
  → CHANGES REQUESTED: loop back to System Designer
        │
        ▼
[3] Developer  ──────────────────────────────────────► feature code on branch
        │
        ▼
[4] Self Tester  ────────────────────────────────────► self-test.md + Jira comment
  → ALL PASS: [Post-Test Hook] → continue
  → ANY FAIL: pause, notify developer, wait for fix
        │
        ▼
[5] Security & Code Reviewer  ──────────────────────► review-report.md
  → PASS: continue
  → FAIL: notify developer with blocking items
        │
        ▼
[6] PR Creator  ─────────────────────────────────────► Bitbucket PR opened
        │
        ▼
[Post-PR Hook]  ─────────────────────────────────────► audit.log sealed
```

## Context Seeding

Before any agent starts, the master skill reads the Jira ticket via Jira MCP
and extracts the following seed object, which is injected into every downstream
agent prompt:

```json
{
  "jira_ticket_id": "{{JIRA_TICKET_ID}}",
  "feature_title": "<extracted from Jira summary field>",
  "acceptance_criteria": "<extracted from Jira description>",
  "linked_confluence_pages": ["<extracted from Jira remote links>"],
  "branch_name": "<extracted or derived from Jira ticket>",
  "session_start": "<ISO 8601 timestamp>"
}
```

## Phase Definitions

### Phase 1 — System Analyst (`system-analyst` agent)

**Reads:** Confluence pages linked in the Jira ticket (via Confluence MCP),
the PRD at `CONFLUENCE_PRD_URL`, and any API contract pages or ADR pages
discoverable from the PRD's child pages.

**Produces:** `docs/design/context-summary.md` containing:
- A plain-language feature summary
- Key business rules extracted from the PRD
- Relevant API contracts (endpoints, request/response shapes)
- Existing architecture decisions that affect this feature
- Any open questions or ambiguities that the System Designer must resolve

**Must not:** Write any code, modify any existing file, or read the codebase.

---

### Phase 2 — System Designer (`system-designer` agent)

**Reads:** `docs/design/context-summary.md` and the directory tree of
`CODEBASE_DIR` (read-only, no file contents).

**Produces:** `docs/design/design-plan.md` containing:
- Feature overview (one paragraph, plain English)
- Component interaction description (which services, modules, or classes are
  touched and why)
- A UML sequence diagram rendered as a fenced Mermaid block
- A list of files to create or modify with a one-line rationale for each
- Assumptions made to resolve any open questions from context-summary.md

**Must not:** Write any code or read file contents (only directory structure).

---

### Human Checkpoint — Design Approval

The pipeline pauses here. The developer opens `docs/design/design-plan.md`,
reviews it, and responds with one of:

- `APPROVED` — pipeline continues to Phase 3
- `CHANGES: <feedback>` — System Designer revises design-plan.md and the
  checkpoint repeats

The post-approval hook fires on every APPROVED decision.

---

### Phase 3 — Developer (`developer` agent)

**Reads:** `docs/design/design-plan.md`, the full content of every file listed
in the "files to create or modify" section, and a sample of nearby files to
infer project conventions (naming, imports, error handling patterns).

**Produces:** Working feature code committed to the branch specified in the
seed context, following all conventions discovered by scanning the codebase.
Every new function must have a docstring or JSDoc comment.

**Must not:** Modify test files, CI/CD configuration, or any file not listed
in design-plan.md without explicit justification written as a code comment.

---

### Phase 4 — Self Tester (`self-tester` agent)

**Reads:** `docs/design/design-plan.md`, the Jira ticket (via Jira MCP) for
acceptance criteria and any test-related comments, and the test directory of
`CODEBASE_DIR`.

**Produces:**
1. All possible test cases derived from the acceptance criteria (happy path,
   edge cases, error conditions).
2. Executes the applicable test runner (`npm test`, `go test ./...`,
   `php vendor/bin/codecept run`, or equivalent detected from the project).
3. `docs/design/self-test.md` with a structured test report (case ID, name,
   expected result, actual result, status).
4. A Jira comment posted via Jira MCP containing the test summary table.

**Pipeline behaviour:** If any test fails, the skill pauses and notifies the
developer with the failing case IDs before proceeding.

---

### Phase 5 — Security & Code Reviewer (`security-code-reviewer` agent)

**Reads:** The full `git diff` of the feature branch against the base branch,
`docs/design/design-plan.md`, and `docs/design/self-test.md`.

**Produces:** `docs/design/review-report.md` containing:
- OWASP Top 10 checklist (item, status: PASS/FAIL/N/A, notes)
- Naming convention compliance
- Error handling completeness
- Missing test coverage gaps
- Documentation completeness
- An overall verdict: APPROVED or BLOCKED (with blocking items listed)

**Pipeline behaviour:** If verdict is BLOCKED, the skill pauses and surfaces
the blocking items to the developer before proceeding.

---

### Phase 6 — PR Creator (`pr-creator` agent)

**Reads:** `docs/design/design-plan.md`, `docs/design/self-test.md`,
`docs/design/review-report.md`, and the Jira ticket URL.

**Produces:** A Bitbucket Pull Request (via Bitbucket MCP) with:
- Title: `[JIRA_TICKET_ID] <feature_title>`
- Description populated from the design plan overview
- A completed security & code review checklist embedded in the PR description
- A passing test summary section with a link to the Jira test report comment
- Links to the Jira ticket and the Confluence design document
- Reviewers pre-populated from the codebase's CODEOWNERS file (if present)

---

## Output Artifacts

All intermediate and final artifacts are written under `docs/design/` in the
repository root:

```
docs/design/
├── context-summary.md      ← System Analyst output
├── design-plan.md          ← System Designer output
├── self-test.md            ← Self Tester output
└── review-report.md        ← Security & Code Reviewer output
```

The audit trail is written to `.github/hooks/audit.log` (or `.hooks/audit.log`
if the repository is not GitHub-hosted).

## References

- Agent instructions: `../../agents/`
- MCP server configuration: `../../mcp/confluence-jira-bitbucket/`
- Audit hook scripts: `../../hooks/scripts/`
- PR description template: `assets/pr-template.md`
- Extraction guide: `references/extraction-guide.md`
