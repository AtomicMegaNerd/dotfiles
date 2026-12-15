{ config, lib, ... }:
let
  enable = true;
  flavor = config.amnOptions.catppuccin.flavor;
  accent = config.amnOptions.catppuccin.accent;
in
{
  catppuccin = {
    inherit enable;
    autoEnable = enable;
    flavor = lib.mkIf enable flavor;
    accent = lib.mkIf enable accent;
    # Neovim manages its own theme
    nvim.enable = false;
    # Starship theming comes from the vendored palette in starship.nix — this
    # module builds its theme via IFD (catppuccin/nix#392)
    starship.enable = false;
  };

  home.sessionVariables = lib.mkIf enable {
    COLOR_THEME = "catppuccin";
    CATPPUCCIN_FLAVOR = "${flavor}";
    CATPPUCCIN_ACCENT = "${accent}";
  };
}
