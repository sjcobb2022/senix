{
  pkgs,
  lib,
}:
{
  systemd = pkgs.systemd.override {
    withSelinux = true;
  };

  openssh = pkgs.openssh.override {
    withSelinux = true;
  };

  # TODO: Open nixpkgs issue to make this configurable.
  dbus = pkgs.dbus.overrideAttrs (old: {
    buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.libselinux ];
    mesonFlags = (old.mesonFlags or [ ]) ++ [
      (lib.mesonEnable "selinux" true)
    ];
  });

  # TODO: Open nixpkgs issue to make this configurable.
  util-linux = pkgs.util-linux.overrideAttrs (old: {
    buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.libselinux ];
    mesonFlags = (old.mesonFlags or [ ]) ++ [
      (lib.mesonEnable "selinux" true)
    ];
  });

  # TODO: Open nixpkgs issue to make this configurable.
  linux-pam = pkgs.linux-pam.overrideAttrs (old: {
    buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.libselinux ];
    mesonFlags = (old.mesonFlags or [ ]) ++ [
      (lib.mesonEnable "selinux" true)
    ];

    postPatch = (old.postPatch or "") + ''
      substituteInPlace modules/module-meson.build \
        --replace-fail "  install_emptydir(
          sepermit_lockdir,
          install_tag: 'config',
        )
      " ""
    '';
  });

  # Disable checks because the sandbox doesn't have SELinux enabled.
  # TODO: Upstream nixpkgs issue to have consistent naming conventions for selinux in general.
  coreutils-full = (pkgs.coreutils-full.override { selinuxSupport = true; }).overrideAttrs {
    doCheck = false;
  };

  # expose erofs-utils from overlay
  erofs-utils = pkgs.erofs-utils;
}
