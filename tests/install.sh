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
mkdir "$HOME/.agents/skills/see-something-say-something"
if ./install.sh 2>/dev/null; then exit 1; fi
echo 'ok   installer'
