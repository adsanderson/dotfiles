{ pkgs, ... }:
{
  home.packages = with pkgs; [
    _1password-cli
    bat
    btop
    eza
    fd
    fzf
    gh
    git
    herdr
    jq
    lazygit
    lazydocker
    mise
    neovim
    openssh
    ripgrep
    starship
    tmux
    unzip
    yazi
    zoxide
  ];
}
