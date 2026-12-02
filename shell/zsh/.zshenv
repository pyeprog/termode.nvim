# Restore the user's startup directory before zsh reads the remaining rc files.
if [[ -n $TERMODE_ORIGINAL_ZDOTDIR_SET ]]; then
  ZDOTDIR=$TERMODE_ORIGINAL_ZDOTDIR
else
  unset ZDOTDIR
fi
[[ ! -r ${ZDOTDIR:-$HOME}/.zshenv ]] || source "${ZDOTDIR:-$HOME}/.zshenv"
source "$TERMODE_BRIDGE_SCRIPT"
