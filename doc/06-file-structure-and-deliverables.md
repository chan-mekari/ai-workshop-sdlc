# File Structure & Deliverables

## Workshop Event

**Online Hands-On AI Workshop for Developers — Batch 4**
Theme: Software Development & Testing | Team 32

---

## 1. Repository Layout

The feature-lifecycle pipeline ships as a self-contained directory that can be placed at the root of any repository or maintained as a standalone skills repository referenced by multiple projects. The layout mirrors the sample folder structure shared in the workshop, adapted for the six-agent pipeline and its four hooks.

```
feature-lifecycle/
│
├── agents/                                  ← Six subagent instruction files
│   ├── system-analyst.agent.md
│   ├── system-designer.agent.md
│   ├── developer.agent.md
│   ├── self-tester.agent.md
│   ├── security-code-reviewer.agent.md
│   └── pr-creator.agent.md
│
├── hooks/                                   ← Audit hooks and pipeline manifest
│   ├── scripts/
│   │   ├── pre-session.sh                   ← Fires on invocation; inits audit.log
│   │   ├── post-approval.sh                 ← Fires on design checkpoint decision
│   │   ├── post-test.sh                     ← Fires after self-tester completes
│   │   └── post-pr.sh                       ← Fires after PR is created; seals audit
│   └── pipeline-manifest.json               ← Machine-readable phase graph
│
├── mcp/
│   └── confluence-jira-bitbucket/
│       └── server.yml                       ← MCP server config (3 servers, per-agent ACL)
│
└── skills/
    └── feature-lifecycle/
        ├── SKILL.md                         ← Master orchestration skill (entry point)
        ├── assets/
        │   └── pr-template.md               ← Pull Request description template
        └── references/
            └── extraction-guide.md          ← Shared extraction patterns for all agents
```

---

## 2. Deliverables Catalogue

Every file in the repository plays a specific role in the pipeline. The following catalogue describes what each file is, who uses it, and why it exists.

### 2.1 Master Skill

**`skills/feature-lifecycle/SKILL.md`** is the entry point for the entire pipeline. When a developer invokes the feature-lifecycle skill in GitHub Copilot, this is the file the runtime loads first. It contains the YAML frontmatter that declares all dependencies (MCP servers, hooks, agents), the full phase definitions, the context seeding logic, the execution flow diagram, and the human checkpoint protocol. Any developer who wants to understand the pipeline from first principles should start here.

### 2.2 Agent Files

The six `.agent.md` files in `agents/` each define the scoped instruction set for one pipeline phase. They are written in a consistent structure (Role, Inputs, Procedure, Rules, Completion Signal) so they can be read and understood quickly when debugging a specific phase. The YAML frontmatter in each agent file declares which tools the agent is allowed to use, which is the runtime enforcement of the per-agent access control model.

### 2.3 Hook Scripts

The four bash scripts in `hooks/scripts/` are the audit trail writers. They are plain POSIX-compatible bash with no external dependencies beyond standard GNU coreutils (`date`, `sha256sum` or `shasum`, `mkdir`, `echo`). This means they run without any additional setup on any Linux or macOS system. Each script is independently executable — it can be called manually with the correct environment variables for testing without running the full pipeline.

### 2.4 MCP Configuration

**`mcp/confluence-jira-bitbucket/server.yml`** is the single place where all external service credentials and access controls are defined. The file uses `${ENV_VAR}` syntax throughout — no credentials are ever hardcoded. The per-agent `allowed_agents` lists are the enforcement mechanism for the access control model described in the architecture document.

### 2.5 Pipeline Manifest

**`hooks/pipeline-manifest.json`** is the machine-readable representation of the pipeline's phase graph. It encodes every phase's type (hook, agent, human_approval), dependencies, MCP server requirements, inputs, outputs, and gate conditions. This file serves two audiences: tooling (a CI/CD system or a monitoring agent can read it to understand the pipeline's current state) and future developers (the manifest makes it trivially easy to understand the full execution model without reading six agent files in sequence).

### 2.6 PR Template

**`skills/feature-lifecycle/assets/pr-template.md`** defines the structure of every Pull Request the pipeline creates. It contains `{{PLACEHOLDER}}` tokens for every dynamic value (feature overview, OWASP checklist cells, test metrics, session ID, branch name, etc.). The PR Creator agent is responsible for replacing every token with a real value sourced from the pipeline documents. A PR description that still contains unfilled `{{...}}` tokens is a validation error.

### 2.7 Extraction Guide

**`skills/feature-lifecycle/references/extraction-guide.md`** is the shared extraction contract that agents reference when parsing structured data from external sources. It defines how to extract feature title and acceptance criteria from Jira's Atlassian Document Format, how to normalise Confluence storage format to plain text and Markdown headings, how to parse API contract tables from Confluence pages, how to read a unified git diff, and how to auto-detect the project's test runner from repository root signals. Without this guide, each agent would invent its own parsing heuristics, leading to inconsistent extractions and fragile context handoffs.

---

## 3. Runtime-Generated Artifacts

When the pipeline runs on a target repository, it generates the following additional artifacts. These are written to the target repository, not to the pipeline's own directory, and they travel with the feature branch through its entire lifecycle.

**`docs/design/context-summary.md`** is produced by the System Analyst and contains the structured requirements context extracted from Confluence. It is the single source of truth for business rules, acceptance criteria, and API contracts for this feature.

**`docs/design/design-plan.md`** is produced by the System Designer and reviewed by the developer at the human checkpoint. It contains the architectural decisions for the feature, including the Mermaid sequence diagram and the authoritative list of files to create or modify.

**`docs/design/self-test.md`** is produced by the Self Tester and contains the complete test case inventory with run results, a coverage gap analysis, and the overall gate decision. It is also the source for the test summary embedded in the PR description.

**`docs/design/review-report.md`** is produced by the Security & Code Reviewer and contains the OWASP Top 10 assessment, the four code quality checks, the design conformance table, and the overall verdict. It is embedded in full in the PR description.

**`.github/hooks/audit.log`** (or `.hooks/audit.log` for non-GitHub repositories) is the session-level audit trail written by the four hooks. It is a newline-delimited JSON file with human-readable comment blocks interspersed. A complete session produces four JSON entries (one per hook) plus two comment blocks (session header and session footer).

---

## 4. Environment Variables

The pipeline requires the following environment variables to be set before invocation. These should be configured in the developer's shell profile or a `.env` file that is excluded from version control, or stored as CI/CD secrets for automated environments.

| Variable | Purpose | Example |
|---|---|---|
| `ATLASSIAN_DOMAIN` | Atlassian subdomain for Confluence and Jira | `mycompany` |
| `ATLASSIAN_CLIENT_ID` | OAuth 2.0 client ID from the Atlassian developer console | `abc123...` |
| `ATLASSIAN_CLIENT_SECRET` | OAuth 2.0 client secret (treat as a password) | `secret...` |
| `BITBUCKET_CLIENT_ID` | OAuth consumer key from Bitbucket workspace settings | `xyz789...` |
| `BITBUCKET_CLIENT_SECRET` | OAuth consumer secret | `secret...` |
| `BITBUCKET_WORKSPACE` | Bitbucket workspace slug | `myorg` |

All six values are required. The pipeline will fail at the MCP server authentication step if any are missing. The `server.yml` configuration file uses `${ENV_VAR}` references throughout — it contains no hardcoded credentials.
