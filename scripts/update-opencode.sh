if [[ $# -gt 1 || ( $# -eq 1 && $1 != --locked ) ]]; then
  echo "Usage: update-opencode [--locked]" >&2
  exit 2
fi

cd "$(git rev-parse --show-toplevel)"
exec 9>"$(git rev-parse --git-path update-opencode.lock)"
if ! flock -n 9; then
  echo "An OpenCode update is already running." >&2
  exit 1
fi

nix_cmd=(nix --extra-experimental-features 'nix-command flakes')
source_path=$("${nix_cmd[@]}" flake metadata --json --no-write-lock-file . | jq -er .path)
tmp=$(mktemp -d ./.opencode-update.XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT

candidate="$tmp/flake"
cp -R "$source_path" "$candidate"
chmod -R u+w "$candidate"
flake="path:$PWD/$candidate"
package="$flake#nixosConfigurations.tower.pkgs.opencode"

if [[ $# -eq 0 ]]; then
  "${nix_cmd[@]}" flake update opencode --flake "$flake"
fi

rev=$(jq -er '.nodes[.nodes[.root].inputs.opencode].locked.rev' "$candidate/flake.lock")
if ! "${nix_cmd[@]}" build --log-format raw --no-link --no-write-lock-file "$package" 2>&1 | tee "$tmp/build.log"; then
  hash=$(sed -n '/hash mismatch in fixed-output derivation .*opencode-node_modules-.*\.drv/,+2 {
    s/^[[:space:]]*got:[[:space:]]*\(sha256-[A-Za-z0-9+/]*=\)$/\1/p
  }' "$tmp/build.log")
  if [[ ! $hash =~ ^sha256-[A-Za-z0-9+/]{43}=$ ]]; then
    exit 1
  fi

  jq --arg rev "$rev" --arg hash "$hash" '.[$rev] = $hash' \
    "$candidate/opencode-hashes.json" > "$tmp/opencode-hashes.json"
  mv "$tmp/opencode-hashes.json" "$candidate/opencode-hashes.json"
  "${nix_cmd[@]}" build --no-link --no-write-lock-file "$package"
fi

if ! cmp -s "$source_path/flake.nix" flake.nix ||
  ! cmp -s "$source_path/flake.lock" flake.lock ||
  ! cmp -s "$source_path/opencode-hashes.json" opencode-hashes.json; then
  echo "The flake or OpenCode hashes changed during the build; retry the update." >&2
  exit 1
fi

# Publish the revision-keyed override first so the old lock stays usable.
cmp -s "$candidate/opencode-hashes.json" opencode-hashes.json ||
  mv "$candidate/opencode-hashes.json" opencode-hashes.json
cmp -s "$candidate/flake.lock" flake.lock || mv "$candidate/flake.lock" flake.lock
echo "Verified OpenCode dev at $rev."
