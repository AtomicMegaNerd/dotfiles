{
  config,
  lib,
  ...
}:
let
  starshipThemeFile =
    (builtins.fromTOML (builtins.readFile ../static/common/starship/frappe.toml))
    .palettes.catppuccin_frappe;
  nf = code: builtins.fromJSON "\"\\u${code}\"";
in
{
  programs.starship = {
    enable = true;
    enableFishIntegration = true;
    configPath = "${config.xdg.configHome}/starship/starship.toml";
    settings = {
      format = lib.mkDefault "$all";
      palette = "catppuccin_frappe";
      palettes.catppuccin_frappe = starshipThemeFile;
      command_timeout = 5000;
      git_branch.truncation_length = 30;
      hostname = {
        ssh_only = false;
        format = "[$hostname]($style) in ";
        style = "bold sapphire";
      };
      os = {
        disabled = false;
        format = "[$symbol]($style) ";
        style = "bold lavender";
        symbols = {
          Macos = nf "F302";
          NixOS = nf "F313";
        };
      };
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
      username = {
        show_always = true;
        format = "[$user]($style) on ";
      };
    };
  };
}
