{
  description = "ECLYRA-SHELL — A New Dimension of Linux (DriftWM • Quickshell • Waybar • awww)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      pkgsFor = system: import nixpkgs { inherit system; };
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          runtimeDeps = with pkgs; [
            quickshell
            waybar
            awww
            matugen
            imagemagick
            jq
            python3
            bash
            coreutils
            findutils
            gnugrep
            gnused
            util-linux
            procps
            inotify-tools
            libnotify
            networkmanager
            bluez
            brightnessctl
            playerctl
            wireplumber
            pulseaudio
            power-profiles-daemon
            upower
            wlsunset
            wl-gammarelay-rs
            swaylock
            swayidle
            wlopm
            fuzzel
            grim
            slurp
            wl-clipboard
            cliphist
          ];

          eclyra-shell = pkgs.stdenvNoCC.mkDerivation {
            pname = "eclyra-shell";
            version = "0.1.0";
            src = ./.;

            nativeBuildInputs = [ pkgs.makeWrapper ];

            dontBuild = true;

            installPhase = ''
              runHook preInstall

              mkdir -p $out/share/eclyra-shell
              mkdir -p $out/bin

              cp -r quickshell $out/share/eclyra-shell/
              cp -r config $out/share/eclyra-shell/
              cp -r scripts $out/share/eclyra-shell/
              chmod +x $out/share/eclyra-shell/scripts/*

              for bin in eclyra-session eclyra-ipc eclyra-capture eclyra-drift-bridge eclyra-wallpaper eclyra-theme eclyra-lock; do
                makeWrapper "$out/share/eclyra-shell/scripts/$bin" "$out/bin/$bin" \
                  --set ECLYRA_ROOT "$out/share/eclyra-shell" \
                  --prefix PATH : "${pkgs.lib.makeBinPath runtimeDeps}:$out/bin"
              done

              runHook postInstall
            '';

            meta = with pkgs.lib; {
              description = "Lightweight cosmic-inspired desktop shell for DriftWM built with Quickshell";
              license = licenses.mit;
              platforms = platforms.linux;
              mainProgram = "eclyra-session";
            };
          };
        in
        {
          inherit eclyra-shell;
          default = eclyra-shell;
        });

      devShells = forAllSystems (system:
        let
          pkgs = pkgsFor system;
        in
        {
          default = pkgs.mkShell {
            name = "eclyra-shell-dev";
            packages = with pkgs; [
              quickshell
              waybar
              awww
              matugen
              imagemagick
              jq
              python3
              inotify-tools
              wlsunset
              wl-gammarelay-rs
              brightnessctl
              playerctl
              swaylock
              swayidle
              fuzzel
              libnotify
              util-linux
              kdePackages.qtdeclarative
              kdePackages.qt5compat
              kdePackages.qtsvg
            ];

            shellHook = ''
              export ECLYRA_ROOT="$PWD"
              export PATH="$PWD/scripts:$PATH"
              echo "ECLYRA-SHELL dev shell ready."
              echo "  Quick run (Quickshell): eclyra-session --mode quickshell"
              echo "  Quick run (Waybar)    : eclyra-session --mode waybar"
              echo "  Nested DriftWM test   : driftwm --backend winit --config ./config/driftwm/config.toml.example"
            '';
          };
        });

      nixosModules.default = { config, lib, pkgs, ... }:
        let
          cfg = config.programs.eclyra-shell;
          system = pkgs.stdenv.hostPlatform.system;
          pkg = self.packages.${system}.eclyra-shell;
        in
        {
          options.programs.eclyra-shell = {
            enable = lib.mkEnableOption "ECLYRA-SHELL desktop environment for DriftWM";

            package = lib.mkOption {
              type = lib.types.package;
              default = pkg;
              description = "The eclyra-shell package to install.";
            };

            mode = lib.mkOption {
              type = lib.types.enum [ "quickshell" "waybar" ];
              default = "quickshell";
              description = "Default shell mode (Quickshell primary or ultra-light Waybar fallback).";
            };

            enableIdleLock = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Whether eclyra-session starts swayidle for automatic locking and DPMS off.";
            };
          };

          config = lib.mkIf cfg.enable {
            environment.systemPackages = [
              cfg.package
              pkgs.quickshell
              pkgs.waybar
              pkgs.awww
              pkgs.matugen
              pkgs.imagemagick
              pkgs.inotify-tools
              pkgs.wlsunset
              pkgs.wl-gammarelay-rs
              pkgs.kdePackages.qtsvg
              pkgs.kdePackages.qt5compat
            ];

            security.pam.services.swaylock = lib.mkDefault {};
            security.pam.services.login = lib.mkDefault {};

            environment.variables = {
              ECLYRA_DEFAULT_MODE = cfg.mode;
              ECLYRA_ENABLE_IDLE = if cfg.enableIdleLock then "1" else "0";
            };
          };
        };
    };
}
