{
  cc,
  opencode,
  rustlings-nix,
  ...
}:
{
  nixpkgs.overlays = [
    cc.overlays.default
    opencode.overlays.default
    (
      final: prev:
      let
        hashes = prev.lib.recursiveUpdate (prev.lib.importJSON "${opencode}/nix/hashes.json") (
          prev.lib.importJSON ./opencode-hashes.json
        );
      in
      {
        opencode = prev.opencode.override {
          node_modules = prev.opencode.node_modules.override {
            hash = hashes.nodeModules.${prev.stdenv.hostPlatform.system};
          };
        };
        opencode-desktop = prev.opencode-desktop.override {
          inherit (final) opencode;
          desktopHashes = hashes.desktop;
        };
      }
    )
    (final: prev: {
      onlykey-cli = prev.onlykey-cli.overrideAttrs {
        version = "1.3.2";
        src = final.fetchPypi {
          pname = "onlykey";
          version = "1.3.2";
          hash = "sha256-9ZfjZmCFtzFsSiJlD4TzUVEgVdfWBwDl9sGL7CYHQBw=";
        };
      };
    })
    rustlings-nix.overlays.default
  ];
}
