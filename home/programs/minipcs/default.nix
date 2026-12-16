{
  config,
  lib,
  pkgs,
  desk,
  hostname,
  ...
}: let
  builder = desk == "builder";
  mesh = import ./mesh.nix {inherit lib pkgs;};
  inherit (mesh) mini-connect;
  inherit (mesh) boxes;
  hbbsKey = "cerjvuAR+7Gi105ctY0t0HJgGXvnprQKLqn8uoiEQD4=";

  rd = pkgs.writeShellApplication {
    name = "rd";
    runtimeInputs = [mini-connect pkgs.coreutils pkgs.procps pkgs.python3];
    text = ''
      box=''${1:?usage: rd <box>   (${lib.concatStringsSep ", " (lib.attrNames boxes)})}
      read -r mode addr rid < <(mini-connect --locate "$box" 21118)
      # point the client at srvcon300 (only while it is closed: it rewrites
      # its config files on exit)
      if ! pgrep -u "$USER" -f '[r]ustdesk' >/dev/null; then
        python3 -I ${./rustdesk-client-setup.py} ${config.sops.secrets.srvcon300_ip.path} \
          ${hbbsKey} ${lib.concatStringsSep " " (lib.mapAttrsToList (a: b: "${b.rustdeskId}=${a}") (lib.filterAttrs (_: b: b.rustdeskId != null) boxes))} >/dev/null
      fi
      if [ "$mode" = lan ]; then
        echo "rd: $box on the LAN at $addr (direct)"
        exec rustdesk --connect "$addr"
      fi
      if [ -z "''${rid:-}" ]; then
        echo "rd: $box is not on this LAN and has no RustDesk ID configured" >&2
        exit 1
      fi
      echo "rd: $box not on this LAN, connecting by ID $rid via srvcon300"
      exec rustdesk --connect "$rid"
    '';
  };
in {
  home.packages = [mini-connect rd];

  sops.secrets = lib.mkIf builder {
    srvcon300_ip.sopsFile = ./../../../secrets + "/${hostname}/net.enc.yaml";
    minipc_key = {
      sopsFile = ./../../../secrets + "/${hostname}/minipc.enc.yaml";
      path = "${config.home.homeDirectory}/.ssh/minipc";
      mode = "0400";
    };
  };

  programs.ssh.settings = mesh.hostSettings "~/.ssh/minipc";

  xdg.desktopEntries =
    lib.mapAttrs' (alias: _:
      lib.nameValuePair "rustdesk-${alias}" {
        name = "RustDesk – ${alias}";
        comment = "Remote desktop to ${alias} (LAN direct, else via srvcon300)";
        exec = "rd ${alias}";
        icon = "rustdesk";
        terminal = false;
        categories = ["Network" "RemoteAccess"];
      })
    boxes;
}
