{
  config,
  desk,
  ...
}: {
  sops = {
    defaultSopsFile = ./../secrets/user/ssh-hosts.enc.yaml;
    defaultSopsFormat = "yaml";
    age.sshKeyPaths = [
      (
        if desk == "builder"
        then "${config.home.homeDirectory}/.ssh/nuc-github"
        else "${config.home.homeDirectory}/.ssh/master"
      )
    ];
  };
}
