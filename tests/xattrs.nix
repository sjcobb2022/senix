{ pkgs, ... }:
let
  hostname = pkgs.writeTextFile {
    name = "test-overlay-hostname";
    destination = "/bin/hostname";
    executable = true;
    text = ''
      #!/bin/sh
      echo overlay-metacopy-contents
    '';
  };

  mkErofs = pkgs.callPackage ../pkgs/closure-2-erofs.nix { };

  metadataImage = mkErofs {
    closure = pkgs.closureInfo { rootPaths = [ hostname ]; };
    contexts = "${pkgs.selinux-refpolicy-monolithic}/etc/selinux/refpolicy/contexts/files";
  };
in
pkgs.testers.nixosTest {
  name = "overlay-metacopy";

  nodes.machine = {
    boot.kernelModules = [
      "loop"
      "erofs"
      "overlay"
    ];

    virtualisation.additionalPaths = [
      metadataImage
      hostname
    ];

    # So we have getfattr
    environment.systemPackages = [ pkgs.attr ];
  };

  testScript =
    let
      file = "${builtins.baseNameOf hostname}/bin/hostname";
    in
    ''
      machine.wait_for_unit("multi-user.target")

      with subtest("set up metadata and real layers"):
          machine.succeed(
              "mkdir -p /meta /real /mnt/overlay",
              "cp ${metadataImage} /run/meta.erofs",
              "mount -t erofs -o loop,ro /run/meta.erofs /meta",
              "cp -a ${hostname} /real/",
          )

      with subtest("metadata layer files have metacopy xattr"):
          machine.succeed("getfattr -h -n trusted.overlay.metacopy /meta/${file}")

      with subtest("metadata layer has the size of the real file"):
          meta_size = machine.succeed("stat -c %s /meta/${file}").strip()
          real_size = machine.succeed("stat -c %s /real/${file}").strip()
          assert meta_size == real_size, f"size mismatch: meta {meta_size}, real {real_size}"

      with subtest("overlay of is still an executable"):
          machine.succeed(
              "mount -t overlay overlay -o lowerdir=/meta:/real,metacopy=on,redirect_dir=on /mnt/overlay"
          )
          output = machine.succeed("/mnt/overlay/${file}").strip()
          assert output == "overlay-metacopy-contents", f"unexpected output: {output!r}"

      with subtest("overlay file has the selinux xattr"):
          label = machine.succeed("getfattr -n security.selinux --only-values /mnt/overlay/${file}")
          assert "hostname_exec_t" in label, f"unexpected label: {label!r}"
    '';
}
