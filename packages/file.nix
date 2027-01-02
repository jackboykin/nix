# a file as it is, fetched when something is built from it
url: hash:
derivation {
  name = baseNameOf url;
  system = "builtin";
  builder = "builtin:fetchurl";
  inherit url;
  urls = [url];
  outputHashMode = "flat";
  outputHash = hash;
  preferLocalBuild = true;
  unpack = false;
  executable = false;
}
