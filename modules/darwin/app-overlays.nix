{
  config,
  lib,
  pkgs,
  ...
}:

with lib;
let
  cfg = config.services.appOverlays;
  enabledApps = filterAttrs (_: app: app.enable) cfg.apps;

  overlayHelper = pkgs.swiftPackages.stdenv.mkDerivation {
    pname = "toggle-overlay-app";
    version = "0.2.0";

    src = ./toggle-overlay-app;

    nativeBuildInputs = [
      pkgs.swift
      pkgs.swiftpm
    ];

    doCheck = true;

    buildPhase = ''
      runHook preBuild
      swift build -c release --disable-sandbox
      runHook postBuild
    '';

    checkPhase = ''
      runHook preCheck
      swift test --disable-sandbox --enable-swift-testing --disable-xctest
      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin
      binPath="$(swift build -c release --disable-sandbox --show-bin-path)"
      install -m755 "$binPath/toggle-overlay-app" "$out/bin/toggle-overlay-app"
      runHook postInstall
    '';

    meta.mainProgram = "toggle-overlay-app";
  };

  watchedBundleIds = mapAttrsToList (_: app: app.bundleId) (
    filterAttrs (_: app: app.autoHideOnFocusLoss) enabledApps
  );

  hotkeyConfig = concatStringsSep "\n" (
    mapAttrsToList (
      _: app:
      optionalString (app.hotkey != null) "${app.hotkey} : ${getExe overlayHelper} ${app.bundleId}"
    ) enabledApps
  );
in
{
  options.services.appOverlays = {
    enable = mkEnableOption "floating app overlays";

    autoHideOnFocusLoss = mkOption {
      type = types.bool;
      default = true;
      description = "Whether to run a background watcher that auto-hides overlays when focus moves to another regular app.";
    };

    focusLossDebounceMs = mkOption {
      type = types.ints.unsigned;
      default = 120;
      description = "Debounce interval in milliseconds before auto-hiding an overlay after focus moves away.";
    };

    apps = mkOption {
      type = types.attrsOf (
        types.submodule {
          options = {
            enable = mkOption {
              type = types.bool;
              default = true;
              description = "Whether to generate a hotkey for this app overlay.";
            };

            bundleId = mkOption {
              type = types.str;
              description = "macOS bundle identifier for the app overlay.";
            };

            hotkey = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "skhd key binding that toggles this app overlay.";
            };

            autoHideOnFocusLoss = mkOption {
              type = types.bool;
              default = true;
              description = "Whether this overlay automatically hides when clicking away to another regular app.";
            };
          };
        }
      );
      default = { };
      description = "Apps that should behave as independently toggled floating overlays.";
    };
  };

  config = mkIf cfg.enable {
    services.skhd = {
      enable = true;
      skhdConfig = mkAfter ''
        ${hotkeyConfig}
      '';
    };

    launchd.user.agents.app-overlays-watch = mkIf (cfg.autoHideOnFocusLoss && watchedBundleIds != [ ]) {
      serviceConfig = {
        ProgramArguments = [
          (getExe overlayHelper)
          "watch"
          "--debounce-ms"
          (toString cfg.focusLossDebounceMs)
        ] ++ watchedBundleIds;
        RunAtLoad = true;
        KeepAlive = true;
        ProcessType = "Interactive";
      };
    };
  };
}
