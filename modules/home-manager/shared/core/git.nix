{ pkgs, ... }:

{
  home.packages = with pkgs; [
    gitleaks
    prek
  ];

  programs = {
    git = {
      enable = true;
      ignores = [
        ".DS_Store"
        "._*"
        "__MACOSX/"
        "Thumbs.db"
      ];

      settings = {
        init.defaultBranch = "main";
        trim.bases = "develop,master,main";

        alias = {
          co = "checkout";
          lg = "log --oneline --graph --decorate";
          dc = "diff --cached";
          amend = "commit --amend";
        };
      };
    };

    gh.enable = true;

    delta = {
      enable = true;
      enableGitIntegration = true;
      options = {
        line-numbers = true;
        navigate = true;
        side-by-side = true;
        true-color = "always";
      };
    };
  };
}
