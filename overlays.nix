{
  cc,
  opencode,
  rustlings-nix,
  ...
}: {
  nixpkgs.overlays = [
    cc.overlays.default
    opencode.overlays.default
    rustlings-nix.overlays.default
  ];
}
