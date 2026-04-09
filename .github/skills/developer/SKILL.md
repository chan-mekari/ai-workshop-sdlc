---
name: developer
description: >
  Translate a Jira ticket description into production-quality code. Use when:
  the Jira ticket has clear acceptance criteria and you need to implement the
  feature — reading the ticket via Jira MCP, inferring project conventions from
  nearby files, writing each required file, and committing to the feature
  branch. Does NOT write or modify test files.
tools:
  - read_file
  - create_file
  - replace_string_in_file
  - run_in_terminal
  - mcp: jira
---

# Developer Skill

## Purpose

Implement a feature described in a Jira ticket into production-quality code.
The Jira ticket's description and acceptance criteria are the authoritative
specification; this skill is about faithful, convention-matching execution.

## Required Inputs

| Input | Description |
|---|---|
| `JIRA_TICKET_ID` | Jira issue key (e.g. `PROJ-1042`) |
| `FEATURE_TITLE` | Short feature name from the Jira summary |
| `ACCEPTANCE_CRITERIA` | Array of criterion strings from the Jira ticket |
| `BRANCH_NAME` | Git branch to commit on |
| `CODEBASE_DIR` | Absolute path to the repository root |
| `JIRA_TICKET_URL` | Full URL to the Jira ticket |

## Workflow

### Step 1 — Read and Internalise the Jira Ticket

Fetch the full Jira ticket via Jira MCP (using `JIRA_TICKET_ID`) **before**
writing a single line of code. Extract and hold in memory:

- The feature description — source of truth for intent and scope
- The acceptance criteria — each one maps to at least one code block
- Any **"Out of Scope"** or **"Non-goals"** notes — any touch here will be caught in review
- Any ticket comments that clarify or update the original description

### Step 2 — Infer Project Conventions

For each directory containing a file you will modify, read up to **five nearby
files** (same directory, not in your work list). Extract:

| Signal | What to look for |
|---|---|
| Naming | camelCase vs snake_case, file name patterns |
| Imports | Grouped, aliased, path aliases vs relative paths |
| Error handling | Exceptions vs error returns vs Result/Either types |
| Logging | Structured fields vs printf-style, log level discipline |
| Test location | Co-located `_test.go` / `.spec.ts` vs separate `tests/` directory |

Document findings as a short internal note (a comment block at the top of the
first file you write is acceptable).

### Step 3 — Implement

Write each file in the work list, in dependency order (dependencies first).
Every piece of code must satisfy all five implementation rules:

#### Rule 1 — Satisfy the Acceptance Criteria

Map every acceptance criterion to at least one function or code block. Add a
comment immediately above that block:

```go
// AC-3: User must receive a 422 if email is malformed
```

```typescript
// AC-3: User must receive a 422 if email is malformed
```

#### Rule 2 — Follow Inferred Conventions Exactly

Use the naming, import, error-handling, and logging patterns you inferred in
Step 2. If you must deviate, add a comment explaining why:

```go
// CONVENTION_DEVIATION: using structured logging here because this path
// is called by background workers where printf logs are lost.
```

#### Rule 3 — Include Full Documentation

Every **exported** function, method, or class must have a docstring or
GoDoc/JSDoc comment that states:
- What the function does (one sentence)
- Each parameter name, type, and meaning
- The return value and its meaning
- Any error conditions that can be returned

#### Rule 4 — Handle Errors Explicitly

Never swallow errors silently. Log, return, or propagate according to the
inferred error-handling pattern. Choose one action per error site:

```
return err            // propagate
log.Error(err); return  // log-and-return (use sparingly)
errs.Wrap(err)        // wrap with context (Go services pattern)
```

#### Rule 5 — Avoid Over-Engineering

Implement exactly what the Jira ticket specifies. Do not add helper utilities,
abstractions, caches, or "nice to have" improvements unless explicitly required
to implement the feature correctly.

### Step 4 — Commit

Stage and commit all changes to `BRANCH_NAME`:

```
feat({{JIRA_TICKET_ID}}): {{FEATURE_TITLE}}

Implements the feature described in {{JIRA_TICKET_URL}}.
Acceptance criteria addressed: AC-1, AC-2, ... (list all)

Ref: {{JIRA_TICKET_URL}}
```

## Constraints

| Constraint | Rule |
|---|---|
| Scope | Only create or modify files directly required by the ticket's acceptance criteria |
| Out-of-scope touches | Add `// TICKET_QUESTION:` comment and proceed |
| Test files | May **create** new test files for new production files; may **not** modify existing ones |
| CI/CD files | Do not touch `.github/`, `Jenkinsfile`, `Dockerfile`, `docker-compose.yml`, or similar |
| Ticket ambiguity | Do NOT guess silently — add `// TICKET_QUESTION:` comment and proceed conservatively |
| Public interfaces | Do not change existing function signatures or API contracts unless the ticket explicitly requires it |

## Completion Signal

Output exactly this when all files are written and committed:

```
AGENT_OUTPUT: Feature implementation committed to branch {{BRANCH_NAME}}.
Files changed: <comma-separated list>
```

## Decision Points

```
Read ticket's requirement
        │
        ▼
Read 5 nearby files per target directory
        │
        ▼
Write files in dependency order
  ┌─────┴─────────────────────────────────────────┐
  │ Ticket requirement ambiguous?                 │
  └──────────────────────────────────────────────┬┘
        │ Yes                   │ No
        ▼                       ▼
  Add TICKET_QUESTION         Continue
  comment, proceed conservatively
        │
        ▼
Commit to BRANCH_NAME
        │
        ▼
Output completion signal
```
