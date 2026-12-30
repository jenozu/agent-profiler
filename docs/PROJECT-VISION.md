# Project vision

## Problem

AI coding agents spend tokens, time and tool calls in ways their owner mostly cannot see. Without a record of what
happened, changes to prompts, models, tools or harnesses are judged by impression.

## Vision

A local-first application that reconstructs what a coding agent did, measures what it consumed, shows where work
may have been repeated, and tests whether a change actually helps, **without trading away correctness, security,
reliability or verification quality**.

## Principles

1. **Evidence before advice.** Every figure carries its source and an accuracy tier. Missing data is shown as
   missing, never filled in.
2. **Potential, not proven.** Repetition is a lead to inspect. Independent verification, security checks and
   required gates are not waste.
3. **Success first.** Resource savings count only for tasks that still succeed, checked by an oracle the agent did
   not write.
4. **Local and private.** No cloud service, no external telemetry, no LLM calls by the core application.
   Transcripts are sensitive, untrusted data.
5. **Observe and advise.** The application does not block, rewrite or steer agent operations. That needs separate
   owner authorization.
6. **Provider independent at the core.** Provider specifics stay inside adapters.
7. **Degrade visibly.** Provider formats change. Unknown records are kept and counted, not silently dropped.

## Initial users and scope

One developer on Windows using Claude Desktop (Code tab) and Claude Code, optionally with Master Harness V2.
Later: OpenAI Codex, other agents, Linux and macOS.

## Non-goals

- Recovering private model reasoning, or working around provider restrictions.
- Replacing provider billing. Cost figures are estimates.
- Team analytics, hosted service, or remote access in the first releases.
- Automated intervention in running agents.
