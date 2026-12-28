{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkOption
    mkIf
    mkDefault
    types
    ;

  cfg = config.security.selinux.userspace;

  selinuxPkgs = import ../pkgs/userspace.nix {
    inherit pkgs lib;
  };
in
{
  options.security.selinux.userspace = {
    enable = mkOption {
      type = types.bool;
      example = false;
      default = config.security.selinux.enable;
      description = "Whether to enable SELinux userspace.";
    };
  };

  config = mkIf cfg.enable {
    systemd.package = mkDefault selinuxPkgs.systemd;

    services.openssh.package = mkDefault selinuxPkgs.openssh;

    services.dbus.dbusPackage = mkDefault selinuxPkgs.dbus;

    security.pam.package = mkDefault selinuxPkgs.linux-pam;

    # Needed for pam since it looks for this.
    systemd.tmpfiles.rules = [
      "d /run/sepermit 0755 root root -"
    ];

    environment.systemPackages = [
      (lib.hiPrio selinuxPkgs.coreutils-full)
    ];
  };
}
