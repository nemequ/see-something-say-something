# Filing an item

Read this when a title is not enough: there is evidence to keep, or the
finding has already been analysed.

```sh
scripts/s4 file -t 'evict() deletes while ranging the map' - <<'ITEM'
where: internal/cache/store.go, evict()
what: deletes entries inside the range loop
checked: nothing; seen while adding a metric
ITEM
```

The command prints the new item's id and nothing else. The final `-` means
"read the body from stdin"; without it, stdin is never read. The current
commit and branch are added for you.

## What to say

- **Where.** A path, a function, a URL: the best pointer you already have.
- **What you saw.** The observation, not a verdict you have not earned.
- **What you checked.** This is the one line triage most depends on,
  because it tells them where to start. Any honest answer will do:

| You | Write |
|---|---|
| saw it in passing | `checked: nothing; only glanced` |
| know part of it | `checked: the caller in api.go holds no lock; did not look at the others` |
| worked it out fully | `checked: reproduced with the test below`, then the test, the cause and the fix you would make |

Put in everything you already have. If a review spent an hour on this and
ruled it out of scope, keep the analysis, so nobody repeats the hour. Add
nothing you would have to go and find out.

Leave out passwords, tokens and personal data; say where they are instead.
Everyone who can read the shared queue can read the item, and its history
is kept.

## Filing in another project

Use this when the code you noticed belongs to a different repository that you
or your organisation works on, and it is checked out on this machine. A
missing feature or an awkward API counts, as well as a bug: the question is
whether it might be better fixed there.

1. **Find the checkout.** Look where the project's dependency settings point
   (`replace`, `workspace:`, a path), then beside the current repository.
   Check with `git -C DIR remote get-url origin` that it is the right project.
   A package manager's cache is not a checkout. Don't clone anything to file.
2. **File it** with `s4 file -C DIR`. The commit recorded is that checkout's,
   so if your project uses another version, say which.
3. **Write for a reader who has never seen your project.** Say what you called,
   what you expected and what happened. Name your project only if that
   repository's readers may know about it: its queue may be public when your
   code is not.

Filing there does not fix anything here. If your task needs the problem solved
now, it is still part of your task: work around it, or ask. Never edit the
other checkout to do it unless that was the job.

## If it fails

Nothing was filed unless an id was printed. Put the observation in your
report, say that it was not filed and why, and carry on with your task. A
"not shared yet" warning is different: the item is filed on this machine
and goes out with the next sync.
