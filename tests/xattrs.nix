{ pkgs, ... }:
let
  hostname = pkgs.writeTextFile {
    name = "test-root-context-hostname";
    destination = "/bin/hostname";
    executable = true;
    text = ''
      #!/bin/sh
      echo root-context-contents
    '';
  };

  other = pkgs.writeTextFile {
    name = "test-root-context-other";
    destination = "/share/dummy.txt";
    text = "dummy";
  };

  mkErofs = pkgs.callPackage ../pkgs/closure-2-erofs.nix { };

  rootContext = "system_u:object_r:usr_t:s0";

  metadataImage = mkErofs {
    closure = pkgs.closureInfo {
      rootPaths = [
        hostname
        other
      ];
    };
    contexts = "${pkgs.selinux-refpolicy-monolithic}/etc/selinux/refpolicy/contexts/files";
    inherit rootContext;
  };
in
pkgs.testers.nixosTest {
  name = "erofs-root-context";

  nodes.machine = {
    boot.kernelModules = [
      "loop"
      "erofs"
      "overlay"
    ];

    virtualisation.additionalPaths = [
      metadataImage
      hostname
      other
    ];

    # So we have getfattr
    environment.systemPackages = [ pkgs.attr ];
  };

  testScript =
    let
      file = "${builtins.baseNameOf hostname}/bin/hostname";
      otherFile = "${builtins.baseNameOf other}/share/dummy.txt";
    in
    ''
      machine.wait_for_unit("multi-user.target")

      with subtest("set up metadata and real layers"):
          machine.succeed(
              "mkdir -p /meta /real /mnt/overlay",
              "cp ${metadataImage} /run/meta.erofs",
              "mount -t erofs -o loop,ro /run/meta.erofs /meta",
              "cp -a ${hostname} ${other} /real/",
              "mount -t overlay overlay -o lowerdir=/meta:/real,metacopy=on,redirect_dir=on /mnt/overlay",
          )

      with subtest("metadata root has the root context"):
          label = machine.succeed("getfattr -n security.selinux --only-values /meta")
          assert label == "${rootContext}", f"unexpected /meta label: {label!r}"

      with subtest("overlay root has the root context"):
          label = machine.succeed("getfattr -n security.selinux --only-values /mnt/overlay")
          assert label == "${rootContext}", f"unexpected /mnt/overlay label: {label!r}"

      with subtest("both paths are in the image"):
          machine.succeed("test -e /mnt/overlay/${file}")
          machine.succeed("test -e /mnt/overlay/${otherFile}")

      with subtest("root context does not override the file labels"):
          label = machine.succeed("getfattr -n security.selinux --only-values /mnt/overlay/${file}")
          assert "hostname_exec_t" in label, f"unexpected label: {label!r}"
    '';
}
