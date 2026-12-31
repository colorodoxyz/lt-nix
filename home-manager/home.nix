{
  pkgs,
  config,
  ...
}:
{
  wayland.windowManager.hyprland = {
    enable = true;
    systemd.enable = false;
    configType = "lua";
    extraConfig = builtins.readFile ./hypr.lua;
  };
  home = {
    username = "gromit";
    homeDirectory = "/home/gromit";
    packages = with pkgs; [
      nurl
      xclip
      tree
      ripgrep
    ];
    file.".ssh/allowed_signers".text = ''
      spencer.liu.liu@gmail.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFYOC0HTedqrgULQ7WOhqwQ7OCapQk+q4ZLOE4knjSkW
    '';
    sessionPath = [ "~/.cargo/bin" ];
  };

  services = {
    wlsunset = {
      enable = true;
      latitude = 37.5;
      longitude = -121.9;
      temperature = {
        night = 3000;
      };
      systemdTarget = "hyprland-session.target";
    };

    hypridle = {
      enable = true;
      settings = {
        general = {
          before_sleep_cmd = "loginctl lock-session";
          after_sleep_cmd = "hyprctl dispatch dpms on";
          ignore_dbus_inhibit = false;
          lock_cmd = "pidof hyprlock || hyprlock";
        };

        listener = [
          {
            timeout = 150;
            on-timeout = "brightnessctl -s set 0";
            on-resume = "brightnessctl -r";
          }
          {
            timeout = 300;
            on-timeout = "loginctl lock-session";
          }
          {
            timeout = 330;
            on-timeout = "hyprctl dispatch dpms off";
            on-resume = "hyprctl dispatch dpms on";
          }
          {
            timeout = 1800;
            on-timeout = "systemctl suspend";
          }
        ];
      };
    };

    blueman-applet = {
      enable = true;
    };
  };

  programs = {
    home-manager.enable = true;
    hyprlock = {
      enable = true;
      settings = {
        general = {
          disable_loading_bar = true;
          ignore_empty_input = true;
          hide_cursor = true;
          no_fade_in = false;
        };

        background = [
          {
            path = "screenshot";
            blur_passes = 3;
            blur_size = 8;
          }
        ];

        input-field = [
          {
            size = "200, 50";
            position = "0, -80";
            monitor = "";
            dots_center = true;
            fade_on_empty = false;
            font_color = "rgb(202, 211, 245)";
            inner_color = "rgb(91, 96, 120)";
            outer_color = "rgb(24, 25, 38)";
            outline_thickness = 5;
            placeholder_text = "\'Password...\'";
            shadow_passes = 2;
          }
        ];
      };
    };

    fuzzel = {
      enable = true;
      settings = {
        main = {
          layer = "overlay";
          terminal = "${pkgs.kitty}/bin/kitty";
        };
        colors.background = "2c2c2c";
      };
    };

    firefox = {
      enable = true;
      configPath = "${config.xdg.configHome}/mozilla/firefox";
    };

    kitty = {
      enable = true;
      themeFile = "Argonaut";
      #extraConfig = (builtins.readFile ./kitty.conf);
    };

    git = {
      enable = true;
      lfs.enable = true;

      settings = {
        user = {
          name = "Spencer Liu";
          email = "spencer.liu.liu@gmail.com";
          signingkey = "/home/gromit/.ssh/gh_sign.pub";
        };
        gpg = {
          format = "ssh";
          ssh.allowedSignersFile = "~/.ssh/allowed_signers";
        };
        commit.gpgsign = true;
      };
    };

    fzf.enable = true;
    starship.enable = true;

    direnv = {
      enable = true;
      nix-direnv.enable = true;
      enableZshIntegration = true;

    };

    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      oh-my-zsh = {
        enable = true;
        plugins = [
          "jj"
          "rust"
          "git"
          "git-lfs"
          "fzf"
        ];
      };

      shellAliases = {
        g = "git";
        gs = "git status";
        gc = "git commit -S";
        gd = "git diff";
        gb = "git branch";
        gl = "git pull";
        gu = "git push";
        ga = "git add";
        gst = "git stage";
        gcl = "git clone";
        gw = "git worktree";
        nv = "nvim";
        gco = "git checkout";
        la = "ls -lhA";
        flakeup = "nix flake lock --update-input";
        fixstore = "nix-store --repair --verify --check-contents";
        nxrb = "nixos-rebuild switch --flake /nix/persist/bonsai#wumbo --sudo";
        #snu = "sudo nix flake update";
        treetrim = "cd /nix/persist/bonsai/";
        workup = "cd /nix/persist/workspace/";
        tailup = "sudo tailscale up --accept-routes";
        piaUp = "sudo ~/manual-connections/run_setup.sh";
      };
    };
    jujutsu = {
      enable = true;
      settings = {
        user = {
          email = "spencer.liu.liu@gmail.com";
          name = "Spencer Liu";
        };
        signing = {
          behavior = "own";
          backend = "ssh";
          key = "/home/gromit/.ssh/gh_sign.pub";
          backends.ssh.allowed-signers = "/home/gromit/.ssh/allowed_signers";
        };
      };
    };

    neovim = {
      enable = true;
      withRuby = false;
      withPython3 = false;
      sideloadInitLua = true;
    };
  };

  # Nicely reload system units when changing configs
  systemd.user.startServices = "sd-switch";

  services.mako = {
    enable = true;
    settings = {
      default-timeout = 5000;
    };
  };

  # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  home.stateVersion = "24.05";
}
