# Git & GitHub CLI
{
  programs.git = {
    enable = true;
    settings = {
      # ANPASSEN:
      # user.name = "Dein Name";
      # user.email = "du@example.com";
      init.defaultBranch = "main";
      pull.rebase = true;
    };
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "https";
  };
}
