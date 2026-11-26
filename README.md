# zsh-opencode-resume

A tiny zsh plugin to resume [opencode](https://opencode.ai) sessions by name, from any directory.

No dependencies beyond zsh and opencode. `sqlite3` is optional but recommended.

## Why This Plugin?

`opencode --session <id>` needs you to know the session ID, and sessions are tied to the directory they were started in. This plugin removes both limits:

- **Resume by name:** `ocr "fix login"` matches against the session title or slug. No IDs to look up or copy.
- **Any session, any directory:** every session is listed, not just the ones from the current project. (Requires `sqlite3`, see the note below.)
- **Pick from a list:** run it with no argument to get an arrow-key list showing title, datetime and directory.

```zsh
# before: find the ID first
opencode --session ses_abc123

# after: from anywhere
ocr "fix login"
```

## Requirements

| Requirement | Needed? | Notes |
|---|---|---|
| `zsh` | yes | |
| `opencode` | yes | Must be in your `PATH` |
| `sqlite3` | optional | Lets you list and resume sessions from **all** directories |
| `jq` or `python3` | only without `sqlite3` | Used to parse `opencode session list --format json` |

> **Note:** if `sqlite3` is not found, the "any directory" flow won't work. The plugin falls back to `opencode session list --format json`, so only sessions for the **current directory** are listed (and it tells you so). Install `sqlite3` to resume sessions from anywhere.

## Installation

### Oh My Zsh

```bash
git clone https://github.com/mavwolverine/zsh-opencode-resume ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-opencode-resume
```

Add to your `.zshrc`:
```bash
plugins=(... zsh-opencode-resume)
```

### Manual

Clone the repository:
```bash
git clone https://github.com/mavwolverine/zsh-opencode-resume ~/.zsh/zsh-opencode-resume
```

Add to your `.zshrc`:
```bash
source ~/.zsh/zsh-opencode-resume/zsh-opencode-resume.plugin.zsh
```

### Antidote

Add to your `.zsh_plugins.txt`:
```
mavwolverine/zsh-opencode-resume
```

### Zinit

```bash
zinit light mavwolverine/zsh-opencode-resume
```

## Usage

```zsh
opencode-resume [name]    # or the short alias: ocr
```

**With a name:** the argument is matched against session title, slug and id. An exact match resumes immediately; a partial (case-insensitive substring) match on title or slug does too if it's unique. If several sessions match, you get the picker limited to those.

```zsh
ocr brave-fox        # by slug
ocr "fix login"      # by part of the title
```

**Without a name:** an interactive list is shown with title, datetime and directory:

```
Select a session (↑/↓ move, Enter select, q quit)   title / datetime / directory
> Fix logout          2026-11-03 10:00:00  ~/work/app
  Add tests           2026-11-02 10:00:00  ~/work/lib
  Fix login bug       2026-11-01 10:00:00  ~/work/app
```

| Key | Action |
|---|---|
| `↑` / `k` | Move up |
| `↓` / `j` | Move down |
| `Enter` | Select |
| `q` / `Esc` / `Ctrl-C` | Cancel |

Once a session is selected, the plugin checks that its directory still exists. If it doesn't, it prints an error and exits. Otherwise it `cd`s there and runs `opencode --session <id>`.

## How it works

- **`sqlite3` available:** reads the opencode database (default `~/.local/share/opencode/opencode.db`, table `session_v2`) read-only, newest first, so sessions from every directory are listed.
- **`sqlite3` missing:** prints a notice that only sessions for the current directory will be listed, and uses `opencode session list --format json` instead. No `cd` is done in this mode, since you're already in the right directory.

## Configuration

| Variable | Default | Purpose |
|---|---|---|
| `OPENCODE_DB` | `${XDG_DATA_HOME:-~/.local/share}/opencode/opencode.db` | Path to the opencode database |

## Disclaimer

This plugin reads opencode's internal SQLite database directly. That is not a public or stable interface, so **it may break if opencode changes**:

- the database location (default `~/.local/share/opencode/opencode.db`)
- the table name (`session_v2`)
- the table structure (it relies on the columns `title`, `slug`, `id`, `directory` and `time_updated`)

If listing breaks after an opencode upgrade, please open an issue. You can point the plugin at a different database file with `OPENCODE_DB`.

The plugin only reads from the database; it never writes to it.

## License

MIT, see [LICENSE](LICENSE).
