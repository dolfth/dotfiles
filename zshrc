# Managed by mise. macOS only.
#
# Keep zsh as the login shell for POSIX `$SHELL -c` commands; fish is not
# POSIX. Hand off to fish only for interactive use. PATH and EDITOR live in
# zshenv because `zsh -c` does not read zshrc.

# Keep these guards:
#   parent != fish            Keep zsh when typed inside fish. Compare the
#                             basename of ps comm output against *fish.
#   no ZSH_EXECUTION_STRING   Preserve `zsh -c` for POSIX subprocesses.
#   login flag propagated     Let fish source its login config too.
if [[ -n "$(command -v fish)" \
   && "${$(/bin/ps -o comm= -p $PPID):t}" != *fish \
   && -z "$ZSH_EXECUTION_STRING" ]]; then
  if [[ -o login ]]; then
    exec fish --login
  else
    exec fish
  fi
fi
