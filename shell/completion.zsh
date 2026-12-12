typeset -g _termode_dir=$TERMODE_BRIDGE_DIR
typeset -g _termode_history=$TERMODE_HISTORY_SEARCH _termode_complete=$TERMODE_SHELL_COMPLETE
unset TERMODE_HISTORY_SEARCH TERMODE_SHELL_COMPLETE TERMODE_BRIDGE_DIR TERMODE_BRIDGE_SCRIPT TERMODE_ORIGINAL_ZDOTDIR TERMODE_ORIGINAL_ZDOTDIR_SET

_termode_matches() {
  if (( _termode_index > 1 )) && [[ -n $compstate[old_list] ]]; then
    compstate[old_list]=keep
  else
    _main_complete
    _termode_count=$compstate[nmatches]
  fi
  compstate[list]=''
  compstate[insert]=$_termode_index
}

_termode_request() {
  emulate -L zsh
  local id left right original=$BUFFER
  local -i point=$CURSOR _termode_count=0 _termode_index=1
  IFS= read -r -u $1 id || return
  [[ $id == <-> && -f $_termode_dir/$id.in ]] || return
  { IFS= read -rd '' left && IFS= read -rd '' right } < "$_termode_dir/$id.in" || return
  {
    while [[ -f $_termode_dir/$id.in ]]; do
      BUFFER=$left$right
      CURSOR=${#left}
      zle _termode_expand
      (( _termode_count )) || break
      printf '%s\0%s\0' "$LBUFFER" "$RBUFFER"
      (( ++_termode_index <= _termode_count && _termode_index <= 200 )) || break
    done
  } always {
    BUFFER=$original
    CURSOR=$point
  } > "$_termode_dir/$id.tmp"
  command mv -f "$_termode_dir/$id.tmp" "$_termode_dir/$id.out"
}

_termode_init() {
  precmd_functions=(${precmd_functions:#_termode_init})
  [[ -n $_termode_complete ]] || return
  if (( ! $+functions[_main_complete] )); then
    autoload -Uz compinit
    compinit -i -D
  fi
  local fifo=$_termode_dir/request
  command mkfifo -m 600 "$fifo" || return
  typeset -g _termode_fd
  exec {_termode_fd}<>"$fifo"
  zle -C _termode_expand complete-word _termode_matches
  zle -N _termode_request
  zle -F -w $_termode_fd _termode_request
  print -r -- request > "$_termode_dir/ready"
}
typeset -ga precmd_functions
precmd_functions+=(_termode_init)

_termode_save_history() {
  emulate -L zsh
  [[ -d $_termode_dir ]] || return
  local -A entries
  entries=( "${(@kv)history}" )
  local id
  for id in ${(onk)entries}; do
    print -rN -- "$entries[$id]"
  done > "$_termode_dir/history.tmp" &&
    command mv -f "$_termode_dir/history.tmp" "$_termode_dir/history"
}
if [[ -n $_termode_history ]]; then
  zmodload zsh/parameter
  precmd_functions+=(_termode_save_history)
fi
