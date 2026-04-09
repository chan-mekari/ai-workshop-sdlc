# Agent Specifications

## Workshop Event

**Online Hands-On AI Workshop for Developers — Batch 4**
Theme: Software Development & Testing | Team 32

---

## 1. Agent Design Philosophy

Before examining each agent individually, it helps to understand the design philosophy that shapes all six of them, because each agent's constraints are not arbitrary — they follow directly from a coherent set of principles.

The first principle is **minimum necessary access**. An agent should be able to read exactly the inputs it needs to produce its output and nothing more. This is not a security constraint imposed from outside; it is a quality constraint imposed from within. An agent that can read anything will drift toward reading everything, producing outputs that reflect a broader context than its designated phase requires. Scoping reads forces each agent to stay focused on its job.

The second principle is **single authorship per artifact**. Each intermediate document (`context-summary.md`, `design-plan.md`, `self-test.md`, `review-report.md`) has exactly one agent that creates it and is authorised to write it. No other agent may modify that document. This eliminates the possibility of two agents producing contradictory versions of the same file, which would make the audit trail unreliable.

The third principle is **explicit completion signals**. Each agent ends its work by emitting a structured `AGENT_OUTPUT:` line that the master skill can detect deterministically. This is more reliable than inferring completion from the absence of further output, especially in a multi-turn agent session where the agent may produce substantial intermediate reasoning before reaching its final artifact.

---

## 2. Agent 1 — System Analyst

### Purpose

The System Analyst is the pipeline's information extraction layer. Its job is to convert unstructured Confluence documentation into structured, consistently-formatted context that every downstream agent can consume without needing to read Confluence themselves. Think of it as the team member who reads all the documents before a planning session and shows up with a concise, well-organised brief.

### Tool Access

The System Analyst is the only agent with Confluence MCP access. It has no access to Jira, Bitbucket, or the codebase. This isolation ensures that the "single source of requirements" principle holds — all business context that enters the pipeline enters through this one agent.

### Inputs

The agent receives the full context seed object from the master skill, including the Jira ticket's list of linked Confluence page URLs. These URLs are its primary reading targets. It also receives `CONFLUENCE_PRD_URL` as the explicit entry point for the PRD.

### Outputs

The agent writes `docs/design/context-summary.md`, structured into six mandatory sections. The Feature Summary provides a synthesised prose description — not a copy-paste from the PRD — of what the feature does and why it exists. The Acceptance Criteria section lists every criterion from the Jira seed, supplemented with any additional criteria found in the PRD that the ticket did not capture; supplemented criteria are marked with `[PRD]`. Business Rules captures all validation rules, permission rules, data constraints, and workflow conditions found in the documentation, each attributed to its source page and section. API Contracts extracts all relevant endpoint definitions, request/response schemas, and status codes from any API contract pages linked in the Jira ticket. Architecture Decisions lists any ADRs that constrain this feature, including their current status. Open Questions flags ambiguities, contradictions, or gaps in the documentation that the System Designer must resolve before producing the design plan.

### Key Constraints

The agent may not write any file other than `context-summary.md`. It may not write, suggest, or quote executable code. Every extracted fact must carry a source attribution in parentheses. The target length for the output document is 800–1500 words — long enough to be complete, short enough to remain readable by a developer doing a quick verification before approving the design.

---

## 3. Agent 2 — System Designer

### Purpose

The System Designer converts structured requirements context into a concrete architectural plan. It is the bridge between "what needs to be built" (the System Analyst's output) and "how to build it" (the Developer's work). Its output must be specific enough that a Developer agent can implement the feature without needing to make any architectural decisions — those decisions have already been made and documented here.

### Tool Access

The System Designer has no MCP access. It works entirely from local data: the context summary and the repository's directory tree. The absence of direct Confluence or Jira access is intentional. The System Designer should be designing based on a clean, structured brief, not re-reading raw documentation and potentially deriving different conclusions than the System Analyst did.

### Inputs

The agent reads `docs/design/context-summary.md` in full. It also receives the output of a bounded `find` command over `CODEBASE_DIR` — directory structure only, limited to 500 lines — which gives it enough visibility into the project's organisation to make informed decisions about where new files should be created and how they fit the existing structure.

### Outputs

The agent writes `docs/design/design-plan.md` with six mandatory sections. The Feature Overview is a single paragraph of 100–200 words written for a developer who has not read the PRD — it should make the feature's purpose and approach immediately clear. The Assumptions section resolves every open question from `context-summary.md` by number; if an open question cannot be resolved, the agent must explain why and flag it for human attention. The Component Interactions section describes in prose the data flow through the system — where input enters, how it is transformed or persisted, and what side effects it produces. The Sequence Diagram is a fenced Mermaid block depicting the happy-path flow with at least one `alt` block for the primary error path. The Files to Create or Modify table gives the Developer its authoritative work list — every file the implementation will touch must appear here with a one-line rationale. The Out of Scope section prevents scope creep by explicitly listing what this implementation will not do.

### Key Constraints

The agent may not write executable code. It may read the directory tree but may not read file contents. Every open question from the context summary must be addressed before the completion signal is emitted.

---

## 4. Agent 3 — Developer

### Purpose

The Developer is the implementation agent. It translates an approved design into production-quality code. Because the design has already been reviewed and approved by a human, the Developer's job is not to make creative architectural decisions — it is to execute the design with precision, following the project's conventions exactly, and producing code that is clean, well-documented, and directly traceable to the acceptance criteria.

### Tool Access

The Developer has no MCP access. It works entirely within the local repository.

### Inputs

The agent reads `docs/design/design-plan.md` completely before writing a single line of code. It reads the full content of every file listed in the "Files to Create or Modify" table. It reads up to five additional files in the same directory as each file it will modify, using these as convention samples to infer naming patterns, import organisation, error handling style, and logging conventions.

### Outputs

The agent commits working feature code to the branch specified in the seed context. Every exported function has a complete docstring or JSDoc comment covering purpose, parameters, return value, and error conditions. Every block of code that satisfies an acceptance criterion is annotated with the criterion's ID (e.g., `// AC-3: Failed webhook deliveries must be retried up to 3 times`). Any deviation from the design plan is marked with a `// DESIGN_QUESTION:` comment rather than silently implemented differently. The commit message follows a structured format: `feat(TICKET_ID): Feature title` with a body listing all addressed acceptance criteria.

### Key Constraints

The agent may only create or modify files listed in the design plan. It may not modify existing test files, CI/CD configuration, or infrastructure files. It may not change existing public interfaces or function signatures without explicit design plan instruction. Backwards compatibility is a hard constraint.

---

## 5. Agent 4 — Self Tester

### Purpose

The Self Tester bridges automated testing and structured reporting. It is responsible for ensuring that the implemented feature actually satisfies the acceptance criteria — not just that the existing test suite passes, but that a complete set of test cases derived from the requirements has been considered and executed. It also serves as the pipeline's communication link back to Jira, posting a structured test report as a ticket comment so the test results travel with the ticket through the rest of the delivery workflow.

### Tool Access

The Self Tester has Jira MCP access with `addComment` write permission. It also executes bash commands to run the test suite.

### Outputs

The agent first constructs a test case inventory — at least three test cases per acceptance criterion (happy path, edge cases, error conditions). It then detects the test runner from signals in the repository root, executes the suite, and maps runner output back to the derived test cases. It writes `docs/design/self-test.md` with the full test case inventory, run results, and a coverage gap analysis. It posts the summary table to the Jira ticket via MCP. If any automated test fails, it sets the pipeline gate to `BLOCKED` and exits with code `2`.

---

## 6. Agent 5 — Security & Code Reviewer

### Purpose

The Security & Code Reviewer is the pipeline's last automated quality gate before the PR is created. It brings an adversarial mindset to the implemented code — looking not just for what the code does right, but for what it might do wrong under attack or under stress conditions the happy-path tests did not cover.

### Tool Access

The agent has no MCP access. It works from the git diff, the design plan, and the self-test report.

### Outputs

The agent writes `docs/design/review-report.md` with an OWASP Top 10 assessment (each item with PASS/FAIL/N/A and a specific rationale), a four-item code quality checklist (naming conventions, error handling, test coverage, documentation), a design conformance table mapping each modified file to its design plan entry, and a list of any `// DESIGN_QUESTION:` comments left by the Developer agent. The overall verdict is APPROVED only if every check is PASS or N/A. A single FAIL produces BLOCKED.

---

## 7. Agent 6 — PR Creator

### Purpose

The PR Creator is the pipeline's publishing agent. Its job is to assemble the outputs of all five preceding phases into a single, self-documenting Pull Request that tells a complete story to any reviewer who has never seen the feature before.

### Tool Access

The agent has Bitbucket MCP access with PR creation and comment posting permissions. Merge, decline, and delete operations are explicitly disabled.

### Outputs

The agent opens a Bitbucket PR with a title in the format `[TICKET_ID] Feature Title`. The description is fully populated from the template, with the feature overview, a completed security checklist, a passing test summary, and links to the Jira ticket and Confluence design document. The agent also posts the full review checklist as a separate PR comment so it is visible in the comment thread even when the description is collapsed. It checks for an existing PR before creating a new one to ensure idempotency.
