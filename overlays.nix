{
  cc,
  rustlings-nix,
  ...
}: {
  nixpkgs.overlays = [
    cc.overlays.default
    rustlings-nix.overlays.default
  ];
}
