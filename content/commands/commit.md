---
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git commit:*)
argument-hint: [hints, e.g. scope:nix, only stage content/, type:fix, one commit]
description: Create a git commit with proper message
---
## Context

- Current git status: !`git status`
- Current git diff: !`git diff HEAD`
- Recent commits: !`git log --oneline -5`
- Hints: $ARGUMENTS

## Task

Based on the changes above, create a single atomic git commit where it makes sense. Use a
conventional commit pattern for the message. Use multiple commits instead when splitting the
changes makes them clearer, easier to maintain, or easier to roll back cleanly. If unsure, ask.

Hints are optional free text. They can set the scope, the type, the files to stage, or the
number of commits. A hint overrides the default above. If a hint conflicts with the changes,
such as a path with no changes, ask.
