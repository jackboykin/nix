final: _: let
  inherit (final) lib;

  fetch = pin: {
    nativeBuildInputs,
    check,
  }:
    final.fetchurl {
      name = lib.concatStringsSep "-" [
        "verified"
        (builtins.substring 0 8 (builtins.hashString "sha256" check))
        (lib.strings.sanitizeDerivationName (lib.replaceStrings ["%2B"] ["+"] (baseNameOf pin.url)))
      ];
      urls = (pin.mirrors or []) ++ [pin.url];
      inherit (pin) hash;
      inherit nativeBuildInputs;
      postFetch = ''
        set -euo pipefail
        export SSL_CERT_FILE=${final.cacert}/etc/ssl/certs/ca-bundle.crt
        cd "$(mktemp -d)"
        ${check}
      '';
    };

  sha256 = ''"$(sha256sum "$downloadedFile" | cut -d" " -f1)"'';
in {
  verify = {
    developerId = pin: {
      team,
      paths,
    }:
      fetch pin {
        nativeBuildInputs = with final; [_7zz gnutar unzip];
        check = ''
          req='anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = "${team}"'
          notarized=' and notarized'
          case ${lib.escapeShellArg (baseNameOf pin.url)} in
            *.dmg)
              if /usr/bin/codesign --verify --strict -R="$req and notarized" "$downloadedFile" 2>/dev/null; then
                notarized=
              fi
              7zz x -bso0 -bsp0 -snld -y "$downloadedFile"
              ;;
            *.zip) unzip -q "$downloadedFile" ;;
            *.tar.* | *.tgz) tar -xf "$downloadedFile" ;;
            *) cp "$downloadedFile" ${lib.escapeShellArg (baseNameOf pin.url)} ;;
          esac
          shopt -s nullglob
          for want in ${lib.escapeShellArgs paths}; do
            found=($want)
            if [ ''${#found[@]} -eq 0 ]; then
              echo "verify: $want is missing from the download" >&2
              exit 1
            fi
            for code in "''${found[@]}"; do
              /usr/bin/codesign --verify --strict --deep -R="$req$notarized" "$code"
            done
          done
        '';
      };

    attested = pin: {
      repo,
      identity,
    }:
      fetch pin {
        nativeBuildInputs = with final; [gh jq];
        check = ''
          curl -sSfL -H "Accept: application/vnd.github+json" \
            "https://api.github.com/repos/${repo}/attestations/sha256:${sha256}" \
            | jq -c '.attestations[].bundle' > bundles.jsonl
          HOME=$PWD GH_CONFIG_DIR=$PWD/gh gh attestation verify "$downloadedFile" \
            --bundle bundles.jsonl --repo ${repo} --cert-identity ${lib.escapeShellArg identity}
        '';
      };

    minisign = pin: key:
      fetch pin {
        nativeBuildInputs = [final.minisign];
        check = ''
          for url in ${lib.escapeShellArgs ((pin.mirrors or []) ++ [pin.url])}; do
            curl -sSfL "$url.minisig" -o sig && break
          done
          comment=$(minisign -V -Q -p ${key} -m "$downloadedFile" -x sig)
          case "$comment" in
            *"file:${baseNameOf pin.url}"[[:space:]]* | *"file:${baseNameOf pin.url}") ;;
            *)
              echo "verify: signature is for another file: $comment" >&2
              exit 1
              ;;
          esac
        '';
      };

    pgpSignature = pin: {
      key,
      signature ? "${pin.url}.sig",
    }:
      fetch pin {
        nativeBuildInputs = [final.sequoia-sop];
        check = ''
          curl -sSfL ${lib.escapeShellArg signature} -o file.sig
          sqop verify file.sig ${key} < "$downloadedFile" > /dev/null
        '';
      };

    pgpSums = pin: {
      sums,
      key,
    }:
      fetch pin {
        nativeBuildInputs = [final.sequoia-sop];
        check = ''
          curl -sSfL ${lib.escapeShellArg sums} | sqop inline-verify ${key} > sums
          if ! awk -v sum=${sha256} -v name=${lib.escapeShellArg (baseNameOf pin.url)} \
            '$1 == sum && ($2 == name || $2 == "*" name) { found = 1 } END { exit !found }' sums; then
            echo "verify: checksum differs from the signed list" >&2
            exit 1
          fi
        '';
      };

    pgpManifest = pin: {
      manifest,
      key,
      checksum,
    }:
      fetch pin {
        nativeBuildInputs = with final; [jq sequoia-sop];
        check = ''
          curl -sSfL ${lib.escapeShellArg manifest} -o manifest.json
          curl -sSfL ${lib.escapeShellArg "${manifest}.sig"} -o manifest.sig
          sqop verify manifest.sig ${key} < manifest.json > /dev/null
          if [ "$(jq -r .version manifest.json)" != ${lib.escapeShellArg pin.version} ]; then
            echo "verify: manifest is for $(jq -r .version manifest.json)" >&2
            exit 1
          fi
          if [ "$(jq -r ${lib.escapeShellArg checksum} manifest.json)" != ${sha256} ]; then
            echo "verify: checksum differs from the signed manifest" >&2
            exit 1
          fi
        '';
      };

    npmSignature = pin: key: let
      registry = "https://registry.npmjs.org/";
      name = lib.head (lib.splitString "/-/" (lib.removePrefix registry pin.url));
    in
      fetch pin {
        nativeBuildInputs = with final; [jq openssl];
        check = ''
          curl -sSfL ${lib.escapeShellArg "${registry}${name}/${pin.version}"} -o meta.json
          integrity=$(jq -r .dist.integrity meta.json)
          if [ "$integrity" != "sha512-$(openssl dgst -sha512 -binary "$downloadedFile" | base64 -w0)" ]; then
            echo "verify: file differs from the registry's integrity" >&2
            exit 1
          fi
          printf '%s' ${lib.escapeShellArg "${name}@${pin.version}:"}"$integrity" > message
          for sig in $(jq -r '.dist.signatures[].sig' meta.json); do
            echo "$sig" | base64 -d > sig
            openssl dgst -sha256 -verify ${key} -signature sig message > /dev/null && exit 0
          done
          echo "verify: no registry signature matches the key" >&2
          exit 1
        '';
      };
  };
}
