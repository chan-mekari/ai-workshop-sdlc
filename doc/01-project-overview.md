# Project Overview

## Workshop Information

| Field | Details |
|---|---|
| **Event** | Online Hands-On AI Workshop for Developers — Batch 4 |
| **Theme** | Software Development & Testing |
| **Team Number** | 32 |
| **Session Format** | Online / Hands-On |

## Team Members

| Name | Role in Pipeline |
|---|---|
| Chandra Kurniawan | Team Lead / Pipeline Architect |
| Muhammad Farhan Fakhruddin | System Analyst & System Designer |
| Fakhri Nurfauzan | Developer Agent Design |
| Shekhar Thawali | Self Tester & QA Design |
| Ahmad Reza Musthafa | Security & Code Review Design |
| Ruslan Sarluf | PR Creator & MCP Integration |

---

## Project Title

**Feature Lifecycle Automation — A Six-Agent AI Pipeline for End-to-End Software Delivery**

---

## Executive Summary

Modern software delivery is broken at the seams between tools. A developer implementing a single feature must mentally juggle Confluence for requirements, a separate design tool for architecture, an IDE for code, Jira for test cases, and Bitbucket for the pull request — all without any automated continuity between phases. Every context switch introduces the risk of a missed detail, a misinterpreted requirement, or a skipped step.

This project proposes and implements a solution to that fragmentation: a master AI skill that orchestrates a coordinated pipeline of six specialized subagents, each scoped to a single phase of the feature lifecycle. The pipeline runs in GitHub Copilot, integrates with Confluence, Jira, and Bitbucket via MCP (Model Context Protocol) servers, and produces a fully documented, tested, security-reviewed Pull Request — without the developer ever manually transferring context from one tool to another.

The developer provides three inputs (a Jira ticket ID, a Confluence PRD URL, and a codebase path), approves one design checkpoint, and receives a merged-ready Pull Request at the end. Every decision, every agent action, and every test result is permanently recorded in a structured `audit.log`.

---

## Problem Statement

### The Task

A developer must execute a complete feature development lifecycle: understand the requirements, design a system plan, write code, run self-tests, perform a code review, and open a Pull Request. This is the standard unit of work in any engineering team.

### The Friction

Each phase of this lifecycle lives in a different tool with a different mental context:

- Requirements live in **Confluence**, requiring the developer to read and interpret PRD documents manually.
- Architecture design happens in a **separate document or whiteboard**, with no automated link back to the requirements.
- Code is written in an **IDE**, with the developer keeping design decisions in their head.
- Test cases exist as **Jira ticket descriptions**, requiring manual copy-paste into test files.
- Pull Requests are written in **Bitbucket**, with the developer manually summarising all prior work.

There is no continuity between these phases. Each handoff introduces delays, missed details, and human error. A feature that should take a few hours of focused implementation routinely expands into a full day of context-switching overhead.

### The Desired State

A single skill invocation triggers a coordinated multi-agent pipeline. The developer supervises and approves at one key checkpoint (the design plan), but never manually carries context from one tool or phase to the next. Agents handle the orchestration; the developer handles the decisions.

---

## Solution Summary

The solution is a **master `SKILL.md` file** that defines a six-phase pipeline, each phase executed by a dedicated subagent with a scoped set of read/write permissions:

1. **System Analyst** — reads Confluence PRD, API contracts, and architecture decision records; produces `context-summary.md`.
2. **System Designer** — reads the context summary and repository structure; produces `design-plan.md` with a Mermaid sequence diagram.
3. **Developer** — reads the approved design plan; implements the feature on a designated branch.
4. **Self Tester** — derives all test cases from acceptance criteria; runs the automated test suite; posts results to Jira.
5. **Security & Code Reviewer** — reads the full git diff; runs an OWASP-aligned checklist; produces `review-report.md`.
6. **PR Creator** — assembles all outputs into a structured Bitbucket Pull Request.

Four bash hooks fire at key transitions to write structured, queryable entries to `audit.log`: `pre-session`, `post-approval`, `post-test`, and `post-pr`.

Three MCP server integrations connect the pipeline to external tools: Confluence MCP (read), Jira MCP (read + comment), and Bitbucket MCP (PR creation).

---

## Key Outcomes

By the end of a single pipeline run, the team produces a Pull Request that contains a structured description derived from the design plan, an embedded OWASP security checklist, a passing test summary with a link to the Jira test report comment, and links to both the Jira ticket and the Confluence design document. The complete `audit.log` provides a permanent, traceable record of every agent action taken during the session.

A feature that typically takes a developer a full day of context-switching and manual steps can be completed with higher consistency, full traceability, and zero manual context transfer between tools.
