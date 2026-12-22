# Managed by mise. macOS only.
#
# Keep zsh for POSIX $SHELL -c commands.
# Start fish only for interactive use.

# Keep zsh when the parent is fish or ZSH_EXECUTION_STRING is set.
# Propagate the login flag when starting fish.
if [[ -n "$(command -v fish)" \
   && "${$(/bin/ps -o comm= -p $PPID):t}" != *fish \
   && -z "$ZSH_EXECUTION_STRING" ]]; then
  if [[ -o login ]]; then
    exec fish --login
  else
    exec fish
  fi
fi
