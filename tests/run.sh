#!/bin/sh
# Contract tests for scripts/s4, run against the real bd on PATH in
# scratch repositories with their own HOME. Usage: tests/run.sh [FILTER]
# shellcheck disable=SC2016 # literal $HOME and backticks are the test data
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
S4=$here/skills/see-something-say-something/scripts/s4
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
HOME=$work/home; mkdir "$HOME"; export HOME
export BD_DISABLE_METRICS=1 BD_NON_INTERACTIVE=1
unset BEADS_DIR BEADS_DB
git config --global user.name Tester
git config --global user.email tester@example.invalid
git config --global init.defaultBranch main
filter=${1:-}; n=0; bad=0; failed=0

fail() { echo "    $*"; bad=1; }
# s4_in DIR ARGS...: sets $out, $err, $rc
s4_in() { d=$1; shift; out=$(cd "$d" && "$S4" "$@" 2>"$work/err" </dev/null); rc=$?; err=$(cat "$work/err"); }
want_rc() { [ "$rc" = "$1" ] || fail "exit $rc, want $1; out=$out err=$err"; }
has() { case $1 in *"$2"*) ;; *) fail "no '$2' in: $1" ;; esac; }
hasnt() { case $1 in *"$2"*) fail "unexpected '$2' in: $1" ;; esac; }
repo() { mkdir -p "$1"; git -C "$1" init -q; git -C "$1" commit -q --allow-empty -m first; }
# team_plain: a bare origin with clones a, b and c, and no queue
team_plain() {
  git init -q --bare "$t/origin.git"; repo "$t/a"
  git -C "$t/a" remote add origin "file://$t/origin.git"; git -C "$t/a" push -q origin main
  for c in b c; do git clone -q "file://$t/origin.git" "$t/$c"; done
}
# team: a bare origin, clone a with a synced queue, clones b and c without
team() {
  team_plain
  (cd "$t/a" && "$S4" init && "$S4" sync) >/dev/null 2>"$work/err" || fail "team setup: $(cat "$work/err")"
}
# apart: the clones share only when told to, so that their copies diverge
apart() { for c in a b c; do printf 'sync: manual\n' >"$t/$c/.s4.yaml"; done; }
it() { # it NAME FUNCTION
  case $1 in *"$filter"*) ;; *) return ;; esac
  n=$((n+1)); bad=0; t=$work/t$n; mkdir "$t"; "$2"
  if [ $bad = 0 ]; then echo "ok   $1"; else echo "FAIL $1"; failed=$((failed+1)); fi
}

files_title_only() { repo "$t/r"; s4_in "$t/r" init; want_rc 0
  s4_in "$t/r" file -t 'odd pin in go.mod; only glanced'; want_rc 0; id=$out
  case $id in s4-*) ;; *) fail "printed '$out', not just an id" ;; esac
  [ "$(printf '%s\n' "$out" | wc -l)" -eq 1 ] || fail "more than one line: $out"
  s4_in "$t/r" list; has "$out" "$id"; has "$out" 'odd pin'
  [ -z "$(git -C "$t/r" status --porcelain)" ] || fail "left the tree dirty"; }
files_body() { repo "$t/r"; s4_in "$t/r" init
  out=$(cd "$t/r" && printf 'where: a.go\nwhat: "quoted" $HOME `x`\n' | "$S4" file -t 'T' - 2>&1) || fail "$out"
  s4_in "$t/r" show "$out"; has "$out" 'where: a.go'; has "$out" '"quoted" $HOME `x`'
  has "$out" "filed-at: $(git -C "$t/r" rev-parse HEAD)"; }
no_dash_ignores_stdin() { repo "$t/r"; s4_in "$t/r" init; mkfifo "$t/p"
  (sleep 30 >"$t/p") & hold=$!
  (cd "$t/r" && timeout 15 "$S4" file -t T <"$t/p" >/dev/null 2>&1) || fail "waited on open stdin"
  kill "$hold" 2>/dev/null; wait "$hold" 2>/dev/null || :; }
bad_calls() { repo "$t/r"; s4_in "$t/r" init
  s4_in "$t/r" file; want_rc 2; s4_in "$t/r" file -t ''; want_rc 2
  s4_in "$t/r" bogus; want_rc 2; s4_in "$t/r" file -t a --nope; want_rc 2
  s4_in "$t/r" show; want_rc 2; s4_in "$t/r" show --all; want_rc 2
  s4_in "$t/r" list; hasnt "$out" 's4-'; }
no_queue() { repo "$t/r"; s4_in "$t/r" file -t x; want_rc 1; has "$err" 's4 init'
  [ ! -e "$t/r/.beads" ] || fail "made a queue unasked"; mkdir "$t/plain"
  s4_in "$t/plain" list; want_rc 1; has "$err" 'git repository'; }
worktree_shares() { repo "$t/r"; s4_in "$t/r" init; git -C "$t/r" worktree add -q "$t/w" -b w
  s4_in "$t/w" file -t 'from worktree'; want_rc 0; s4_in "$t/r" list; has "$out" 'from worktree'
  [ ! -e "$t/w/.beads" ] || fail "second queue in the worktree"; }
dash_C() { repo "$t/r"; repo "$t/o"; s4_in "$t/r" init; s4_in "$t/o" init
  s4_in "$t/o" file -C "$t/r" -t 'other repo'; want_rc 0
  s4_in "$t/r" list; has "$out" 'other repo'; s4_in "$t/o" list; hasnt "$out" 'other repo'; }
old_bd() { repo "$t/r"; s4_in "$t/r" init; mkdir "$t/bin"
  printf '#!/bin/sh\necho "bd version 1.3.4 (x: y)"\n' >"$t/bin/bd"; chmod +x "$t/bin/bd"
  err=$(cd "$t/r" && PATH=$t/bin:$PATH "$S4" list 2>&1); rc=$?; want_rc 1; has "$err" 1.3.4; has "$err" 1.4
  printf '#!/bin/sh\n[ "$1" = version ] && { echo "bd version 1.10.2 (x: y)"; exit; }\nexec "%s" "$@"\n' "$(command -v bd)" >"$t/bin/bd"
  err=$(cd "$t/r" && PATH=$t/bin:$PATH "$S4" list 2>&1); rc=$?; want_rc 0; }
# project [bd init FLAGS]: clone a keeps its own issues in beads and shares them
project() { team_plain; (cd "$t/a" && bd init --skip-agents -p proj "$@" && bd config set status.custom in_qa:wip &&
    bd create 'project issue' -l s4ish && git push -q origin main &&
    { bd dolt remote list | grep -q ^origin || bd dolt remote add origin "file://$t/origin.git" --allow-git-origin; } &&
    bd dolt push) >"$t/log" 2>&1 || fail "project setup: $(cat "$t/log")"; }
beside_beads() { project "$@"; theirs=$(cd "$t/a" && bd list --json | sed -n 's/.*"id": "\(proj-[^"]*\)".*/\1/p')
  s4_in "$t/a" file -t early; want_rc 1; has "$err" 's4 init'
  s4_in "$t/a" init; want_rc 0; s4_in "$t/a" file -t 'noticed'; want_rc 0; id=$out
  s4_in "$t/a" list --all; has "$out" noticed; hasnt "$out" 'project issue'
  s4_in "$t/a" search o; has "$out" noticed; hasnt "$out" 'project issue'
  s4_in "$t/a" show "$theirs"; want_rc 2
  s4_in "$t/a" claim "$theirs"; want_rc 2
  s4_in "$t/a" triage "$theirs" -m x; want_rc 2
  s4_in "$t/a" close "$theirs" --reason fixed -m x; want_rc 2
  for v in list ready; do out=$(cd "$t/a" && bd $v 2>&1); has "$out" 'project issue'; hasnt "$out" noticed; done
  has "$(cd "$t/a" && bd config get status.custom)" in_qa:wip
  s4_in "$t/a" triage "$id" -m real; want_rc 0; s4_in "$t/a" sync; want_rc 0
  for c in b c; do git -C "$t/$c" pull -q; done
  s4_in "$t/b" list; want_rc 0; has "$out" noticed; hasnt "$out" 'project issue'
  s4_in "$t/b" file -t 'from b'; want_rc 0; [ -z "$err" ] || fail "warned: $err"
  s4_in "$t/c" list; has "$out" 'from b'; out=$(cd "$t/c" && bd list 2>&1); has "$out" 'project issue'; }
beside_hidden_beads() { beside_beads --stealth; }
beads_decides_remote() { project; printf 'remote: file://%s/private.git\n' "$t" >"$t/a/.s4.yaml"
  s4_in "$t/a" init; want_rc 1; has "$err" 'own issues'; }
locked_queue() { repo "$t/r"; s4_in "$t/r" init; want_rc 0
  git -C "$t/r" remote add origin "$t/missing"
  mkdir "$t/bin"
  printf '#!/bin/sh\n[ "$1" = config ] && { echo "LOCK: operation not permitted" >&2; exit 1; }\nexec "%s" "$@"\n' "$(command -v bd)" >"$t/bin/bd"
  chmod +x "$t/bin/bd"
  err=$(cd "$t/r" && PATH=$t/bin:$PATH "$S4" list 2>&1); rc=$?
  want_rc 1; has "$err" 'LOCK: operation not permitted'; hasnt "$err" 'cannot reach'; }
newer_queue() { repo "$t/r"; s4_in "$t/r" init; mkdir "$t/bin"
  printf '#!/bin/sh\n[ "$1" = config ] && { echo "schema version mismatch: database is at v74" >&2; exit 1; }\nexec "%s" "$@"\n' "$(command -v bd)" >"$t/bin/bd"
  chmod +x "$t/bin/bd"; err=$(cd "$t/r" && PATH=$t/bin:$PATH "$S4" list 2>&1); rc=$?; want_rc 1; has "$err" 'same version'; }
failed_init() { repo "$t/r"; mkdir "$t/bin"
  printf '#!/bin/sh\n[ "$1" = init ] && { mkdir -p .beads; echo broken; exit 1; }\nexec "%s" "$@"\n' "$(command -v bd)" >"$t/bin/bd"
  chmod +x "$t/bin/bd"; err=$(cd "$t/r" && PATH=$t/bin:$PATH "$S4" init 2>&1); rc=$?; want_rc 1; has "$err" broken
  s4_in "$t/r" init; want_rc 0; s4_in "$t/r" file -t x; want_rc 0; }
unlabelled() { repo "$t/r"; (cd "$t/r" && bd init --stealth --skip-agents -p s4 &&
    bd config set status.custom filed,triaged,backlog && bd create 'from before' -s filed) >/dev/null 2>&1 || fail setup
  s4_in "$t/r" list; want_rc 0; has "$out" 'from before'; id=$(echo "$out" | grep -o 's4-[a-z0-9]*' | head -1)
  s4_in "$t/r" triage "$id" -m ok; want_rc 0; s4_in "$t/r" file -t 'since then'; want_rc 0
  s4_in "$t/r" list; has "$out" 'from before'; has "$out" 'since then'; }
first_sync_is_asked_for() { team_plain; s4_in "$t/a" init; s4_in "$t/a" file -t 'private so far'; want_rc 0
  [ -z "$err" ] || fail "warned: $err"
  [ -z "$(git ls-remote "$t/origin.git" 'refs/dolt/*')" ] || fail "published without being asked"
  s4_in "$t/a" sync; want_rc 0; s4_in "$t/a" file -t 'shared at once'; want_rc 0
  s4_in "$t/b" list; has "$out" 'private so far'; has "$out" 'shared at once'
  s4_in "$t/b" file -t 'b shares too'; want_rc 0; s4_in "$t/c" list; has "$out" 'b shares too'
  git init -q --bare "$t/other.git"; git -C "$t/a" remote set-url origin "file://$t/other.git"
  s4_in "$t/a" file -t 'origin moved'; want_rc 0; has "$err" 's4 sync'
  [ -z "$(git ls-remote "$t/other.git")" ] || fail "followed origin to a new place unasked"; }
odd_path() { t="$t/with space & é"; mkdir "$t"; team; s4_in "$t/a" file -t 'odd path'; want_rc 0; [ -z "$err" ] || fail "$err"
  s4_in "$t/b" list; want_rc 0; has "$out" 'odd path'; }
stuck() { team; s4_in "$t/a" file -t x; id=$out; s4_in "$t/b" list; apart
  for c in a b; do (cd "$t/$c" && bd update "$id" --notes "notes $c") >/dev/null 2>&1; done
  s4_in "$t/b" file -t 'new in b'; s4_in "$t/a" sync; want_rc 0; s4_in "$t/b" sync; want_rc 1; has "$err" 'A stuck sync'
  doc=$(sed -n '/^## A stuck sync/,$p' "$here/skills/see-something-say-something/setup.md" |
    sed -n '/^```sh/,/^```/p' | sed '/^```/d; /scripts\/s4 sync/d')
  (cd "$t/b" && sh -c "$doc") >"$t/log" 2>&1 || fail "the documented way out failed: $(cat "$t/log")"
  s4_in "$t/b" sync; want_rc 0; s4_in "$t/c" list; has "$out" 'new in b'; }
at_once() { team; s4_in "$t/b" list
  for i in 1 2 3; do for c in a b; do (cd "$t/$c" && "$S4" file -t "item $c$i" >/dev/null 2>>"$t/log") & done; done; wait
  for c in a b a; do s4_in "$t/$c" sync; want_rc 0; done
  for c in a b c; do s4_in "$t/$c" list; for i in a1 a2 a3 b1 b2 b3; do has "$out" "item $i"; done; done; }
moves() { repo "$t/r"; s4_in "$t/r" init; s4_in "$t/r" file -t one; id=$out
  s4_in "$t/r" triage "$id"; want_rc 2
  s4_in "$t/r" backlog "$id" -m early; want_rc 2; has "$err" triaged
  s4_in "$t/r" triage "$id" -p high -m 'reproduced it'; want_rc 0
  s4_in "$t/r" show "$id"; has "$out" TRIAGED; has "$out" P1; has "$out" 'reproduced it'
  s4_in "$t/r" backlog "$id" -m 'until the rewrite'; want_rc 0
  s4_in "$t/r" show "$id"; has "$out" BACKLOG; has "$out" 'until the rewrite'
  s4_in "$t/r" list; hasnt "$out" "$id"; s4_in "$t/r" list --backlog; has "$out" "$id"
  s4_in "$t/r" close "$id" --reason fixed -m 'in abc123'; want_rc 0
  s4_in "$t/r" show "$id"; has "$out" CLOSED; has "$out" 'fixed: in abc123'
  s4_in "$t/r" triage "$id" -m again; want_rc 2; s4_in "$t/r" close "$id" --reason rejected -m x; want_rc 2
  s4_in "$t/r" show "$id"; hasnt "$out" again
  s4_in "$t/r" list; hasnt "$out" "$id"; s4_in "$t/r" list --all; has "$out" "$id"; }
close_rules() { repo "$t/r"; s4_in "$t/r" init; s4_in "$t/r" file -t one; a=$out; s4_in "$t/r" file -t two; b=$out
  s4_in "$t/r" close "$a" --reason wontfix -m x; want_rc 2; s4_in "$t/r" close "$a" --reason rejected; want_rc 2
  s4_in "$t/r" close "$a" --reason duplicate -m x; want_rc 2; has "$err" other
  s4_in "$t/r" close "$a" --reason duplicate --other s4-nope9 -m x; want_rc 2
  s4_in "$t/r" show "$a"; hasnt "$out" CLOSED
  s4_in "$t/r" close "$a" --reason duplicate --other "$b" -m same; want_rc 0
  s4_in "$t/r" show "$a"; has "$out" CLOSED; has "$out" "$b"; s4_in "$t/r" show s4-nope9; want_rc 2; }
handoff() { repo "$t/r"; s4_in "$t/r" init; want_rc 0
  s4_in "$t/r" file -t handoff; want_rc 0; id=$out
  s4_in "$t/r" claim "$id" --as triager; want_rc 0
  s4_in "$t/r" triage "$id" -p high -m confirmed; want_rc 0
  s4_in "$t/r" claim "$id" --as worker; want_rc 0
  s4_in "$t/r" triage "$id" -m stale; want_rc 2
  s4_in "$t/r" claim "$id" --as second; want_rc 2; has "$err" claimed
  s4_in "$t/r" show "$id"; has "$out" worker; has "$out" confirmed; has "$out" P1
  s4_in "$t/r" backlog "$id" -m later; want_rc 0
  s4_in "$t/r" claim "$id" --as reviewer; want_rc 0
  s4_in "$t/r" triage "$id" -m resumed; want_rc 0
  s4_in "$t/r" claim "$id" --as worker; want_rc 0; }
claiming() { repo "$t/r"; s4_in "$t/r" init; s4_in "$t/r" file -t one; id=$out
  s4_in "$t/r" claim "$id" --as alice; want_rc 0; s4_in "$t/r" claim "$id" --as alice; want_rc 0
  s4_in "$t/r" claim "$id" --as bob; want_rc 2; has "$err" claimed
  s4_in "$t/r" show "$id"; has "$out" alice; }
clone_gets_queue() { team; s4_in "$t/a" file -t 'seen by a'; s4_in "$t/a" sync; want_rc 0
  s4_in "$t/b" list; want_rc 0; has "$out" 'seen by a'
  [ -z "$(git -C "$t/b" status --porcelain)" ] || fail "clone left dirty"
  s4_in "$t/c" init; want_rc 0; s4_in "$t/c" list; has "$out" 'seen by a'; }
both_file() { team; apart; s4_in "$t/b" list; s4_in "$t/a" file -t 'by a'; s4_in "$t/b" file -t 'by b'
  for c in a b a; do s4_in "$t/$c" sync; want_rc 0; done
  for c in a b c; do s4_in "$t/$c" list; has "$out" 'by a'; has "$out" 'by b'; done; }
both_triage() { team; apart; s4_in "$t/a" file -t x; id=$out; s4_in "$t/a" sync; s4_in "$t/b" list
  s4_in "$t/a" claim "$id" --as alice; s4_in "$t/a" triage "$id" -p high -m 'note from a'; want_rc 0; sleep 1
  s4_in "$t/b" claim "$id" --as bob; s4_in "$t/b" triage "$id" -p low -m 'note from b'; want_rc 0
  for c in a b a; do s4_in "$t/$c" sync; want_rc 0; done
  for c in a b c; do s4_in "$t/$c" show "$id"; has "$out" 'note from a'; has "$out" 'note from b'; has "$out" P3; done; }
both_close() { team; apart; s4_in "$t/a" file -t x; id=$out; s4_in "$t/a" sync; s4_in "$t/b" list
  s4_in "$t/a" close "$id" --reason rejected -m 'why a'; sleep 1; s4_in "$t/b" close "$id" --reason obsolete -m 'why b'
  for c in a b a; do s4_in "$t/$c" sync; want_rc 0; done
  for c in a b c; do s4_in "$t/$c" show "$id"; has "$out" CLOSED; has "$out" 'why a'; has "$out" 'why b'; done; }
separate_repo() { git init -q --bare "$t/origin.git"; git init -q --bare "$t/queue.git"
  repo "$t/seed"; git -C "$t/seed" push -q "file://$t/queue.git" main
  repo "$t/a"; git -C "$t/a" remote add origin "file://$t/origin.git"
  printf '# queue\nremote: file://%s/queue.git\n' "$t" >"$t/a/.s4.yaml"
  git -C "$t/a" add .s4.yaml; git -C "$t/a" commit -qm config; git -C "$t/a" push -q origin main
  s4_in "$t/a" init; want_rc 0; s4_in "$t/a" file -t 'kept apart'; s4_in "$t/a" sync; want_rc 0
  [ -z "$(git ls-remote "$t/origin.git" 'refs/dolt/*')" ] || fail "queue reached the code's origin"
  git clone -q "file://$t/origin.git" "$t/b"; s4_in "$t/b" list; want_rc 0; has "$out" 'kept apart'; }
auto_sync() { team; s4_in "$t/a" file -t 'pushed at once'; want_rc 0; id=$out
  case $id in *' '*|*'
'*) fail "extra output: $id" ;; esac
  s4_in "$t/b" list; has "$out" 'pushed at once'; mv "$t/origin.git" "$t/gone.git"
  s4_in "$t/a" file -t 'offline'; want_rc 0; has "$err" 'not shared'; s4_in "$t/a" list; has "$out" offline; }
bad_config() { repo "$t/r"; s4_in "$t/r" init; printf 'sync: sometimes\n' >"$t/r/.s4.yaml"
  s4_in "$t/r" list; want_rc 1; has "$err" sometimes
  printf 'remot: x\n' >"$t/r/.s4.yaml"; s4_in "$t/r" list; want_rc 1; has "$err" remot; }
manual_stays_local() { team; printf 'sync: manual\n' >"$t/a/.s4.yaml"; s4_in "$t/a" file -t 'local only'; s4_in "$t/b" list; hasnt "$out" 'local only'; }

it 'file: a title alone prints only the new id' files_title_only
it 'file: a body from stdin is kept verbatim' files_body
it 'file: without - an open stdin is not read' no_dash_ignores_stdin
it 'bad calls exit 2 and file nothing' bad_calls
it 'no queue: says how to make one, makes none' no_queue
it 'a worktree shares the main checkout queue' worktree_shares
it '-C files into another repository' dash_C
it 'an older bd is refused, a newer one accepted' old_bd
it 'beside a project that uses beads' beside_beads
it 'beside a project that uses beads privately' beside_hidden_beads
it "a project's beads decide where S4 items go" beads_decides_remote
it 'locked local queue reports the local error without fetching' locked_queue
it 'a queue written by a newer bd says so' newer_queue
it 'init that fails can be run again' failed_init
it 'items from before labels are still found' unlabelled
it 'moves: only legal ones, each with its note' moves
it 'close: needs a known reason and evidence' close_rules
it 'handoff releases claims only on successful transitions' handoff
it 'claim: a second person is refused' claiming
it 'share: a fresh clone fetches the queue itself' clone_gets_queue
it 'share: both clones file' both_file
it 'share: both clones triage one item' both_triage
it 'share: both clones close one item' both_close
it 'share: the queue in a separate repository' separate_repo
it 'share: nothing is published until the first sync' first_sync_is_asked_for
it 'share: every change is shared, and offline filing' auto_sync
it 'share: several filing at once' at_once
it 'share: a path with odd characters' odd_path
it 'share: the documented way out of a stuck sync' stuck
it 'share: manual stays local until sync' manual_stays_local
it 'config: an unknown key or value is refused' bad_config
echo "$((n-failed)) of $n passed"; [ $failed = 0 ]
