_:
(_final: prev: {
  hex = prev.stdenv.mkDerivation {
    pname = "hex";
    version = "3.8.1";

    src = prev.fetchurl {
      url = "https://github.com/anomalyco/hex/releases/download/v3.8.1/hex-3.8.1-macos-arm64.dmg";
      hash = "sha256-YkHXu6YWklfJdsfwGl0pK0WlKWZKbS0gMh2FSKxi4n0=";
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
