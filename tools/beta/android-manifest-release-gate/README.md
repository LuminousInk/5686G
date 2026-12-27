# Android export binary manifest release gate (read-only)

The Python gate checks ZIP/CRC/path safety, Android binary manifest typed attributes and IDs, provider authority uniqueness, launcher, expected package/version/SDK, ARM64 native ELF and unsigned markers. Exact local Godot 4.6 official release template positive; existing signed Android R4 structural negative (exact five confirmed manifest failures). No APK or key committed; no device-install failure or signature claim from this parser.

Official Godot non-Gradle exporter 4.6-stable source writes both Vulkan fields as strings and collapses all provider authorities to .fileprovider. A fixed compiled manifest must use numeric version ID0x01010519 types0x10/0x11, bool required ID0x0101028e type0x12, distinct FileProvider and AndroidX Startup authorities. This gate does not prove complete icon/resource resolution or actual install/launch. Also independently run both Android packaging tools and real device smoke.

For unsigned output use:
`python tools/beta/android-manifest-release-gate/apk_manifest_gate.py path/to/new-unsigned.apk --package com.luminousink.lonestar.beta --version-code 5 --version-name 0.1.4-friends-beta --min-sdk 24 --target-sdk 35 --vulkan required --vulkan-level 1 --vulkan-version 0x400003 --abi arm64-only --unsigned --require-lib liblimboai.android.template_release.arm64.so --require-lib libterrain.android.release.arm64.so`
Adjust explicit expected version to selected release. No signing unless complete unsigned build and validation pass. Private isolated tool/source gate only; not applied to owner/export branch.
