_:
(
  _final: prev:
  let
    vencordMcpSrc = prev.fetchFromGitHub {
      owner = "AugusDogus";
      repo = "vencord-mcp";
      rev = "2182f703f259296212bd7a5602c3be71df815454";
      hash = "sha256-yDAgxm5GzibYm8gCkB3fN/71xuphR6axwx+lBmlX5Ss=";
    };
  in
  {
    vencord = prev.vencord.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        mkdir -p src/userplugins
        cp -R ${vencordMcpSrc}/plugin src/userplugins/mcp.desktop
        chmod -R u+w src/userplugins/mcp.desktop

        # Allow Antigravity CLI/App/IDE's OAuth redirect URI alongside loopback URIs
        # during RFC 7591 Dynamic Client Registration.
        substituteInPlace src/userplugins/mcp.desktop/server/OAuth.ts \
          --replace-fail \
            'return url.protocol === "http:" && isLoopbackHost(url.hostname);' \
            'return uri === "https://antigravity.google/oauth-callback" || (url.protocol === "http:" && isLoopbackHost(url.hostname));'
      '';
    });
  }
)
