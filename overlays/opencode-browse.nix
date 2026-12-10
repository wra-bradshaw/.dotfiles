_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.4.0";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-f5tCZqhUKBFMmkBffFPqsVnyxZMMgW+/279aj51SGYY=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-CVZS+TJbaQEUQbDWGzMEYrp170jKNDdCI0Y2/dw4YZI=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-67hvgbEGSwCC/6ZaRgbdz4a26eLlKog7orst0jW5hzI=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-ccyb43WD8KYodZvcEZ91NOEOAQZxtHRJ375KwAsUzSA=";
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
