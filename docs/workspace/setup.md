# Machine setup

One-time setup for the OpenCode slots in the planner file's "Launch" section. No agent
reads this at runtime. It is not a role file.

The OpenCode agents live in `~/.config/opencode/agents/`, outside the repo, so the
workspace files stay the same in every project. Fill in each `model:` with the exact id
that `opencode models` prints.

`model:` sets the model. The reasoning variant is a provider option that OpenCode passes
through as is. `reasoningEffort` below is the name OpenAI-style providers use. After the
first launch, check that the variant shown in the OpenCode status bar matches, and change
the key if it doesn't.

## herdr-executor.md

```markdown
---
description: Herdr executor. Edits source from a plan, never writes git history.
mode: primary
model: <DeepSeek V4.1 Flash Free id>
reasoningEffort: high
permission:
  edit: allow
  task: deny
  bash:
    "*": allow
    "git commit*": deny
    "git stash*": deny
    "git checkout*": deny
    "git switch*": deny
    "git reset*": deny
    "git restore*": deny
    "git rebase*": deny
    "git merge*": deny
    "git push*": deny
---
Follow WORKSPACE.md in the repo root.
```

## herdr-executor-max.md

The same file with `reasoningEffort: max`. Used for `xhigh` plans.

## herdr-reviewer.md

```markdown
---
description: Herdr reviewer. Reads the diff, never edits.
mode: primary
model: <MiMo V2.6 Flash Free id>
permission:
  edit: deny
  task: deny
  webfetch: deny
  bash:
    "*": deny
    "git diff*": allow
    "git ls-files*": allow
    "git log*": allow
    "git show*": allow
    "git status*": allow
    "herdr-ask whoami*": allow
    "jq *": allow
---
Follow WORKSPACE.md in the repo root.
```

The reviewer sets no reasoning variant because MiMo rejects every one, `max` included.

Both deny `task` so the model can't spread work across subagents. The reviewer denies
unlisted shell commands instead of asking, because an ask raises a dialog that only the
user can answer.
