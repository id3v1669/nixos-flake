# Forced command for ci-push: either the Nix daemon protocol or GC-root upkeep.
#   ci-root add REPO BRANCH RUN STORE_PATH
#   ci-root drop REPO BRANCH
base=/nix/var/nix/gcroots/ci
deny() { echo "ci-push: $1" >&2; exit 1; }

read -r -a args <<< "${SSH_ORIGINAL_COMMAND:-}"
case "${args[0]:-}" in
  nix-daemon) exec nix-daemon --stdio ;;
  ci-root) ;;
  *) deny "command not allowed" ;;
esac

verb=${args[1]:-} repo=${args[2]:-} branch=${args[3]:-} run=${args[4]:-} path=${args[5]:-}
[[ $repo =~ ^[a-z0-9][a-z0-9-]*$ ]] || deny "bad repo name"
[[ $branch =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ ]] || deny "bad branch name"
dir=$base/$repo/${branch//\//%}

case "$verb" in
  add)
    [ "${#args[@]}" = 6 ] || deny "usage: ci-root add REPO BRANCH RUN STORE_PATH"
    [[ $run =~ ^[1-9][0-9]*$ ]] || deny "bad run number"
    [[ $path =~ ^/nix/store/[0-9a-z]{32}-[A-Za-z0-9+._?=-]+$ ]] || deny "bad store path"
    mkdir -p "$dir/$run"
    ln -sfn "$path" "$dir/$run/${path##*/}"
    # rooted first, then checked: a path collected in between is reported, not lost silently
    [ -e "$path" ] || {
      rm -f "$dir/$run/${path##*/}"
      rmdir --ignore-fail-on-non-empty "$dir/$run"
      deny "$path is not in this store"
    }
    keep=2
    [ "$branch" = main ] && keep=5
    find "$dir" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -rn | tail -n +$((keep + 1)) \
      | while read -r old; do rm -rf "${dir:?}/$old"; done
    ;;
  drop)
    [ "${#args[@]}" = 4 ] || deny "usage: ci-root drop REPO BRANCH"
    rm -rf "${dir:?}"
    ;;
  *) deny "unknown ci-root verb" ;;
esac
