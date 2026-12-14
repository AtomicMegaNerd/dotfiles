{ pkgs, ... }:
{
  # To force lazygit to use XDG_CONFIG_HOME we can't use programs.lazygit on Mac as it will
  # put the config in ~/Library/Application Support/
  home.packages = [ pkgs.lazygit ];

  xdg.configFile."lazygit/config.yml".source = ../static/common/lazygit/config.yml;
}
