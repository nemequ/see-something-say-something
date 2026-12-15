---
name: see-something-say-something
description: Use the moment you notice anything off that is not part of your current task (a possible bug, odd or unidiomatic code, stale docs, a review finding ruled out of scope) and are tempted to fix, investigate or ignore it; also when asked to file, list, triage, work or close S4 items, or to set up or sync the S4 queue. Not for defects your own change caused.
---

# See something, say something

You see something. You file it. You go back to what you were doing.

Filing takes one command and no investigation. The queue (S4) holds
everything noticed along the way, from "this comment looks wrong" to a fully
analysed finding that a review ruled out of scope. Someone decides later
what each item is worth. That is triage, and it is separate work.

**Why bother:** without a place to put it, a noticed thing has two bad
endings. It gets pulled into the current change, which grows past what
anyone asked for and is harder to review. Or it is forgotten. Filing costs
less than either.

## The rule

When you notice something, before you touch it or look into it:

1. **Is it yours?** If your change caused it, or your task cannot be
   finished correctly without it, deal with it now, as part of the task.
   Never file a defect you are introducing. Unsure? Read [scope.md](scope.md).
2. **Otherwise file it**, with what you already know and no more:

   ```sh
   scripts/s4 file -t 'evict() deletes while ranging the map, internal/cache/store.go; only glanced'
   ```

   **File it where the code lives.** If the thing is in another project that
   you or your organisation works on, such as an internal library this one
   depends on, and there is a checkout of it on this machine, file it there
   with `-C`. The people who can fix it look in that queue, not this one:

   ```sh
   scripts/s4 file -C ~/src/httpkit -t 'Client.Do: no way to set a per-call timeout; read the signature only'
   ```

   No checkout, or a project neither of you works on? File it here.

3. **Go back to your task.** Leave the thing itself alone, even if the fix
   is one line. Mention the item's id when you report.

Small is fine. Unsure is fine. A duplicate is fine. Don't search the queue
first, and don't confirm a suspicion to earn the right to file it.

**Exception: harm happening now.** For a live security problem, data being
lost, or a leaked credential, tell the person you work for at once. A queue
is read later. Never copy a secret into an item.

## Which file to read

`scripts/s4` is beside this file; call it by its full path. `s4 help` lists
every command.

| You want to | Read |
|---|---|
| Decide whether something is part of your task | [scope.md](scope.md) |
| File something longer than a title, or a finding already analysed | [file.md](file.md) |
| Look through the queue, or work or close an item | [triage.md](triage.md) |
| Set up a queue, share it with a team, or fix a failed sync | [setup.md](setup.md) |

If filing fails because the repository has no queue, make one with `s4 init`
(`s4 init -C DIR` for another repository), file, and say in your report that
you made it. It adds nothing to the code's history. Never run the first
`s4 sync` unasked: that publishes the queue.

If another repository still cannot be filed in, file here and start the title
with that project's name. If that fails too, put the observation in your
report and say it was not filed.
