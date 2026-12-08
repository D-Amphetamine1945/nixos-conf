# Git & GitHub CLI
{
  programs.git = {
    enable = true;
    settings = {
      # ANPASSEN:
      # user.name = "Nix";
      # user.email = "we_dont@exist.nomore";
      init.defaultBranch = "main";
      pull.rebase = true;
    };

    # Commits mit GnuPG signieren (Key-ID: gpg --list-secret-keys --keyid-format long)
    # signing = {
    #   key = "0xDEINE_KEY_ID";
    #   signByDefault = true;
    # };
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "https";
  };
}
