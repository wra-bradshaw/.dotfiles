{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.cua-driver;
  appName = "CuaDriver.app";
in
{
  options.programs.cua-driver.enable = lib.mkEnableOption "the CuaDriver.app macOS bundle in /Applications";

  config = lib.mkIf cfg.enable {
    system.activationScripts.applications.text = lib.mkAfter ''
      install -o root -g wheel -m0555 -d ${lib.escapeShellArg "/Applications/${appName}"}

      rsyncFlags=(
        # mtime is standardized in the nix store, which would leave only file size to distinguish files.
        # Thus we need checksums, despite the speed penalty.
        --checksum
        # Converts all symlinks pointing outside of the copied tree (thus unsafe) into real files and directories.
        # This neatly converts all the symlinks pointing to application bundles in the nix store into
        # real directories, without breaking any relative symlinks inside of application bundles.
        --copy-unsafe-links
        --archive
        --delete
        --chmod=-w
        --no-group
        --no-owner
      )

      ${lib.getExe pkgs.rsync} "''${rsyncFlags[@]}" \
        ${lib.escapeShellArg "${pkgs.cua-driver}/libexec/${appName}/"} ${lib.escapeShellArg "/Applications/${appName}"}

      /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
        -f ${lib.escapeShellArg "/Applications/${appName}"} >/dev/null 2>&1 || true
    '';
  };
}
