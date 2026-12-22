{ config, pkgs, lib, ... }:

let
  ghGuard = pkgs.writeShellScriptBin "gh" ''
    args=("$@")
    command_name=""
    subcommand=""
    repo="''${GH_REPO:-}"
    help=false
    positional=false

    # Cobra discovers commands before parsing leaf flags. Unknown parent flags
    # consume a following word, even when the leaf later treats them as booleans.
    skip=false
    flag_args=("$@")
    for index in "''${!args[@]}"; do
      arg="''${args[index]}"
      if [[ "$skip" == true ]]; then skip=false; continue; fi
      case "$arg" in
        --) break ;;
        --help|--version|--*=*) continue ;;
        --*|-?) skip=true; continue ;;
        -*|"") continue ;;
      esac
      unset 'flag_args[index]'
      if [[ -z "$command_name" ]]; then
        command_name="$arg"
      else
        subcommand="$arg"
        break
      fi
    done

    # Cobra removes the command words before a cluster can consume flag values.
    set -- "''${flag_args[@]}"
    # Parse value-taking flags so notes/titles cannot be mistaken for repo flags.
    while (( $# )); do
      if [[ "$positional" == false ]]; then
        case "$1" in
          --) positional=true; shift; continue ;;
          --repo)
            repo="''${2:-}"
            shift
            if (( $# )); then shift; fi
            continue ;;
          --repo=*) repo="''${1#*=}"; shift; continue ;;
          --discussion-category|--notes|--notes-file|--notes-start-tag|--target|--title|--tag)
            shift
            if (( $# )); then shift; fi
            continue ;;
          --help|--help=true|--help=True|--help=TRUE|--help=t|--help=T|--help=1)
            help=true; shift; continue ;;
          --help=*) help=false; shift; continue ;;
          --*) shift; continue ;;
          -?*)
            flags="''${1#-}"
            shift
            # gh accepts shorthand clusters, e.g. -dRowner/repo and -ntitle.
            while [[ -n "$flags" ]]; do
              flag="''${flags:0:1}"
              flags="''${flags:1}"
              case "$flag" in
                h) exec ${pkgs.unstable.gh}/bin/gh "''${args[@]}" ;;
                R|n|F|t)
                  if [[ -n "$flags" ]]; then
                    value="''${flags#=}"
                  else
                    value="''${1:-}"
                    if (( $# )); then shift; fi
                  fi
                  if [[ "$flag" == R ]]; then repo="$value"; fi
                  break ;;
                *)
                  # A boolean's explicit value consumes the rest of the cluster.
                  if [[ "$flags" == =* ]]; then break; fi ;;
              esac
            done
            continue ;;
        esac
      fi
      shift
    done
    repo="''${repo:-''${GH_REPO:-}}"

    case "$command_name/$subcommand" in
      release/create|release/new|release/edit|release/delete|release/upload|release/delete-asset)
        if [[ "$help" != true ]]; then
          # Block explicit protected targets offline, including URL/host forms.
          shopt -s nocasematch
          if [[ "$repo" == Atlas-Design/* || "$repo" == */Atlas-Design/* ]]; then
            printf 'gh: release changes are blocked for Atlas-Design repositories (%s).\n' "$repo" >&2
            exit 1
          fi

          target=()
          if [[ -n "$repo" ]]; then target=("$repo"); fi
          if ! resolved=$(${pkgs.unstable.gh}/bin/gh repo view "''${target[@]}" --json nameWithOwner --jq .nameWithOwner) || [[ "$resolved" != */* ]]; then
            printf 'gh: refusing release change because the repository could not be resolved.\n' >&2
            exit 1
          fi
          if [[ "$resolved" == Atlas-Design/* ]]; then
            printf 'gh: release changes are blocked for Atlas-Design repositories (%s).\n' "$resolved" >&2
            exit 1
          fi
        fi ;;
    esac

    exec ${pkgs.unstable.gh}/bin/gh "''${args[@]}"
  '';
  gh = pkgs.symlinkJoin {
    name = "gh-guarded";
    # Keep upstream man pages and completions, but expose only the guarded CLI.
    paths = [ ghGuard pkgs.unstable.gh ];
    meta.mainProgram = "gh";
  };
  nwgPowerMenu = pkgs.writeShellScriptBin "nwg-power-menu" ''
    exec ${pkgs.nwg-bar}/bin/nwg-bar \
      -t ${pkgs.nwg-bar}/share/nwg-bar/bar.json \
      -s ${pkgs.nwg-bar}/share/nwg-bar/style.css \
      "$@"
  '';
in
{

  home.username = "gio";
  home.homeDirectory = "/home/gio";

  home.stateVersion = "25.05";

  programs = {
    home-manager.enable = true;
    yazi = {
      enable = true; # terminal file manager
      shellWrapperName = "yy";
    };
    btop.enable = true; # TUI for resource usage monitoring
    bat.enable = true; # cat with syntax highlighting
    starship.enable = true;
  };

  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    # Reapply on every shell startup: exec zsh inherits Home Manager's
    # session-variable guards and otherwise skips settings added by a rebuild.
    envExtra = ''
      export OPENCODE_DB=${lib.escapeShellArg config.home.sessionVariables.OPENCODE_DB}
    '';

    shellAliases = {
      ll = "ls -l";
      vim = "nvim";

      # Git Aliases
      ga = "git add";
      gc = "git commit";
      gp = "git push --set-upstream origin HEAD";
      gx = "git checkout";
      gg = "git pull"; 

      # cat
      bat = "bat --style=numbers --color=always -P";

      # Kubernetes
      k = "kubectl";
      kcurl = "k run tmp --restart=Never --rm -i --image=nginx:alpine -- curl -m 5";

      # Other Aliases
      ld = "lazydocker";
      docker-clean = "docker container prune -f && docker image prune -f && docker network prune -f && docker volume prune -f";
      cr = "cargo run";
      battery = "upower -i /org/freedesktop/UPower/devices/battery_BAT1";
      y = "yazi";
      zc = "zellij --layout compact";
      zs = "zellij --layout split";
      zj = "zellij attach --create main";
      oc = "${pkgs.bash}/bin/bash ${config.xdg.configHome}/zellij/scripts/opencode.sh";
      ocw = "${pkgs.bash}/bin/bash ${config.xdg.configHome}/zellij/scripts/opencode.sh \"$PWD\"";
    };

    history = {
      size = 10000;
      path = "${config.xdg.dataHome}/zsh/zsh_history";
    };

    oh-my-zsh = {
      enable = true;
      plugins = [ ];
      theme = "clean"; # agnoster, amuse, arrow, clean
    };

    initContent = ''
      # --- Start: Custom Terminal Title ---

      export DISABLE_AUTO_TITLE="true"

      set_term_title() {
        local my_emoji="🥱" # 🫥 👾 🥱
        print -Pn "\e]0;''${my_emoji}\a"
      }

      autoload -Uz add-zsh-hook
      add-zsh-hook precmd set_term_title

      # --- End: Custom Terminal Title ---

      # https://github.com/alacritty/alacritty/issues/1408#issuecomment-467970836
      bindkey "^[[1;3C" forward-word
      bindkey "^[[1;3D" backward-word

      # ripgrep + fzf
      ff() {
        if [ "$#" -eq 0 ]; then
          fzf --preview 'bat --style=numbers --color=always {}'
          return
        fi
        rg --files-with-matches --no-messages --hidden "$1" --glob "!.git/*" \
          | fzf --preview "bat --style=numbers --color=always {} | rg --passthru --color=always --colors 'match:bg:yellow' --colors 'match:fg:black' --ignore-case '$1'"
      }

      # ripgrep + fzf -> helix
      fh() {
        if [ "$#" -eq 0 ]; then
          rg --files --hidden --glob "!.git/*" \
            | fzf --preview 'bat --style=numbers --color=always {}' \
            | xargs -r hx
          return
        fi
        rg --files-with-matches --no-messages --hidden "$1" --glob "!.git/*" \
          | fzf --preview "bat --style=numbers --color=always {} | rg --passthru --color=always --colors 'match:bg:yellow' --colors 'match:fg:black' --ignore-case '$1'" \
          | xargs -r hx
      }

      # Environment variables
      export do="--dry-run=client -o yaml"
      export now="--force --grace-period 0"

      # Source kubectl completion script
      source <(kubectl completion zsh)

      # Worktrunk needs a shell wrapper so `wt switch` can cd in this shell.
      export WORKTRUNK_BIN="${pkgs.unstable.worktrunk}/bin/wt"
      eval "$("$WORKTRUNK_BIN" config shell init zsh)"

      ${builtins.readFile ../dotfiles/kubeconfig.zsh}
    '';
  };

  # ls replacement
  programs.eza.enable = true;
  programs.eza.enableZshIntegration = true;

  programs.git = {
    enable = true;
    settings = {
      alias = {
        pu = "push";
        co = "checkout";
        cm = "commit";
      };
      user = {
        email = "giordano2407@gmail.com";
        name = "gio";
      };
    };
  };

  # a 'post-modern' text editor
  programs.helix = {
    enable = true;
    defaultEditor = true;
    package = pkgs.unstable.helix;
  };

  # a modern tmux
  programs.zellij = {
    enable = true;
    enableZshIntegration = false;
  };

  # a better 'cd'
  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
  };

  # a fuzzy finder
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  # a recursive search tool
  programs.ripgrep = {
    enable = true;
  };

  # Keep the existing session database for v2's built-in history migration.
  home.sessionVariables.OPENCODE_DB = "opencode-stable.db";

  programs.opencode = {
    enable = true;
    package = pkgs.opencode;
    context = ''
      Use Git alone for checkpoints and recovery. In your own Git worktree,
      unless the user or repository directs otherwise, commit periodically
      at coherent, tested milestones and before handoff. Inspect status and
      review the diff first. Stage and commit only your task's files or hunks;
      preserve unrelated changes, including staged work. If ownership is
      unclear, leave the changes uncommitted and report why. Do not push or
      rewrite history unless explicitly requested.
    '';
    settings = {
      "$schema" = "https://opencode.ai/config.json";
      snapshots = false;
      experimental.todo = true;
      compaction = {
        auto = true;
        # context-limit.js caps GPT input at 320k: compact at ~300k usage.
        buffer = 20000;
      };
      permissions = [
        { action = "external_directory"; resource = "*"; effect = "allow"; }
        { action = "shell"; resource = "*"; effect = "allow"; }
        { action = "shell"; resource = "sudo *"; effect = "ask"; }
        { action = "shell"; resource = "gcloud *"; effect = "allow"; }
        { action = "shell"; resource = "firebase *"; effect = "allow"; }
      ];
    };
  };

  # V2 saves preferences here too: merge into a writable file rather than
  # symlinking cli.json into the Nix store or replacing unrelated TUI settings.
  home.activation.opencodeCliSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    cli_file="${config.xdg.configHome}/opencode/cli.json"
    cli_dir="$(dirname "$cli_file")"

    if [ -n "''${DRY_RUN_CMD:-}" ]; then
      echo "Would merge OpenCode CLI settings into $cli_file"
    else
      mkdir -p "$cli_dir"
      tmp_file="$(mktemp "$cli_dir/cli.json.tmp.XXXXXX")"
      input_file=/dev/null
      if [ -e "$cli_file" ]; then input_file="$cli_file"; fi
      if ! ${pkgs.jq}/bin/jq -e -s '
        (if length == 0 then {} elif length == 1 and (.[0] | type) == "object"
         then .[0] else error("cli.json must be one object") end) *
        { "$schema": "https://opencode.ai/v2/cli.json",
          prompt: { paste: "full" }, session: { thinking: "show" },
          tabs: { mode: "off" } }
      ' "$input_file" > "$tmp_file"; then
        rm -f "$tmp_file"
        echo "Refusing to overwrite invalid OpenCode CLI settings: $cli_file" >&2
        exit 1
      fi
      if [ -e "$cli_file" ] && [ ! -e "$cli_file.before-nix-v2" ]; then
        cp -p "$cli_file" "$cli_file.before-nix-v2"
      fi

      chmod 0600 "$tmp_file"
      mv "$tmp_file" "$cli_file"
    fi
  '';

  programs.kitty = {
    enable = true;
    shellIntegration.enableZshIntegration = false;
    themeFile = "adwaita_dark";

    font = {
      # Use the Nerd Font package installed above.
      # Important: The 'name' must match the font family name known to fontconfig.
      # Use `fc-list | grep "YourFontName"` to find the exact name if unsure.
      name = "JetBrainsMono Nerd Font"; # Construct the name based on the 'let' variable
      size = 15;
      # package = pkgs.kitty; # Usually defaults to the kitty package itself for font rendering support if needed.
    };

    # See: https://sw.kovidgoyal.net/kitty/conf/
    settings = {

      # --- Appearance ---
      background_opacity = "1.0"; # Slightly transparent (0.0 to 1.0)
      # macos_titlebar_color = "background"; # macOS specific: Blend title bar
      hide_window_decorations = "titlebar-only"; # Example: Hide titlebar on macOS/Wayland if desired
      window_padding_width = 10; # Padding around window edges
      cursor_shape = "Block"; # Beam, Block, Underline
      cursor_blink_interval = 0; # Disable cursor blinking

      # --- Behavior ---
      scrollback_lines = 10000; # Increase scrollback history
      copy_on_select = true; # Copy when selecting text
      strip_trailing_spaces = "smart"; # Keep spaces in commands, strip elsewhere
      enable_audio_bell = false; # No annoying bell sound
      confirm_os_window_close = 0; # 0 = Never ask before closing window

      # --- Tab Bar ---
      # tab_bar_edge = "bottom"; # top, bottom, hidden
      # tab_bar_style = "powerline"; # fade, separator, powerline, hidden
      # tab_powerline_style = "slanted"; # slanted, angled, round
      shell_integration = "no-title";

      # --- URL Handling ---
      # url_color = "#0087bd"; # Handled by theme usually
      # url_style = "dotted";
      open_url_modifiers = "ctrl+shift"; # Keys to press while clicking URL
      open_url_with = "default"; # Use default browser

      # --- Mouse ---
      # mouse_hide_wait = 3.0; # Hide mouse after 3s of inactivity
      # click_interval = 0.5; # Time for double/triple clicks

      # --- Performance ---
      # repaint_delay = 10;
      # input_delay = 3;
      sync_to_monitor = true; # Helps prevent tearing
    };

    # See: https://sw.kovidgoyal.net/kitty/actions/
    # Use `kitty --debug-keyboard` to find key names
    keybindings = {
      # # --- Navigation ---
      # "kitty_mod+left" = "previous_window";
      # "kitty_mod+right" = "next_window";
      # "kitty_mod+up" = "previous_tab";
      # "kitty_mod+down" = "next_tab";
      # "kitty_mod+shift+," = "move_tab_backward";
      # "kitty_mod+shift+." = "move_tab_forward";

      # # --- Window/Tab Management ---
      "alt+t" = "new_tab_with_cwd";
      "alt+shift+]" = "next_tab";
      "alt+shift+[" = "previous_tab";
      # "kitty_mod+t" = "new_tab"; # Default new tab
      # "kitty_mod+w" = "close_tab"; # Close tab (default)
      # "kitty_mod+enter" = "new_window"; # Default new window
      # "kitty_mod+shift+enter" = "new_os_window"; # New OS window

      # # --- Copy/Paste ---
      # "ctrl+shift+c" = "copy_to_clipboard";
      # "ctrl+shift+v" = "paste_from_clipboard";
      # # "shift+insert"      = "paste_from_selection"; # Linux middle-click style paste

      # # --- Font Size ---
      # "kitty_mod+equal" = "increase_font_size";
      # "kitty_mod+minus" = "decrease_font_size";
      # "kitty_mod+backspace" = "restore_font_size";

      # # --- Scrolling ---
      # "kitty_mod+k" = "scroll_line_up";
      # "kitty_mod+j" = "scroll_line_down";
      # "kitty_mod+page_up" = "scroll_page_up";
      # "kitty_mod+page_down" = "scroll_page_down";
      # "kitty_mod+home" = "scroll_home";
      # "kitty_mod+end" = "scroll_end";

      # # --- Shell Interaction ---
      # # Map Ctrl+Left/Right to move by word in many shells (sends Alt+B/F)
      # "ctrl+left" = "send_text all \\x1b\\x62"; # Send Alt+B (backward-word)
      # "ctrl+right" = "send_text all \\x1b\\x66"; # Send Alt+F (forward-word)

      # # --- Misc ---
      # "kitty_mod+shift+k" = "clear_terminal scrollback"; # Clear scrollback
      # "kitty_mod+shift+f11" = "toggle_fullscreen";
      # "kitty_mod+f1" = "show_scrollback"; # View scrollback in pager (less)
      # "kitty_mod+," = "edit_config_file"; # Open kitty.conf for editing
    };
  };

  # Define user environment packages
  home.packages = with pkgs; [
    htop
    hyperfine
    lsof
    jq

    google-chrome
    firefox
    obsidian

    unstable.xmodmap
    grim
    slurp
    swappy
    wl-clipboard

    nwg-bar
    nwgPowerMenu

    zip
    unzip

    argo-workflows

    unstable.worktrunk
    gh

    unstable.kubectl
    unstable.k9s
    unstable.kubernetes-helm
    unstable.fluxcd
    unstable.kind
    unstable.sops

    unstable.opentofu
    unstable.terragrunt

    unstable.hcloud

    # unstable.walker # rofi alternative

    awscli2
    s3cmd
    unstable.rclone

    (google-cloud-sdk.withExtraComponents [google-cloud-sdk.components.gke-gcloud-auth-plugin])

    sqlite

    openssl
    websocat

    # (nerdfonts.override { fonts = [ "JetBrainsMono" ]; })
    nerd-fonts.jetbrains-mono
    noto-fonts-color-emoji
  ];

  # fonts.fontconfig.enable = true;

}
