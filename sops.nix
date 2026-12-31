{ pkgs, ... }:
{
  sops = {
    defaultSopsFile = ./secrets.yaml;
    age.plugins = [ pkgs.onlykey-cli ];
    # Names the OnlyKey key to use; not a secret. Must exist at activation.
    age.keyFile = "/nix/persist/var/lib/sops-nix/onlykey-identity.txt";
    secrets.example = { };
  };
}
