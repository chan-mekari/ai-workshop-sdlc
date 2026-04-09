# Tools & Customisation

## Workshop Event

**Online Hands-On AI Workshop for Developers — Batch 4**
Theme: Software Development & Testing | Team 32

---

## 1. Overview

The feature-lifecycle pipeline is assembled from three categories of tooling: MCP server integrations for external service access, a master skill definition for pipeline orchestration, and six custom subagents each carrying their own scoped instructions. These three categories are not independent — they interlock in a specific way that is worth understanding before looking at each one individually.

The MCP servers define *what external services the pipeline can reach*. The master skill defines *in what order and under what conditions agents are invoked*. The subagents define *what each phase actually does*. And the hooks record *that it happened, when, and what the outcome was*. Remove any one of these four layers and the system loses either capability, control, auditability, or all three.

---

## 2. MCP Integrations

MCP (Model Context Protocol) is the standardised mechanism by which AI agents make authenticated, structured calls to external services. In this pipeline, three MCP servers handle every interaction with tools outside the repository.

### 2.1 Confluence MCP

The Confluence MCP server is the System Analyst's sole source of truth for requirements. It connects to the Atlassian Confluence REST API via OAuth 2.0 and exposes read operations for retrieving page content, page children, and space summaries. In this pipeline it is configured with `allow_write: false` and restricted in `allowed_agents` to `system-analyst` only.

The key operations the System Analyst calls are `getPageById` (with `expand=body.storage,children.page`) to retrieve the PRD content in Confluence Storage Format, and a recursive child-page lookup limited to one level deep for pages with architecture-related titles. The storage format is XHTML-based and requires heading normalisation before the content is summarised — the extraction guide at `skills/feature-lifecycle/references/extraction-guide.md` defines this transformation in full.

A critical design constraint here is that Confluence MCP read access is siloed to a single agent. Even though the Developer, Self Tester, and PR Creator might theoretically benefit from reading Confluence directly, granting them that access would create ambiguity about which agent is the authoritative source of requirement interpretation. The System Analyst is the single point of truth extraction; all other agents read from `context-summary.md`.

### 2.2 Jira MCP

The Jira MCP server handles both read and limited write operations on Jira issues. It connects via the same Atlassian OAuth 2.0 app as the Confluence MCP (shared `ATLASSIAN_CLIENT_ID` and `ATLASSIAN_CLIENT_SECRET`), which simplifies credential management while allowing separate scope grants per server.

The master skill calls `getIssue` with `fields=summary,description,comment,remotelinks` to build the context seed object at session start. The Self Tester calls `getIssue` again specifically to read ticket comments — any test-related notes left by team members are incorporated into the test case derivation. After the test run, the Self Tester calls `addComment` to post the structured test summary table back to the ticket.

The write permission is deliberately narrowed. The `allowed_write_operations` configuration in `server.yml` restricts Jira MCP write access to `addComment` only. Agents cannot transition ticket status (e.g., move from "In Progress" to "In Review"), cannot reassign the ticket, and cannot delete or edit existing comments. This constraint prevents the pipeline from inadvertently disrupting a team's Jira workflow while still providing the traceability benefit of having test results attached to the source ticket.

### 2.3 Bitbucket MCP

The Bitbucket MCP server is the pipeline's only outbound write connection that creates a persistent, externally visible artifact: the Pull Request. It is available exclusively to the PR Creator agent and has three negative permissions explicitly set: `allow_merge: false`, `allow_decline: false`, and `allow_delete: false`. The PR Creator can open a PR and post a comment on it — nothing else.

This constraint has a practical safety motivation. In an automated pipeline, the ability to merge a PR automatically would be extremely dangerous — it would bypass any required human review or CI gate checks configured in Bitbucket itself. The pipeline's job is to prepare the PR for human review, not to replace it.

The PR Creator also implements an idempotency check before calling `createPullRequest`. It queries the Bitbucket API for any existing open PR from the feature branch to the base branch. If one exists, it updates the description rather than creating a duplicate. This prevents the common problem of running the pipeline twice on the same branch and ending up with two open PRs.

---

## 3. The Master Skill (`SKILL.md`)

The master skill is the pipeline's conductor. It defines the execution model, manages context injection, controls the human checkpoint, and is the only component that can see the full pipeline state at any given moment.

### 3.1 Structure

The master `SKILL.md` follows the standard skill file format with a YAML frontmatter block that declares the skill's name, description, required tools, hooks, and agent references. The body of the file defines the pipeline in prose and structured tables, making it readable both by humans inspecting the configuration and by the AI model executing it.

The frontmatter's `tools`, `hooks`, and `agents` declarations are not merely documentation — they are the mechanism by which the GitHub Copilot runtime knows which MCP servers to connect and which agent files to load before the pipeline begins. This means the master skill must accurately list every dependency; a missing entry means a missing capability at runtime.

### 3.2 Context Seed Object

The first thing the master skill does after the pre-session hook fires is call Jira MCP to build the context seed object. This object contains the Jira ticket ID, feature title, all acceptance criteria extracted from the ADF-format description, linked Confluence page URLs extracted from the ticket's remote links, the derived branch name, and the session start timestamp.

The branch name derivation is worth noting specifically. The master skill first checks the Jira development panel for an existing branch. If none exists, it derives the branch name from the ticket key and a slugified version of the feature title, limited to 40 characters: `feature/PROJ-1042-add-payment-webhook`. This ensures branch naming is consistent with the ticket and predictable for the hooks that need to pass it to git commands.

### 3.3 Human Checkpoint Management

The master skill pauses the pipeline between Phase 2 and Phase 3 and waits for an explicit `APPROVED` or `CHANGES: <feedback>` response from the developer. This is the only point in the pipeline where a human decision is required, and it is positioned specifically at the design plan because the design plan is the last artifact produced before code is written. Approving the design plan is the developer's authorisation for the Developer agent to proceed — it is the equivalent of a tech lead signing off on a design document before implementation begins.

If the developer requests changes, the master skill feeds the feedback back into the System Designer, which revises `design-plan.md` and the checkpoint repeats. The post-approval hook fires on every approval decision regardless of how many revision cycles occurred, giving the audit log a complete record of the design review history.

---

## 4. Custom Subagents

Each subagent is defined in a `.agent.md` file that functions as a scoped instruction set — the equivalent of a `__copilot-instructions.md__` for that specific phase. The file structure for each agent follows a consistent pattern: a YAML frontmatter block declaring the agent's name, description, and tools; a Role section defining the agent's identity; an Inputs section listing every variable injected by the master skill; a detailed procedural definition of what the agent must do; a Rules section listing explicit prohibitions; and a Completion Signal — a specific output string the master skill uses to detect that the agent has finished its phase.

The completion signal pattern is a deliberate design choice. Rather than relying on the agent implicitly "finishing" its turn, each agent explicitly emits a structured `AGENT_OUTPUT:` line when its work is done. This gives the master skill a reliable, unambiguous signal that the phase is complete and the next phase can begin, regardless of how much conversational output the agent produced during its work.

The six agents are designed with a clear separation of concerns that maps directly to the phase sequence. The System Analyst and System Designer are planning agents — they produce structured documents but do not touch the codebase. The Developer is the sole implementation agent — it writes code but does not read Confluence or post to Jira. The Self Tester bridges automation and reporting — it executes real commands and calls Jira MCP. The Security & Code Reviewer is a pure analysis agent — it reads only artifacts that already exist and produces a verdict. The PR Creator is a pure assembly and publishing agent — it reads all prior outputs and uses Bitbucket MCP to publish the result.

---

## 5. Audit Hooks

The four bash hooks are designed to be lean, reliable, and failure-safe. Each uses `set -euo pipefail` to exit immediately on any error, validates its required environment variables before doing anything, and writes to the audit log as an append-only operation. The log format is newline-delimited JSON, which means it can be queried with standard tools (`jq`, `grep`, `awk`) without a database or special log viewer.

The `pre-session.sh` hook also creates `docs/design/` if it does not already exist. This is an important detail: the agent files reference this directory as the output location for all intermediate documents, but if it does not exist, every agent's first file write will fail. Centralising this initialisation in the pre-session hook ensures the directory is always present before any agent runs.

The `post-test.sh` hook exits with code `2` — not `1` — when the test gate is BLOCKED. This distinction matters because in a CI/CD environment, exit code `1` is a generic failure that might trigger a generic error handler. Exit code `2` is a known sentinel value that the master skill and any surrounding automation can detect as "pipeline intentionally paused" rather than "hook crashed". This separation of failure modes is a small but meaningful piece of operational robustness.

The `post-pr.sh` hook is the only hook that performs a computation rather than just recording input values: it calculates the total session wall-clock duration by comparing the `SESSION_START` timestamp (passed in from the master skill, which captured it from the pre-session hook's output) against the current time. This gives the team a concrete metric for each pipeline run — how long did it actually take, from first invocation to open PR — which is essential for measuring the efficiency gains the system is meant to deliver.
