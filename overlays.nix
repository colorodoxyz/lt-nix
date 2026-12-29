{
  cc,
  opencode,
  rustlings-nix,
  ...
}: {
  nixpkgs.overlays = [
    cc.overlays.default
    opencode.overlays.default
    /*
    (final: prev: let
      hashes =
        prev.lib.recursiveUpdate
        (prev.lib.importJSON "${opencode}/nix/hashes.json")
        (prev.lib.importJSON ./opencode-hashes.json);
    in {
      opencode = prev.opencode.override {
        node_modules = prev.opencode.node_modules.override {
          hash = hashes.nodeModules.${prev.stdenv.hostPlatform.system};
        };
      };
      opencode-desktop = prev.opencode-desktop.override {
        inherit (final) opencode;
        desktopHashes = hashes.desktop;
      };
    })
    */
    rustlings-nix.overlays.default
  ];
}
