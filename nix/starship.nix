{ config, ... }:
{
  programs.starship = {
    enable = true;
    enableFishIntegration = true;
    configPath = "${config.xdg.configHome}/starship/starship.toml";
    settings = {
      command_timeout = 5000;
      git_branch.truncation_length = 30;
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
