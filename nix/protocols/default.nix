{
  pkgs,
  kintsugi ? import ../kintsugi-bin.nix { inherit pkgs; },
}:
let
  protocol =
    name: src:
    pkgs.stdenvNoCC.mkDerivation {
      name = "kintsugi-${name}";
      inherit src;
      nativeBuildInputs = [ pkgs.makeWrapper ];
      dontBuild = true;
      installPhase = ''
        mkdir -p "$out/bin" "$out/share"
        cp -r prompts scenarios fixes "$out/share/"
        makeWrapper "${kintsugi}/bin/kintsugi" "$out/bin/kintsugi-${name}" \
          --add-flags "${name}" \
          --set PROTOCOL_ROOT "$out/share"
      '';
      meta = {
        description = "Kintsugi's ${name} protocol";
        mainProgram = "kintsugi-${name}";
        inherit (kintsugi.meta) platforms;
      };
    };
in
{
  package-conflict = protocol "package-conflict" ./package-conflict;
}
