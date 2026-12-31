# Home Manager module: OpenCode and the notes command, using the models and
# notes served by strix. Standalone, so it can be copied to any NixOS machine
# with Home Manager:
#
#   home-manager.users.<you>.imports = [ ./strix-client.nix ];
#
# Put two keys on that machine, readable only by you (chmod 600). On strix they
# are /run/secrets/lemonade_api_key and /run/secrets/cognee_default_password:
#
#   ~/.config/strix/lemonade-key
#   ~/.config/strix/cognee-password
#
# OpenCode downloads the reviewer plugin from npm on first start.
#
# strix's Lemonade (port 8000) and cognee (port 8300) speak plain HTTP. The
# default host is its Tailscale name, which encrypts the traffic; over the LAN
# prompts, code and keys are readable to others on that network.
#
# OpenCode: shell commands run in a bubblewrap sandbox. Commands that no rule
# below allows or denies are judged by d3-flash, a decision model on strix's GPU:
# about 35 s each. It asks when unsure. Of 158 test cases it approved none it
# should not have; gpt-oss-sg-20b-FLM on the NPU approved 4 of 7 dangerous ones
# in a smaller run.
#
# The sandbox has no network. To allow it for one session:
#   OPENCODE_SANDBOX_NET=1 opencode --standalone
#
# Notes (stored in cognee on strix, shared by every machine):
#   notes add FILE...     store files; indexing continues in the background
#   notes find "words"    matching passages (embeddings only)
#   notes ask "question"  answer written by Qwen4 from the stored notes
#   notes status          whether indexing is running, done or failed
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.strix-client;
  opencode = config.programs.opencode.package;
  lemonade = "http://${cfg.host}:8000/v1";

  rule = action: effect: resource: { inherit action effect resource; };
  rules = action: effect: map (rule action effect);

  reviewModel = "vllm-d3-flash-GGUF";

  # OpenCode checks permissions on the raw command, then runs it with this shell.
  # Sandbox plugins rewrite the command before the check, so deny rules stop
  # matching, and they miss automations. If bwrap fails, nothing runs.
  # Must be named bash: OpenCode picks its command parser by the shell's name.
  sandboxShell = pkgs.writeShellScriptBin "bash" ''
    set -eu
    dir=$(pwd -P)
    root=$(${pkgs.git}/bin/git -C "$dir" rev-parse --show-toplevel 2>/dev/null || echo "$dir")
    if [ "$root" = / ] || [[ "$HOME/" == "$root/"* ]]; then
      echo "sandbox: refusing to make $root writable, start OpenCode in a project folder" >&2
      exit 126
    fi

    # /run and the home folder start empty: that hides sops secrets, the docker
    # and D-Bus sockets, SSH and age keys, browser profiles and OpenCode's config.
    args=(
      --die-with-parent --unshare-pid --unshare-ipc
      --ro-bind / / --dev /dev --proc /proc --tmpfs /tmp
      --tmpfs /run
      --ro-bind-try /run/current-system /run/current-system
      --ro-bind-try /run/opengl-driver /run/opengl-driver
      --ro-bind-try /run/nscd /run/nscd
      --tmpfs "$HOME"
      --ro-bind-try "$HOME/.config/git" "$HOME/.config/git"
      --bind "$root" "$root"
    )
    # Files that would later run outside the sandbox, as you.
    for f in .git/hooks .git/config .envrc .opencode opencode.json opencode.jsonc; do
      if [ -e "$root/$f" ]; then args+=(--ro-bind "$root/$f" "$root/$f"); fi
    done
    if [ "''${OPENCODE_SANDBOX_NET:-0}" = 1 ]; then
      args+=(--ro-bind-try /run/systemd/resolve /run/systemd/resolve)
    else
      args+=(--unshare-net)
    fi
    exec ${pkgs.bubblewrap}/bin/bwrap "''${args[@]}" --chdir "$dir" ${pkgs.bashInteractive}/bin/bash "$@"
  '';

  # OpenCode's file tools run outside the sandbox, so these need rules too.
  secretPaths = [
    "/run/secrets*"
    "~/.config/sops/*"
    "~/.ssh/*"
    "~/.claude/*"
    cfg.lemonadeKeyFile
    cfg.cogneePasswordFile
  ];
  # Editing these could run code outside the sandbox later.
  trustedFiles = [
    ".git/*"
    ".envrc"
    ".opencode/*"
    "opencode.json*"
  ];

  # Uses the plugin's built-in policy, which is what the tests above ran with.
  reviewer = {
    model = "lemonade/${reviewModel}";
    # Address and key come from providers.lemonade below.
    systemOneProvider = {
      providerID = "lemonade";
      modelIDs = [ reviewModel ];
    }
    # The plugin refuses plain HTTP to another machine unless told otherwise.
    // lib.optionalAttrs (
      !lib.elem cfg.host [
        "127.0.0.1"
        "localhost"
      ]
    ) { allowInsecureHTTP = true; };
    timeoutMs = 180000;
    enforcementMode = "enforce";
    escalationMode = "manual";
    # The model rereads the whole prompt for each of 15 questions, so keep it short.
    maxContextChars = 8000;
    maxPartChars = 2000;
    maxEnrichmentChars = 4000;
    maxIntentChars = 4000;
  };

  notes = pkgs.writeShellApplication {
    name = "notes";
    runtimeInputs = [
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      url=''${COGNEE_URL:-http://${cfg.host}:8300}/api/v1
      password=''${COGNEE_PASSWORD_FILE:-${
        lib.replaceStrings [ "~/" ] [ "$HOME/" ] cfg.cogneePasswordFile
      }}
      usage() { echo "usage: notes add FILE... | find WORDS | ask QUESTION | status" >&2; exit 2; }
      [ $# -ge 2 ] || [ "''${1:-}" = status ] || usage
      cmd=$1
      shift

      # curl reads the password from its file and the token from stdin, so neither
      # shows up in the process list. A copied password file may end in a newline.
      token=$(tr -d '\r\n' <"$password" | curl -fsS "$url/auth/login" \
        --data-urlencode username=default_user@example.com --data-urlencode password@- | jq -er .access_token)
      api() { printf 'Authorization: Bearer %s\n' "$token" | curl -sS --fail-with-body -H @- "$@"; }
      search() { # TYPE QUERY JQ_FILTER
        local out
        out=$(jq -n --arg q "$2" --arg t "$1" '{searchType: $t, query: $q, topK: 5, datasets: ["notes"]}' |
          curl -sS --fail-with-body -H "Content-Type: application/json" -H @<(printf 'Authorization: Bearer %s\n' "$token") -d @- "$url/search") ||
          { jq -r '.detail? // .error? // .' <<<"$out" >&2 || true; exit 1; }
        jq -r "$3" <<<"$out"
      }

      case $cmd in
        add)
          for f in "$@"; do
            [ -r "$f" ] || { echo "notes: cannot read $f" >&2; exit 1; }
            path=''${f//\\/\\\\}
            path=''${path//\"/\\\"}
            api -F "data=@\"$path\"" -F datasetName=notes -F run_in_background=true "$url/remember" >/dev/null
            echo "added $f"
          done
          ;;
        find) search CHUNKS "$*" '.[].search_result[] | "== \(.document_name)\n\(.text)\n"' ;;
        ask) search GRAPH_COMPLETION "$*" '.[].search_result | if type == "array" then .[] else . end' ;;
        status) # adding any file again retries after a failure
          id=$(api "$url/datasets" | jq -r '.[] | select(.name == "notes") | .id')
          [ -n "$id" ] || { echo "no notes yet"; exit; }
          api "$url/datasets/status?dataset=$id" | jq -r '.[] | tostring | ltrimstr("DATASET_PROCESSING_") | ascii_downcase'
          ;;
        *) usage ;;
      esac
    '';
  };
in
{
  options.programs.strix-client = {
    host = lib.mkOption {
      type = lib.types.str;
      default = "strix";
      description = "Host name or address of the machine running Lemonade and cognee.";
    };
    lemonadeKeyFile = lib.mkOption {
      type = lib.types.str;
      default = "~/.config/strix/lemonade-key";
      description = "File on this machine holding Lemonade's API key. Kept as text, never copied to the Nix store.";
    };
    cogneePasswordFile = lib.mkOption {
      type = lib.types.str;
      default = "~/.config/strix/cognee-password";
      description = "File on this machine holding cognee's password. Kept as text, never copied to the Nix store.";
    };
  };

  config.assertions = [
    {
      assertion = opencode == null || lib.versionAtLeast (lib.getVersion opencode) "2.3.0";
      message = "strix-client.nix was tested with OpenCode 2.3.0 and 2.7.0, not ${lib.getVersion opencode}. Set programs.opencode.package to a newer one.";
    }
  ];

  config.home.packages = [ notes ];

  config.programs.opencode = {
    enable = true;
    context = ''
      Shell commands run in a sandbox. Only the project folder is writable. There is no network, the home folder is empty, and /tmp is wiped after every command.
      If a command is refused or the sandbox blocks it, stop and tell the user. Do not look for another way to run it.
    '';

    settings = {
      model = "lemonade/Qwen4-35B-A3B-Uncensored-GGUF-Q8_0";

      # On the NPU, so naming a session doesn't take Qwen4's only slot. OpenCode
      # falls back to the main model if this one fails.
      agents.title.model = "lemonade/llama3.2-1b-FLM";

      # Local models only: OpenCode also offers free cloud models by default.
      policies = [
        (rule "provider.use" "deny" "*")
        (rule "provider.use" "allow" "lemonade")
      ];

      providers.lemonade = {
        name = "Lemonade";
        package = "@opencode/ai/providers/openai-compatible";
        settings = {
          baseURL = lemonade;
          apiKey = "{file:${cfg.lemonadeKeyFile}}";
        };
        models = {
          "Qwen4-35B-A3B-Uncensored-GGUF-Q8_0" = {
            capabilities = {
              tools = true;
              input = [
                "text"
                "image"
              ];
              output = [ "text" ];
            };
            # Lemonade loads it with 1M; compact earlier, long prompts are slow.
            limit = {
              context = 262144;
              output = 32768;
            };
          };
          "llama3.2-1b-FLM" = {
            capabilities = {
              tools = false;
              input = [ "text" ];
              output = [ "text" ];
            };
            # The size Lemonade loads it with.
            limit = {
              context = 8192;
              output = 1024;
            };
          };
        };
      };

      shell = "${sandboxShell}/bin/bash";

      plugins = [ { package = "@noppu-labs/opencode-permission-reviewer@3.13.0"; } ];

      # The last matching rule wins.
      permissions = [
        (rule "shell" "ask" "*")
        (rule "external_directory" "ask" "*")
        (rule "external_directory" "allow" "/nix/store/*")
      ]
      # Safe without a review because of the sandbox: project-only, no network.
      # A trailing " *" also matches the command without arguments.
      ++ rules "shell" "allow" [
        "git status *"
        "git diff *"
        "git log *"
        "git show *"
        "jj status *"
        "jj log *"
        "jj diff *"
        "jj show *"
        "ls *"
        "rg *"
        "grep *"
        "cat *"
        "head *"
        "tail *"
        "wc *"
        "nix eval *"
        "cargo check *"
        "cargo build *"
        "cargo test *"
        "npm test *"
        "pytest *"
      ]
      ++ rules "shell" "deny" [
        "sudo *"
        "jj commit *"
        "jj new *"
        "jj edit *"
        "jj describe *"
        "jj git push *"
        "git commit *"
        "git push *"
        "git reset --hard *"
        "git clean *"
        "nixos-rebuild *"
        "docker *"
        "npm publish *"
        "cargo publish *"
      ]
      ++ rules "read" "deny" secretPaths
      ++ rules "edit" "deny" (secretPaths ++ trustedFiles);
    };
  };

  # A real file, not a link into the store: the reviewer plugin refuses to open
  # symlinks. Changes made in its menu are overwritten on each activation.
  config.home.activation.opencodePermissionReviewer = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -Dm600 ${pkgs.writeText "permission-reviewer.json" (builtins.toJSON reviewer)} \
      "$HOME/.config/opencode/permission-reviewer.jsonc"
  '';
}
