#!/usr/bin/env bash
# Copies the complete discoverable license files and exact source pins for the
# bundled binary closure into the app. This supplements, rather than replaces,
# the reviewed THIRD_PARTY_NOTICES summary.
set -euo pipefail

# Shared helpers (submodule walker); the embed phase sources this too, but the
# script is also run standalone by the release-readiness test.
source "$PROJECT_DIR/Scripts/libretro-core-symbols.sh"

readonly legal_path="${TARGET_BUILD_DIR:?}/${UNLOCALIZED_RESOURCES_FOLDER_PATH:?}/Legal"
readonly licenses_path="$legal_path/ThirdPartyLicenses"
readonly manifests_path="$legal_path/CoreManifests"
readonly bundled_vendors=(
  Gambatte Bsnes FCEUmm MGBA PUAE Stella2014 Atari800 ProSystem
  VirtualJaguar Handy VICE Gearcoleco PrBoom DOSBoxPure BeetleNGP
  MelonDS BeetlePCFX PCSXReARMed BlastEm Gearsystem BeetlePCEFast
  BeetleSaturn BeetleVB BeetleWSwan Mupen64PlusNext
)

test -n "$TARGET_BUILD_DIR"
test -n "$UNLOCALIZED_RESOURCES_FOLDER_PATH"
rm -rf "$legal_path"
mkdir -p "$licenses_path" "$manifests_path"

cp -X "$PROJECT_DIR/LICENSE" "$legal_path/channel3-AGPL-3.0.txt"
cp -X "$PROJECT_DIR/THIRD_PARTY_NOTICES.md" "$legal_path/THIRD_PARTY_NOTICES.md"
cp -X "$PROJECT_DIR/PRIVACY.md" "$legal_path/PRIVACY.md"
cp -X "$PROJECT_DIR"/LibretroCores/*-core.json "$manifests_path/"
mkdir -p "$licenses_path/Aptabase" "$licenses_path/Gearsystem" "$licenses_path/Gearcoleco"
cp -X "$PROJECT_DIR/docs/notices/aptabase-MIT.txt" "$licenses_path/Aptabase/LICENSE.txt"
# These compiled files carry complete MIT notices in their opening comment,
# which filename-based discovery cannot find. Preserve the upstream wording.
for vendor_name in Gearsystem Gearcoleco; do
  awk '/\/\*\*/ { notice = 1 } notice { print } notice && /\*\// { exit }' \
    "$PROJECT_DIR/Vendor/$vendor_name/platforms/shared/dependencies/miniz/miniz.c" \
    > "$licenses_path/$vendor_name/miniz-MIT.txt"
  test -s "$licenses_path/$vendor_name/miniz-MIT.txt"
done

# Mupen64Plus-Next components whose only license text is a file header:
# xxHash (BSD-2-Clause), libretro-common (MIT), and the bundled zlib and
# libpng. Angrylion has no notice anywhere in the tree (gap register G22).
mkdir -p "$licenses_path/Mupen64PlusNext"
for header in xxHash/xxhash.h:xxHash-BSD-2-Clause.txt \
  libretro-common/glsm/glsm.c:libretro-common-MIT.txt \
  custom/dependencies/libzlib/zlib.h:zlib-license.txt; do
  awk '/\/\*/ { notice = 1 } notice { print } notice && /\*\// { exit }' \
    "$PROJECT_DIR/Vendor/Mupen64PlusNext/${header%%:*}" \
    > "$licenses_path/Mupen64PlusNext/${header##*:}"
  test -s "$licenses_path/Mupen64PlusNext/${header##*:}"
done
awk '/COPYRIGHT NOTICE, DISCLAIMER, and LICENSE:/ { notice = 1 } notice { print } notice && /END OF COPYRIGHT NOTICE/ { exit }' \
  "$PROJECT_DIR/Vendor/Mupen64PlusNext/custom/dependencies/libpng/png.h" \
  > "$licenses_path/Mupen64PlusNext/libpng-license.txt"
test -s "$licenses_path/Mupen64PlusNext/libpng-license.txt"
# GlideHQ's notice is named gpl-2.0.txt, which filename discovery misses.
mkdir -p "$licenses_path/Mupen64PlusNext/GLideN64/licenses/GlideHQ"
cp -X "$PROJECT_DIR/Vendor/Mupen64PlusNext/GLideN64/licenses/GlideHQ/gpl-2.0.txt" \
  "$licenses_path/Mupen64PlusNext/GLideN64/licenses/GlideHQ/gpl-2.0.txt"

for vendor_name in "${bundled_vendors[@]}"; do
  vendor_path="$PROJECT_DIR/Vendor/$vendor_name"
  test -d "$vendor_path"
  while IFS= read -r -d '' notice_path; do
    relative_path="${notice_path#"$vendor_path/"}"
    destination="$licenses_path/$vendor_name/$relative_path"
    mkdir -p "$(dirname "$destination")"
    cp -X "$notice_path" "$destination"
  done < <(find "$vendor_path" -type f \( \
    -iname 'COPYING*' -o -iname 'LICENSE*' -o -iname 'LICENCE*' -o \
    -iname 'NOTICE*' -o -iname 'AUTHORS*' \) -print0)
done

{
  echo "Channel 3 commit: $(git -C "$PROJECT_DIR" rev-parse HEAD)"
  echo "build number: ${CURRENT_PROJECT_VERSION:-unknown}"
  echo
  core_submodule_status_recursive "$PROJECT_DIR"
} > "$legal_path/SOURCE_PROVENANCE.txt"

# Relative paths keep the checksum file valid after archiving or installation.
(cd "$legal_path" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 shasum -a 256) \
  > "$legal_path/SHA256SUMS"
