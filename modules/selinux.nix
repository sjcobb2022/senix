# Based on https://github.com/NixOS/nixpkgs/pull/396177/commits/394ec3e8b8a6415f28190d3a4fca717ab77a4ce5
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.security.selinux;

  policyDir = "${cfg.refpolicyPackage}/etc/selinux/${cfg.type}";

  #
  chattrVarEmpty = flag:
    "-"
    + lib.escapeShellArgs [
      (lib.getExe' pkgs.e2fsprogs "chattr")
      "-f"
      flag
      "/sysroot/var/empty"
    ];
in {
  options.security.selinux = {
    enable = lib.mkEnableOption "SELinux";

    # Reference the policy package as a whole so we can have a single instance.enable
    # Maybe add an assertion somewhere saying that we should be monilithic?
    refpolicyPackage = lib.mkPackageOption pkgs "selinux-refpolicy-monolithic" {};

    type = lib.mkOption {
      type = lib.types.str;
      description = "The SELinux policy type to load. Must match the name the policy package was built with.";
      default = "refpolicy";
    };

    mode = lib.mkOption {
      type = lib.types.enum [
        "enforcing"
        "permissive"
        "disabled"
      ];
      description = "The SELinux enforcement mode.";
      default = "permissive";
    };

    relabel = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.enable;
        defaultText = lib.literalExpression "config.security.selinux.enable";
      };

      fileContexts = lib.mkOption {
        type = lib.types.str;
        default = "${policyDir}/contexts/files/file_contexts";
        defaultText = lib.literalExpression ''"''${config.security.selinux.refpolicyPackage}/etc/selinux/''${config.security.selinux.type}/contexts/files/file_contexts"'';
      };

      # List of directories NOT to relabel
      exclude = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [
          "/var/empty"
        ];
      };
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernelPatches = [
      {
        name = "selinux";
        structuredExtraConfig = with lib.kernel; {
          SECURITY_SELINUX = yes;
        };
        patch = null;
      }
    ];

    security.lsm = ["selinux"];

    environment.etc = {
      "selinux/config".text = ''
        SELINUX=${cfg.mode}
        SELINUXTYPE=${cfg.type}
      '';

      # The policy is prebuilt, so it only needs to be linked into place.
      "selinux/${cfg.type}".source = policyDir;
    };

    environment.systemPackages = [
      pkgs.libselinux
      pkgs.policycoreutils
    ];

    boot.initrd.systemd = lib.mkIf cfg.relabel.enable {
      storePaths = [
        (lib.getExe' pkgs.policycoreutils "setfiles")
      ];
      services.selinux-relabel = {
        description = "Label root file system";
        after = ["initrd-nixos-activation.service"];
        before = ["initrd-switch-root.service"];
        requiredBy = ["initrd-switch-root.service"];
        unitConfig.DefaultDependencies = false;
        serviceConfig = {
          Type = "oneshot";
          # nixos marks /var/empty as immutable, but we need to add tags to it...
          # Wait do we...
          ExecStartPre = chattrVarEmpty "-i";
          ExecStopPost = chattrVarEmpty "+i";
          ExecStart = lib.escapeShellArgs (
            [
              (lib.getExe' pkgs.policycoreutils "setfiles")
              "-F"
              "-q"
              "-m"
              "-r"
              "/sysroot"
            ]
            ++ (lib.concatMap (d: [
                "-e"
                "/sysroot${d}"
              ])
              cfg.relabel.exclude)
            ++ [
              "/sysroot${cfg.relabel.fileContexts}"
              "/sysroot"
            ]
          );
        };
      };
    };
  };
}
