# TemplateRepository

How I start a new repository. It is a thin layer over
[OpenSSFTemplate](https://github.com/onyks-os/OpenSSFTemplate), which does the real work:
governance, security policy, CI, signed releases, `AGENTS.md`. This layer only adds what is mine.

```bash
git clone --recurse-submodules https://github.com/onyks-os/TemplateRepository
cd TemplateRepository
make new TARGET=../MyTool PROFILE=python          # or node, rust, generic
make new TARGET=../MyTool PROFILE=rust PRESET=standard WITH=pkg-deb
make dry-run TARGET=../MyTool PROFILE=python      # preview
```

Every option of OpenSSFTemplate's `bootstrap.sh` works through `scripts/new.sh`; see its
[usage guide](https://github.com/onyks-os/OpenSSFTemplate/blob/main/docs/usage.md).

## What the layer adds

| File | What it does |
| :--- | :----------- |
| `defaults.env` | My owner and author name, so they are never asked. A `--set` still overrides them. |
| `overlay/AGENTS.md.append` | The **working modes** (dev-playbook's text, plus a section of my own), appended once to the generated `AGENTS.md`: at the start of every session I say *rapida* (I need the result) or *studio* (I build in order to learn: the agent frames each component, I propose a design first, we compare, I review every pull request before it merges, and each component ends in a study note). |
| `overlay/docs/learning/` | Where those study notes live, with the shape each one follows. |
| `overlay/.claude/settings.json` | Enables the superpowers plugin (brainstorm, plan, TDD, debugging) and [dev-playbook](https://github.com/onyks-os/dev-playbook) (the skills that carry out the working modes, and the hook that holds the review gate), pinned to a release tag, and allows the read-only `make` targets without a prompt. |

Files are rendered with the generated project's own values, and never overwrite an existing file.

## Staying current

`upstream/` is a git submodule pinned to an OpenSSFTemplate commit. Dependabot proposes the next
pin weekly, and CI scaffolds every profile through the layer before it can merge. `make upstream`
does the same by hand.

dev-playbook is pinned the same way: a weekly workflow opens an issue when a newer release is out, and
`scripts/bump-playbook.sh vX.Y.Z` moves the pin and refreshes the working modes from that release.
The bump is done by hand, in a pull request, because it changes how agents behave in every new
repository.

Generic improvements go to OpenSSFTemplate, not here: if a change would help a repository that is
not mine, it belongs upstream.

## Tests

`make test` scaffolds every profile through the layer and checks what the layer adds: the defaults,
the appended modes (once, on re-runs too), the dev-playbook pin and its bump script, the rendered files, replays, overrides, `--dry-run`, and
ShellCheck.
