# Architecture & Technical Design

## Workshop Event

**Online Hands-On AI Workshop for Developers — Batch 4**
Theme: Software Development & Testing | Team 32

---

## 1. System Architecture Overview

The feature-lifecycle pipeline is designed around a single architectural principle: **every agent is a pure function of its inputs**. Given the same Jira ticket, Confluence PRD, and codebase state, the pipeline will always produce the same structured outputs in the same order. This predictability is what makes the system auditable, debuggable, and safe to run in a production engineering environment.

The overall architecture has four layers. The **invocation layer** is the developer interface — the point where a human provides three inputs and receives one output (a merged-ready PR). The **orchestration layer** is the master `SKILL.md`, which controls execution order, manages context injection, and decides when to advance or pause the pipeline. The **agent layer** consists of six specialised subagents, each isolated to a single phase. The **integration layer** consists of three MCP servers and four bash hooks that connect the pipeline to external tools and the audit trail.

```
┌─────────────────────────────────────────────────────────────┐
│                     DEVELOPER INTERFACE                      │
│   Inputs: JIRA_TICKET_ID, CONFLUENCE_PRD_URL, CODEBASE_DIR   │
│   Output: Bitbucket Pull Request + audit.log                 │
└──────────────────────────┬──────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────┐
│                   ORCHESTRATION LAYER                        │
│                     master SKILL.md                          │
│   - Reads Jira seed context via Jira MCP                     │
│   - Injects shared context object into all agents            │
│   - Controls sequential / checkpoint execution               │
│   - Fires hooks at every phase transition                    │
└──┬────────┬────────┬────────┬────────┬────────┬─────────────┘
   │        │        │        │        │        │
   ▼        ▼        ▼        ▼        ▼        ▼
[Agent 1] [Agent 2] [Agent 3] [Agent 4] [Agent 5] [Agent 6]
Analyst  Designer   Dev      Tester  Reviewer  PR-Creator
   │        │        │        │        │        │
   ▼        ▼        ▼        ▼        ▼        ▼
┌─────────────────────────────────────────────────────────────┐
│                    INTEGRATION LAYER                         │
│   MCP: Confluence (read) | Jira (read+comment) | Bitbucket  │
│   Hooks: pre-session | post-approval | post-test | post-pr   │
└─────────────────────────────────────────────────────────────┘
```

---

## 2. Context Seeding — The Backbone of the Pipeline

The most important design decision in the entire system is the **context seed object**. Before any agent starts work, the master skill calls Jira MCP to extract a structured JSON object from the ticket. This object — containing the feature title, all acceptance criteria, linked Confluence page URLs, the derived branch name, and the session timestamp — is injected into the prompt of every downstream agent.

This design solves the core problem of inter-agent context loss. Because every agent receives the same seed, there is no telephone-game degradation as context moves through the pipeline. The Developer knows the acceptance criteria. The Self Tester knows the acceptance criteria. The PR Creator knows the Jira ticket URL. Nobody has to pass a note to the next agent.

```json
{
  "jira_ticket_id": "PROJ-1042",
  "feature_title": "Add webhook notifications for payment events",
  "acceptance_criteria": [
    "AC-1: System sends a POST request to the registered webhook URL within 5s of a payment event",
    "AC-2: Webhook payload must include event_type, payment_id, amount, currency, and timestamp",
    "AC-3: Failed webhook deliveries must be retried up to 3 times with exponential backoff",
    "AC-4: Each delivery attempt must be logged with status code and response body"
  ],
  "linked_confluence_pages": [
    "https://wiki.company.com/pages/123456",
    "https://wiki.company.com/pages/789012"
  ],
  "branch_name": "feature/PROJ-1042-add-payment-webhook",
  "session_start": "2025-01-15T09:00:00Z"
}
```

---

## 3. Agent Architecture — Scope Isolation

Each of the six agents is defined in its own `.agent.md` file, which functions as a scoped `__copilot-instructions.md__`. The file defines exactly three things: what the agent is allowed to read, what it must produce, and what it must never touch. This triple constraint is deliberate — it prevents agents from drifting into each other's responsibilities and makes the system's behaviour predictable.

### 3.1 System Analyst (`system-analyst.agent.md`)

The System Analyst is the only agent with access to Confluence MCP. It reads the PRD page, all Confluence pages linked from the Jira ticket, and one level of child pages from the PRD if those children are titled with architecture-related keywords. It is explicitly prohibited from reading the codebase. Its output, `context-summary.md`, is structured into six sections: Feature Summary, Acceptance Criteria, Business Rules, API Contracts, Architecture Decisions, and Open Questions. Every extracted fact carries a source attribution.

### 3.2 System Designer (`system-designer.agent.md`)

The System Designer has no MCP access. It reads `context-summary.md` and the output of a `find` command over `CODEBASE_DIR` — the directory tree only, no file contents. This restriction is intentional: the Designer's job is to design a solution appropriate to the existing project structure, not to read implementation details that might bias its design toward the current code rather than the requirements. Its output, `design-plan.md`, must include a valid Mermaid sequence diagram showing the happy path and at least one error path.

### 3.3 Developer (`developer.agent.md`)

The Developer reads the approved design plan and the full content of every file listed in the plan's "Files to Create or Modify" table. It also reads up to five nearby files per directory it will modify — just enough to infer conventions. It is bound by the design plan: any file touch not listed there requires an inline `// DESIGN_QUESTION:` comment justifying the deviation. Every function it writes must have a complete docstring, and every block satisfying an acceptance criterion must be annotated with the criterion's ID.

### 3.4 Self Tester (`self-tester.agent.md`)

The Self Tester combines structured derivation with automated execution. It first derives a complete test case inventory by mapping each acceptance criterion to a set of test cases (happy path, edge cases, error conditions). It then auto-detects the test runner from signals in the repository root (presence of `package.json`, `go.mod`, `codeception.yml`, `pytest.ini`, etc.) and executes the suite. After execution it maps runner output back to the derived test cases, identifying which are covered by automation and which require manual verification. The Jira comment it posts is the only write operation in the entire pipeline that touches the Jira ticket's content.

### 3.5 Security & Code Reviewer (`security-code-reviewer.agent.md`)

The Security & Code Reviewer works entirely from local data — the git diff, the design plan, and the self-test report. It has no MCP access. It runs an OWASP Top 10 assessment by examining the diff for each vulnerability class. A PASS verdict requires the agent to state a specific rationale (e.g., "No outbound HTTP calls in the diff — A10 SSRF is structurally N/A"). A FAIL verdict requires a file path, line number, and one-sentence exploit scenario. Vague findings are not permitted. A single FAIL anywhere produces an overall BLOCKED verdict that halts the pipeline.

### 3.6 PR Creator (`pr-creator.agent.md`)

The PR Creator is the only agent with Bitbucket MCP access. Before creating the PR, it checks whether a PR already exists for the feature branch — if one does, it updates rather than duplicates. It populates the PR description from the template at `skills/feature-lifecycle/assets/pr-template.md`, replacing every `{{PLACEHOLDER}}` token with real values from the pipeline documents. Reviewer handles are extracted from the repository's CODEOWNERS file if present.

---

## 4. Execution Flow

The pipeline is primarily sequential because each phase depends on verified output from the previous one. The one scheduling optimisation is that both agents in the planning stage can be instantiated at session start — the System Analyst begins reading Confluence immediately while the System Designer begins scanning the repository directory tree. The Designer then blocks on `context-summary.md` rather than waiting for the entire upstream queue to complete.

```
[Pre-Session Hook: audit.log initialised]
         │
         ▼
[1] System Analyst ──────────────────────────► context-summary.md
         │
         ▼
[2] System Designer ─────────────────────────► design-plan.md
         │
         ▼
[HUMAN CHECKPOINT: developer approves design-plan.md]
  → APPROVED  ──► [Post-Approval Hook] ──► Phase 3
  → CHANGES   ──► loop back to Phase 2
         │
         ▼
[3] Developer ───────────────────────────────► code committed to branch
         │
         ▼
[4] Self Tester ─────────────────────────────► self-test.md + Jira comment
  → gate=PASS  ──► [Post-Test Hook] ──► Phase 5
  → gate=BLOCK ──► pipeline paused, developer notified
         │
         ▼
[5] Security & Code Reviewer ────────────────► review-report.md
  → APPROVED ──► Phase 6
  → BLOCKED  ──► pipeline paused, blocking items surfaced
         │
         ▼
[6] PR Creator ──────────────────────────────► Bitbucket PR opened
         │
         ▼
[Post-PR Hook: audit.log sealed with PR URL and session summary]
```

---

## 5. Intermediate Artifacts

All intermediate documents are written to `docs/design/` within the repository. This co-location with the codebase is deliberate — it means the design context travels with the code through version control, is visible to any reviewer who clones the branch, and is preserved in the repository history.

```
docs/design/
├── context-summary.md    ← System Analyst output; structured feature context
├── design-plan.md        ← System Designer output; reviewed and approved by developer
├── self-test.md          ← Self Tester output; test case inventory and run results
└── review-report.md      ← Security & Code Reviewer output; OWASP checklist and verdict
```

The audit trail lives at `.github/hooks/audit.log` (or `.hooks/audit.log` for non-GitHub repositories). Each entry is a single line of newline-delimited JSON, making the log both human-readable with `tail` and machine-queryable with `jq`.

---

## 6. MCP Integration Architecture

MCP (Model Context Protocol) is the mechanism by which agents interact with external services. The three MCP servers in this pipeline are configured in `mcp/confluence-jira-bitbucket/server.yml` with explicit per-agent access controls.

The **Confluence MCP** (`https://mcp.atlassian.com/confluence`) is set to `allow_write: false` and is listed in `allowed_agents` only for `system-analyst`. No other agent can call it.

The **Jira MCP** (`https://mcp.atlassian.com/jira`) is available to `master`, `self-tester`, and `pr-creator`. Its `allowed_write_operations` is restricted to `addComment` only — agents cannot transition ticket status, reassign issues, or delete anything.

The **Bitbucket MCP** (`https://mcp.bitbucket.org/sse`) is available only to `pr-creator`. It has `allow_merge: false`, `allow_decline: false`, and `allow_delete: false`. The agent can create a PR and post a comment; it cannot touch anything else.

This defence-in-depth access model means a bug or misconfiguration in any agent can cause at most the damage that agent is authorised to cause — not a cascade across all external systems.

---

## 7. Audit Hook Architecture

The four bash hooks are designed so that each one can be read independently and is fully self-contained. Each hook validates its required environment variables at startup using `set -euo pipefail` and Bash parameter substitution, resolves the audit log path using the same logic as the pre-session hook, writes a machine-readable JSON entry, writes a human-readable comment block, and prints a `HOOK_OUTPUT:` line to stdout for the master skill to detect completion.

The `post-test.sh` hook exits with code `2` (not `1`) when the test gate is BLOCKED. This allows the master skill to distinguish a blocked pipeline gate from a script failure — a subtle but important detail for error handling in CI/CD environments.

The `post-pr.sh` hook computes total session duration by comparing the `SESSION_START` timestamp (written by `pre-session.sh`) to the current time. This gives an accurate wall-clock measurement of the entire pipeline run, which is valuable for tracking efficiency improvements over time.
