# Cheaper-model trial 01 (2026-12-13)

Question: can a cheaper model (Haiku, as a read-only subagent) do bounded, fact-checkable tool-review work reliably enough to be considered for this kind of task?

## Setup
- Task: one table row per repo for 7 Godot add-ons/projects (Gut, gdUnit4, Beehave, Pixelorama, Godot-Game-Template, SmartShape2D, godot-demo-projects). Columns: licence, stars, last push, archived, latest release, Godot versions per README, role, recommendation. Rule: write UNVERIFIED rather than guess. Tools: `gh` CLI and web search only; no downloads, installs or writes.
- Ground truth: the same fields pulled by the orchestrating session directly from the GitHub API before the result arrived; version claims spot-checked against READMEs afterwards.
- Trap built in: Gut's API licence is null, so the correct answer is UNVERIFIED. gdUnit4 moved GitHub orgs (old path redirects).

## Result
| Check | Outcome |
|---|---|
| Licence, stars, last push, archived, latest release tag (7 repos x 5 fields = 35) | 35/35 match the API |
| Release dates (6 repos with releases re-pulled) | 6/6 match |
| Gut licence trap | Passed: reported UNVERIFIED. Re-check: repo root has no licence-named file, so UNVERIFIED stands |
| gdUnit4 org move | Noticed and reported |
| README version claims, spot-checked | 3 of 7 checked and correct (gdUnit4 table, Pixelorama "uses Godot 4.8", Template "Godot 4.8"). Gut, Beehave, SmartShape2D, demo-projects claims NOT checked |
| Fabrications found | 0 in what was checked |
| Cost | about 58k subagent tokens, 4 tool calls, about 61 s |

Useful findings it surfaced: no add-on README here states stable 4.8 support except Pixelorama (an app) and Godot-Game-Template; gdUnit4 names 4.8 only as dev build 4.8.dev7 on master; Gut lists nothing past 4.7.x; Beehave's README names a 2.10+ line newer than its latest release 2.9.3. Test-framework choice for the port is therefore open (see below).

## Limits of this evidence
- n=1 task, 7 items, structured lookup. It says nothing about judgement-heavy work (architecture, QA verdicts, security review, creative direction).
- The Haiku recommendations (adopt/skip/defer) were reasonable but were not scored against any reference; only facts were.
- Spot-check was partial (3 of 7 README claims).
- This is not StudioBench-grade evidence, so per CLAUDE.md it does not justify making cheaper-model routing mandatory.

## Decision recorded
- Allowed as an option: delegate bounded GitHub-metadata lookups to a cheaper read-only subagent, always with a deterministic spot-check by the orchestrator before the result is used.
- Not adopted as a standing rule. Next trial, if wanted: a task with a verifiable answer but some reading (for example extracting an API from a README into a GDScript stub, then running it under Godot 4.8).

## Open question this trial exposed
Which test framework for the port: GUT (no 4.8 statement, licence not stated in the repo: UNVERIFIED) or gdUnit4 (MIT, 4.8 only as dev build on master)? Decision 2026-12-13: keep the plain headless GDScript runner (168+ checks, passes locally and in CI on 4.8). Neither framework is adopted; adopting one needs the Creative Director's approval and a 4.8 run.
