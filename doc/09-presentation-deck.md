# Workshop Presentation

## Online Hands-On AI Workshop for Developers — Batch 4
### Theme: Software Development & Testing | Team 32

---

## Slide 1 — Title

**Feature Lifecycle Automation**
*A Six-Agent AI Pipeline for End-to-End Software Delivery*

**Team 32**
Chandra Kurniawan · Muhammad Farhan Fakhruddin · Fakhri Nurfauzan
Shekhar Thawali · Ahmad Reza Musthafa · Ruslan Sarluf

*Online Hands-On AI Workshop for Developers — Batch 4*

---

## Slide 2 — The Problem We Chose to Solve

Every software team faces the same invisible tax: the overhead of manually carrying context between tools. A developer implementing a single feature must read Confluence for requirements, sketch a design separately, write code, copy-paste test cases from Jira, and finally compose a PR description in Bitbucket — each step in a different tool, with no automated continuity between them.

The impact is not just time lost. It is quality lost at every seam. An acceptance criterion buried in a Jira comment gets missed. A security requirement in an architecture decision record never makes it into the code review. A PR description written from memory omits the architectural decisions that shaped the implementation.

We asked: what if a single skill invocation could execute the entire feature lifecycle — from reading the requirements to opening the Pull Request — with the developer supervising but never manually transferring context?

---

## Slide 3 — Our Solution: A Six-Agent Pipeline

We built a master `SKILL.md` that orchestrates six specialised subagents in a coordinated pipeline:

**Agent 1 — System Analyst** reads Confluence via MCP and produces a structured `context-summary.md` containing all business rules, acceptance criteria, and API contracts. It is the pipeline's single point of requirements extraction — no other agent reads Confluence directly.

**Agent 2 — System Designer** reads the context summary and the repository's directory tree, then produces a `design-plan.md` with a feature overview, a Mermaid sequence diagram, and a precise list of files to create or modify.

**Agent 3 — Developer** reads the approved design plan and implements the feature on the designated branch, annotating every code block with the acceptance criterion it satisfies.

**Agent 4 — Self Tester** derives a complete test case inventory from the acceptance criteria, runs the automated test suite, and posts a structured test report to the Jira ticket via MCP.

**Agent 5 — Security & Code Reviewer** reads the full git diff and runs an OWASP Top 10 assessment plus four code quality checks, producing a verdict of APPROVED or BLOCKED.

**Agent 6 — PR Creator** assembles all pipeline outputs into a structured Bitbucket Pull Request via MCP, with the feature overview, security checklist, test summary, and links to the Jira ticket and Confluence design document.

---

## Slide 4 — The Execution Flow

The pipeline runs sequentially to preserve the dependency chain between phases, with one parallel scheduling optimisation at the planning stage.

```
[Pre-Session Hook]  →  audit.log initialised

[1] System Analyst  →  context-summary.md
[2] System Designer →  design-plan.md

      ▼ HUMAN CHECKPOINT ▼
  Developer approves design-plan.md
  (or requests changes → loop back to Agent 2)
[Post-Approval Hook] → decision recorded

[3] Developer       →  feature code on branch
[4] Self Tester     →  self-test.md + Jira comment
      gate=PASS → continue  |  gate=FAIL → pause
[Post-Test Hook]    →  test metrics recorded

[5] Code Reviewer   →  review-report.md
      APPROVED → continue  |  BLOCKED → pause
[6] PR Creator      →  Bitbucket PR opened
[Post-PR Hook]      →  audit.log sealed
```

The one human touch point — the design approval checkpoint — sits between Agent 2 and Agent 3. This is deliberately positioned at the highest-leverage decision point: the last moment before code is written. Every other handoff is fully automated.

---

## Slide 5 — The Context Seed Object

The architectural innovation that makes the pipeline work is the **context seed object** — a structured JSON payload extracted from Jira at session start and injected into every downstream agent. This eliminates the telephone-game problem of context degrading as it passes between phases.

```json
{
  "jira_ticket_id": "PROJ-1042",
  "feature_title": "Add webhook notifications for payment events",
  "acceptance_criteria": [
    "AC-1: System sends POST to webhook URL within 5s of payment event",
    "AC-2: Payload must include event_type, payment_id, amount, currency, timestamp",
    "AC-3: Failed deliveries must be retried up to 3 times with exponential backoff",
    "AC-4: Each delivery attempt must be logged with status code and response body"
  ],
  "linked_confluence_pages": ["https://wiki.company.com/pages/123456"],
  "branch_name": "feature/PROJ-1042-add-payment-webhook",
  "session_start": "2025-01-15T09:00:00Z"
}
```

Because every agent receives the same seed, the Developer knows the acceptance criteria without asking the Self Tester. The Self Tester knows the acceptance criteria without reading the Developer's code. The PR Creator knows the Jira ticket URL without asking anyone. The seed is the backbone of the pipeline's continuity.

---

## Slide 6 — MCP Integration Strategy

Three MCP (Model Context Protocol) servers connect the pipeline to external tools. The key design principle here is **per-agent access control** — each server is available only to the specific agents that need it, and each server's write permissions are narrowed to the minimum necessary operation.

The **Confluence MCP** is read-only and available only to the System Analyst. This ensures that requirements interpretation is centralised — if multiple agents could read Confluence independently, they might derive contradictory conclusions from the same source material.

The **Jira MCP** is available to the master skill (for seeding), the Self Tester (for posting the test report comment), and the PR Creator (for linking the ticket in the PR description). Its write permission is scoped to `addComment` only — no agent can transition ticket status or reassign issues.

The **Bitbucket MCP** is available exclusively to the PR Creator, with merge, decline, and delete operations explicitly disabled. The pipeline's job is to prepare the PR for human review, not to replace it.

This per-agent, per-operation access model means a misconfigured agent can cause at most the damage it is authorised to cause — not a cascade across all external systems.

---

## Slide 7 — Audit Hooks Design

Four bash hooks fire at key phase transitions, writing structured entries to `audit.log` in newline-delimited JSON format.

The **pre-session hook** fires on invocation and records the ticket ID, branch name, and session start timestamp. It also initialises the `docs/design/` directory, ensuring the output path exists before any agent tries to write to it.

The **post-approval hook** fires on every design checkpoint decision and records the approval outcome along with the SHA-256 hash of the approved `design-plan.md`. This hash creates immutable evidence of exactly which version of the design was reviewed and approved.

The **post-test hook** fires after the Self Tester completes and records the full test metrics — passed, failed, skipped, and manual-required counts. It exits with code `2` (not `1`) when the gate is blocked, allowing the master skill to distinguish an intentional pipeline pause from a script error.

The **post-pr hook** fires after the PR is created and seals the audit trail with the PR URL, total session wall-clock duration, and a human-readable session summary. The duration metric — computed by diffing the pre-session timestamp against the current time — gives the team a concrete measurement of how long each pipeline run takes.

---

## Slide 8 — Key Design Decisions

Three design decisions shaped the system more than any others.

**Scope isolation per agent.** Each agent file defines exactly what the agent reads, what it produces, and what it must never touch. This is not just good hygiene — it is the mechanism that makes the system predictable and debuggable. When something goes wrong, you know immediately which agent's scope to examine.

**Single authorship per artifact.** Each intermediate document has exactly one agent authorised to create it. No two agents can produce conflicting versions of the same file. This makes the audit trail reliable and the pipeline's state at any point deterministic.

**Completion signals for phase detection.** Each agent emits a structured `AGENT_OUTPUT:` line when its work is done. This is more reliable than inferring completion from the absence of further output, especially in multi-turn agent sessions where an agent may produce substantial intermediate reasoning before finishing.

---

## Slide 9 — Impact

The impact of the pipeline operates on three dimensions simultaneously.

On **time**, the 2–4 hours of context management overhead that a feature previously required is compressed into the 5–15 minutes it takes to review and approve a design plan. A feature that consumed a full working day can now be completed with approximately 20 minutes of active developer time.

On **quality**, the pipeline produces consistent, complete outputs at every phase because agents work from structured inputs, not memory. The Self Tester derives edge cases systematically. The Security & Code Reviewer runs the same OWASP checklist against every PR with no variance in thoroughness.

On **traceability**, every decision is permanently recorded. The PR links to the Jira ticket, the Confluence PRD, and the Jira test comment. The `docs/design/` directory on the feature branch contains the full requirements analysis, architectural design, test results, and security review. The `audit.log` traces every agent action with timestamps.

---

## Slide 10 — Demo Walkthrough

The live demo follows a single feature through the complete pipeline. The feature is: adding webhook notifications for payment events to a Node.js service, triggered by a real Jira ticket with four acceptance criteria and a linked Confluence PRD.

The demo shows the pre-session hook firing and the audit log entry being written; the System Analyst reading the Confluence PRD and producing a structured `context-summary.md`; the System Designer generating a `design-plan.md` with a Mermaid sequence diagram; the human checkpoint where the design is reviewed and approved; the Developer implementing the feature on the branch with acceptance criterion annotations; the Self Tester running the Jest test suite and posting results to Jira; the Security & Code Reviewer analysing the diff and returning APPROVED; and the PR Creator opening the Bitbucket PR with the fully populated description.

Total elapsed time from invocation to open PR: approximately 15 minutes, with 8 minutes of active developer time (reading and approving the design plan).

---

## Slide 11 — Thank You

**Team 32 — Feature Lifecycle Automation**

Chandra Kurniawan · Muhammad Farhan Fakhruddin · Fakhri Nurfauzan
Shekhar Thawali · Ahmad Reza Musthafa · Ruslan Sarluf

*Online Hands-On AI Workshop for Developers — Batch 4*
*Theme: Software Development & Testing*

The full pipeline — all 15 files including the master skill, six agent definitions, four hook scripts, MCP configuration, pipeline manifest, PR template, and extraction guide — is available in the project repository linked in the workshop submission.
