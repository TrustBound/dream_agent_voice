# Contributing to Dream Agent Voice

Read [AGENTS.md](AGENTS.md) and [STANDARDS.md](STANDARDS.md) before changing code. Use a feature or fix branch from the current release branch. Include the issue ID in the commit scope, explain why the change matters and group related commits in a labeled pull request.

## Checks

Install the versions in [CI](.github/workflows/ci.yml), Python with tomllib, Make and jq. Run `gleam deps download` and `make check`. The build treats warnings as errors, checks all source lines with Dream Test, verifies public examples and builds the documentation.

After building documentation, `make check` verifies local page links and section targets in the rendered guides. To repeat that check, run `gleam docs build` followed by `python3 scripts/check-guide-links.py`. Give each contents link a matching HTML anchor in the guide. Gleam leaves Markdown headings without IDs.

A feature branch with a release-only Git pin must supply its actual review target. Save the JSON from `gh pr view --json title,body,labels` in `build/pull_request.json` and run `BASE=origin/release/1.0.0 PULL_REQUEST=build/pull_request.json make check`. Before opening a PR, use your proposed title, body and labels in that file. Use the same flags with `gleam run -m our_standards -- --base=origin/release/1.0.0 --pull-request=build/pull_request.json` to regenerate the standards files. Check the resulting changes into Git.

## Review

Generate the standards files with Dream Quality. Check the downstream consumer and verify registration before publication. Replace development Git pins with verified Hex dependencies and rerun the package checks.
