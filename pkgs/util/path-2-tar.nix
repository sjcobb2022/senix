{
  lib,
  runCommand,
  gnutar,
  findutils,
}:
path:
runCommand "path-2-tar"
  {
    nativeBuildInputs = [
      gnutar
      findutils
    ];
    meta.platforms = lib.platforms.linux;
  }
  ''
    # root=$TMPDIR/root
    # mkdir -p "$root"
    # cp -rP --attributes-only --preserve=mode ${path} "$root"

    # Use the path names so that the globbing is all good.
    tar --format=pax --sort=name \
      --hard-dereference \
      --owner=0 --group=0 --numeric-owner --mtime=@1 \
      --pax-option='SCHILY.xattr.trusted.overlay.metacopy:=' \
      -C "$(dirname ${path})" -cf "$out" \
      -- "$(basename ${path})"
  ''
