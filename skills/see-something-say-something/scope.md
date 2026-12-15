# Is it part of this task?

Read this when you have noticed something and are not sure whether to
handle it now or file it.

Ask in order, and stop at the first yes:

1. **Did my change cause it?** Broken callers, a failing test, docs your
   change made false, an edge case you left half done: fix it now, in
   whatever file it is. Filing it would land a defect you know about.
2. **Does my task need it?** If the work you were asked for cannot be
   correct or finished without it, it is part of the task. Say so in your
   report, because the task turned out bigger than it looked.
3. **Was I asked for it?** Reread the request. If it covers this, do it.

Three noes: **file it.**

## Reasons that are not a yes

| The thought | Why it still gets filed |
|---|---|
| "It's one line, I'll just fix it" | Reviewers must now check a change nobody asked for, and it hides in an unrelated diff. Ten of these are a different pull request. |
| "I'm already in this file" | Being nearby is not being needed. |
| "It's definitely a bug" | Certainty about the bug says nothing about whose task it is. |
| "It's too small to file" | Then filing it is also small. Triage can reject it in a minute. |
| "I should check it first" | Checking is the expensive part, and triage does it once, with time set aside. |

## When someone should decide

If you think the extra work *should* be done now, though the task does not
need it, that is the requester's call. Say what it is and what it would add
to the change, and ask. Keep working on the original task meanwhile. If
they say no or don't answer, file it.

If a review finding on your change is real but was there before you, file
it and reply with the id. If you disagree with a finding, argue it in the
review; filing is not a way to make it go away.
