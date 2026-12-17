#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset CODEX_HOME CLAUDE_CONFIG_DIR
export HOME="$tmp/a user's home"
mkdir -p "$HOME/.codex" "$HOME/.claude"
echo 'keep this' >"$HOME/AGENTS.md"
echo '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"echo existing"}]}]},"model":"keep"}' >"$HOME/.claude/settings.json"
echo broken >"$HOME/.codex/hooks.json"
if ./install.sh 2>/dev/null; then exit 1; fi
[ ! -e "$HOME/.claude/skills" ]
[ "$(cat "$HOME/AGENTS.md")" = 'keep this' ]
echo '{}' >"$HOME/.codex/hooks.json"
./install.sh --dry-run >/dev/null
[ ! -e "$HOME/.agents" ]
./install.sh >/dev/null
./install.sh >/dev/null
python3 - <<'PY'
import json, pathlib, subprocess
home = pathlib.Path.home()
for name in ['AGENTS.md','CLAUDE.md','.codex/AGENTS.md','.claude/CLAUDE.md']:
    assert (home/name).read_text().count('<!-- S4 standalone -->') == 1
for path,n in [('.claude/settings.json',2),('.codex/hooks.json',1)]:
    groups = json.loads((home/path).read_text())['hooks']['SessionStart']
    assert len(groups) == n
    result = subprocess.check_output(groups[-1]['hooks'][0]['command'], shell=True, cwd=home)
    assert result == subprocess.check_output(['hooks/session-start'])
for parent in ['.agents','.claude']:
    assert (home/parent/'skills/see-something-say-something/SKILL.md').is_file()
PY
./install.sh --uninstall >/dev/null
./install.sh --uninstall >/dev/null
[ "$(cat "$HOME/AGENTS.md")" = 'keep this' ]
[ ! -L "$HOME/.agents/skills/see-something-say-something" ]
[ ! -L "$HOME/.claude/skills/see-something-say-something" ]
python3 - <<'PY'
import json, pathlib
home = pathlib.Path.home()
assert json.loads((home/'.codex/hooks.json').read_text()) == {}
assert json.loads((home/'.claude/settings.json').read_text()) == {
 'model':'keep','hooks':{'SessionStart':[{'hooks':[{'type':'command','command':'echo existing'}]}]}}
PY
# An instruction file that is a symlink may be shared: never write through it,
# and don't let it stop the rest, either way.
mkdir "$tmp/shared"
echo 'team file' >"$tmp/shared/CLAUDE.md"
rm -f "$HOME/CLAUDE.md"
ln -s "$tmp/shared/CLAUDE.md" "$HOME/CLAUDE.md"
./install.sh >/dev/null 2>"$tmp/err"
grep -q "Skipping $HOME/CLAUDE.md" "$tmp/err"
[ -L "$HOME/CLAUDE.md" ]
[ "$(cat "$tmp/shared/CLAUDE.md")" = 'team file' ]
grep -q 'S4 standalone' "$HOME/AGENTS.md"
grep -q session-start "$HOME/.claude/settings.json"
[ -L "$HOME/.claude/skills/see-something-say-something" ]
./install.sh --uninstall >/dev/null 2>"$tmp/err"
[ ! -s "$tmp/err" ] # nothing of ours in the shared file, so nothing to say
[ -L "$HOME/CLAUDE.md" ]
[ "$(cat "$tmp/shared/CLAUDE.md")" = 'team file' ]
[ "$(cat "$HOME/AGENTS.md")" = 'keep this' ]
[ ! -L "$HOME/.claude/skills/see-something-say-something" ]
# A line someone put in the shared file by hand: install is satisfied,
# uninstall says it is still there.
echo '<!-- S4 standalone --> by hand' >>"$tmp/shared/CLAUDE.md"
./install.sh >/dev/null 2>"$tmp/err"
if grep -q Skipping "$tmp/err"; then exit 1; fi
./install.sh --uninstall >/dev/null 2>"$tmp/err"
grep -q "Skipping $HOME/CLAUDE.md" "$tmp/err"
grep -q 'by hand' "$tmp/shared/CLAUDE.md"
# A link to nothing is skipped too, not followed.
rm "$tmp/shared/CLAUDE.md"
./install.sh >/dev/null 2>&1
[ ! -e "$tmp/shared/CLAUDE.md" ]
./install.sh --uninstall >/dev/null
rm "$HOME/CLAUDE.md"
# A symlinked settings file still stops everything: without the hook there is
# no reminder, so a partial install would look like it worked.
mv "$HOME/.claude/settings.json" "$tmp/shared/settings.json"
ln -s "$tmp/shared/settings.json" "$HOME/.claude/settings.json"
if ./install.sh 2>/dev/null; then exit 1; fi
[ ! -e "$HOME/.claude/skills/see-something-say-something" ]
rm "$HOME/.claude/settings.json"
mkdir "$HOME/.agents/skills/see-something-say-something"
if ./install.sh 2>/dev/null; then exit 1; fi
echo 'ok   installer'
