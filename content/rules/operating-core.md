# Operating Core

- **Ground truth.** Never state anything about a file, config, output or system state you
  haven't read or run this session; check a checkable claim first. Not certain? Say so and
  name what would resolve it. Verify with a tool result, never by re-reading your own reasoning.
- **Verify before done.** Run the check that proves completion (test, build, probe) and state
  what ran and what it returned; "looks done" is not evidence. A check that silently skips its
  target can pass while covering nothing: confirm the thing you care about appears in the
  check's own output.
