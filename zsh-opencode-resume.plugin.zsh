# zsh-opencode-resume
# Resume opencode sessions from anywhere.
#
# Usage:
#   opencode-resume [name]     (alias: ocr)
#
# With sqlite3 + the opencode DB: lists sessions from every directory.
# Pick with ↑/↓ + Enter (pure zsh, no extra dependencies).
# Without sqlite3: lists only the current directory's sessions via
# `opencode session list --format json`.
#
# Config (optional):
#   OPENCODE_DB   path to opencode.db (default ~/.local/share/opencode/opencode.db)

: ${OPENCODE_DB:=${XDG_DATA_HOME:-$HOME/.local/share}/opencode/opencode.db}

typeset -g _OCR_SEP=$'\x1f'

_ocr_err() { print -u2 -r -- "opencode-resume: $*"; }

# Print sessions as lines: title SEP slug SEP id SEP directory SEP datetime
_ocr_load_sqlite() {
  sqlite3 -readonly -separator "$_OCR_SEP" "$OPENCODE_DB" \
    "select replace(replace(coalesce(title, slug, id), char(10), ' '), char(13), ' '),
            slug, id, directory,
            datetime(time_updated/1000, 'unixepoch', 'localtime')
       from session_v2 order by time_updated desc;"
}

# Same output format, from `opencode session list --format json` (cwd only).
_ocr_load_cli() {
  local json
  json=$(opencode session list --format json 2>/dev/null) || return 1
  if (( $+commands[jq] )); then
    print -r -- "$json" | jq -r --arg sep "$_OCR_SEP" '
      def ts: if . == null then ""
              elif type == "number" then ((if . > 99999999999 then ./1000 else . end) | floor | strftime("%Y-%m-%d %H:%M:%S"))
              else tostring end;
      (if type == "array" then . else (.sessions // []) end)[]
      | [ ((.title // "") | gsub("[\r\n]"; " ")),
          (.slug // ""),
          .id,
          (.directory // ""),
          ((.time.updated // .updated // .time.created // .created // .datetime) | ts) ]
      | join($sep)'
  elif (( $+commands[python3] )); then
    print -r -- "$json" | python3 -I -c '
import sys, json, datetime
sep = "\x1f"
d = json.load(sys.stdin)
if isinstance(d, dict): d = d.get("sessions", [])
def ts(v):
    if v is None: return ""
    if isinstance(v, (int, float)):
        if v > 99999999999: v /= 1000
        return datetime.datetime.fromtimestamp(v).strftime("%Y-%m-%d %H:%M:%S")
    return str(v)
for s in d:
    t = s.get("time") or {}
    when = t.get("updated") or s.get("updated") or t.get("created") or s.get("created") or s.get("datetime")
    print(sep.join([(s.get("title") or "").replace("\n", " ").replace("\r", " "),
                    s.get("slug") or "", s["id"], s.get("directory") or "", ts(when)]))'
  else
    _ocr_err "need jq or python3 to parse JSON output"
    return 1
  fi
}

# Interactive arrow-key picker (pure zsh). Input: array name of rows.
# Up/Down (or k/j) move, Enter selects, q/Esc/Ctrl-C cancels. Sets REPLY.
_ocr_pick() {
  local -a rows=("${(@P)1}") display
  local row i n key rest
  local -i sel=1 top=1 height
  for row in $rows; do
    local -a f=("${(@ps:$_OCR_SEP:)row}")
    display+=("$(printf '%-36.36s │ %-19s │ %s' "${f[1]:-<untitled>}" "${f[5]}" "${f[4]}")")
  done
  n=${#display}
  height=$(( ${LINES:-24} - 4 ))
  (( height > n )) && height=n
  (( height < 1 )) && height=1
  local -i width=$(( ${COLUMNS:-80} - 3 ))

  print -u2 -r -- "Select a session (↑/↓ move, Enter select, q quit)"
  printf '\e[2m  %-36s │ %-19s │ %s\e[0m\n' TITLE DATETIME DIRECTORY >&2
  printf '\e[?25l' >&2
  local -i drawn=0
  local saved_tty
  saved_tty=$(stty -g 2>/dev/null)

  _ocr_pick_draw() {
    (( drawn )) && printf '\e[%dA' $height >&2
    local -i j
    for (( j = top; j < top + height; j++ )); do
      local line=${display[j]}
      (( ${#line} > width )) && line=${line[1,width]}
      if (( j == sel )); then
        printf '\e[2K\e[1;97;44m> %s\e[0m\n' "$line" >&2
      else
        printf '\e[2K  %s\n' "$line" >&2
      fi
    done
    drawn=1
  }

  local rc=1
  while true; do
    (( sel < top )) && top=$sel
    (( sel >= top + height )) && top=$(( sel - height + 1 ))
    _ocr_pick_draw
    read -rsk1 key || break
    case $key in
      $'\e')
        rest=
        read -rsk2 -t 0.05 rest
        case $rest in
          '[A'|'OA') (( sel > 1 )) && (( sel-- )) ;;
          '[B'|'OB') (( sel < n )) && (( sel++ )) ;;
          '') break ;;   # bare Esc
        esac ;;
      k) (( sel > 1 )) && (( sel-- )) ;;
      j) (( sel < n )) && (( sel++ )) ;;
      $'\n'|$'\r') REPLY=${rows[sel]}; rc=0; break ;;
      q|$'\003') break ;;
    esac
  done
  printf '\e[?25h' >&2
  [[ -n $saved_tty ]] && stty "$saved_tty" 2>/dev/null
  unfunction _ocr_pick_draw 2>/dev/null
  return $rc
}

opencode-resume() {
  emulate -L zsh
  setopt local_options pipe_fail

  if (( ! $+commands[opencode] )); then
    _ocr_err "opencode not found in PATH"
    return 1
  fi

  local query="$*" raw
  local -a rows

  if (( $+commands[sqlite3] )); then
    if [[ ! -f $OPENCODE_DB ]]; then
      _ocr_err "opencode database not found at $OPENCODE_DB (set OPENCODE_DB to override)"
      return 1
    fi
    raw=$(_ocr_load_sqlite) || { _ocr_err "failed to query $OPENCODE_DB"; return 1; }
  else
    _ocr_err "sqlite3 is not installed, so only sessions for this directory will be listed."
    raw=$(_ocr_load_cli) || { _ocr_err "failed to run 'opencode session list --format json'"; return 1; }
  fi

  rows=("${(@f)raw}")
  rows=("${(@)rows:#}")   # drop empty lines
  if (( ${#rows} == 0 )); then
    _ocr_err "no sessions found"
    return 1
  fi

  local chosen
  if [[ -n $query ]]; then
    local -a exact partial
    local row
    for row in $rows; do
      local -a f=("${(@ps:$_OCR_SEP:)row}")
      if [[ ${f[1]:l} == ${query:l} || ${f[2]:l} == ${query:l} || ${f[3]} == $query ]]; then
        exact+=("$row")
      elif [[ ${f[1]:l} == *${query:l}* || ${f[2]:l} == *${query:l}* ]]; then
        partial+=("$row")
      fi
    done
    local -a matches=("${exact[@]}")
    (( ${#matches} )) || matches=("${partial[@]}")
    if (( ${#matches} == 0 )); then
      _ocr_err "no session matching '$query'"
      return 1
    elif (( ${#matches} == 1 )); then
      chosen=${matches[1]}
    else
      print -u2 "Multiple sessions match '$query'."
      _ocr_pick matches || return 1
      chosen=$REPLY
    fi
  else
    _ocr_pick rows || return 1
    chosen=$REPLY
  fi

  local -a f=("${(@ps:$_OCR_SEP:)chosen}")
  local sid=${f[3]} dir=${f[4]}

  if (( $+commands[sqlite3] )); then
    if [[ -z $dir || ! -d $dir ]]; then
      _ocr_err "directory does not exist: ${dir:-<none>}"
      return 1
    fi
    cd -- "$dir" || return 1
  fi
  opencode --session "$sid"
}

alias ocr='opencode-resume'
