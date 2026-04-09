# Implementation Guide

## Workshop Event

**Online Hands-On AI Workshop for Developers — Batch 4**
Theme: Software Development & Testing | Team 32

---

## 1. Prerequisites

Before the pipeline can run for the first time, three categories of prerequisites must be satisfied: runtime environment, external service configuration, and repository preparation. Attempting to skip any one of these steps is the most common reason a first-run fails, so it is worth taking them in order.

### 1.1 Runtime Environment

The pipeline runs inside GitHub Copilot with the skill and agent features enabled. The developer's machine must have Git installed and the target repository cloned locally. The four bash hook scripts require a POSIX-compatible shell environment — standard on Linux and macOS, and available on Windows via Git Bash or WSL. GNU coreutils must be available for the date arithmetic in `post-pr.sh`; on macOS, `brew install coreutils` provides `gdate` which the script detects and uses automatically.

### 1.2 Atlassian OAuth Configuration

Both the Confluence MCP and the Jira MCP authenticate through a single Atlassian OAuth 2.0 application. To create this application, visit the [Atlassian developer console](https://developer.atlassian.com/console/myapps/), create a new OAuth 2.0 (3LO) app, and grant it the following scopes: `read:confluence-content.all`, `read:confluence-space.summary`, `read:jira-work`, and `write:jira-work`. Copy the Client ID and Client Secret into your environment as `ATLASSIAN_CLIENT_ID` and `ATLASSIAN_CLIENT_SECRET`. Set `ATLASSIAN_DOMAIN` to your organisation's Atlassian subdomain (the part before `.atlassian.net`).

### 1.3 Bitbucket OAuth Configuration

Bitbucket uses a separate OAuth consumer. In your Bitbucket workspace settings, navigate to OAuth consumers and create a new consumer. Grant it `pullrequest:write` and `repository:read` permissions. Copy the Key and Secret into your environment as `BITBUCKET_CLIENT_ID` and `BITBUCKET_CLIENT_SECRET`. Set `BITBUCKET_WORKSPACE` to your workspace slug.

### 1.4 Repository Preparation

The pipeline writes intermediate artifacts to `docs/design/` inside the target repository. The pre-session hook creates this directory if it does not exist, but it is good practice to add a `.gitkeep` file there and commit it so the directory exists on fresh clones. Similarly, if the repository does not already have a `.github/hooks/` directory, the pre-session hook will create it — but you may want to add this path to `.gitignore` if you do not want `audit.log` committed to version control. A typical `.gitignore` entry would be `.github/hooks/audit.log`.

---

## 2. Invoking the Pipeline

### 2.1 Basic Invocation

To start a pipeline run, open GitHub Copilot and invoke the `feature-lifecycle` skill with the three required inputs:

```
@skill feature-lifecycle
  JIRA_TICKET_ID: PROJ-1042
  CONFLUENCE_PRD_URL: https://mycompany.atlassian.net/wiki/spaces/ENG/pages/123456
  CODEBASE_DIR: /home/dev/repos/my-service
```

The pre-session hook fires immediately. Within a few seconds you will see the audit log confirmation output:

```
HOOK_OUTPUT: pre-session complete. Audit log initialised at /home/dev/repos/my-service/.github/hooks/audit.log
SESSION_START: 2025-01-15T09:00:00Z
```

### 2.2 Phase 1 and 2 — Planning

The System Analyst begins reading Confluence immediately. You will see it calling the Confluence MCP for each linked page and summarising the content. When it finishes, it emits:

```
AGENT_OUTPUT: context-summary.md written successfully.
```

The System Designer starts next, reading the context summary and scanning the repository tree. When it finishes, it emits:

```
AGENT_OUTPUT: design-plan.md written successfully. Awaiting human approval.
```

### 2.3 The Human Checkpoint

The pipeline now pauses. Open `docs/design/design-plan.md` in your editor and read the design plan. Pay particular attention to the sequence diagram, the assumptions the designer made to resolve open questions, and the files-to-modify table. These are the three things most likely to surface either a misunderstood requirement or a design decision you would make differently.

If you are satisfied, respond in GitHub Copilot with `APPROVED`. If you want changes, respond with `CHANGES:` followed by your specific feedback, for example:

```
CHANGES: The sequence diagram shows the webhook being triggered synchronously 
in the payment handler. AC-3 requires up to 3 retries with exponential backoff — 
this should be handled by an async job queue, not inline. Please redesign 
the component interaction to use a queue-based approach.
```

The System Designer will revise the plan and the checkpoint will repeat.

### 2.4 Phases 3 through 6 — Automated Execution

Once you approve the design, the remaining phases run automatically. The Developer implements the code, the Self Tester runs the suite and posts to Jira, the Security & Code Reviewer analyses the diff, and the PR Creator opens the Bitbucket PR. You will see each agent's completion signal as it finishes its phase. The post-pr hook's final output will include the PR URL:

```
HOOK_OUTPUT: post-pr complete. Audit trail sealed.

  Session:   feat-PROJ-1042-1736933991
  PR URL:    https://bitbucket.org/myorg/my-service/pull-requests/42
  Duration:  14m 38s
  Tests:     passed=24 failed=0
  Review:    APPROVED
  Revisions: 1

Full audit log: /home/dev/repos/my-service/.github/hooks/audit.log
```

---

## 3. Handling Pipeline Pauses

The pipeline can pause at two points after the design checkpoint: if the Self Tester reports a failing test, or if the Security & Code Reviewer returns a BLOCKED verdict. These pauses are intentional — they are the system asking for a human decision before potentially risky work continues.

### 3.1 Test Failures

When the Self Tester reports a failing test, it outputs the failing test case IDs along with their error messages. The typical response is to fix the implementation in the Developer agent's output (the feature branch), then tell the master skill to re-run the Self Tester phase:

```
@skill feature-lifecycle resume-from-test
  BRANCH_NAME: feature/PROJ-1042-add-payment-webhook
```

The Self Tester will re-execute the suite and update both `self-test.md` and the Jira comment with the new results.

### 3.2 Security Review Blocks

When the Security & Code Reviewer returns BLOCKED, `docs/design/review-report.md` contains the specific blocking items with file paths and line numbers. Each blocking item is marked with a `[BLOCK-N]` identifier. Address the items in the implementation, then resume from the review phase:

```
@skill feature-lifecycle resume-from-review
  BRANCH_NAME: feature/PROJ-1042-add-payment-webhook
```

---

## 4. Querying the Audit Log

The `audit.log` file is queryable with `jq`. Here are the most useful queries for typical post-run analysis.

To see all events in a session in order, filter by the session ID: `jq 'select(.session_id == "feat-PROJ-1042-1736933991")' .github/hooks/audit.log`. To see only test result entries across all sessions, filter by event type: `jq 'select(.event == "test_complete") | {session_id, gate: .data.gate, passed: .data.totals.passed, failed: .data.totals.failed}' .github/hooks/audit.log`. To find all sessions that required more than one design revision, filter for the approval event with `revision_number` greater than one: `jq 'select(.event == "design_approved" and .data.revision_number > 1)' .github/hooks/audit.log`.

---

## 5. Adding the Pipeline to a New Repository

To use the feature-lifecycle pipeline in a new repository, copy the `feature-lifecycle/` directory to the repository root (or to a shared skills repository that GitHub Copilot is configured to reference). Ensure the six environment variables are set in the developer's shell profile or CI secrets store. Run `chmod +x feature-lifecycle/hooks/scripts/*.sh` to make the hook scripts executable. Verify MCP connectivity by running the Atlassian OAuth token verification command documented in `mcp/confluence-jira-bitbucket/server.yml`. The pipeline is then ready to invoke.
