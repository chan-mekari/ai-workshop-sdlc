---
name: self-tester
description: >
  Derive test cases from acceptance criteria, execute the automated test suite,
  map results back to test cases, and produce a structured self-test report. Use
  when: the developer has committed the feature implementation and you need to
  verify every acceptance criterion is covered before security review. Posts a
  summary comment to the Jira ticket and gates the pipeline on test status.
tools:
  - run_in_terminal
  - read_file
  - create_file
  - mcp: jira
---

# Self Tester Skill

## Purpose

Ensure the implemented feature satisfies every acceptance criterion before any
human reviewer or CI system sees it. Derive a complete test case inventory,
execute the test suite, map results to criteria, report gaps, and gate the
pipeline strictly on outcome.

## Required Inputs

| Input | Description |
|---|---|
| `JIRA_TICKET_ID` | Jira issue key (e.g. `PROJ-1042`) |
| `FEATURE_TITLE` | Short feature name from the Jira summary |
| `ACCEPTANCE_CRITERIA` | Array of criterion strings |
| `BRANCH_NAME` | Feature branch name |
| `CODEBASE_DIR` | Absolute path to the repository root |
| `JIRA_TICKET_URL` | Full URL to the Jira ticket |

The feature branch must already be committed before this skill runs.

## Workflow

### Step 1 — Derive Test Cases

Before running anything, produce a complete test case inventory. For **each**
acceptance criterion, derive at minimum:

| Test type | Description |
|---|---|
| **Happy path** | Criterion satisfied under normal, valid conditions |
| **Edge case(s)** | Boundary values, empty inputs, max lengths, zero quantities |
| **Error condition(s)** | Input violates preconditions, or a dependency fails |

Format:

```
TC-01 | Happy path: valid email creates account
      | Criterion: AC-2 (User must register with valid email)
      | Input: email="user@example.com", password="Str0ng!Pass"
      | Expected: HTTP 201, account record created, welcome email queued
```

Collect all test cases. They become the rows in the test report.

### Step 2 — Detect and Execute the Test Runner

Auto-detect the test runner from project signals:

| Signal | Runner |
|---|---|
| `go.mod` present | `go test ./...` |
| `package.json` with `"test"` script | `npm test` or `yarn test` |
| `vendor/bin/codecept` present | `vendor/bin/codecept run` |
| `pytest.ini` / `pyproject.toml` | `pytest` |
| `Makefile` with `test` target | `make test` |

Execute from within `CODEBASE_DIR`. Capture:
- stdout (full test output)
- stderr (build errors, panics)
- exit code

Parse output to extract per-test results:
- Test name
- Status: `PASS`, `FAIL`, or `SKIP`
- Duration (milliseconds, if available)
- Error message and stack trace excerpt (if `FAIL`)

### Step 3 — Map Results to Test Cases

For each derived test case (`TC-01`, `TC-02`, …):

1. Search the test runner output for a test whose name is **semantically similar**
   to the derived test case description.
2. If a match exists → populate `actual_result` and `status` from the runner.
3. If no automated test exists → mark `status` as `MANUAL_REQUIRED` and record
   the gap in the Coverage Gaps section.

### Step 4 — Write self-test.md

Write `docs/design/self-test.md`:

```markdown
# Self-Test Report: {{JIRA_TICKET_ID}} — {{FEATURE_TITLE}}

**Branch:** {{BRANCH_NAME}}
**Test runner:** {{DETECTED_RUNNER}}
**Run timestamp:** {{ISO_TIMESTAMP}}
**Overall result:** PASS / FAIL

## Summary

| Metric | Count |
|---|---|
| Total test cases | N |
| Automated — PASS | N |
| Automated — FAIL | N |
| Automated — SKIP | N |
| Manual required | N |

## Test Cases

| ID | Criterion | Name | Expected | Actual | Status |
|---|---|---|---|---|---|
| TC-01 | AC-2 | Happy path: valid email | 201 Created | 201 Created | PASS |

## Failing Tests

(Populate only when status is FAIL)
For each failing test: test name, error message, relevant stack trace excerpt.

## Coverage Gaps

(Test cases with status MANUAL_REQUIRED)
For each gap: test case description and reason no automated test covers it.
```

### Step 5 — Post Jira Comment

Post a comment to `JIRA_TICKET_ID` via Jira MCP containing:
- The **Summary** table (counts only — no individual test rows)
- The overall result (`PASS` / `FAIL`)
- A note: "Full report available in `docs/design/self-test.md`"

### Step 6 — Pipeline Gate

Evaluate the test outcome and emit the gate signal:

| Condition | Gate |
|---|---|
| Any test case has `status = FAIL` | `BLOCKED` — list all failing TC IDs and names |
| All automated tests pass (`MANUAL_REQUIRED` is acceptable) | `PASS` |

If `BLOCKED`: the pipeline pauses; surface failing cases to the developer
before any further steps.

## Completion Signal

Output exactly this when the report is written and Jira comment is posted:

```
AGENT_OUTPUT: self-test.md written. Jira comment posted.
gate={{PASS|BLOCKED}}
failed_cases={{comma-separated TC-IDs or "none"}}
totals=passed:N,failed:N,skipped:N,manual:N
```

## Decision Points

```
Derive test cases from acceptance criteria
        │
        ▼
Auto-detect test runner
        │
        ▼
Execute test suite
        │
        ▼
Map runner results → derived test cases
  ┌─────┴──────────────────────────┐
  │ Automated test found for TC?   │
  └────────────────────────────────┘
        │ Yes              │ No
        ▼                  ▼
  Populate              Mark MANUAL_REQUIRED,
  actual/status         log coverage gap
        │
        ▼
Write self-test.md + post Jira comment
        │
        ▼
  ┌─────┴──────────────────┐
  │   Any FAIL results?    │
  └────────────────────────┘
        │ Yes              │ No
        ▼                  ▼
  gate=BLOCKED         gate=PASS
  Pause pipeline       Continue to security review
```
