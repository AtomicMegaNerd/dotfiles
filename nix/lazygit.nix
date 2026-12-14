{
  programs.lazygit = {
    enable = true;
    settings = {
      gui = {
        mouseEvents = false;
        timeFormat = "2006-01-02";
        shortTimeFormat = "15:04";
        showRandomTip = false;
        showBottomLine = false;
        nerdFontsVersion = "3";
        commandLogSize = 12;
      };
      git = {
        autoFetch = false;
        autoRefresh = false;
        # Append the branch names to the commit
        commitPrefix = [
          {
            pattern = "^\\w+/(\\w+-\\w+).*";
            replace = "[$1] ";
          }
          {
            pattern = ".*";
            replace = "[$0] ";
          }
        ];
        diffRenderers = [
          { command = "delta --dark --paging=never"; }
        ];
      };
      os.editPreset = "nvim";
      update.method = "never";
    };
  };
}
