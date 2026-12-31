# Based on https://github.com/NixOS/nixpkgs/pull/396177/commits/394ec3e8b8a6415f28190d3a4fca717ab77a4ce5
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.security.selinux;

  cil = import ../lib/cil.nix { inherit lib; };

  moduleFiles = lib.mapAttrs (
    name: module:
    if builtins.isList module then pkgs.writeText "${name}.cil" (cil.render module) else module
  ) cfg.modules;

  policyDir = "${cfg.policyPackage}/etc/selinux/${cfg.type}";
in
{
  options.security.selinux = {
    enable = lib.mkEnableOption "SELinux";

    # Reference the policy package as a whole so we can have a single instance.enable
    # Maybe add an assertion somewhere saying that we should be monilithic?
    refpolicyPackage = lib.mkPackageOption pkgs "selinux-refpolicy-monolithic" { };

    modules = lib.mkOption {
      type = lib.types.attrsOf (lib.types.either lib.types.path (lib.types.listOf lib.types.raw));
      default = { };
      description = ''
        Extra CIL modules to include https://github.com/SELinuxProject/selinux/blob/main/secilc/docs/cil_introduction.md
      '';
    };

    # Combined CIL and policy.
    policyPackage = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Base refpolicy combined with custom cil modules";
      default = pkgs.callPackage ../pkgs/policy.nix { } {
        refpolicy = cfg.refpolicyPackage;
        policyType = cfg.type;
        extraModules = moduleFiles;
      };
    };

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
        default = [ ];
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

    security.lsm = [ "selinux" ];

    # needs var empty
    security.selinux.relabel.exclude = [ "/var/empty" ];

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
        after = [ "initrd-nixos-activation.service" ];
        before = [ "initrd-switch-root.service" ];
        requiredBy = [ "initrd-switch-root.service" ];
        unitConfig.DefaultDependencies = false;
        serviceConfig = {
          Type = "oneshot";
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
            ]) cfg.relabel.exclude)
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
