final: prev: {
  selinux-refpolicy-monolithic = prev.selinux-refpolicy.overrideAttrs (old: {
    # build monolithic so that we have file_contexts super file
    makeFlags = final.lib.unique (
      old.makeFlags
      ++ [
        "MONOLITHIC=y"
        "SETFILES=${final.lib.getExe' final.policycoreutils "setfiles"}"
      ]
    );
  });

  # Get tests working: ref https://github.com/NixOS/nixpkgs/issues/570146
  swtpm = prev.swtpm.overrideAttrs {
    doCheck = false;
  };

  # use override erofs-utils for packages
  erofs-utils = (prev.erofs-utils.override { selinuxSupport = true; }).overrideAttrs (
    old:
    let
      patch = ./patches/erofs-utils-${old.version}.patch;
    in
    {
      patches = final.lib.unique (
        (old.patches or [ ]) ++ final.lib.optional (builtins.pathExists patch) patch
      );
    }
  );
}
