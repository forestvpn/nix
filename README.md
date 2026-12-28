# fv for Nix and NixOS

`fv`, the ForestVPN command line. It is **not open source**: it is free to use under the licence inside each download
(`share/licenses/fv/LICENSE`), and you may not re-host it. Nix therefore asks you to allow this one unfree package.

On NixOS with flakes, in your `flake.nix` (`myhost` is your host name):

```nix
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.fv.url = "github:forestvpn/nix";
  inputs.fv.inputs.nixpkgs.follows = "nixpkgs";

  outputs = { nixpkgs, fv, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      modules = [
        ./configuration.nix
        {
          imports = [ fv.nixosModules.default ];
          nixpkgs.config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "fv";
          services.fv-account.enable = true;
          # services.fv-account.args = "up --iface fvpn0 --state /etc/forestvpn --http-port 0";
        }
      ];
    };
  };
}
```

The service starts at once and prints a linking code. Read it with `sudo journalctl -u fv-account -f` and type it in the
ForestVPN app (**Devices** > **+**; on Windows and Linux **Devices** > **Add a device**). A code lasts 10 minutes, then a new one is printed. Do not start a second
`fv up` by hand: the service already runs one.

To remove it, take those lines out and rebuild: the service and the `fv` command go. /etc/forestvpn is kept, with this
device's keys; delete it with `sudo rm -rf /etc/forestvpn`.

Without NixOS:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix --extra-experimental-features "nix-command flakes" run --impure github:forestvpn/nix -- --version
```

`up --server` and `up --server --exit` do not work on NixOS yet.
