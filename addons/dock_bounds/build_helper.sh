#!/bin/sh
set -eu

source_file=$1
helper=$2
native_dir=$(dirname "$helper")

if [ -f "$helper" ] && [ "$helper" -nt "$source_file" ] && [ "$helper" -nt "$0" ] &&
    /usr/bin/lipo "$helper" -verify_arch arm64 &&
    /usr/bin/lipo "$helper" -verify_arch x86_64 &&
    /usr/bin/codesign --verify "$helper"; then
    exit 0
fi

mkdir -p "$native_dir"
staging=$(mktemp -d "$native_dir/build.XXXXXX")
trap 'command rm -rf "$staging"' EXIT
sdk=$(/usr/bin/xcrun --sdk macosx --show-sdk-path)
command cp "$source_file" "$staging/DockBounds.swift"
for arch in arm64 x86_64; do
    minimum_os=12.0
    # Recent Apple Silicon CLTs supply the older Swift back-deployment archives
    # only for arm64. macOS 14 supplies the required Intel runtime itself.
    if [ "$arch" = x86_64 ]; then minimum_os=14.0; fi
    /usr/bin/xcrun --sdk macosx swiftc -swift-version 6 -O -target "$arch-apple-macosx$minimum_os" \
        -sdk "$sdk" -module-cache-path "$native_dir/ModuleCache" \
        "$staging/DockBounds.swift" -o "$staging/$arch"
done
/usr/bin/lipo -create "$staging/arm64" "$staging/x86_64" -output "$staging/DockBounds"
/usr/bin/codesign --force --sign - --identifier as.ason.dockrail.bounds "$staging/DockBounds"
/usr/bin/codesign --verify --strict "$staging/DockBounds"
cmp -s "$source_file" "$staging/DockBounds.swift"
command mv -f "$staging/DockBounds" "$helper"
