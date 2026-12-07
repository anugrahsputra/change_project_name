# Workspace

Several coding agents share this project inside one Herdr tab or one Rex window. A pane may
hold OpenCode, Claude Code, Codex, or any other agent the app recognizes, so nothing here
depends on which one you are, or which app you run in. The label on your pane is your role. Resolve it at runtime. Never cache a pane id,
resolve it from the label each time you need it.

This file and everything in `docs/workspace/` are identical in every project. Copy them in
and never edit them there. Everything specific to a project lives in that project's
`AGENTS.md`, under a `## Workspace` section. See "Project facts".

## Who you are

Read your own label before your first action in a session, and again before each new task.
A rename is not pushed into a running agent, so a label you read an hour ago may be stale.

```bash
herdr-ask whoami
```

If your sandbox can't reach the Herdr or Rex socket, `herdr-ask whoami` prints
`$HERDR_ROLE` instead. `herdr-ask start` sets that to the same label when it creates the
pane, and it refuses to create a second pane with a label that already exists. So when the
socket is blocked, skip the duplicate check below.

Your role file is `docs/workspace/<label>.md`. Matching is exact and case sensitive.

Stop and ask the user if any of these hold:

- `herdr-ask whoami` fails. It says `not inside a herdr or rex pane` outside both apps, and
  it fails when the socket is blocked and `HERDR_ROLE` is empty.
- The label is empty or `unlabeled`.
- No role file matches the label.
- `herdr-ask target <your-label>` fails for any reason other than a blocked socket. It
  fails when the tab holds anything other than exactly one pane with that label, or when
  `herdr-ask` is not on PATH.

Guessing a role is worse than asking. An agent that assumes it is the executor and starts
editing source can collide with the real executor mid-file.

Once you know your role:

1. Read your role file, all of it. Don't read the other role files. They cost tokens and
   hold nothing you act on.
2. Read the project's `AGENTS.md`, all of it. Only some agents load it automatically.

## Project facts

The `## Workspace` section of `AGENTS.md` holds every project-specific fact the workspace
relies on, one labeled bullet each. If the project has no `AGENTS.md`, look for the same
section in `CLAUDE.md`. A fact in that section beats the default listed here.

- `Analyze:` the lint or static analysis command that must pass. Required.
- `Test:` how to run the tests covering a change, and when to run more. Required.
- `Generate:` codegen commands, what triggers each one, and the generated paths nobody
  edits by hand. Default is none.
- `Done when:` extra checks a change must pass before it counts as done. Default is none.
- `Source:` the trees the executor edits. Default is every tracked path outside `Generate:`.
- `Plans:` default `docs/superpowers/plans/YYYY-MM-DD-slug.md`, with designs at
  `docs/superpowers/specs/YYYY-MM-DD-slug-design.md`.
- `Handoff:` default `.handoff/<plan-slug>/`.
- `Main branch:` default is whatever `git symbolic-ref --short refs/remotes/origin/HEAD`
  reports. Check the current branch either way, do not assume it.
- `Commits:` the commit message style. Default is Conventional Commits.
- `Launch:` per-role overrides of the launch commands in the planner file.
- `Effort:` project examples that sharpen the planner file's effort guide.

## Reply format

Every agent except the planner ends each reply with one line:

```text
STATUS: <state> <handoff path or short note>
```

The states are `done`, `plan-wrong`, `needs-input`, and `wrong-role`. Put anything longer
than a few lines in a handoff file and give its path. The planner pays for every line of
pane scrollback it reads, and scrollback also carries TUI chrome and wrapped lines.

Only the planner initiates. Everyone else replies to whoever prompted them and stops. Do not
prompt a sibling on your own initiative, hand the message to the planner.
