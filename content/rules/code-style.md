# Code Style Guidelines

- Use consistent formatting
- Follow language conventions
- **No new custom scripts.** Before adding a script to a repo, try in order: existing flags or
  config, or an installed tool; a native feature of the platform; a maintained third-party
  tool; community content (pre-commit hooks, Actions, Nix or Terraform modules). Write code
  only when each fails, and say why. For one-off work, use `jq` for JSON and `gh api` or `curl`
  for APIs, not a throwaway script.
