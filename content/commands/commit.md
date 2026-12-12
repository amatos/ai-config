---
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git commit:*)
description: Create a git commit with proper message
---
## Context

- Current git status: !`git status`
- Current git diff: !`git diff HEAD`
- Recent commits: !`git log --oneline -5`

## Task

Based on the changes above, create a single atomic git commit where it makes sense. Use a
conventional commit pattern for the message. Use multiple commits instead when splitting the changes makes them clearer,
easier to maintain, or easier to roll back cleanly. If unsure, ask.
