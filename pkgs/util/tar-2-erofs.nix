{
  lib,
  runCommand,
  erofs-utils,
}:
{
  tar,
  context,
}:
runCommand "tar-2-erofs"
  {
    nativeBuildInputs = [
      # (erofs-utils.override {selinuxSupport = true;})
      erofs-utils
    ];
    meta.platforms = lib.platforms.linux;
  }
  ''
    # use tar=i for meta-only erofs: https://man.archlinux.org/man/extra/erofs-utils/mkfs.erofs.1.en#tar,
    mkfs.erofs --tar=i -zlz4 -T 0 --ovlfs-strip=0 \
      --force-uid=0 --force-gid=0 \
      --mount-point=/nix/store \
      -U 00000000-0000-0000-0000-000000000000 \
      --file-contexts=${context} \
      "$out" ${tar}
  ''
