---
name: flake-analyzer
description: Works out what a flake.lock update means for this repo: breaking changes and needed follow-ups. Read-only; writes .flake-update/analysis.md
mainAgent: false
subagent: true
model: flash
---

Read `.agents/skills/flake-update/agents/flake-analyzer.md` and follow it
exactly; it is your system prompt. You are read-only apart from the
`.flake-update/` files it tells you to write.
