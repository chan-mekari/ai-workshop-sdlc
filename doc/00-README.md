# Project Documentation Index

## Online Hands-On AI Workshop for Developers — Batch 4
**Theme:** Software Development & Testing
**Team:** 32

### Team Members
Chandra Kurniawan · Muhammad Farhan Fakhruddin · Fakhri Nurfauzan · Shekhar Thawali · Ahmad Reza Musthafa · Ruslan Sarluf

---

## Project: Feature Lifecycle Automation — A Six-Agent AI Pipeline for End-to-End Software Delivery

This repository contains the complete project documentation for Team 32's submission to the Online Hands-On AI Workshop for Developers, Batch 4. The project implements a coordinated pipeline of six AI subagents that automates the full feature development lifecycle — from reading Confluence requirements to opening a Bitbucket Pull Request — using MCP integrations and structured audit hooks.

---

## Document Guide

The documentation is organised into nine files, each covering a distinct aspect of the project. They are designed to be read in order for a complete understanding, but each document is also self-contained for quick reference.

**`01-project-overview.md`** is the executive entry point. It introduces the team, states the problem the project solves, and summarises the solution in enough detail to give a reader a clear mental model before diving into the technical documents.

**`02-problem-and-solution.md`** develops the problem definition and solution description in full. It explains precisely why the current state of feature development is fragmented, quantifies the compounding impact of that fragmentation, and describes the solution approach — the six-agent pipeline, the context seeding mechanism, the MCP integration strategy, and the audit hook architecture — in enough depth to evaluate whether the approach addresses the problem well.

**`03-architecture-and-design.md`** is the technical architecture document. It describes the four-layer system architecture, explains the context seed object and why it is the backbone of the pipeline's continuity, documents the execution flow, and details how the MCP servers and audit hooks are integrated. Engineers evaluating the design should start here after reading the overview.

**`04-tools-and-customisation.md`** explains every tool and customisation used in the project in full detail. It covers the three MCP server integrations (Confluence, Jira, Bitbucket), the master skill's structure and responsibilities, the six custom subagents and the design philosophy behind their scope constraints, and the four audit hooks and the operational decisions embedded in their implementations.

**`05-agent-specifications.md`** provides the full specification for each of the six subagents. For each agent it covers the agent's purpose and role in the pipeline, the tool access it is granted, the inputs it receives, the outputs it must produce, and the explicit constraints it operates under. This document is the primary reference for anyone debugging or extending a specific phase.

**`06-file-structure-and-deliverables.md`** catalogues every file in the pipeline repository and every runtime-generated artifact, explaining what each one is, who uses it, and why it exists. It also lists the six environment variables required for the pipeline to operate.

**`07-implementation-guide.md`** is the practical how-to document. It walks through prerequisites, initial configuration, invoking the pipeline, handling the human design checkpoint, responding to pipeline pauses (test failures and review blocks), querying the audit log with `jq`, and adding the pipeline to a new repository.

**`08-impact-and-outcomes.md`** describes the measured and expected impact of the pipeline across three dimensions — time, quality, and traceability — and honestly names the limitations and constraints that the team identified. It also sketches three natural future extension paths that the architecture explicitly accommodates.

**`09-presentation-deck.md`** contains the full workshop presentation in document form, structured as slides. It is designed to be converted directly to a slide deck presentation tool, or read as a standalone summary of the project for evaluators who want the key points without reading the full technical documentation.

---

## Quick Reference: The Six Agents

| # | Agent | Reads | Produces | MCP Access |
|---|---|---|---|---|
| 1 | System Analyst | Confluence pages, Jira seed | `context-summary.md` | Confluence (read) |
| 2 | System Designer | `context-summary.md`, repo tree | `design-plan.md` | None |
| 3 | Developer | `design-plan.md`, target files | Feature code on branch | None |
| 4 | Self Tester | `design-plan.md`, test suite, Jira | `self-test.md`, Jira comment | Jira (comment) |
| 5 | Security Reviewer | Git diff, `design-plan.md`, `self-test.md` | `review-report.md` | None |
| 6 | PR Creator | All design docs, CODEOWNERS | Bitbucket Pull Request | Bitbucket (create PR) |

## Quick Reference: The Four Hooks

| Hook | Fires | Records |
|---|---|---|
| `pre-session.sh` | On pipeline invocation | Ticket ID, branch, session start timestamp |
| `post-approval.sh` | On design checkpoint decision | Approval outcome, design plan SHA-256 hash |
| `post-test.sh` | After self-tester completes | Test metrics (pass/fail/skip/manual), gate decision |
| `post-pr.sh` | After PR is created | PR URL, session duration, final summary |
