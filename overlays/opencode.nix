_: final: _prev:

let
  inherit (final) lib stdenv fetchurl;

  version = "2.4.3";

  releaseForSystem = {
    "x86_64-linux" = {
      target = "linux-x64";
      hash = "sha256-4fvenAQbq1R4QhSdCSc/OHqkBi/aUfnBavfcM5q7Ab4=";
    };
    "aarch64-linux" = {
      target = "linux-arm64";
      hash = "sha256-tjEOBSw0A5AvY39KVokK/k59Vw/hMfFTsZgAbXEXQaM=";
    };
    "x86_64-darwin" = {
      target = "darwin-x64";
      hash = "sha256-q5iY/g9n9YWFrvrNXGTL+/gAy6hbaowzQfaQ65Q1zmc=";
    };
    "aarch64-darwin" = {
      target = "darwin-arm64";
      hash = "sha256-FzWGSQlcqnQnEkSXlE6rzT4Ugl9/U0KkVa9aziVHsKg=";
    };
  };

  release =
    releaseForSystem.${stdenv.hostPlatform.system}
      or (throw "opencode v2 overlay: unsupported system ${stdenv.hostPlatform.system}");
in
{
  opencode = stdenv.mkDerivation {
    pname = "opencode";
    inherit version;

    src = fetchurl {
      url = "https://registry.npmjs.org/@opencode/cli-${release.target}/-/cli-${release.target}-${version}.tgz";
      inherit (release) hash;
    };

    dontStrip = true;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ final.autoPatchelfHook ];
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      final.zlib
      final.openssl
      final.icu
      stdenv.cc.cc.lib
    ];

    installPhase = ''
      runHook preInstall
      install -Dm755 bin/opencode "$out/bin/opencode"
      runHook postInstall
    '';

    meta = {
      description = "OpenCode v2 beta - the open source AI coding agent";
      homepage = "https://opencode.ai";
      license = lib.licenses.mit;
      mainProgram = "opencode";
      platforms = builtins.attrNames releaseForSystem;
    };
  };
}
