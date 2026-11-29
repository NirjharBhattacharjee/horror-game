#!/usr/bin/env bash
# Run the pinned Godot: tools/godot.sh <args>
# Uses $GODOT if set. Otherwise downloads the official build once into the cache.
set -euo pipefail

VERSION=4.7.2-stable
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64)
    ZIP=Godot_v${VERSION}_linux.x86_64.zip
    SHA512=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
    BIN=Godot_v${VERSION}_linux.x86_64
    ;;
  Darwin-*)
    ZIP=Godot_v${VERSION}_macos.universal.zip
    SHA512=38aa16e5bba2083941fc5b3e54be0089bd4cc35e32415f5b9fd9a8a6a7b9818255d44532ea8ef94b5aef56c4b407c2d634fa4f657e4ebe681ebbf59b7bac69ca
    BIN=Godot.app/Contents/MacOS/Godot
    ;;
  *)
    echo "godot.sh: no pinned build for $(uname -s) $(uname -m); set GODOT" >&2
    exit 1
    ;;
esac

if [[ -z "${GODOT:-}" ]]; then
  DIR="${XDG_CACHE_HOME:-$HOME/.cache}/godot/$VERSION"
  GODOT="$DIR/$BIN"
  if [[ ! -x "$GODOT" ]]; then
    mkdir -p "$DIR"
    TMP="$(mktemp -d "$DIR.tmp.XXXXXX")" # same filesystem, so mv is a rename
    trap 'rm -rf "$TMP"' EXIT
    echo "godot.sh: downloading $ZIP" >&2
    curl -fsSL -o "$TMP/$ZIP" "https://github.com/godotengine/godot/releases/download/$VERSION/$ZIP"
    if command -v sha512sum >/dev/null; then
      echo "$SHA512  $TMP/$ZIP" | sha512sum -c - >/dev/null
    else
      echo "$SHA512  $TMP/$ZIP" | shasum -a 512 -c - >/dev/null
    fi
    # Unzip beside the download and move it in whole, so an interrupted run
    # never leaves a truncated binary in the cache.
    unzip -q "$TMP/$ZIP" -d "$TMP/out"
    rm -rf "${DIR:?}/${BIN%%/*}"
    mv "$TMP/out/${BIN%%/*}" "$DIR/"
    rm -rf "$TMP"
    trap - EXIT
  fi
fi

exec "$GODOT" "$@"
