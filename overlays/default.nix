final: prev: {
  selinux-refpolicy-monolithic = prev.selinux-refpolicy.overrideAttrs (old: {
    # build monolithic so that we have file_contexts super file
    makeFlags =
      old.makeFlags
      ++ [
        "MONOLITHIC=y"
        "SETFILES=${final.lib.getExe' final.policycoreutils "setfiles"}"
      ];
  });

  # use override erofs-utils for packages
  erofs-utils = (prev.erofs-utils.override {selinuxSupport = true;}).overrideAttrs (
    old: let
      dir = ./patches/erofs-utils/${old.version};
    in {
      patches =
        (old.patches or [])
        ++ final.lib.optionals (builtins.pathExists dir) (final.lib.filesystem.listFilesRecursive dir);
    }
  );
}
