# Working the queue

Read this when your task is the queue itself: going through it, or working
one item. Not when you have just noticed something; file that and move on.

An item is something somebody noticed. Until you have checked it, it is not
a fact, and not a reason to ask anyone to change code.

```
filed ──triage──> triaged ──backlog──> backlog
  │                  │  <────triage───────┘
  └──────close───────┴──────close──> closed
```

## One item, start to finish

1. **Pick.** `s4 sync` if the queue is shared, then `s4 list --filed`,
   oldest first. Take the one you were given, or the oldest.
2. **Claim it** with `s4 claim ID`, so a teammate does not work it too. A
   claim refused means someone has it: take another.
3. **Read it.** `s4 show ID`. `filed-at` is the commit it was seen at. If
   the code has moved since, `git show COMMIT:PATH` shows what the filer saw.
4. **Check it yourself** against the current code. Work out what the code
   should do, then whether it does. For a bug, reproduce it. Trust the
   item's `checked:` line only as a place to start.
5. **Decide**, and record why. The reason is for someone who has only this
   item to go on:

| What you found | Command |
|---|---|
| Not a problem | `s4 close ID --reason rejected -m 'what you checked, what it showed'` |
| Was real, but the code is gone or already fixed | `s4 close ID --reason obsolete -m 'what changed it'` |
| Another item covers it | `s4 close ID --reason duplicate --other ID2 -m '...'` (or `superseded`) |
| Real, worth doing | `s4 triage ID -p high\|medium\|low -m 'what is wrong, and what it costs'` |
| Real, not worth doing now | `s4 triage` it, then `s4 backlog ID -m 'what would change that'` |
| Fixed, and the fix is merged | `s4 close ID --reason fixed -m 'commit or pull request'` |

6. **Report** the id, the outcome and the evidence.

Rejecting is a normal result. Filing is meant to be cheap, so many items
will come to nothing.

## Separate triage and repair jobs

Sync the shared queue before each pass. Triage reads `s4 list --filed`.
A repair job reads `s4 list --triaged`. Before picking an item, check for
an open S4 pull request if your team limits work to one at a time.

Moving an item to triaged or backlog clears its claim in the same update.
The next worker claims it under its own name. A refused transition leaves
the current claim intact. Two clones working offline can each claim an item
before syncing, so run only one repair job per repository if you need a
strict limit.

## If you were asked to fix it too

- Work on a branch of its own: one item, one branch. Use the project's usual
  way of testing, reviewing and committing, and any skills it has for those.
- Name the item's id in the commit or pull request.
- Close it as `fixed` only once the fix is on the main branch. Until then it
  stays `triaged`.
- If the project's own landing tool marks items fixed, leave that to it and
  don't close the item yourself.
- Anything else you notice on the way is a new item. File it.

## Going through many

Do one at a time and finish each before the next. Stop where you were told
to stop. Leave an item open and ask its owner when the answer spends money,
publishes something, destroys something, or depends on what they want rather
than on what is true.

A queue nobody triages is a place where things get lost. If it has grown and
nobody owns it, say so to the person you work for.

Change items only with `s4`, not with `bd` directly. Editing an item's notes
or metadata with `bd` can block syncing for everyone (see setup.md).
