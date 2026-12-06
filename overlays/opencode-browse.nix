_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "0.3.1";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-s/aVens6jTyy58Bin5o0qWXHmqDTHvT5j87HB3wtGSU=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-8dzlWVf2oYVqdo4mHAsy4TOimQLgKBSZRotkbBxrmvU=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-w/CU0p/2SU6R9L/O+jWOkSpxu1/3ymH/IE1rinWpkt0=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-8MH9I1JI23j2Ac9SwanUn91ZrF8qgMJ6LIS5jh3wKtg=";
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
