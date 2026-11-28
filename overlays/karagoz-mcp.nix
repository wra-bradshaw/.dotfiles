_:
(_final: prev: {
  karagoz-mcp = prev.stdenv.mkDerivation (finalAttrs: {
    pname = "karagoz-mcp";
    version = "0.5.1";

    src = prev.fetchurl {
      url = "https://registry.npmjs.org/karagoz-mcp/-/karagoz-mcp-${finalAttrs.version}.tgz";
      hash = "sha256-OdiY7QDuJZrrH99MLZoEYFtxCUOiNftf7guuxfJgjAM=";
    };

    nativeBuildInputs = [ prev.makeWrapper ];

    # Own Node runtime for the CLI and MCP server, independent of environment node.
    # Upstream requires Node >= 22.
    buildInputs = [ prev.nodejs_24 ];

    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib/karagoz-mcp $out/bin
      cp -R dist package.json LICENSE README.md THIRD_PARTY_NOTICES.txt $out/lib/karagoz-mcp/
      makeWrapper ${prev.nodejs_24}/bin/node $out/bin/karagoz \
        --add-flags "$out/lib/karagoz-mcp/dist/cli.js"
      runHook postInstall
    '';

    meta = {
      description = "CLI and MCP server for iOS Simulator and mobile device automation";
      homepage = "https://github.com/yagizdo/karagoz-mcp";
      license = prev.lib.licenses.mit;
      mainProgram = "karagoz";
      platforms = prev.lib.platforms.all;
    };
  });
})
