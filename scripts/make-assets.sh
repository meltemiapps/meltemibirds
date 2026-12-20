#!/usr/bin/env bash
# Makes the app icons, the in-app logo and the colours from Design/icon-1024.png.
# Xcode derives every iPhone, iPad and Apple Watch size from the 1024 px icon. tools/icon.py makes that picture, without an alpha channel.
set -euo pipefail
cd "$(dirname "$0")/.."
INFO='"info":{"author":"xcode","version":1}'
icon() { # folder, platform
  mkdir -p "$1/AppIcon.appiconset"; echo "{$INFO}" > "$1/Contents.json"
  sips -s format png -z 1024 1024 Design/icon-1024.png --out "$1/AppIcon.appiconset/AppIcon-1024.png" >/dev/null
  echo '{"images":[{"filename":"AppIcon-1024.png","idiom":"universal","platform":"'$2'","size":"1024x1024"}],'"$INFO}" > "$1/AppIcon.appiconset/Contents.json"
  sips -g pixelWidth -g pixelHeight -g hasAlpha "$1/AppIcon.appiconset/AppIcon-1024.png"
}
icon App/Assets.xcassets ios
icon Watch/Assets.xcassets watchos
A=Shared/Resources/Shared.xcassets; mkdir -p $A; echo "{$INFO}" > $A/Contents.json
logo() { # name, size in points. Apple asks for pictures no larger than their space in Live Activities, so there is a small one.
  mkdir -p $A/$1.imageset
  for s in 2 3; do sips -s format png -z $(($2*s)) $(($2*s)) Design/icon-1024.png --out $A/$1.imageset/logo@${s}x.png >/dev/null; done
  echo '{"images":[{"filename":"logo@2x.png","idiom":"universal","scale":"2x"},{"filename":"logo@3x.png","idiom":"universal","scale":"3x"}],'"$INFO}" > $A/$1.imageset/Contents.json
}
logo Logo 160
logo LogoSmall 56
color() { mkdir -p $A/$1.colorset; echo '{"colors":[{"idiom":"universal","color":{"color-space":"srgb","components":{"red":"'$2'","green":"'$3'","blue":"'$4'","alpha":"1.000"}}}],'"$INFO}" > $A/$1.colorset/Contents.json; }
color AccentColor 0x6E 0xE7 0xB7
color LaunchBackground 0x06 0x1A 0x2B
