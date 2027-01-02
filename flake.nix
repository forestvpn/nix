# Rendered by packaging/nix/render.sh in the fvpn repository. Do not edit.
{
  description = "fv, the ForestVPN command line for Linux";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      # the signed fv-files archives, by hash
      files = {
        x86_64-linux = { arch = "x86_64"; sha256 = "754a3caae14d5ad8fd50a01116a980f42b60c69afac78bca4833f95f0a2af2fe"; };
        aarch64-linux = { arch = "aarch64"; sha256 = "ca22bbe6552667ba650063914e75f1af736902b0cc8afca3dbb55947cfcb6eba"; };
        armv7l-linux = { arch = "armv7"; sha256 = "0dca5c23a5841a5e9d343243d9adbf3838545f2c64f368d7b0f01359a0e2a4e2"; };
      };
      package = { lib, stdenvNoCC, fetchurl }:
        let
          f = files.${stdenvNoCC.hostPlatform.system};
          path = "fv-files/0.39.0/fv-0.39.0-linux-${f.arch}.tar.gz";
        in
        stdenvNoCC.mkDerivation {
          pname = "fv";
          version = "0.39.0";
          src = fetchurl { urls = [ "https://github.com/forestvpn/downloads/releases/download/fvpn-downloads/${path}" "https://downloads.fvpn.net/${path}" ]; inherit (f) sha256; };
          dontFixup = true; # the signed bytes, unchanged
          installPhase = ''
            install -Dm755 fv $out/bin/fv
            install -Dm644 -t $out/share/licenses/fv LICENSE COPYRIGHT
          '';
          meta = {
            description = "ForestVPN command line";
            homepage = "https://fvpn.net";
            # not open source: the text is LICENSE in the archive, installed to share/licenses/fv
            license = lib.licenses.unfree // { fullName = "ForestVPN licence for the fv program"; };
            sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
            platforms = builtins.attrNames files;
            mainProgram = "fv";
          };
        };
    in
    {
      packages = builtins.mapAttrs
        (system: _: rec { fv = nixpkgs.legacyPackages.${system}.callPackage package { }; default = fv; })
        files;

      # the same command as the fv-account.service of our deb and rpm packages
      nixosModules.default = { config, lib, pkgs, ... }:
        let
          cfg = config.services.fv-account;
          fv = pkgs.callPackage package { };
        in
        {
          options.services.fv-account = {
            enable = lib.mkEnableOption "fv with my ForestVPN account";
            args = lib.mkOption {
              type = lib.types.str;
              default = "up --iface fvpn0 --state /etc/forestvpn --http-port 0";
              description = "Arguments of fv. FV_ARGS in /etc/forestvpn/fv-account.env wins over this.";
            };
          };
          config = lib.mkIf cfg.enable {
            environment.systemPackages = [ fv pkgs.iproute2 pkgs.nftables ];
            systemd.tmpfiles.rules = [ "d /etc/forestvpn 0750 root root -" ];
            systemd.services.fv-account = {
              description = "fv with my ForestVPN account";
              after = [ "network-online.target" ];
              wants = [ "network-online.target" ];
              wantedBy = [ "multi-user.target" ];
              path = [ pkgs.bash pkgs.iproute2 pkgs.nftables ]; # bash: PostUp and the other hooks run through sh
              environment.FV_ARGS = cfg.args;
              unitConfig.StartLimitIntervalSec = 10;
              serviceConfig = {
                EnvironmentFile = "-/etc/forestvpn/fv-account.env";
                ExecStart = "${fv}/bin/fv $FV_ARGS";
                Restart = "on-failure";
                RestartSec = 5;
                OOMPolicy = "continue";
                RestartPreventExitStatus = "78 2";
                LimitNOFILE = 8192;
                NoNewPrivileges = true;
              };
            };
          };
        };
    };
}
