_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.2.3";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "x86_64-unknown-linux-gnu";
      hash = "sha256-+n6UJbHN3L2ouwn1XRNx0Vo0DZUT5E0ZSsieTB3qI3g=";
    };
    "aarch64-linux" = {
      target = "aarch64-unknown-linux-gnu";
      hash = "sha256-T5n7pOLZF90wKmL0GtlgRsJxS51FZH6eM32BF9GMMOw=";
    };
    "x86_64-darwin" = {
      target = "x86_64-apple-darwin";
      hash = "sha256-Tg+j4EMHiSok4dvuD3PqvfsXdFM7eOBst7fRkec5AeI=";
    };
    "aarch64-darwin" = {
      target = "aarch64-apple-darwin";
      hash = "sha256-+yjYsg/fgfmGcujD1uOgzKDhgXuPx6MzCeXjG8vdilc=";
    };
  };

  release =
    releaseForSystem.${stdenv.hostPlatform.system}
      or (throw "cook-mcp overlay: unsupported system ${stdenv.hostPlatform.system}");
in
{
  cook-mcp = stdenv.mkDerivation {
    pname = "cook-mcp";
    inherit version;

    src = fetchurl {
      url = "https://github.com/cook-md/cook-mcp/releases/download/v${version}/cook-mcp-${release.target}.tar.gz";
      inherit (release) hash;
    };

    sourceRoot = ".";

    dontBuild = true;
    dontStrip = true;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ final.autoPatchelfHook ];
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];

    installPhase = ''
      runHook preInstall
      install -Dm755 cook-mcp "$out/bin/cook-mcp"
      runHook postInstall
    '';

    meta = {
      description = "MCP server for Cooklang recipes and cook.md";
      homepage = "https://github.com/cook-md/cook-mcp";
      license = lib.licenses.mit;
      mainProgram = "cook-mcp";
      platforms = builtins.attrNames releaseForSystem;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  };
}
