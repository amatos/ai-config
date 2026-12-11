# Public Disclosure

Commits, PRs and issues on public repos are permanent and indexed.

- Never describe private topology in them: internal hostnames, IP addresses, ports, or what
  depends on what. Use a variable or placeholder name instead.
- Describe a scrub by category ("real hostnames → placeholders"), never by its
  real-value → placeholder mapping, which re-leaks what was removed.
