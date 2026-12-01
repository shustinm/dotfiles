export XDG_CONFIG_HOME="$HOME/.config"

# Priority before standard PATH
export PATH="$HOME/.local/bin:$PATH"
if [[ "$(uname)" == "Darwin" ]]; then
	export PATH="/opt/homebrew/opt/python/libexec/bin:$PATH"
fi

if [ -d "$HOME/go/bin" ]; then
	export PATH="$PATH:$HOME/go/bin"
fi

# LM Studio CLI
if [ -d "$HOME/.lmstudio/bin" ]; then
	export PATH="$PATH:$HOME/.lmstudio/bin"
fi

# bun
if [ -d "$HOME/.bun" ]; then
	export BUN_INSTALL="$HOME/.bun"
	export PATH="$BUN_INSTALL/bin:$PATH"
fi

# Source cargo (rust) if exists
if [ -f "$HOME/.cargo/env" ]; then
	. "$HOME/.cargo/env"
elif [ -d "$HOME/.cargo/bin" ]; then
    export PATH="$HOME/.cargo/bin:$PATH"
fi

