# Review: Godot 4.6 non-Gradle unsigned Android export repair

## Scope
Prefer official Godot Gradle export with the matching Android SDK, JDK and Gradle dependencies. This narrow fallback is for a newly exported, locally authorized **unsigned** Godot 4.6 APK only when its exact manifest exhibits the known exporter bug. It does not patch existing signed APKs, bypass package verification, change game logic, assets, native libraries, or implement signing. Do not use on arbitrary APKs or other exporter versions. An unknown structure is HOLD. No APK bytes, secrets, signing commands or private delivery links accompany this review.

Source files (Python standard library only):
- `apk_manifest_gate.py` SHA256 `37fb01f50ee08080fd8b334e3fbe34feee0ca234b5135aa68be65766ec2c7170`. Independently parses binary AXML types and resource IDs, verifies exact package/version/SDK, provider and launcher, ABI ELF headers, CRC and unsigned markers.
- `repair_unsigned_manifest.py` SHA256 `afc235796ba2c36622245c18c3b5da30187f85a4fee8f719c1c9392d7ff84c3a`. Exact runnable repair used on fresh R5. Requires pinned APK/manifest hashes, strict expected pool/map/element roles, no signature markers, five exact typed or string attribute changes. Preserves original string bytes/indices, all other AXML node bytes and semantics and every other ZIP member's uncompressed SHA256, size, method and order. Output exclusive new path. Calls independent gate. Missing themed icon is explicit HOLD, not pass.
- Exact official themed-icon restoration was performed separately and verified; this review includes only the two executed Python tools. The resource must be restored from the matching pinned template in a new unsigned output, never by relinking the resource table.

## Exactly accepted manifest edits
| Element | Field | Original | Corrected |
| --- | --- | --- | --- |
| Vulkan level | android:required | string false | boolean type 0x12, value 0, framework ID 0x0101028e |
| Vulkan level | android:version | string 1, ID absent | decimal integer type 0x10, value 1, framework ID 0x01010519 |
| Vulkan version | android:required | string true | boolean type 0x12, value 0xffffffff, ID 0x0101028e |
| Vulkan version | android:version | string 0x400003, ID absent | hex integer type 0x11, value 0x400003, framework ID 0x01010519 |
| InitializationProvider | android:authorities | same package.fileprovider as FileProvider | package.androidx-startup, string type 3, ID 0x01010018 |

In actual R5: pool 100→101 strings, resource map 41→95 with zero-filled holes and version name index 94; original map prefix and pool bytes preserved. FileProvider unchanged. Android 15 platform IDs and parser behavior corroborated by primary AOSP sources: https://raw.githubusercontent.com/aosp-mirror/platform_frameworks_base/android-15.0.0_r1/core/res/res/values/public-final.xml and https://raw.githubusercontent.com/aosp-mirror/platform_frameworks_base/android-15.0.0_r1/libs/androidfw/ResourceTypes.cpp (getAttributeNameResID). Vulkan types/requirements documentation: https://developer.android.com/guide/topics/manifest/uses-feature-element.

## Reproducible procedure (only unsigned local input)
Use already installed matching official Android SDK build tools. Pin fresh unsigned APK and manifest hashes from the actual exporter receipt; do not copy the historical hashes into a new release. Strictly require the intended package, version, SDK, and ABI. Example:

```sh
python repair_unsigned_manifest.py "$FRESH_UNSIGNED" "$MANIFEST_FIXED_UNSIGNED" \
  --input-sha256 "$FRESH_APK_SHA" --manifest-sha256 "$FRESH_MANIFEST_SHA" \
  --package "$PACKAGE" --version-code "$VERSION_CODE" --version-name "$VERSION_NAME" \
  --min-sdk 24 --target-sdk 35 \
  --require-lib liblimboai.android.template_release.arm64.so \
  --require-lib libterrain.android.release.arm64.so
```

An ordinary exit 0 means manifest technical pass, **not release approval**. If the result is specifically HOLD_THEMED_ICON_MISSING and all independent manifest checks pass, preserve that diagnostic unsigned artifact; no other failure is admissible. Restore exactly the missing official template XML in a separate step. The already published matching Godot 4.6 template SHA256 is `37f0752b50b333c475c532e8f9c79f0d92e52c940fa74a538487c667186c8c99`. The existing file `res/mipmap-anydpi-v26/themed_icon.xml` is 548 bytes with SHA256 `645458bb3f04e0aa02e5cc2d763904a67a625ac00aba107fe47e0f4ce10c9b8c`. It references exactly existing mipmap IDs 0x7f0a0001 background, 0x7f0a0002 foreground, 0x7f0a0003 monochrome; actual target resource 0x7f0a0004 themed_icon already maps to that missing path. Verify those IDs and dependencies in the actual resource table before addition. Do not relink or rewrite resources.arsc, regenerate art or suppress warnings. The actual separate restoration appended the existing pinned template entry to a new unsigned copy and verified member hashes and resource-table references. No unexecuted wrapper is supplied here.
No other resource warning allowed. Required third-party license/notices, if any, are separately audited packaging requirements, not manifest or icon changes.

Perform ordinary unsigned ZIP alignment to a fresh file and verify; do not alter signed packages:
```sh
"$ZIPALIGN" -P 16 4 "$COMPLETE_UNSIGNED_UNALIGNED" "$ALIGNED_UNSIGNED"
"$ZIPALIGN" -c -P 16 4 "$ALIGNED_UNSIGNED"
python apk_manifest_gate.py "$ALIGNED_UNSIGNED" --package "$PACKAGE" \
  --version-code "$VERSION_CODE" --version-name "$VERSION_NAME" --min-sdk 24 --target-sdk 35 \
  --vulkan required --vulkan-level 1 --vulkan-version 0x400003 --abi arm64-only --unsigned \
  --require-lib liblimboai.android.template_release.arm64.so \
  --require-lib libterrain.android.release.arm64.so
"$AAPT" dump xmltree "$ALIGNED_UNSIGNED" AndroidManifest.xml
"$AAPT2" dump xmltree "$ALIGNED_UNSIGNED" --file AndroidManifest.xml
"$AAPT" dump badging "$ALIGNED_UNSIGNED"
"$AAPT2" dump badging "$ALIGNED_UNSIGNED"
"$AAPT2" dump resources "$ALIGNED_UNSIGNED"
```
Require zero errors/warnings, verify exact intended typed attributes/authorities, and compare uncompressed SHA/size/method for every original payload member after alignment. No APK writing or credentials beyond the unsigned preparation described here. Subsequent release handling is outside this tool's scope.

## Actual R5 evidence (independently re-read and payload-hashed)
| Stage | Bytes | ZIP members | SHA256 |
| --- | ---: | ---: | --- |
| Fresh credits unsigned exporter input | 194122879 | 1531 | e3dfe59e214306817f6317c49eafff8b031abf7e16cb8cac377bcd9b6e0c4ac9 |
| Manifest corrected unsigned | 194100578 | 1531 | 6dec909b0ac058d4da42b5a34871c5495a44444805b33646e2d5ff39eaa51d36 |
| Complete unsigned before alignment | 194120815 | 1548 | 905ef9a9d5ed01d3b84743f170f56670ec22876cfebacfe7f963e1d1d8eeec5c |
| Complete aligned unsigned | 194143116 | 1548 | 2abfa25353a2328a1bb1b2c87cad0b8fe0ab0c5f883117308ddcbdb1b9d1aa18 |
| Final private APK (read-only audit) | 194300435 | 1551 | baf619cc22919c90f6b22ca9f582a569583dbe67af82f53ae5b34e8ef0add544 |

Original AXML 8208 B SHA256 b770e2e602608c318c6564d5db6b6efb743edea8ec03b53eedb66ed80df48130. Corrected 8524 B SHA256 e0f5d98f901d3046f6adc6ca8bb129f8346c978fae9899a7f583d624c2506f50. Exact 1530 nonmanifest member checks passed across repair; only AXML changed. Separately adding missing exact icon XML plus 16 license/notice entries preserved all 1531 existing entries. Alignment preserved 1548/1548 member SHA256, size, compression method, names. Final private APK retains all 1548 complete unsigned entries exactly; only three conventional archive signature members added, no game payload changes. Original source art/native assets unchanged by the repair. No claim that export's separate in-app credits changes were part of manifest repair.

Actual complete unsigned independent gate PASS, zero errors, CRC, arm64-only and four native AArch64 ELF shared objects (Godot, libc++, LimboAI, Terrain3D), com.luminousink.lonestar.beta versionCode 5 / 0.1.4-friends-beta, min24 target35, extractNativeLibs true, exact launcher, separate provider authorities and corrected Vulkan policy. Actual final private APK gate PASS as signed inspection; no signing performed by this review. Root release process separately verified matching signer; no signer certificate or private signing details included. Final unsigned and final private APK both independently rechecked `zipalign -c -P 16 4` exit0. Both AAPT badging and AAPT2 resource-error receipts zero bytes for unsigned and final private package. The original malformed version had legacy AAPT badging exit1, string-typed required attribute; original icon absence generated AAPT2 warning. After restoration, read-only actual icon resource check and exact official XML tree comparison passed. No physical Android install, update, rendering, gameplay or phone FPS claim. The fallback is a controlled exporter compatibility workaround, not a general APK editor.
