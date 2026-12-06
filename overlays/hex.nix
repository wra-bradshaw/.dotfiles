_:
(_final: prev: {
  hex = prev.stdenv.mkDerivation {
    pname = "hex";
    version = "3.6.1";

    src = prev.fetchurl {
      url = "https://github.com/anomalyco/hex/releases/download/v3.6.1/hex-3.6.1-macos-arm64.dmg";
      hash = "sha256-Vp/D0H6WPb0wNaQiN3JdRmsS4DpnaboJVcMlkk20GZg=";
    };

    nativeBuildInputs = [ prev._7zz ];

    dontStrip = true;

    unpackPhase = ''
      runHook preUnpack
      7zz x -snld "$src"
      find . -name '*:com.apple.provenance' -delete
      runHook postUnpack
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/Applications"
      cp -R "Hex.app" "$out/Applications/"
      runHook postInstall
    '';

    meta = {
      description = "Hex — local-first voice dictation";
      homepage = "https://anoma.ly/hex";
      license = prev.lib.licenses.mit;
      platforms = prev.lib.platforms.darwin;
      sourceProvenance = [ prev.lib.sourceTypes.binaryNativeCode ];
    };
  };
})
