# ========================== #
# ==== OH-MY-ZSH =========== #
# ========================== #

# On NixOS, /etc/zshrc already loads oh-my-zsh with the theme and plugins
# configured in nix-config/home/shell.nix. Sourcing it again duplicates
# compinit, precmd hooks and the theme, which can cause redraw glitches.
if [ ! -f /etc/NIXOS ]; then
	export ZSH="$HOME/.oh-my-zsh"
	ZSH_THEME="agnoster"
	plugins=(git gpg-agent asdf rust bun python pip)
	source $ZSH/oh-my-zsh.sh
fi

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='mvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"

# ========================== #
# ==== PACKAGE MANAGERS ==== #
# ========================== #

if [ ! -f /etc/NIXOS ]; then
  # ==== Brew ==== #
  # Add brew to path
	eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"

  # ==== asdf ==== #
  export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"

  # append completions to fpath
  fpath=(${ASDF_DIR}/completions $fpath)
  # initialise completions with ZSH's compinit
  autoload -Uz compinit && compinit
  # ==== /asdf ==== #

  # ==== Neovim ==== #
  export PATH="/opt/nvim/bin:$PATH"
  # ==== /Neovim ==== #
fi

# ==== pnpm ==== #
export PNPM_HOME="/home/cubo/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# ==== /pnpm ==== #

# ================== #
# ==== PROGRAMS ==== #
# ================== #

# ==== Local programs ==== #
export PATH="/home/cubo/.local/bin:$PATH"
# ==== /Local programs ==== #

# ===  Android configs === #
# export PATH="/opt/android-studio/bin:$PATH"
#
# export JAVA_HOME=/opt/android-studio/jbr
# export PATH="$JAVA_HOME/bin:$PATH"
#
# export ANDROID_HOME=/usr/local/lib/Android
# export PATH="$ANDROID_HOME/tools:$PATH"
# export PATH="$ANDROID_HOME/platform-tools:$PATH"
# export PATH="$ANDROID_HOME/tools/bin:$PATH"
# export PATH="$ANDROID_HOME/platform-tools/bin:$PATH"
#
# export NDK_HOME="$ANDROID_HOME/ndk/27.0.11718014"
#
# export CAPACITOR_ANDROID_STUDIO_PATH="/mnt/c/Program Files/Android/Android Studio/bin/studio64.exe"
# === /Android configs === #
