# SameBoy core notices

The first production emulator core is built from the pinned `Vendor/SameBoy`
submodule at `213a12ce93d66b105a113debd9396306066a7cfc`. SameBoy is distributed
under the Expat (MIT) license; its complete notice is retained in
[`Vendor/SameBoy/LICENSE`](../Vendor/SameBoy/LICENSE).

The build generates SameBoy's included open boot ROMs using the pinned
`Vendor/rgbds` submodule at `d1829ed92327a9f9210ffd45d865331f24dfa4e6`.
The source, tool revision, Apple SDK target, and output architecture are
validated by `Scripts/build-sameboy-core.sh`.
