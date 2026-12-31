{ pkgs, ... }:
{
  sops = {
    defaultSopsFile = ./secrets/secrets.yaml;
    defaultSopsFormat = "yaml";
    age = {
      plugins = [ pkgs.onlykey-cli ];
      keyFile = "/var/lib/sops-nix/keys.txt";
      #sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    };
    # Names the OnlyKey key to use; not a secret. Must exist at activation.
    #age.keyFile = "/nix/persist/var/lib/sops-nix/onlykey-identity.txt";
    secrets = {
      tanjoubi.neededForUsers = true;
      lemonade_api_key = {
        owner = "gromit";
        mode = "0400";
      };
      cognee_default_password = {
        owner = "gromit";
        mode = "0400";
      };
    };
  };
}
