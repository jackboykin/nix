pin: final: _: {
  libplacebo-release = final.llvmStdenv.mkDerivation {
    pname = "libplacebo";
    inherit (pin) version;
    src = final.fetchgit {
      inherit (pin) url rev hash;
      fetchSubmodules = false;
    };

    env = final.tune;
    strictDeps = true;
    mesonBuildType = "release";
    mesonAutoFeatures = "disabled";

    postPatch = ''
      substituteInPlace meson.build --replace-fail 'python_env.append' '#'
    '';

    nativeBuildInputs = with final; [meson ninja pkg-config python3Packages.jinja2];

    buildInputs = with final; [
      fast-float
      lcms2
      libdovi
      shaderc
      vulkan-headers
      vulkan-loader
      xxhash
    ];

    mesonFlags = [
      "-Db_lto=true"
      "-Db_lto_mode=thin"
      "-Ddemos=false"
      "-Dvulkan-registry=${final.vulkan-headers}/share/vulkan/registry/vk.xml"
      "-Ddovi=enabled"
      "-Dlcms=enabled"
      "-Dlibdovi=enabled"
      "-Dshaderc=enabled"
      "-Dvk-proc-addr=enabled"
      "-Dvulkan=enabled"
      "-Dxxhash=enabled"
    ];
  };
}
