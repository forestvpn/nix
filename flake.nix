# Rendered by packaging/nix/render.sh in the fvpn repository. Do not edit.
{
  description = "fv, the ForestVPN command line for Linux";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      # the signed fv-files archives, by hash
      files = {
        x86_64-linux = { arch = "x86_64"; sha256 = "a8625f069f3e2578eb5fd627a3f6cae4324ec0c92d56c3d77617fee5b8c040aa"; };
        aarch64-linux = { arch = "aarch64"; sha256 = "a341226f604f599a814cfbbdf2aaf6a68b6e289c4b7966d9558725cea7204ac5"; };
        armv7l-linux = { arch = "armv7"; sha256 = "60e3daf0b54ccb79ed2ea2f95c4e1ea18602007d106f467e490b21855bb377fe"; };
      };
      package = { lib, stdenvNoCC, fetchurl }:
        let
          f = files.${stdenvNoCC.hostPlatform.system};
          path = "fv-files/0.38.0/fv-0.38.0-linux-${f.arch}.tar.gz";
        in
        stdenvNoCC.mkDerivation {
          pname = "fv";
          version = "0.38.0";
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
                RestartPreventExitStatus = "78 2";
                LimitNOFILE = 8192;
                NoNewPrivileges = true;
              };
            };
          };
        };
    };
}
