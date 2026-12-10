{ ... }:
{
  imports = [
    ../../modules/darwin/system.nix
    ../../modules/darwin/cua-driver.nix
    ../../modules/darwin/foqos.nix
    ../../darwin/common
  ];

  username = "will";

  services = {
    solarWallpaper.enable = true;
    tailscale.enable = true;
  };
  programs = {
    cua-driver.enable = true;
    foqos.enable = true;

    helium.webApps = {
      gmail = {
        url = "https://mail.google.com/mail/?usp=installed_webapp";
        expectedBundleId = "net.imput.helium.app.fmgjjmmmlfnkbppncabfkddbjimcfncm";
        defaultLaunchContainer = "window";
      };
      outlook = {
        url = "https://outlook.office.com/mail/";
        expectedBundleId = "net.imput.helium.app.faolnafnngnfdaknnbpnkhgohbobgegn";
        defaultLaunchContainer = "window";
      };
    };
  };

  nixpkgs.hostPlatform = "aarch64-darwin";
  networking = {
    computerName = "willmb";
    hostName = "willmb";
    localHostName = "willmb";
  };

  system.stateVersion = 5;
}
