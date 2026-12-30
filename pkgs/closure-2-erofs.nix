{
  lib,
  pkgs,
  callPackage,
  ...
}:
{
  closure,
  contexts ? "${pkgs.selinux-refpolicy-monolithic}/etc/selinux/refpolicy/contexts/files",
  rootContext,
}:
let
  mkSubs = callPackage ../pkgs/util/pkg-2-subs.nix { };
  mkContexts = callPackage ../pkgs/util/sub-2-contexts.nix { };
  mkTar = callPackage ../pkgs/util/path-2-tar.nix { };
  mkImage = callPackage ../pkgs/util/tar-2-erofs.nix { };
  merge = callPackage ../pkgs/util/erofs-2-image.nix { };

  # "yuck gross IFD". YEH I KNOW
  paths = lib.filter (p: p != "") (lib.splitString "\n" (builtins.readFile "${closure}/store-paths"));

  contextFor =
    path:
    mkContexts {
      context = "${contexts}/file_contexts";
      subs = mkSubs path;
    };

  imageFor =
    path:
    mkImage {
      tar = mkTar path;
      context = "${contextFor path}/file_contexts";
    };
in
merge {
  inherit rootContext;
  images = map imageFor paths;
}
