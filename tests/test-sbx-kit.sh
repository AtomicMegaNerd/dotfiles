#!/usr/bin/env bash
# Automated tests for the sbx opencode-config kit (Docker Sandboxes migration).
#
# Layers:
#   0 (default)  static checks: kit file set, JSON/YAML validity, dockerfile
#                COPY targets and installer pin, the inline sandbox notes,
#                the bounded ssh-agent capability, flake wiring (incl. the
#                sandbox arch in `systems`), sandbox-agent.nix imports and
#                static paths
#   1 (--nix)   nix build of homeConfigurations."agent@sandbox".activationPackage
#               (cross-builds aarch64-linux via the host's linux-builder;
#               large download on the first run)
#   2 (auto)    `sbx env plan` smoke test against a generated temp project
#               (skipped unless `sbx` is on PATH)
#   3 (--e2e)   create a throwaway sandbox and assert inside it: HM tools,
#                the baked opencode.json plus gateway boot merge, agents,
#                git-via-gh credentials, nix develop on a mini flake and on
#                the repo flake (needs main), the shared skills store, and a
#                forwarded SSH agent when the host supplies one
#
# Usage: tests/test-sbx-kit.sh [--nix] [--e2e]

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KIT="$ROOT/static/hosts/Schooner/sbx/opencode-config"
SBXENV="$ROOT/static/hosts/Schooner/sbx/sbxenv.yaml"
MODULE="$ROOT/nix/sandbox-agent.nix"

PASS=0; FAIL=0; SKIP=0; WARN=0
ok()   { PASS=$((PASS + 1)); printf '  ok    %s\n' "$1"; }
bad()  { FAIL=$((FAIL + 1)); printf '  FAIL  %s\n' "$1"; }
skip() { SKIP=$((SKIP + 1)); printf '  skip  %s\n' "$1"; }
warn() { WARN=$((WARN + 1)); printf '  warn  %s\n' "$1"; }

# t <desc> <cmd...>: pass if the command succeeds.
t() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$desc"; else bad "$desc"; fi
}
# tn <desc> <cmd...>: pass if the command FAILS (negated).
tn() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then bad "$desc"; else ok "$desc"; fi
}
# te <desc> <expected> <actual>: pass if the strings are equal.
te() {
  local desc="$1" exp="$2" act="$3"
  if [ "$exp" = "$act" ]; then ok "$desc"; else bad "$desc (expected '$exp', got '$act')"; fi
}

section() { printf '\n== %s\n' "$1"; }

# ---------------------------------------------------------------------------
# Layer 0: static checks
# ---------------------------------------------------------------------------
layer0() {
  section "layer 0: kit file set"
  for f in README.md opencode.json opencode-config.yaml opencode-config.dockerfile; do
    t "kit contains $f" test -f "$KIT/$f"
  done
  # Regression guards: these moved out of the kit (to the flake, or
  # inlined into the descriptor); if they reappear, the image and the
  # flake will fight over the same paths.
  for gone in agents fish sbx-flake cli.json context.md; do
    tn "kit no longer carries '$gone'" test -e "$KIT/$gone"
  done

  section "layer 0: opencode.json (sandbox permissions and model policy)"
  command -v jq >/dev/null 2>&1 || { skip "jq not on PATH; JSON checks skipped"; return; }
  t "valid JSON" jq -e . "$KIT/opencode.json"
  te "shell is fish" "fish" "$(jq -r '.shell' "$KIT/opencode.json")"
  te "default model is opencode-go/glm-5.3" "opencode-go/glm-5.3" \
    "$(jq -r '.model' "$KIT/opencode.json")"
  # Order matters: provider.use statements are last-match-wins, so the
  # deny-all must come before the opencode-go allow.
  t "provider policies: deny all, then allow only opencode-go" \
    jq -e '.policies == [{"action":"provider.use","resource":"*","effect":"deny"},{"action":"provider.use","resource":"opencode-go","effect":"allow"}]' "$KIT/opencode.json"
  t "shell action allowed outright" \
    jq -e '.permissions[] | select(.action == "shell" and .effect == "allow" and .resource == "*")' "$KIT/opencode.json"
  t "at least 11 secret read denies" \
    test "$(jq '.permissions | map(select(.action == "read" and .effect == "deny")) | length' "$KIT/opencode.json")" -ge 11
  t "edit stays ask" \
    jq -e '.permissions[] | select(.action == "edit" and .effect == "ask")' "$KIT/opencode.json"
  t "external_directory asks except /tmp" \
    jq -e '.permissions[] | select(.action == "external_directory" and .effect == "allow" and .resource == "/tmp/*")' "$KIT/opencode.json"
  # The workmbp host variant is gone; the kit's opencode.json is the only one.
  tn "workmbp strict host config removed" test -f "$ROOT/static/common/opencode/opencode.json"
  tn "shared opencode config dir removed" test -d "$ROOT/static/common/opencode"
  tn "sandbox variant has no ask-gated shell rules" \
    jq -e '.permissions[] | select(.action == "shell" and .effect == "ask")' "$KIT/opencode.json"

  section "layer 0: agent-context sandbox notes"
  # The content embeds a copy of the source AGENTS.md (agent-context@2 has
  # no contentFile field), but the copy is deliberately not compared against
  # the source: the documented re-copy rule covers it, and comparing file
  # contents across the two copies is not a test invariant.
  t "kit-added sandbox notes present" grep -q '## Sandbox notes' "$KIT/opencode-config.yaml"
  t "sandbox notes mention nix develop -c" grep -q 'nix develop -c' "$KIT/opencode-config.yaml"

  section "layer 0: kit descriptor and dockerfile"
  # YAML parseability runs on the flake's own tools, never ruby: hm_base.nix
  # installs yamllint on the hosts, sandbox-agent.nix in the sandbox.
  # line-length stays off because the inline AGENTS.md content block carries
  # long lines by design; only real parse errors fail.
  if command -v yamllint >/dev/null 2>&1; then
    t "descriptor parses as YAML" \
      yamllint -d '{extends: relaxed, rules: {line-length: disable}}' "$KIT/opencode-config.yaml"
    t "sbxenv parses as YAML" \
      yamllint -d '{extends: relaxed, rules: {line-length: disable}}' "$SBXENV"
  else
    skip "yamllint not on PATH; YAML parse checks skipped"
  fi
  # A v3 sandbox only gets an SSH agent when a kit asks for it. Keep the
  # request optional (sandboxes start without a host agent) and bounded to
  # git commit signing and GitHub logins; widening it is a permission change.
  # Each bound is a unique literal line in the descriptor, so fixed-string
  # rg matches are enough; -F keeps the patterns and labels readable.
  if command -v rg >/dev/null 2>&1; then
    t "descriptor requests the SSH agent capability" \
      rg -qF 'type: com.docker.sandbox/ssh-agent@1' "$KIT/opencode-config.yaml"
    for bound in 'phase: [runtime]' 'unrestricted: false' 'sign: [git]' 'authenticate: [git@github.com]'; do
      t "ssh-agent bound kept: $bound" rg -qF "$bound" "$KIT/opencode-config.yaml"
    done
  else
    skip "rg not on PATH; ssh-agent capability checks skipped"
  fi
  t "descriptor declares v3 syntax line" grep -q '^# syntax=docker/sandbox-kit:3' "$KIT/opencode-config.yaml"
  t "descriptor is a mixin" grep -q '^kind: mixin' "$KIT/opencode-config.yaml"
  t "descriptor names its dockerfile" grep -q 'dockerfile: ./opencode-config.dockerfile' "$KIT/opencode-config.yaml"
  t "lifecycle hook builds the activationPackage" \
    grep -q 'activationPackage' "$KIT/opencode-config.yaml"
  t "lifecycle hook selects the arch-matching homeConfiguration" \
    grep -q 'homeConfigurations."agent@sandbox"' "$KIT/opencode-config.yaml"
  t "lifecycle hook runs activate" grep -q '/activate' "$KIT/opencode-config.yaml"
  t "lifecycle hook exports USER for the HM activation check" \
    grep -q 'export USER' "$KIT/opencode-config.yaml"
  t "lifecycle hook runs as the agent user" grep -q 'user: agent' "$KIT/opencode-config.yaml"
  t "lifecycle hands the root-owned home directory to the agent" \
    grep -q 'chown agent:agent /home/agent' "$KIT/opencode-config.yaml"
  for domain in channels.nixos.org releases.nixos.org cache.nixos.org tarballs.nixos.org pkgs.superlogical.com proxy.golang.org; do
    t "egress allows $domain" grep -q "$domain" "$KIT/opencode-config.yaml"
  done
  t "agent-context inlines the guidance content" grep -q 'content: |' "$KIT/opencode-config.yaml"

  local df="$KIT/opencode-config.dockerfile"
  t "dockerfile declares BuildKit syntax" grep -q '^# syntax=docker/dockerfile:1' "$df"
  t "installer version pinned" grep -q '^ARG NIX_INSTALLER_VERSION=2.35.4' "$df"
  t "installer checksum verified against SHA256SUMS" grep -q 'sha256sum -c' "$df"
  t "installer runs with --init none" grep -q -- '--init none' "$df"
  t "store handed to the agent uid" grep -q 'chown -R 1000:1000 /nix' "$df"
  t "build asserts the default profile layout" grep -q 'test -x /nix/var/nix/profiles/default/bin/nix' "$df"
  t "nix.conf empties build users" grep -q "'build-users-group ='" "$df"
  t "nix.conf enables the user-namespace build sandbox" grep -q "'sandbox = true'" "$df"
  t "nix.conf enables flakes" grep -q 'experimental-features = nix-command flakes' "$df"
  t "ENV PATH covers the nix default profile" \
    grep -q 'PATH="/home/agent/.nix-profile/bin:/nix/var/nix/profiles/default/bin' "$df"
  # Every plain COPY source must exist in the kit dir (the build context).
  while IFS= read -r src; do
    t "COPY source exists in context: $src" test -e "$KIT/$src"
  done < <(grep -E '^COPY [^-]' "$df" | awk '{print $2}' | sort -u)
  t "overlay copies the nix store" grep -q 'COPY --from=nix /nix /nix' "$df"
  t "overlay copies /etc/nix/nix.conf only" grep -q 'COPY --from=nix /etc/nix/nix.conf /etc/nix/nix.conf' "$df"

  section "layer 0: sbxenv.yaml"
  te "user defaults select the opencode agent" "opencode" \
    "$(grep -E '^agent:' "$SBXENV" | awk '{print $2}')"
  te "user defaults point at the repo kit" "$KIT" \
    "$(grep -E '^  - /Users' "$SBXENV" | awk '{print $2}')"
  t "github secret resolved from gh" grep -q 'command: gh auth token' "$SBXENV"
  t "superlogical MCP registered" grep -q 'superlogical' "$SBXENV"

  section "layer 0: flake wiring"
  t "buildSandboxAgent defined" grep -q 'buildSandboxAgent =' "$ROOT/flake.nix"
  t "agent@sandbox homeConfiguration (aarch64)" \
    grep -q '"agent@sandbox" = buildSandboxAgent "aarch64-linux"' "$ROOT/flake.nix"
  t "agent@sandbox-x86_64 homeConfiguration" \
    grep -q '"agent@sandbox-x86_64" = buildSandboxAgent "x86_64-linux"' "$ROOT/flake.nix"
  t "builder uses nix/sandbox-agent.nix" \
    grep -q 'modules = \[ ./nix/sandbox-agent.nix \]' "$ROOT/flake.nix"
  # devShells (and formatter) are generated with `forAllSystems systems`. The
  # sandbox is aarch64-linux on Apple Silicon, so `nix develop` on this flake
  # only works there when that system is listed; layer 3 proves the result.
  t "systems includes the sandbox arch (devShells for aarch64-linux)" \
    awk '/^ *systems = \[/{f = 1} f && /"aarch64-linux"/{found = 1} f && /\]/{exit} END{exit !found}' \
    "$ROOT/flake.nix"
  # Flakes only see git-tracked files; an untracked referenced module is an
  # instant eval failure with a confusing trace.
  t "sandbox-agent.nix is git-tracked" \
    git -C "$ROOT" ls-files --error-unmatch -- nix/sandbox-agent.nix
  while IFS= read -r untracked; do
    warn "untracked file under nix/ or static/ breaks eval if referenced: $untracked"
  done < <(git -C "$ROOT" status --porcelain -- nix static | awk '$1 == "??" {print $2}')

  section "layer 0: nix/sandbox-agent.nix"
  t "module exists" test -f "$MODULE"
  while IFS= read -r imp; do
    t "import exists: $imp" test -f "$ROOT/nix/$imp"
  done < <(grep -oE '\./[a-z-]+\.nix' "$MODULE" | sort -u)
  while IFS= read -r p; do
    t "static path exists: $p" test -e "$ROOT/nix/$p"
  done < <(grep -oE '\.\./static/[A-Za-z0-9._/-]+' "$MODULE" | sort -u)
  te "agent username" "agent" \
    "$(grep -A1 'username =' "$MODULE" | grep -oE '"[a-z]+"' | tr -d '"')"
  t "home is /home/agent" grep -q 'homeDirectory = "/home/agent"' "$MODULE"
  t "home-manager available in-sandbox" grep -q 'home-manager.enable = true' "$MODULE"
  t "opencode cli settings wired" grep -q 'cli = {' "$MODULE"
  t "cli theme is catppuccin-frappe" grep -q 'catppuccin-frappe' "$MODULE"
  te "agent definitions count" "5" "$(grep -c 'static/agents/' "$MODULE")"
  # The volatile opencode.json is baked by the kit; the module must not
  # manage it (hasSettings would make HM write opencode.json).
  tn "module does not set programs.opencode.settings" grep -E '^\s*settings\s*=' "$MODULE"
  # AGENTS.md is composed by the kit's agent-context capability.
  tn "module does not set opencode context" grep -E '^\s*context\s*=' "$MODULE"
  t "git credentials go through gh" grep -q '"!gh auth git-credential"' "$MODULE"
  t "git credential manager disabled in-sandbox" grep -q 'helper = lib.mkForce ""' "$MODULE"
  t "LSP servers included" grep -q 'lua-language-server' "$MODULE"
  t "fish package present" grep -qE '^\s+fish$' "$MODULE"

  section "layer 0: removed host plumbing"
  tn "nix/opencode.nix is gone" test -e "$ROOT/nix/opencode.nix"
  tn "nix/dev-agents.nix is gone" test -e "$ROOT/nix/dev-agents.nix"
  tn "Schooner rcd.nix no longer imports opencode.nix" \
    grep -q 'opencode.nix' "$ROOT/nix/hosts/Schooner/rcd.nix"
  t "darwin.nix taps docker/tap" \
    grep -q 'name = "docker/tap"' "$ROOT/nix/hosts/Schooner/darwin.nix"
  t "darwin.nix casks the tap-qualified sbx cask" \
    grep -q '"docker/tap/sbx"' "$ROOT/nix/hosts/Schooner/darwin.nix"
  tn "rcd.nix no longer packages docker-sbx (brew installs it)" \
    grep -q 'docker-sbx' "$ROOT/nix/hosts/Schooner/rcd.nix"
  t "Schooner rcd.nix deploys .sbxenv.yaml" \
    grep -q 'file."\.sbxenv\.yaml"' "$ROOT/nix/hosts/Schooner/rcd.nix"
  if grep -q 'nix/opencode.nix' "$ROOT/AGENTS.md" 2>/dev/null; then
    warn "root AGENTS.md still references the deleted nix/opencode.nix (your edit to make)"
  fi
}

# ---------------------------------------------------------------------------
# Layer 1: real flake build
# ---------------------------------------------------------------------------
layer1() {
  section "layer 1: build homeConfigurations.\"agent@sandbox\".activationPackage"
  if ! command -v nix >/dev/null 2>&1; then
    skip "nix: nix not on PATH"; return
  fi
  local start elapsed out log
  start=$(date +%s)
  if out=$(nix build --no-link --print-out-paths \
      '.#homeConfigurations."agent@sandbox".activationPackage' 2>&1); then
    elapsed=$(( $(date +%s) - start ))
    ok "activationPackage built in ${elapsed}s: $(echo "$out" | tail -1)"
  else
    log="$(mktemp)"
    echo "$out" > "$log"
    bad "activationPackage build failed (last 40 lines below; full log: $log)"
    echo "$out" | tail -40 | sed 's/^/       /'
  fi
}

# ---------------------------------------------------------------------------
# Layer 2: sbx env plan smoke test
# ---------------------------------------------------------------------------
mk_temp_env() {
  # $1 = env dir; writes a project flake + sbxenv.yaml pointing at the repo kit
  local dir="$1"
  mkdir -p "$dir/project"
  cat > "$dir/project/flake.nix" <<'EOF'
{
  description = "throwaway project for sbx kit tests";
  inputs.nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
  outputs = { self, nixpkgs }:
    let systems = [ "x86_64-linux" "aarch64-linux" ];
        forAll = nixpkgs.lib.genAttrs systems;
    in {
      devShells = forAll (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in { default = pkgs.mkShell { buildInputs = [ pkgs.hello ]; }; });
    };
}
EOF
  cat > "$dir/sbxenv.yaml" <<EOF
schemaVersion: "1"
name: sbx-kit-test
agent: opencode
workspace: ./project

kits:
  - $KIT

secrets:
  github:
    command: gh auth token
EOF
}

layer2() {
  section "layer 2: sbx env plan smoke test"
  if ! command -v sbx >/dev/null 2>&1; then
    skip "sbx not on PATH (run: nh home switch . then sbx login)"; return
  fi
  local tmp; tmp="$(mktemp -d)"
  mk_temp_env "$tmp"
  local out
  if out=$(cd "$tmp" && sbx env plan 2>&1); then
    ok "sbx env plan succeeds"
    if echo "$out" | grep -q 'opencode-config'; then
      ok "plan resolves the opencode-config kit"
    else
      warn "plan output does not mention opencode-config (inspect manually)"
    fi
  else
    bad "sbx env plan failed (first lines below)"
    echo "$out" | head -15 | sed 's/^/       /'
    warn "if this is an auth error: sbx login, then re-run"
  fi
  rm -rf "$tmp"
}

# ---------------------------------------------------------------------------
# Layer 3: end-to-end sandbox
# ---------------------------------------------------------------------------
sbx_exec() {
  # $1 = env file, rest = command; prints stdout, returns sbx's exit code
  local envfile="$1"; shift
  sbx env exec "$envfile" -- "$@"
}

layer3() {
  section "layer 3: end-to-end sandbox"
  if ! command -v sbx >/dev/null 2>&1; then
    skip "e2e: sbx not on PATH (run: nh home switch . then sbx login)"; return
  fi
  local tmp; tmp="$(mktemp -d)"
  mk_temp_env "$tmp"
  local envfile="$tmp/sbxenv.yaml"

  echo "  ..   creating throwaway sandbox (kit build + Home Manager activation; minutes)"
  local create_log
  create_log="$(mktemp)"
  if ! sbx env create --force "$envfile" >"$create_log" 2>&1; then
    bad "sbx env create failed (last 30 lines below; full log: $create_log)"
    tail -30 "$create_log" | sed 's/^/       /'
    warn "throwaway env kept for debugging: $envfile"
    warn "clean up after fixing: sbx env rm --force $envfile && rm -rf $tmp"
    return
  fi
  rm -f "$create_log"
  ok "sandbox created (kit image built, lifecycle hooks ran)"

  t "HM tools on PATH" sbx_exec "$envfile" bash -lc \
    'for c in fish gh nu just jq rg fd fzf bat eza nil lua-language-server home-manager nixfmt nix; do command -v "$c" >/dev/null || exit 1; done'
  t "baked opencode.json present" sbx_exec "$envfile" bash -lc \
    'test -f ~/.config/opencode/opencode.json'
  t "opencode shell is fish" sbx_exec "$envfile" bash -lc \
    'test "$(jq -r .shell ~/.config/opencode/opencode.json)" = fish'
  t "gateway boot merge rewrote opencode.json" sbx_exec "$envfile" bash -lc \
    'jq -e ".mcp[\"mcp-gateway\"]" ~/.config/opencode/opencode.json >/dev/null'
  t "default model survives the gateway merge" sbx_exec "$envfile" bash -lc \
    'test "$(jq -r .model ~/.config/opencode/opencode.json)" = "opencode-go/glm-5.3"'
  t "provider policies survive the gateway merge" sbx_exec "$envfile" bash -lc \
    'jq -e ".policies == [{\"action\":\"provider.use\",\"resource\":\"*\",\"effect\":\"deny\"},{\"action\":\"provider.use\",\"resource\":\"opencode-go\",\"effect\":\"allow\"}]" ~/.config/opencode/opencode.json >/dev/null'
  t "five agent definitions from the flake" sbx_exec "$envfile" bash -lc \
    'test "$(ls ~/.config/opencode/agents/ | wc -l)" = 5'
  t "kit guidance staged for the agent" sbx_exec "$envfile" bash -lc \
    'grep -q "Global OpenCode Guidance" ~/.config/opencode/kits-agent-context/opencode-config.md'
  t "git authenticates through gh" sbx_exec "$envfile" bash -lc \
    'test "$(git config --get credential.https://github.com.helper)" = "!gh auth git-credential"'
  t "project devShell via nix develop" sbx_exec "$envfile" bash -lc \
    'nix develop --command bash -c "command -v hello"'

  # The repo's own devShell: layer 0 only checks that `systems` names the
  # sandbox arch; this proves the flake on main really provides it. It pulls
  # the whole toolchain, so the first run is slow.
  t "repo flake devShell on the sandbox arch (needs this fix on main)" sbx_exec "$envfile" bash -lc \
    'nix develop github:AtomicMegaNerd/dotfiles --command bash -c "command -v gcc >/dev/null"'

  # Shared skills: the host store is linked read-only into the agent's skills
  # directory, so every skill `sbx skills ls` reports must be visible there.
  local host_skills sandbox_skills s missing=""
  host_skills="$(sbx skills ls -q 2>/dev/null | grep -E '^[A-Za-z0-9._-]+$')"
  sandbox_skills="$(sbx_exec "$envfile" bash -lc 'ls ~/.config/opencode/skills' 2>/dev/null)"
  if [ -z "$host_skills" ]; then
    warn "shared skills store is empty (run: sbx skills import, then restart the sandbox)"
  else
    for s in $host_skills; do
      echo "$sandbox_skills" | grep -qx -- "$s" || missing="$missing $s"
    done
    te "shared skills mounted in the sandbox" "" "$missing"
  fi

  # The kit's ssh-agent@1 entry is optional: the host decides whether an
  # agent is forwarded (ssh.agentSocketPath, or the client's SSH_AUTH_SOCK).
  # When one is, it must answer; when none is, say how to turn it on.
  if sbx_exec "$envfile" bash -lc 'test -n "${SSH_AUTH_SOCK:-}"' >/dev/null 2>&1; then
    t "forwarded SSH agent lists identities" sbx_exec "$envfile" bash -lc \
      'ssh-add -L 2>/dev/null | grep -q "^ssh-"'
  else
    warn "no SSH agent forwarded (host: sbx settings set ssh.agentSocketPath ...; sbx daemon restart)"
  fi

  echo "  ..   removing throwaway sandbox"
  if sbx env rm --force "$envfile" >/dev/null 2>&1; then
    ok "sandbox removed"
  else
    warn "sbx env rm failed; remove manually: sbx env rm --force $envfile"
  fi
  rm -rf "$tmp"
}

# ---------------------------------------------------------------------------
main() {
  RUN_NIX=0; RUN_E2E=0
  for arg in "$@"; do
    case "$arg" in
      --nix) RUN_NIX=1 ;;
      --e2e) RUN_E2E=1 ;;
      *) echo "unknown flag: $arg" >&2; exit 2 ;;
    esac
  done

  layer0
  [ "$RUN_NIX" = 1 ] && layer1
  layer2
  [ "$RUN_E2E" = 1 ] && layer3

  printf '\n== summary: %d passed, %d failed, %d skipped, %d warnings\n' \
    "$PASS" "$FAIL" "$SKIP" "$WARN"
  [ "$FAIL" -gt 0 ] && exit 1
  exit 0
}
main "$@"
