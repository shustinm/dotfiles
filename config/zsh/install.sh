#!/usr/bin/env bash

# ANSI color codes
GREEN="\033[0;32m"
RED="\033[0;31m"
BLUE="\033[0;34m"
BOLD="\033[1m"
RESET="\033[0m"

# Unicode symbols
CHECKMARK="✓"
CROSS="✘"

REPO="shustinm/dotfiles"
CONFIG_LOCATION="config/zsh"
BARE_FILES="zshrc zprofile zshenv"
IGNORED_FILES="install.sh README.md"

is_installed() {
    local software_name=$1
    local check_command=$2

    if [[ -n "$check_command" ]]; then
        eval "$check_command" &> /dev/null
    else
        command -v "$software_name" &> /dev/null
    fi
}

detect_editor() {
    local candidates=(nvim vim vi nano)
    local candidate

    for candidate in "${candidates[@]}"; do
        if is_installed "$candidate"; then
            echo "$candidate"
            return 0
        fi
    done

    return 1
}

configure_editor() {
    local editor
    local vars_file="$HOME/.$CONFIG_LOCATION/vars.zsh"

    if ! editor=$(detect_editor); then
        echo -e "${RED}${CROSS}${RESET} No supported editor found (nvim, vim, vi, nano)."
        return 1
    fi

    if [[ ! -f "$vars_file" ]]; then
        echo -e "${RED}${CROSS}${RESET} vars.zsh not found; skipping EDITOR configuration."
        return 1
    fi

    local tmp_file
    tmp_file=$(mktemp)
    sed "s/^export EDITOR=.*/export EDITOR=$editor/" "$vars_file" > "$tmp_file"
    mv "$tmp_file" "$vars_file"

    echo -e "${GREEN}${CHECKMARK}${RESET} Set EDITOR=$editor"
}

check_and_install() {
    local software_name=$1
    local install_command=$2
    local check_command=$3

    if is_installed "$software_name" "$check_command"; then
        echo -e "${GREEN}${CHECKMARK}${RESET} $software_name is already installed."
    else
        echo -e "${RED}${CROSS}${RESET} $software_name is ${RED}not${RESET} installed."
        echo "Installing $software_name..."
        # Detach stdin: if this script is piped (e.g. `curl ... | bash`), any
        # command that reads stdin would swallow the rest of the script and
        # silently end it mid-run.
        eval "$install_command" </dev/null
        if is_installed "$software_name" "$check_command"; then
            echo -e "${GREEN}${CHECKMARK} $software_name installed successfully.${RESET}"
        else
            echo -e "${RED}${CROSS} Installation of $software_name failed. Please check and try again.${RESET}"
        fi
    fi
}

backup_zsh_files() {
    local timestamp
    timestamp=$(date +"%Y%m%d_%H%M%S")

    for file in $BARE_FILES; do
        local file_path="$HOME/.$file"
        if [[ -f "$file_path" ]]; then
            local backup_file="${file_path}.backup_$timestamp"
            cp "$file_path" "$backup_file"
            echo -e "${GREEN}${CHECKMARK}${RESET} Backed up $(basename "$file_path") to $(basename "$backup_file")"
        fi
    done

    for file in "$HOME/.$CONFIG_LOCATION"/*.zsh; do
        if [[ -f "$file" ]]; then
            local backup_file="${file}.backup_$timestamp"
            cp "$file" "$backup_file"
            echo -e "${GREEN}${CHECKMARK}${RESET} Backed up $(basename "$file") to $(basename "$backup_file")"
        fi
    done

    local starship_path="$HOME/.config/starship.toml"
    if [[ -f "$starship_path" ]]; then
        local backup_file="${starship_path}.backup_$timestamp"
        cp "$starship_path" "$backup_file"
        echo -e "${GREEN}${CHECKMARK}${RESET} Backed up $(basename "$starship_path") to $(basename "$backup_file")"
    fi
}

download_zsh_files() {
    mkdir -p "$HOME/.$CONFIG_LOCATION" || { echo "Failed to create directory $HOME/.$CONFIG_LOCATION"; exit 1; }

    for file in $BARE_FILES; do
        [[ " $IGNORED_FILES " =~ " $file " ]] && continue
        url="https://raw.githubusercontent.com/$REPO/main/$file"
        dest="$HOME/.$file"
        curl -fsSL "$url" -o "$dest" && \
            echo -e "${GREEN}${CHECKMARK}${RESET} Downloaded $file"
    done

    config_url="https://api.github.com/repos/$REPO/contents/$CONFIG_LOCATION"

    files=$(curl -fsSL "$config_url" | grep -o '"name": "[^"]*"' | awk -F'"' '{print $4}')

    for file in $files; do
        [[ " $IGNORED_FILES " =~ " $file " ]] && continue
        url="https://raw.githubusercontent.com/$REPO/main/$CONFIG_LOCATION/$file"
        dest="$HOME/.$CONFIG_LOCATION/$file"
        curl -fsSL "$url" -o "$dest" && \
            echo -e "${GREEN}${CHECKMARK}${RESET} Downloaded $CONFIG_LOCATION/$file"
    done

    mkdir -p "$HOME/.config" || { echo "Failed to create directory $HOME/.config"; exit 1; }
    url="https://raw.githubusercontent.com/$REPO/main/config/starship.toml"
    dest="$HOME/.config/starship.toml"
    curl -fsSL "$url" -o "$dest" && \
        echo -e "${GREEN}${CHECKMARK}${RESET} Downloaded config/starship.toml"
}

echo -e "${BOLD}${BLUE}Installing prerequisites...${RESET}"
check_and_install "brew" '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
check_and_install "starship" "brew install starship"
check_and_install "font-jetbrains-mono-nerd-font" "brew install --cask font-jetbrains-mono-nerd-font" "brew list --cask font-jetbrains-mono-nerd-font"
check_and_install "bat" "brew install bat"
check_and_install "fzf" "brew install fzf"
check_and_install "eza" "brew install eza"

echo -e "\n${BOLD}${BLUE}Backing up Zsh configuration files...${RESET}"
backup_zsh_files

echo -e "\n${BOLD}${BLUE}Downloading Zsh configuration from ${REPO}${RESET}"
download_zsh_files

echo -e "\n${BOLD}${BLUE}Configuring editor...${RESET}"
configure_editor
