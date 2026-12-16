{
  config,
  lib,
  desk,
  hostname,
  ...
}: let
  builder = desk == "builder";
  portBlock = ''
    Host srvcon300 srvcon300-relay
      Port ${config.sops.placeholder.srvcon300_port}
  '';
in {
  sops = lib.mkMerge [
    (lib.mkIf builder {
      secrets.srvcon300_port.sopsFile = ./../../../secrets + "/${hostname}/net.enc.yaml";
      templates."ssh-hosts".content = portBlock;
    })
    (lib.mkIf (!builder) {
      secrets = {
        srvcon300_ip = {};
        srvcon300_port = {};
        k3vpn_ip = {};
      };

      templates."ssh-hosts".content =
        portBlock
        + ''

          Host srvcon300
            HostName ${config.sops.placeholder.srvcon300_ip}

          # passphrase-less relay hop for mini-connect (restricted key on the server)
          Host srvcon300-relay
            HostName ${config.sops.placeholder.srvcon300_ip}
            User srvcon300user
            IdentityFile ~/.ssh/minipc
            IdentitiesOnly yes

          Host k3vpn
            HostName ${config.sops.placeholder.k3vpn_ip}
        '';
    })
  ];

  programs.ssh = {
    enable = true;
    includes = [config.sops.templates."ssh-hosts".path];
    enableDefaultConfig = false;
    settings = lib.mkMerge [
      {
        "*" = {
          ForwardAgent = false;
          AddKeysToAgent = "no";
          Compression = false;
          ServerAliveInterval = 0;
          ServerAliveCountMax = 3;
          HashKnownHosts = false;
          UserKnownHostsFile = "~/.ssh/known_hosts";
          ControlMaster = "no";
          ControlPath = "~/.ssh/master-%r@%n:%p";
          ControlPersist = "no";
        };
      }
      (lib.mkIf (!builder) {
        srvcon300 = {
          User = "srvcon300user";
          IdentityFile = "~/.ssh/master";
          IdentitiesOnly = true;
        };
        github-bot = {
          HostName = "github.com";
          IdentityFile = "~/.ssh/id_rsa_git_read_bot";
        };
        github-ai = {
          HostName = "github.com";
          IdentityFile = "~/.ssh/id_rsa_git_read_ai_proxy";
        };
        k3vpn = {
          User = "srvconauuser";
          Port = 1432;
          IdentityFile = "~/.ssh/id_rsa_k3_team";
        };
        dbr-pi = {
          HostName = "10.110.0.2";
          User = "user";
          ProxyJump = "k3vpn";
          IdentityFile = "~/Documents/dbr/pi/id_ed25519_dbr_pi";
          IdentitiesOnly = true;
        };
        "github.com" = {
          User = "git";
          IdentityFile = "~/.ssh/master";
          IdentitiesOnly = true;
          AddKeysToAgent = "yes";
        };
      })
      (lib.mkIf builder {
        srvcon300 = {
          HostName = "10.100.0.1";
          User = "srvcon300user";
          IdentityFile = "~/.ssh/nuc-github";
        };
        srvcon300-relay = {
          HostName = "10.100.0.1";
          User = "srvcon300user";
          IdentityFile = "~/.ssh/minipc";
          IdentitiesOnly = true;
        };
        "github.com" = {
          HostName = "ssh.github.com";
          Port = 443;
          User = "git";
          IdentityFile = "~/.ssh/nuc-github";
          IdentitiesOnly = true;
        };
      })
    ];
  };
}
