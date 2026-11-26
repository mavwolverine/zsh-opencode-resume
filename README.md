# zsh-opencode-resume

A tiny zsh plugin to resume [opencode](https://opencode.ai) sessions from anywhere. It finds your sessions, lets you pick one with the arrow keys (or by name), `cd`s into the session's directory and runs `opencode --session <id>`.

No dependencies beyond zsh and opencode. `sqlite3` is optional but recommended.

## Requirements

| Requirement | Needed? | Notes |
|---|---|---|
| `zsh` | yes | |
| `opencode` | yes | Must be in your `PATH` |
| `sqlite3` | optional | Lets you list and resume sessions from **all** directories |
| `jq` or `python3` | only without `sqlite3` | Used to parse `opencode session list --format json` |

## Install

### Oh My Zsh

```zsh
git clone https://github.com/mavwolverine/zsh-opencode-resume ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-opencode-resume
```

Then add `zsh-opencode-resume` to the `plugins=(...)` list in `~/.zshrc`.

### zinit

```zsh
zinit light mavwolverine/zsh-opencode-resume
```

### Antigen

```zsh
antigen bundle mavwolverine/zsh-opencode-resume
```

### Manual

```zsh
git clone https://github.com/mavwolverine/zsh-opencode-resume ~/.zsh/zsh-opencode-resume
echo 'source ~/.zsh/zsh-opencode-resume/zsh-opencode-resume.plugin.zsh' >> ~/.zshrc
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

## Notes

- The database schema (`session_v2` with `title`, `slug`, `id`, `directory`, `datetime`) is an opencode internal and may change between versions. If listing breaks after an opencode upgrade, please open an issue.
- The plugin only reads from the database; it never writes to it.

## License

MIT, see [LICENSE](LICENSE).
