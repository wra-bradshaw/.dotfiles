_: {
  programs.vesktop = {
    enable = true;
    mutableSettings = true;

    settings = {
      checkUpdates = false;
    };

    vencord = {
      useSystem = true;
      mutableSettings = true;
      settings = {
        autoUpdate = false;
        autoUpdateNotification = false;
        notifyAboutUpdates = false;
        plugins.MCP.enabled = true;
      };
    };
  };
}
