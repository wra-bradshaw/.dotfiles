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
    vencord = prev.vencord.overrideAttrs (
      finalAttrs: old: {
        # TODO: Remove workaround: nixpkgs's vencord 1.15.20 crashes when opening ConfirmModal on current Discord Web (fixed in v1.15.21); drop the version/src/pnpmDeps override once nixpkgs ships vencord >= 1.15.21
        version = "1.15.22";

        src = prev.fetchFromGitHub {
          owner = "Vendicated";
          repo = "Vencord";
          tag = "v${finalAttrs.version}";
          hash = "sha256-cpMJLNVFCONAGSRxY7Mq5SLnvzD0pLl4GzqRwunR/ek=";
        };

        inherit (old) pnpmDeps;

        env = (old.env or { }) // {
          VENCORD_HASH = finalAttrs.version;
        };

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
      }
    );
  }
)
