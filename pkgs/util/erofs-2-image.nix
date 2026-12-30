{
  lib,
  runCommand,
  erofs-utils,
  coreutils,
}:
{
  images,
  rootContext,
}:
runCommand "erofs-2-image"
  {
    nativeBuildInputs = [
      erofs-utils
      coreutils
    ];

    meta.platforms = lib.platforms.linux;
  }
  ''
    runHook preInstall

    # Merge the erofs images i rebuild mode. This is currently experimental so may change.
    # Patches are applied within this context so that we can simply apply a root context
    # to the virtual parent inode created by mkfs.erofs.
    mkfs.erofs -zlz4 -T 0 --ovlfs-strip=0 \
      -U 00000000-0000-0000-0000-000000000000 \
      --root-context=${rootContext} \
      "$out" ${lib.escapeShellArgs (lib.sort (a: b: a < b) (map toString images))}

    runHook postInstall
  ''
