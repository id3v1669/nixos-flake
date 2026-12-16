{
  lib,
  pkgs,
}: rec {
  boxes = {
    topton = {
      reg = "toptonf12";
      wg = "10.100.0.3";
      lan = "toptonf12";
      rustdeskId = "234881446";
    };
    nuc = {
      reg = "nuc10ch";
      wg = "10.100.0.4";
      lan = "nuc10ch";
      rustdeskId = null;
    };
  };

  hostSettings = identityFile:
    lib.mapAttrs (_: b: {
      User = "user";
      IdentityFile = identityFile;
      IdentitiesOnly = true;
      HostKeyAlias = b.reg;
      ProxyCommand = "${mini-connect}/bin/mini-connect %n %p";
    })
    boxes;

  relayHost = "srvcon300-relay";

  caseTable = lib.concatStringsSep "\n" (lib.mapAttrsToList (alias: b: ''
      ${alias}|${b.reg}) reg=${b.reg}; wg=${b.wg}; lan=${b.lan}; rid=${toString b.rustdeskId} ;;'')
    boxes);

  mini-connect = pkgs.writeShellApplication {
    name = "mini-connect";
    runtimeInputs = with pkgs; [openssh netcat-openbsd iproute2 gawk coreutils getent];
    text = ''
      locate_only=0
      if [ "''${1:-}" = --locate ]; then locate_only=1; shift; fi
      box=''${1:?usage: mini-connect [--locate] <box> [port]}; port=''${2:-22}
      case "$box" in
      ${caseTable}
        *) echo "mini-connect: unknown box '$box'" >&2; exit 2 ;;
      esac

      cache="''${XDG_CACHE_HOME:-$HOME/.cache}/mini-connect"; mkdir -p "$cache"
      if entry=$(timeout 6 ssh -n -o BatchMode=yes -o ConnectTimeout=4 ${relayHost} \
            cat "/var/lib/lanreg/$reg" 2>/dev/null) && [ -n "$entry" ]; then
        printf '%s\n' "$entry" > "$cache/$reg"
      else
        entry=$(cat "$cache/$reg" 2>/dev/null || true)
      fi
      cidr=''${entry%% *}

      ip2int() { local IFS=.; read -r a b c d <<< "$1"; echo $(( (a<<24)|(b<<16)|(c<<8)|d )); }
      on_my_lan() { # is $1 inside one of this machine's IPv4 subnets?
        local t mine addr len mask
        t=$(ip2int "$1")
        while read -r mine; do
          addr=''${mine%/*}; len=''${mine#*/}
          mask=$(( len == 0 ? 0 : (0xffffffff << (32 - len)) & 0xffffffff ))
          [ $(( t & mask )) -eq $(( $(ip2int "$addr") & mask )) ] && return 0
        done < <(ip -4 -o addr show scope global | awk '$2 != "wg0" {print $4}')
        return 1
      }
      reachable() { timeout 1 bash -c "exec 3<>/dev/tcp/$1/$port" 2>/dev/null; }

      cands=()
      case "$cidr" in
        */*) ip=''${cidr%/*}; on_my_lan "$ip" && cands+=("$ip") ;;
      esac
      lease=$(awk -v h="$lan" '$4 == h {ip = $3} END {print ip}' \
        /var/lib/NetworkManager/dnsmasq-*.leases 2>/dev/null || true)
      if [ -n "$lease" ] && on_my_lan "$lease"; then cands+=("$lease"); fi
      dns=$(getent ahostsv4 "$lan" 2>/dev/null | awk 'NR==1{print $1}' || true)
      if [ -n "$dns" ] && on_my_lan "$dns"; then cands+=("$dns"); fi

      for c in "''${cands[@]}"; do
        if reachable "$c"; then
          if [ "$locate_only" = 1 ]; then echo "lan $c"; exit 0; fi
          exec nc "$c" "$port"
        fi
      done

      # 3. relay: through srvcon300 to the box's WireGuard address
      if [ "$locate_only" = 1 ]; then echo "relay $wg ''${rid}"; exit 0; fi
      exec ssh -o BatchMode=yes -W "$wg:$port" ${relayHost}
    '';
  };
}
