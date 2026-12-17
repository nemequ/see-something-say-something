# See something, say something

Coding agents notice things. Halfway through adding a metric, one spots a
loop that looks wrong in a file it was only passing through. With nowhere to
put that, it has two choices, both bad:

- **Fix the loop.** Your small change now has a second change hidden in
  it, which nobody asked for and somebody has to review.
- **Say nothing.** The observation is gone when the session ends.

This skill gives it a third choice: file what it saw with one command, and go
back to work. Deciding whether it matters is a separate job, done later.

## What it looks like

The agent adding the metric files what it saw. It hasn't checked, and says so:

```console
$ s4 file -t 'evict() deletes while ranging the map, internal/cache/store.go; only glanced'
s4-4yx
```

That is all it does about the loop. Later, someone going through the queue
looks into it, and it turns out to be fine:

```console
$ s4 close s4-4yx --reason rejected -m 'Go allows deleting from a map while ranging over it'
```

The false alarm never touched the metric change. Had it been a real bug, it
would have been waiting in the queue with a pointer to the code.

## How it works

```mermaid
flowchart TB
  subgraph now [During the task]
    see([Agent notices something]) --> mine{Part of this task?}
    mine -->|yes| fix[Fix it now]
    mine -->|no| file[File it in one command]
    fix --> back([Carry on with the task])
    file --> back
  end
  subgraph later [Later, as separate work]
    triage[Triage: check it against the code]
    triage -->|real, worth doing| triaged[Triaged, ready to fix]
    triage -->|real, not now| backlog[Backlog]
    triage -->|not a problem| closed[Closed, with the reason]
  end
  now -.->|filed items wait in the queue| later
```

**Filing has no bar.** A hunch, a typo and a fully analysed bug are all
welcome, and duplicates are fine. An agent that must first prove a problem is
real has already left its task. All the skill asks is that the item say what
was checked, even if that is "nothing", so nobody mistakes a guess for a fact.

**Filing is not a way out of your own bugs.** A problem is part of the task if
the agent's own change caused it, or if the task can't be done right without
fixing it. Those get fixed now, not filed.

**It goes where the code lives.** If the agent trips over something in an
internal library while working on an app, and the library is checked out on the
same machine, the item goes in the library's queue, where somebody can fix it.

**Somebody has to triage.** The skill covers that too: ask an agent to go
through the S4 queue. It checks each item against the current code and records
why it kept or closed it. Expect to reject plenty; that is the price of
filing freely.

## Install

You need `git` and [beads](https://github.com/gastownhall/beads) (`bd`) 1.4 or
newer. Agree on the same Beads version before sharing a queue. Opening a
database with a newer version can make it unreadable to older clients.

### Claude Code and Codex

On macOS with Homebrew, run `brew install beads` for a new installation or
`brew upgrade beads` for an existing one. Check `bd version` from the shell
your agent uses. The installer also needs Python 3.9+.

```sh
git clone https://github.com/nemequ/see-something-say-something.git
cd see-something-say-something
./install.sh --dry-run
./install.sh
```

Keep the checkout in place. Both agents run its `hooks/session-start` on
startup, so review changes before updating it. Restart the agents and use
`/hooks` in Codex to review and trust the command. The reminder makes the
skill available when needed. It never runs a queue command on startup.

The installer links the skill into `~/.claude/skills` and `~/.agents/skills`,
merges a SessionStart hook into `~/.claude/settings.json` and
`~/.codex/hooks.json`, and adds two sentences to `~/AGENTS.md`, `~/CLAUDE.md`,
`~/.codex/AGENTS.md` and `~/.claude/CLAUDE.md`. It respects `CODEX_HOME` and
`CLAUDE_CONFIG_DIR`. Run `./install.sh --uninstall` from the same checkout to
remove the links, matching hooks and instructions. Empty files may remain.
Both skip an instruction file that is a symlink, because its target may be
shared with people who don't use S4, and say so if that leaves the line
missing or still there. The SessionStart hook gives the reminder either way.

Choose one installation method. If Bran already provides S4, check that
your agent selects the standalone skill with `scripts/s4` before using it on
real work. Existing queues and scheduled jobs are left alone. A worker that
runs an older `s4` from PATH will miss new items. Point the worker at this
checkout's script and check its assumptions about IDs, states and closing
items before switching a team over. Use `s4 list --filed` for triage and
`s4 list --triaged` for the worker. Sync a shared queue before reading it
from a long-lived clone, since listing alone can return a stale local copy.

### Claude Code plugin only

For Claude Code alone, you can instead use its marketplace:

```
/plugin marketplace add nemequ/see-something-say-something
/plugin install see-something-say-something@see-something-say-something
```

### Start filing

In each repository that should have a queue, ask your agent to "set up S4".
S4 is the queue's name, after the four S's, and `s4` is the script that works
it. The script comes with the skill. Your agent knows where it is, so you can
ask for any of this in plain words; to type `s4` yourself, link
[`scripts/s4`](skills/see-something-say-something/scripts/s4) into your `PATH`.

The plugin also prints a one-paragraph reminder when a session starts. For
agents other than Claude Code and Codex, copy
[`skills/see-something-say-something/`](skills/see-something-say-something)
to where they look for skills, and
[add the reminder yourself](skills/see-something-say-something/setup.md#make-agents-remember).

## Share a queue with your team

A new queue is private to your machine. Run `s4 sync` once to share it through
your git remote, with no server to run and no accounts to create. From then on
every change is shared as it is made, by you and by everyone who clones:

```mermaid
flowchart LR
  subgraph you [Your clone]
    q1[(S4 queue)]
  end
  subgraph remote [Git remote]
    branches[Code branches]
    ref[("S4 queue<br/>refs/dolt/data")]
  end
  subgraph mate [Teammate's clone]
    q2[(S4 queue)]
  end
  q1 <-->|syncs| ref
  ref <-->|syncs| q2
```

The queue sits beside your branches, not in them, so items never show up in a
diff. A teammate's first `s4` command in a fresh clone fetches it.

If the project already tracks its own issues in beads, S4 uses the same database
and labels its items `s4`. They stay out of the project's `bd list` and
`bd ready`, and are shared wherever the project's issues are.

> [!IMPORTANT]
> Anyone who can read the remote can read the queue, including unproven
> suspicions about security. If the code is public, keep the queue in a
> private repository.

Settings go in a `.s4.yaml` at the top of the code repository. Commit it, so
everyone gets the same ones. Both are optional:

```yaml
remote: git@github.com:example/our-queue.git   # default: git's origin
sync: auto                                     # or manual
```

[setup.md](skills/see-something-say-something/setup.md) covers the rest,
including what to do if a sync gets stuck.

## Why it is built this way

**A reminder, as well as a skill.** Agents load a skill when something brings
it to mind. An agent that has just noticed something is busy with its task, so
the reminder is there before the moment comes. Whether it is strictly needed
has not been tested.

**A short entry page.** Most uses are one filing in the middle of other work,
so [`SKILL.md`](skills/see-something-say-something/SKILL.md) holds the whole
rule. Triage, setup and the harder scope questions are in separate files,
read only by an agent doing those things.

**beads, and only beads.** It already stores issues in a database that merges
and travels through git. A second kind of store would give every command two
sets of abilities. You install `bd` yourself; `s4` only checks its version.

**A shell script.** [`s4`](skills/see-something-say-something/scripts/s4)
comes with the skill, so there is nothing to build or install separately.

**The first sync is yours to make.** Syncing is automatic once a queue is
shared, because a few seconds of a script's time costs an agent nothing. Sharing
it in the first place is a person's choice. A clone's `origin` may be public, or
someone else's project, and unproven notes should not turn up there because an
agent filed one.

**A label, not a second database.** beads keeps one database per repository and
always shares it through the same git ref, so a project's issues and its S4 items
live together. The label tells them apart. beads also lets a project define
statuses that its ordinary lists leave out, which keeps unproven notes away from
people looking for work to do.

**Strict settings.** `s4` stops at a setting it doesn't know, so a typo in
`.s4.yaml` can't quietly send your queue to the wrong repository.

### How items are stored

| Part of an item | Where it is in beads |
|---|---|
| That it is an S4 item | The label `s4` |
| State | Status: `filed`, `triaged`, `backlog` or `closed` |
| What was seen | Description, written once, with the commit and branch it was filed from |
| Why it moved | A comment, one per move |
| Priority | Priority: high is 1, medium 2, low 3 |
| Who is on it | Assignee |

Each move checks the item's current state and changes it in one step, so two
sessions on one machine can't both make it. A move to triaged or backlog
releases the claim so another worker can take the next step.

Reasons are comments because comments survive two people changing one item.
We had two clones change the same item, synced both, and checked the result
from a third:

| Both clones changed | After syncing |
|---|---|
| Comments | Both kept |
| Status | Later one wins |
| Assignee | Later one wins |
| Notes | Sync stops |
| Metadata, even different keys | Sync stops |

The last two rows are why `s4` never writes notes or metadata, and why you should
change items with `s4` and not with `bd`.

## Working on this

`tests/run.sh` tests the command against the `bd` on your `PATH`. It needs
`timeout` (available in Homebrew coreutils). Run `tests/install.sh` to check
installation and removal in a temporary home.

[MIT licence](LICENSE).
