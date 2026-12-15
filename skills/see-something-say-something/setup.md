# Setting up and sharing the queue

## Install

You need `git` and [beads](https://github.com/gastownhall/beads) (`bd`)
**1.4 or newer**, installed however you like: a package manager, a release
download, or from source with embedded Dolt. `s4` is a POSIX shell script and
needs no installation of its own.

`s4` turns off beads' usage metrics for the commands it runs. If you also use
`bd` yourself, `bd metrics off` turns them off there.

## Make a queue

In the repository: `scripts/s4 init`. The queue is a beads database in
`.beads/` in the main checkout, hidden from git, and every worktree shares
it. With nothing else done it is private to your machine.

**If the project already tracks its own issues in beads,** S4 uses that
database. `s4 init` adds three statuses to it, `filed`, `triaged` and
`backlog`, and every S4 item carries the label `s4`:

- `s4` shows and changes only items with the label.
- The project's `bd list` and `bd ready` leave S4 items out until they close.
  To see them with `bd`, use `bd list --all --label s4`.
- S4 items are shared wherever the project's issues are, including when
  somebody runs `bd sync`. `remote` below cannot be set.

## Share it with a team

Run `s4 sync` once, after asking the person you work for: it publishes the
queue. From then on, every change is synced as it is made. The queue travels
through a git remote, beside the code but outside its branches, so branch
protection does not apply to it and it never appears in a diff. Teammates need
nothing special: the first `s4` command in a fresh clone fetches the queue, and
their changes are synced too.

**Who can read it:** anyone who can read that remote. Items hold unproven
suspicions, sometimes about security. For a public repository, or when the
queue should have fewer readers than the code, keep it in a separate one.

Settings go in `.s4.yaml` at the top of the repository, committed so that
everyone gets them. Both are optional:

```yaml
remote: git@github.com:example/our-queue.git
sync: auto
```

- `remote`: the repository that holds the queue. Default: git's `origin`. A
  new one needs at least one commit first. You choose the repository, not a
  branch: beads always uses the ref `refs/dolt/data`, and also adds a small
  branch called `__dolt_remote_info__`.
- `sync`: `auto` (the default) syncs around every change once the queue is
  shared. If the network is down, the item is still filed, with a warning.
  `manual` shares only when someone runs `s4 sync`.

If the remote changes later, automatic syncing stops, with a warning, until
someone runs `s4 sync` to share the queue in the new place.

## Make agents remember

Use the [installer](../../README.md#claude-code-and-codex) for Claude Code
and Codex. The Claude Code plugin also supplies the reminder on its own.
For other tools, put this in the file they read every session, such as
`AGENTS.md`:

> If you notice something off that is not part of your task, don't fix or
> investigate it. File it with the see-something-say-something skill, in the
> repository it belongs to if that is checked out here, and go back to your
> task. If your own change caused it, fix it.

## Upgrading beads

Upgrade as a team. A new version can change the database format for good, and
then older copies can no longer read it until they are upgraded too.

## A stuck sync

Normal use merges by itself, even when two people change one item: both
notes are kept, and the later status and priority win.

If `s4 sync` says two copies changed one item in a way beads cannot merge,
somebody changed an item's notes, metadata or text with `bd` directly. Every
sync from that copy fails until it is settled. Nothing is lost while you
wait. To settle it by taking the shared copy's version wherever the two
disagree:

```sh
bd vc merge origin/main --strategy theirs
scripts/s4 sync
```

This discards your side of the conflicting fields only; your new items are
kept. Run `s4 show` on the item first and save anything you need. If it is
not your copy, ask its owner before running this.
