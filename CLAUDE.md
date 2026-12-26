# Notes for coding agents

This repository is the package index of RIPTIDE (riptide-editor/riptide): RIPTIDE's [`CLAUDE.md`](https://github.com/riptide-editor/riptide/blob/dev/CLAUDE.md) holds the rules here too (git, the GitHub App, style, Markdown, spelling, what is never written in a public repository). The [readme](readme.md) says how a manifest is added; RIPTIDE's design ("Packages", `docs/design.md`) says what one holds.

- `main` and `dev`: work reaches `dev` by a pull request; `main` takes `dev` only through the standing `dev` to `main` pull request, which emanspeaks merges, never an agent.
- A manifest is added only for a file whose address, version and SHA-256 are stated on its author's release page, or computed from the file fetched for that alone. Nothing downloaded is ever run.
- The check (`.github/workflows/check.yml`) builds RIPTIDE at a pinned commit and runs its reader on `packages`; when RIPTIDE's manifest changes, move the pin in the same pull request as the manifests that need it.
- `tools/updates.sh` looks for new releases and `updates.yml` files an issue for each, every week; `tools/tracks.txt` says where, and a new package gets a line there. An issue's manifest is a draft: check it as one written by hand. The workflow opens no pull request, as the organization does not let workflows do so.
- No Python, Node or Java in the repository; scripts are bash.
- Before a pull request: the check, `npx markdownlint-cli2@VERSION "**/*.md"` and `bash .github/workflows/spelling.sh` (versions in `.github/workflows/linters.sh`, kept as RIPTIDE's).
