#!/bin/sh
# Install only for the current user. No Git or Beads data is changed.
set -eu
cd "$(dirname "$0")"
case ${1-} in
  ''|--dry-run|--uninstall) ;;
  *) echo "usage: ./install.sh [--dry-run|--uninstall]" >&2; exit 2 ;;
esac
[ "$#" -le 1 ] || exit 2
if [ "${1-}" != --uninstall ]; then
  command -v git >/dev/null || { echo "Install git first" >&2; exit 1; }
  skills/see-something-say-something/scripts/s4 check
fi
exec python3 - "$@" <<'PY'
import json, os, shlex, shutil, sys, tempfile
from pathlib import Path

mode = sys.argv[1:] or ['install']
remove = mode == ['--uninstall']
home = Path.home()
root = Path.cwd()
name = 'see-something-say-something'
skill = root / 'skills' / name
claude = Path(os.environ.get('CLAUDE_CONFIG_DIR') or home / '.claude')
codex = Path(os.environ.get('CODEX_HOME') or home / '.codex')
command = shlex.quote(str(root / 'hooks/session-start'))
group = {'matcher': 'startup|resume|clear|compact',
         'hooks': [{'type': 'command', 'command': command}]}
marker = '<!-- S4 standalone -->'
line = (marker + ' For incidental findings, use the standalone see-something-say-something '
        'skill and its bundled scripts/s4 (Beads), even when Bran also offers S4. '
        'Fix what your change caused or your task requires, otherwise file what you know and resume without triage.')
links = [claude / 'skills' / name, home / '.agents/skills' / name]
writes = {}
existing = shutil.which('s4')
if existing and not remove and Path(existing).resolve() != skill / 'scripts/s4':
    print(f'Leaving {existing} on PATH. Use {skill}/scripts/s4 for the Beads queue.', file=sys.stderr)

def check(path):
    if path.is_symlink():
        sys.exit(f'{path} is a symlink. Edit its target manually or remove the link first.')
    return path.read_bytes().decode('utf-8') if path.exists() else ''

def unique_keys(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError('duplicate JSON keys')
    return obj

# Check every destination before changing anything.
for path in links:
    if path.is_symlink() and path.readlink() == skill:
        continue
    if path.exists() or path.is_symlink():
        sys.exit(f'Refusing to replace {path}')
for path in (claude / 'settings.json', codex / 'hooks.json'):
    raw = check(path)
    try:
        data = json.loads(raw, object_pairs_hook=unique_keys) if path.exists() else {}
        groups = data.setdefault('hooks', {}).setdefault('SessionStart', [])
        if not isinstance(groups, list):
            raise ValueError('SessionStart must be an array')
        if remove:
            if group not in groups:
                continue
            groups.remove(group)
            if not groups:
                del data['hooks']['SessionStart']
            if not data['hooks']:
                del data['hooks']
        elif group in groups:
            continue
        else:
            groups.append(group)
    except (AttributeError, ValueError) as e:
        sys.exit(f'Cannot update {path}: {e}')
    writes[path] = json.dumps(data, indent=2, ensure_ascii=False) + '\n'

for path in (home / 'AGENTS.md', home / 'CLAUDE.md', codex / 'AGENTS.md', claude / 'CLAUDE.md'):
    if path.is_symlink():
        # The target may be a file a whole team shares. Leave it alone, and
        # speak up only if the line is missing (or, on removal, still there).
        try:
            present = marker in path.read_text(encoding='utf-8')
        except (OSError, UnicodeDecodeError):
            present = False
        if present == remove:
            print(f'Skipping {path}: it is a symlink, and its target may be shared. '
                  + ('Its target still has the S4 line; remove that by hand.' if remove else
                     'The session-start hook still gives the reminder.'), file=sys.stderr)
        continue
    raw = check(path)
    if remove:
        new = ''.join(x for x in raw.splitlines(True) if x.rstrip('\r\n') != line)
    elif marker not in raw:
        new = raw + ('\n' if raw and not raw.endswith('\n') else '') + line + '\n'
    else:
        continue
    if new != raw:
        writes[path] = new

for path in links:
    if path.is_symlink() == remove:  # remove existing links or create missing ones
        print('Unlink' if remove else 'Link', path)
        if mode != ['--dry-run']:
            if remove:
                path.unlink()
            else:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.symlink_to(skill, target_is_directory=True)
for path, content in writes.items():
    print('Update', path)
    if mode == ['--dry-run']:
        continue
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile('w', dir=path.parent, encoding='utf-8', delete=False) as f:
        f.write(content)
        if path.exists():
            os.fchmod(f.fileno(), path.stat().st_mode & 0o777)
    os.replace(f.name, path)
if mode == ['install']:
    print('Keep this checkout in place. Restart Claude Code and Codex. Review the Codex hook in /hooks.')
PY
