{
  uservars,
  config,
  lib,
  desk,
  ...
}: let
  useSops = desk == "desktop" || desk == "laptop";
  owlmSopsFile = ./../../../secrets/user/git-owlm.enc.yaml;
in {
  sops = lib.mkIf useSops {
    secrets = {
      git_owlm_username = {
        sopsFile = owlmSopsFile;
        key = "username";
      };
      git_owlm_token = {
        sopsFile = owlmSopsFile;
        key = "token";
      };
    };

    templates."git-owlm-creds".content = ''
      username=${config.sops.placeholder.git_owlm_username}
      password=${config.sops.placeholder.git_owlm_token}
    '';
  };

  programs.git = {
    enable = true;
    settings =
      {
        user = {
          name = "${uservars.owner}";
          email = "git@${uservars.domain}";
        };
      }
      // lib.optionalAttrs useSops {
        credential."https://git.owlm.org".helper = [
          ""
          "!f() { case \"$1\" in get) cat ${config.sops.templates."git-owlm-creds".path} ;; esac; }; f"
        ];
      };
    signing = {
      format = "ssh";
      key = "${config.home.homeDirectory}/.ssh/master.pub";
      signByDefault = true;
    };
  };
}
