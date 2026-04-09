# Problem & Solution Definition

## Workshop Event

**Online Hands-On AI Workshop for Developers — Batch 4**
Theme: Software Development & Testing | Team 32

---

## 1. Problem Definition

### 1.1 The Core Task

Every feature shipped by a software team passes through the same sequence of phases: someone reads the requirements, someone designs the approach, a developer writes the code, tests are executed, the code is reviewed for quality and security, and finally a Pull Request is opened to merge the work into the main branch. This sequence is so universal that it has become the atomic unit of software delivery.

The problem is not the work itself — it is the **infrastructure of friction** surrounding the handoffs between each phase.

### 1.2 The Fragmentation Problem

Consider what a developer must actually do to ship a single feature today:

They open **Confluence** to read the PRD, mentally extracting acceptance criteria and business rules. They sketch a design in a separate document or whiteboard tool, with no automated link back to the exact PRD sections that motivated each design decision. They open their **IDE** and write code, keeping the design in their head because no tool has transferred it for them. They manually copy test cases from the **Jira ticket description** into test files, inevitably missing edge cases that were buried in ticket comments. They open **Bitbucket** and write a PR description from memory, summarising all of the above without any automated traceability to the decisions made in earlier phases.

At no point does any tool automatically carry context forward. Every transition between phases is a manual, lossy, error-prone handoff.

### 1.3 The Compounding Impact

This fragmentation compounds in three measurable ways. First, **time loss**: a senior developer can spend two to four hours per feature just on context management — reading, re-reading, copying, pasting, and reformatting information between tools. Second, **quality degradation**: when context is carried manually, details get dropped. An acceptance criterion buried on page three of the PRD may never make it into a test case. A security requirement mentioned in an architecture decision record may never make it into the code review. Third, **traceability gaps**: when a bug surfaces in production, there is often no clean audit trail connecting the deployed code back to the original requirement, the design decision that shaped it, and the test that should have caught it.

### 1.4 The Desired State

The developer should be able to invoke a single command, provide three inputs — a Jira ticket ID, a Confluence PRD URL, and a path to the codebase — and then supervise one design approval checkpoint. From that point, the system should carry all context forward automatically, executing every remaining phase with full traceability, and deliver a merged-ready Pull Request.

The developer focuses entirely on decisions. Agents handle all repetitive orchestration work between tools.

---

## 2. Solution Definition

### 2.1 The Core Approach

The solution is a **master `SKILL.md` file** that acts as a pipeline controller for six specialised AI subagents. Each subagent is scoped to a single phase of the feature lifecycle. The master skill controls execution order, injects shared context into each agent, manages the one human checkpoint, and fires audit hooks at every phase transition.

This design draws on three key principles. **Scope isolation** means each agent reads only what it needs and writes only what it is authorised to produce — preventing agents from interfering with each other's work. **Context seeding** means the master skill extracts a structured seed object from Jira at the very start and injects it into every downstream agent, eliminating manual context transfer entirely. **Auditability by design** means every agent action, every approval decision, and every test result is permanently recorded in a structured, queryable `audit.log` before the pipeline advances.

### 2.2 The Six-Agent Pipeline

The pipeline runs in six sequential phases, with a parallel scheduling opportunity in the planning stage.

**Phase 1 — System Analyst** reads Confluence via MCP to extract the PRD, API contracts, and architecture decision records. It produces `docs/design/context-summary.md`, a structured document that captures all business rules, acceptance criteria, API shapes, and open questions in a form the System Designer can consume directly.

**Phase 2 — System Designer** reads the context summary and the repository's directory tree (not file contents) to understand existing structure. It produces `docs/design/design-plan.md`, which includes a plain-English feature overview, a component interaction description, a UML sequence diagram rendered as a Mermaid block, and a precise list of files to create or modify. This is the document the developer reviews and approves.

**Human Checkpoint** — the developer reads the design plan and either approves it or requests specific changes. This is the single moment of human supervision in the pipeline. The post-approval hook records the decision and the SHA-256 hash of the approved document, creating immutable evidence of what was reviewed.

**Phase 3 — Developer** reads the approved design plan and the content of every file it lists. It infers project conventions by scanning nearby files, then implements the feature on the designated branch. Every function it writes includes a docstring. Every block that satisfies an acceptance criterion is annotated with the criterion's ID.

**Phase 4 — Self Tester** derives a complete test case inventory from the acceptance criteria — happy path, edge cases, and error conditions for each. It auto-detects the project's test runner, executes the suite, and maps runner output back to the derived test cases. It writes `docs/design/self-test.md` and posts the summary table as a comment on the Jira ticket. If any test fails, the pipeline pauses.

**Phase 5 — Security & Code Reviewer** reads the full git diff and runs an OWASP Top 10 assessment plus four code quality checks: naming conventions, error handling completeness, test coverage gaps, and documentation completeness. It writes `docs/design/review-report.md` with a specific verdict of APPROVED or BLOCKED. A single FAIL anywhere is enough to block the pipeline.

**Phase 6 — PR Creator** reads all three design documents and assembles a structured Bitbucket Pull Request via MCP. The PR description includes the feature overview, an embedded security checklist, a passing test summary with a link to the Jira comment, and links to the Jira ticket and Confluence PRD. Reviewers are pre-populated from the repository's CODEOWNERS file.

### 2.3 MCP Integrations

Three MCP (Model Context Protocol) servers connect the pipeline to external tools. The **Confluence MCP** is read-only and available only to the System Analyst agent — it cannot write or modify Confluence content. The **Jira MCP** is available to the master skill (for seed context), the Self Tester (for posting the test comment), and the PR Creator (for linking the ticket); its write permission is scoped only to the `addComment` operation. The **Bitbucket MCP** is available exclusively to the PR Creator and is restricted from merge, decline, or delete operations.

This per-agent access control means a misconfigured or misbehaving agent cannot accidentally create PRs, post Jira comments, or read Confluence pages outside its phase.

### 2.4 Audit Hooks

Four bash hooks fire at phase transitions and write newline-delimited JSON entries to `audit.log`. The **pre-session hook** fires immediately on invocation, logging the ticket ID, branch name, and session start timestamp. The **post-approval hook** fires on every design checkpoint decision, recording the approval outcome and the design plan's file hash. The **post-test hook** fires after the Self Tester completes, logging the full test metrics (passed, failed, skipped, manual-required) and the gate decision. The **post-pr hook** fires after the PR is created, recording the PR URL, total session duration, and a human-readable session summary — sealing the audit trail.

### 2.5 Final Output

A single pipeline run produces a fully documented, tested, security-reviewed Pull Request on Bitbucket, backed by a complete and queryable `audit.log` that traces every automated decision back to its source. The developer retains full control through the design checkpoint while being freed from every repetitive orchestration task between phases.
