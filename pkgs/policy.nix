{
  lib,
  stdenvNoCC,
  linkFarm,
  writeText,
  policycoreutils,
  libselinux,
  refpolicy,
  policyType ? "refpolicy",
  extraModules ? { },
}:
let
  semanageConf = writeText "semanage.conf" ''
    compiler-directory = ${policycoreutils}/libexec/selinux/hll
    # Don't derive home directory labels from the build sandbox's users.
    usepasswd = false

    [setfiles]
    path = ${lib.getExe' policycoreutils "setfiles"}
    args = -q -c $@ $<
    [end]

    [sefcontext_compile]
    path = ${lib.getExe' libselinux "sefcontext_compile"}
    args = $@
    [end]
  '';

  # semodule names a CIL module after its file name.
  moduleDir = linkFarm "selinux-extra-modules" (
    lib.mapAttrs' (name: lib.nameValuePair "${name}.cil") extraModules
  );

  cilFiles = map (name: "${moduleDir}/${name}.cil") (lib.attrNames extraModules);
in
stdenvNoCC.mkDerivation {
  name = "selinux-policy-${policyType}";

  dontUnpack = true;
  dontFixup = true;
  strictDeps = true;

  nativeBuildInputs = [ policycoreutils ];

  buildPhase = ''
    runHook preBuild

    mkdir -p root/etc/selinux root/var/lib/selinux
    cp -r ${refpolicy}/etc/selinux/${policyType} root/etc/selinux/
    chmod -R u+w root

    semodule -n -p "$PWD/root" -g ${semanageConf} -s ${policyType} \
      -i ${refpolicy}/share/selinux/${policyType}/*.pp ${lib.escapeShellArgs cilFiles}

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/etc/selinux
    cp -r root/etc/selinux/${policyType} $out/etc/selinux/

    runHook postInstall
  '';

  passthru = { inherit policyType; };
}
