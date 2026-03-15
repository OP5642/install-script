#!/bin/sh
# install.sh - Arch Linux setup script
# Assumes: base system installed, iwd/iwctl/dhcpcd configured, drivers installed
# Idempotent: safe to run multiple times

set -u

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info()    { printf "${BLUE}[INFO]${NC} %s\n" "$1"; }
success() { printf "${GREEN}[OK]${NC} %s\n" "$1"; }
warn()    { printf "${YELLOW}[WARN]${NC} %s\n" "$1"; }
error()   { printf "${RED}[ERROR]${NC} %s\n" "$1"; exit 1; }

# ── Sanity checks ─────────────────────────────────────────────────────────────
[ "$(id -u)" = "0" ] && error "Do not run this script as root."
command -v pacman >/dev/null 2>&1 || error "This script is for Arch Linux only."

# ── Variables ─────────────────────────────────────────────────────────────────
DOTFILES_REPO="https://github.com/OP5642/dotfiles"
NVIM_REPO="https://github.com/OP5642/nvim"
GIT_DIR="$HOME/git"
CFG_DIR="$HOME/.cfg"
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
DEFAULT_WALLPAPER="$WALLPAPER_DIR/default.jpg"

# ── Package lists ─────────────────────────────────────────────────────────────

# Core system
PKGS_CORE="
    zsh
    git
    base-devel
    curl
    wget
    man-db
    man-pages
    moreutils
    sudo
    which
    unzip
    unrar
    zip
    rsync
    openssh
    stow
    bat
    bc
    vim
    neovim
    chafa
"

# X11 (for dwm)
PKGS_X11="
    xorg-server
    xorg-xinit
    xorg-xrdb
    xorg-xsetroot
    xorg-xrandr
    xorg-xprop
    xorg-xkill
    xorg-xev
    xorg-xdpyinfo
    xorg-xinput
    xscreensaver
    xorg-xmodmap
    xf86-input-wacom
    xclip
    xdotool
    maim
    libxinerama
    xwallpaper
    xcompmgr
    picom
    unclutter
    rxvt-unicode
    sxiv
    nsxiv
"

# Wayland / Hyprland
PKGS_WAYLAND="
    hyprland
    hyprlauncher
    hypridle
    hyprlock
    xorg-xwayland
    waybar
    wl-clipboard
    grim
    slurp
    fuzzel
    cliphist
    xdg-desktop-portal-hyprland
    wayland-protocols
    hyprpicker
"

# Terminal and shell tools
PKGS_TERM="
    foot
    fzf
    lf
    imv
    zathura
    zathura-pdf-mupdf
    zathura-djvu
    zathura-ps
    neofetch
"

# Fonts
PKGS_FONTS="
    ttf-sourcecodepro-nerd
    ttf-jetbrains-mono
    ttf-jetbrains-mono-nerd
    noto-fonts
    ttf-liberation
    ttf-nerd-fonts-symbols
    ttf-nerd-fonts-symbols-mono
    ttf-font-awesome-4
    woff2-font-awesome
    adobe-source-code-pro-fonts
"

# Audio
PKGS_AUDIO="
    pipewire
    pipewire-pulse
    pipewire-alsa
    wireplumber
    pamixer
    pavucontrol
    alsa-utils
    pulseaudio-alsa
"

# Network
PKGS_NET="
    iwd
    dhcpcd
    iw
"

# Apps and utilities
PKGS_APPS="
    firefox
    keepassxc
    syncthing
    python-pywal
    python-pywalfox
    mpv
    light
    playerctl
    gimp
    darktable
    xournalpp
    qbittorrent
    discord
    telegram-desktop
    dunst
    flatpak
    powertop
    tlp
    tlp-rdw
    ffmpegthumbnailer
    pdf2svg
    pandoc-cli
    github-cli
    ueberzug
    stremio
"

# TeX Live
PKGS_TEX="
    texlive-basic
    texlive-latex
    texlive-latexextra
    texlive-latexrecommended
    texlive-fontsextra
    texlive-fontsrecommended
    texlive-fontutils
    texlive-mathscience
    texlive-humanities
    texlive-publishers
    texlive-binextra
    texlive-bibtexextra
    texlive-pictures
    texlive-luatex
    texlive-xetex
    texlive-context
    texlive-plaingeneric
    texlive-pstricks
    texlive-langcyrillic
    texlive-music
    texlive-games
    texlive-formatsextra
    biber
"

# ── Helper functions ──────────────────────────────────────────────────────────

pkg_installed() {
    pacman -Qi "$1" >/dev/null 2>&1
}

install_pkgs() {
    desc="$1"
    shift
    info "Installing $desc..."
    failed=""
    for pkg in $@; do
        pkg=$(echo "$pkg" | tr -d '[:space:]')
        [ -z "$pkg" ] && continue
        if pkg_installed "$pkg"; then
            warn "  $pkg already installed, skipping"
        else
            if ! sudo pacman -S --noconfirm --needed "$pkg" 2>/dev/null; then
                warn "  $pkg not found or failed to install, skipping"
                failed="$failed $pkg"
            fi
        fi
    done
    if [ -n "$failed" ]; then
        warn "$desc done (skipped:$failed)"
    else
        success "$desc done"
    fi
}

# ── Step 1: Install yay ───────────────────────────────────────────────────────
install_yay() {
    if command -v yay >/dev/null 2>&1; then
        warn "yay already installed, skipping"
        return
    fi
    info "Installing yay..."
    mkdir -p "$GIT_DIR"
    cd "$GIT_DIR"
    if [ ! -d "$GIT_DIR/yay" ]; then
        git clone https://aur.archlinux.org/yay.git
    fi
    cd yay
    makepkg -si --noconfirm
    cd "$HOME"
    success "yay installed"
}

# ── Step 2: Install AUR packages ─────────────────────────────────────────────
install_aur_pkgs() {
    info "Installing AUR packages..."
    AUR_PKGS="
        hyprlauncher-git
        hyprland-welcome
        hyprpaper-git
        hyprpolkitagent-git
        ttf-font-awesome-4
        librewolf-bin
        opentabletdriver
        vimv
    "
    for pkg in $AUR_PKGS; do
        pkg=$(echo "$pkg" | tr -d '[:space:]')
        [ -z "$pkg" ] && continue
        if pkg_installed "$pkg"; then
            warn "  $pkg already installed, skipping"
        else
            yay -S --noconfirm --needed "$pkg"
        fi
    done
    success "AUR packages done"
}

# ── Step 3: Install oh-my-zsh ─────────────────────────────────────────────────
install_omz() {
    if [ -d "$HOME/.oh-my-zsh" ]; then
        warn "oh-my-zsh already installed, skipping"
        return
    fi
    info "Installing oh-my-zsh..."
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
    success "oh-my-zsh installed"
}

# ── Step 4: Set zsh as default shell ──────────────────────────────────────────
set_zsh_default() {
    if [ "$SHELL" = "$(which zsh)" ]; then
        warn "zsh already default shell, skipping"
        return
    fi
    info "Setting zsh as default shell..."
    chsh -s "$(which zsh)"
    success "zsh set as default shell"
}

# ── Step 5: Clone dotfiles (bare git) ─────────────────────────────────────────
clone_dotfiles() {
    if [ -d "$CFG_DIR" ]; then
        warn "Dotfiles repo already exists at $CFG_DIR"
        info "Checking for conflicts before pulling..."
        conflicts=$(/usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" status --porcelain 2>/dev/null | grep "^[AMD]" | wc -l)
        if [ "$conflicts" -gt 0 ]; then
            warn "The following files would be overwritten:"
            /usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" status --porcelain | grep "^[AMD]"
            printf "${YELLOW}Continue and overwrite? [y/N]${NC} "
            read answer
            case "$answer" in
                y|Y) ;;
                *) warn "Skipping dotfiles pull"; return ;;
            esac
        fi
        info "Pulling latest dotfiles..."
        /usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" pull
        return
    fi
    info "Cloning dotfiles..."
    # Check if any tracked files already exist
    info "Checking for conflicts before checkout..."
    git clone --bare "$DOTFILES_REPO" "$CFG_DIR"
    conflicts=$(/usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" checkout 2>&1 | grep "error: Your local changes" | wc -l)
    if [ "$conflicts" -gt 0 ]; then
        warn "Some files already exist and would be overwritten:"
        /usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" checkout 2>&1 | grep -v "^error" | grep -v "^hint"
        printf "${YELLOW}Backup existing files and continue? [y/N]${NC} "
        read answer
        case "$answer" in
            y|Y)
                mkdir -p "$HOME/.dotfiles-backup"
                /usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" checkout 2>&1 \
                    | grep -E "^\s+" \
                    | awk '{print $1}' \
                    | xargs -I{} mv "$HOME/{}" "$HOME/.dotfiles-backup/{}" 2>/dev/null
                info "Backed up conflicting files to ~/.dotfiles-backup"
                /usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" checkout
                ;;
            *) warn "Skipping dotfiles checkout"; return ;;
        esac
    fi
    /usr/bin/git --git-dir="$CFG_DIR" --work-tree="$HOME" config status.showUntrackedFiles no
    success "Dotfiles cloned"
}

# ── Step 6: Clone and set up neovim config ────────────────────────────────────
clone_nvim() {
    if [ -d "$HOME/.config/nvim" ]; then
        warn "Neovim config already exists, pulling latest..."
        git -C "$HOME/.config/nvim" pull
        return
    fi
    info "Cloning neovim config..."
    git clone "$NVIM_REPO" "$HOME/.config/nvim"
    success "Neovim config cloned"
}

# ── Step 7: Clone and compile suckless tools ──────────────────────────────────
compile_suckless() {
    mkdir -p "$GIT_DIR"

    for repo in dwm st dwmblocks dmenu; do
        dir="$GIT_DIR/$repo"
        if [ -d "$dir" ]; then
            warn "$repo already exists, pulling and recompiling..."
            git -C "$dir" pull
        else
            info "Cloning $repo..."
            git clone "https://github.com/OP5642/$repo" "$dir"
        fi
        info "Compiling $repo..."
        cd "$dir"
        sudo make clean install
        cd "$HOME"
        success "$repo compiled and installed"
    done
}

# ── Step 8: Set up wallpaper directory ────────────────────────────────────────
setup_wallpaper() {
    mkdir -p "$WALLPAPER_DIR"
    if [ -f "$DEFAULT_WALLPAPER" ]; then
        warn "Default wallpaper already exists, skipping"
        return
    fi
    info "Downloading default wallpaper..."
    # Download a neutral dark wallpaper - replace this URL with your preferred one
    curl -fsSL "https://raw.githubusercontent.com/OP5642/dotfiles/main/Pictures/Wallpapers/default.jpg" \
        -o "$DEFAULT_WALLPAPER" 2>/dev/null || \
    warn "Could not download wallpaper - place one manually at $DEFAULT_WALLPAPER"
    success "Wallpaper directory set up at $WALLPAPER_DIR"
}

# ── Step 9: Run pywal with default wallpaper ──────────────────────────────────
setup_wal() {
    if [ ! -f "$DEFAULT_WALLPAPER" ]; then
        warn "No default wallpaper found, skipping pywal setup"
        return
    fi
    info "Generating pywal colorscheme..."
    wal -i "$DEFAULT_WALLPAPER"
    success "pywal colorscheme generated"
}

# ── Step 10: Create required directories ──────────────────────────────────────
setup_dirs() {
    info "Creating required directories..."
    mkdir -p "$HOME/Pictures/Screenshots"
    mkdir -p "$HOME/Pictures/Wallpapers"
    mkdir -p "$HOME/.cache/zsh"
    mkdir -p "$HOME/.local/bin"
    mkdir -p "$HOME/.config/wal/templates"
    success "Directories created"
}

# ── Step 11: Make scripts executable ──────────────────────────────────────────
setup_scripts() {
    info "Making scripts executable..."
    find "$HOME/.local/bin" -type f -exec chmod +x {} \;
    success "Scripts executable"
}

# ── Step 12: Enable services ──────────────────────────────────────────────────
enable_services() {
    info "Enabling services..."
    for svc in iwd dhcpcd pipewire pipewire-pulse wireplumber; do
        if systemctl is-enabled "$svc" >/dev/null 2>&1; then
            warn "  $svc already enabled, skipping"
        else
            systemctl --user enable "$svc" 2>/dev/null || \
            sudo systemctl enable "$svc" 2>/dev/null || \
            warn "  Could not enable $svc"
        fi
    done
    success "Services enabled"
}

# ── Main ──────────────────────────────────────────────────────────────────────
main() {
    printf "\n${BLUE}========================================${NC}\n"
    printf "${BLUE}   Arch Linux Setup Script${NC}\n"
    printf "${BLUE}========================================${NC}\n\n"

    # Packages
    install_pkgs "core packages"       $PKGS_CORE
    install_pkgs "X11 packages"        $PKGS_X11
    install_pkgs "Wayland packages"    $PKGS_WAYLAND
    install_pkgs "terminal tools"      $PKGS_TERM
    install_pkgs "fonts"               $PKGS_FONTS
    install_pkgs "audio"               $PKGS_AUDIO
    install_pkgs "network"             $PKGS_NET
    install_pkgs "applications"        $PKGS_APPS
    install_pkgs "TeX Live"            $PKGS_TEX

    # Setup
    install_yay
    install_aur_pkgs
    install_omz
    set_zsh_default
    setup_dirs
    clone_dotfiles
    clone_nvim
    compile_suckless
    setup_wallpaper
    setup_wal
    setup_scripts
    enable_services

    printf "\n${GREEN}========================================${NC}\n"
    printf "${GREEN}   Setup complete!${NC}\n"
    printf "${GREEN}========================================${NC}\n\n"
    printf "Next steps:\n"
    printf "  1. Add a wallpaper to ~/Pictures/Wallpapers/ and run: wal -i <wallpaper>\n"
    printf "  2. Log out and back in for shell change to take effect\n"
    printf "  3. Start Hyprland with: Hyprland\n"
    printf "  4. Start X with: startx\n\n"
}

main "$@"
