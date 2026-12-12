_termode_dir=$TERMODE_BRIDGE_DIR
_termode_history=$TERMODE_HISTORY_SEARCH _termode_complete=$TERMODE_SHELL_COMPLETE
unset TERMODE_BRIDGE_DIR TERMODE_BASH_INIT TERMODE_HISTORY_SEARCH TERMODE_SHELL_COMPLETE

_termode_candidates() {
  local spec word=$2 prev=$3 arg action fn= cmd= prefix= suffix= filter=
  local -a generate=() options=()
  COMPREPLY=()
  if (( COMP_CWORD == 0 )); then
    spec=$(complete -p -I 2>/dev/null) || action=command
  else
    spec=$(complete -p -- "$1" 2>/dev/null) ||
      spec=$(complete -p -- "${1##*/}" 2>/dev/null) ||
      spec=$(complete -p -D 2>/dev/null) || action=file
  fi
  if [[ -n $action ]]; then
    while IFS= read -r arg; do COMPREPLY+=("$arg"); done < <(compgen -A "$action" -- "$word")
    _termode_files=1
    return
  fi
  # Only evaluate Bash's own shell-quoted serialization of the registered rule.
  eval "set -- ${spec#complete }"
  while (( $# )); do
    case $1 in
      -F) fn=$2; shift ;;
      -C) cmd=$2; shift ;;
      -P) prefix=$2; shift ;;
      -S) suffix=$2; shift ;;
      -X) filter=$2; shift ;;
      -o) options+=("$2"); shift ;;
      -A)
        [[ $2 != file && $2 != directory ]] || _termode_files=1
        generate+=("$1" "$2"); shift ;;
      -f|-d) _termode_files=1; generate+=("$1") ;;
      -G|-W) generate+=("$1" "$2"); shift ;;
      -D|-E|-I) ;;
      --|[!-]*) break ;;
      -*) generate+=("$1") ;;
    esac
    shift
  done
  if [[ -n $fn ]]; then
    "$fn" "${COMP_WORDS[0]}" "$word" "$prev"
    if [[ $? == 124 && -z $_termode_retry ]]; then
      local _termode_retry=1
      _termode_candidates "${COMP_WORDS[0]}" "$word" "$prev"
      return
    fi
  fi
  if [[ -n $cmd ]]; then
    while IFS= read -r arg; do COMPREPLY+=("$arg"); done < <(eval "$cmd" '"${COMP_WORDS[0]}" "$word" "$prev"')
  fi
  if (( ${#generate[@]} )); then
    while IFS= read -r arg; do COMPREPLY+=("$arg"); done < <(compgen "${generate[@]}" -- "$word")
  fi
  local -a matches=()
  local inverse=
  if [[ $filter == '!'* ]]; then inverse=1; filter=${filter#\!}; fi
  filter=${filter//&/$word}
  for arg in "${COMPREPLY[@]}"; do
    if [[ -n $filter ]]; then
      if [[ -n $inverse ]]; then [[ $arg == $filter ]] || continue
      else [[ $arg != $filter ]] || continue
      fi
    fi
    matches+=("$prefix$arg$suffix")
  done
  COMPREPLY=("${matches[@]}")
  for arg in "${options[@]}"; do
    case $arg in
      filenames) _termode_files=1 ;;
      nospace) _termode_nospace=1 ;;
      default|bashdefault|dirnames|plusdirs)
        if (( ${#COMPREPLY[@]} == 0 )) || [[ $arg == plusdirs ]]; then
          action=file
          [[ $arg != *dirs && $arg != dirnames ]] || action=directory
          while IFS= read -r arg; do COMPREPLY+=("$arg"); done < <(compgen -A "$action" -- "$word")
          _termode_files=1
        fi ;;
    esac
  done
}

_termode_reply() {
  local left right head quote word prev= item escaped path
  local COMP_LINE COMP_POINT COMP_CWORD COMP_TYPE=9 COMP_KEY=9
  local -a COMP_WORDS=() COMPREPLY=()
  local _termode_files= _termode_nospace=
  IFS= read -rd '' left && IFS= read -rd '' right && IFS= read -rd '' head && IFS= read -rd '' quote || return
  IFS= read -rd '' word && IFS= read -rd '' COMP_CWORD || return
  while IFS= read -rd '' item; do COMP_WORDS+=("$item"); done
  COMP_LINE=$left$right COMP_POINT=${#left}
  (( COMP_CWORD >= 0 )) || return
  (( ! COMP_CWORD )) || prev=${COMP_WORDS[COMP_CWORD-1]}
  export COMP_LINE COMP_POINT COMP_KEY COMP_TYPE
  _termode_candidates "${COMP_WORDS[0]}" "$word" "$prev" >/dev/null
  for item in "${COMPREPLY[@]:0:200}"; do
    [[ -n $item ]] || continue
    path=${item/#\~\//$HOME/}
    if [[ -n $_termode_files && -d $path && $item != */ ]]; then item+=/; fi
    case $quote in
      "'") escaped="'${item//\'/\'\\\'\'}" ;;
      '"')
        escaped=${item//\\/\\\\}
        escaped=${escaped//\"/\\\"}
        escaped=${escaped//\$/\\\$}
        escaped="\"${escaped//\`/\\\`}" ;;
      *)
        if [[ -n $_termode_files ]]; then printf -v escaped '%q' "$item"; else escaped=$item; fi ;;
    esac
    if [[ -z $right && $item != */ && -z $_termode_nospace ]]; then escaped+="$quote "; fi
    printf '%s\0%s\0' "$head$escaped" "$right"
  done
}

_termode_serve() {
  local fifo=$1 id
  # Completion functions call compopt to change options for the current request.
  compopt() {
    while (( $# > 1 )); do
      case "$1 $2" in
        '-o filenames') _termode_files=1 ;;
        '+o filenames') _termode_files= ;;
        '-o nospace') _termode_nospace=1 ;;
        '+o nospace') _termode_nospace= ;;
      esac
      shift 2
    done
    return 0
  }
  while [[ -p $fifo ]]; do
    IFS= read -r -t 2 id || continue
    [[ $id =~ ^[0-9]+$ && -f $_termode_dir/$id.in ]] || continue
    (_termode_reply) < "$_termode_dir/$id.in" > "$_termode_dir/$id.tmp"
    command mv -f "$_termode_dir/$id.tmp" "$_termode_dir/$id.out"
  done
}

_termode_prompt() {
  local status=$? fifo
  [[ -d $_termode_dir ]] || return "$status"
  if [[ -n $_termode_history ]]; then
    # Mark record starts so embedded newlines and user timestamp formats are harmless.
    HISTTIMEFORMAT=$'\036' builtin history > "$_termode_dir/history.tmp" &&
      command mv -f "$_termode_dir/history.tmp" "$_termode_dir/history"
  fi
  [[ -n $_termode_complete ]] || return "$status"
  _termode_generation=$((${_termode_generation:-0} + 1))
  fifo=$_termode_dir/request.$_termode_generation
  command mkfifo -m 600 "$fifo" || return "$status"
  # Fork at the prompt to inherit this session's functions, options and cwd.
  : < <(_termode_serve "$fifo" <>"$fifo" >/dev/null 2>&1)
  printf '%s\n' "${fifo##*/}" > "$_termode_dir/next"
  command mv -f "$_termode_dir/next" "$_termode_dir/ready"
  [[ -z $_termode_previous ]] || command rm -f "$_termode_previous"
  _termode_previous=$fifo
  return "$status"
}
if [[ $(declare -p PROMPT_COMMAND 2>/dev/null) == 'declare -a '* ]]; then
  PROMPT_COMMAND+=(_termode_prompt)
else
  PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND$'\n'}_termode_prompt"
fi
