{
  config,
  lib,
  ...
}:
let
  # Vendored catppuccin frappe palette — parsed at eval time from a plain flake
  # source file, so no IFD (see catppuccin/nix#392; the starship module is
  # disabled in catppuccin.nix).
  catppuccinPalette =
    (builtins.fromTOML (builtins.readFile ../static/common/starship/frappe.toml))
    .palettes.catppuccin_frappe;
in
{
  programs.starship = {
    enable = true;
    enableFishIntegration = true;
    configPath = "${config.xdg.configHome}/starship/starship.toml";
    settings = {
      format = lib.mkDefault "$all";
      palette = "catppuccin_frappe";
      palettes.catppuccin_frappe = catppuccinPalette;
      command_timeout = 5000;
      git_branch.truncation_length = 30;
      hostname.ssh_only = false;
      shell.disabled = false;
      battery.display = [
        {
          threshold = 10;
          style = "bold red";
          discharging_symbol = "😰";
        }
        {
          threshold = 30;
          style = "bold yellow";
          discharging_symbol = "😬";
        }
      ];
      username.show_always = true;
    };
  };
}
