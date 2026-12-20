#!/bin/bash
set -eu
cd "$(dirname "$0")"
for sdk in iphoneos iphonesimulator; do
  target=air64-apple-ios17.0
  if [ "$sdk" = iphonesimulator ]; then target="$target-simulator"; fi
  folder="../Aidoku/App/Resources/Assets.xcassets/WaterWave$sdk.dataset"
  mkdir -p "$folder"
  xcrun -sdk "$sdk" metal -target "$target" -std=metal3.1 TouchWave.metal -o "$folder/Wave.bin"
  echo '{"data":[{"filename":"Wave.bin","idiom":"universal"}],"info":{"author":"xcode","version":1}}' > "$folder/Contents.json"
done
