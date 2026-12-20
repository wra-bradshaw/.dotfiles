_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.5.1";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-12ZDtZ0HF0k5QXFV1FCw88dOFAxv3X3I8RcuM+uL/ag=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-iLtQxz2A/jgLJzDTqkKxcH6Mf4Xien0WXF/eLPmPXqM=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-P3HHu+JUegMF1HmgA/gsb9fzU65Y6HkRRXJgqdTSYXY=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-UQ4dfUgkSbgG0X+0NAzgLbHIlk/Bvbncpw9XWYCWNF4=";
    };
  };

  release =
    releaseForSystem.${stdenv.hostPlatform.system}
      or (throw "opencode-browse overlay: unsupported system ${stdenv.hostPlatform.system}");
in
{
  opencode-browse = stdenv.mkDerivation {
    pname = "opencode-browse";
    inherit version;

    src = fetchurl {
      url = "https://registry.npmjs.org/@opencode/browse-${release.target}/-/browse-${release.target}-${version}.tgz";
      inherit (release) hash;
    };

    dontBuild = true;
    dontStrip = true;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ final.autoPatchelfHook ];

    installPhase = ''
      runHook preInstall
      install -Dm755 bin/browse "$out/bin/browse"
      runHook postInstall
    '';

    meta = {
      description = "Let your AI agents use your real browser: an MCP server and a Chromium extension";
      homepage = "https://github.com/anomalyco/browse";
      license = lib.licenses.mit;
      mainProgram = "browse";
      platforms = builtins.attrNames releaseForSystem;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  };
}
