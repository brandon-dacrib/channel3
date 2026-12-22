# Security reporting

Do not put credentials, private server URLs, ROMs, or exploit details in public
issues. Send private vulnerability reports to **support@channel3.games**. GitHub's
**Security → Report a vulnerability** may also be used where it is enabled.

The latest development revision is the maintenance target. Historical TestFlight
builds are not a promise of ongoing security support. This prototype has not had
an independent security audit.

Reports should describe the affected revision, impact, and minimal reproduction
using synthetic data. Areas of interest include pairing/token handling, archive
extraction, downloaded content, save synchronization, and native emulator cores.
Never include live tokens or third-party game content with a report.

## What the app trusts

Channel 3 is a client for one RomM server that its owner pairs it with. A report
is most useful when it is clear which of these boundaries it crosses.

- **The paired server is trusted with the device token, and with nothing else on
  the device.** The token is sent only to the paired origin — the same scheme,
  host and port. Artwork and logo URLs that RomM's metadata points at other hosts
  are fetched without it. A server that can make the app send the token
  elsewhere, write outside the app's cache, or crash the app from library
  metadata alone is in scope.
- **Content from the server reaches native code.** ROMs, save states, battery
  saves and firmware are handed to bundled libretro cores: third-party C and C++
  emulators that were not written to withstand hostile input. The host checks
  what it can (archive paths and sizes, save sizes, state buffer lengths), but a
  malformed ROM can still crash a core, and may do worse. Pair only with a server
  whose library you trust. Defects in a core's own parsing are best reported to
  that core's upstream as well.
- **Plain HTTP is allowed on the local network**, because that is how most
  self-hosted RomM servers are reached. The token then crosses that network
  unencrypted. An address entered with `https://` is never downgraded.
- **Server discovery trusts the local network.** It looks for `romm` under the
  DHCP search domains and at `romm.local`, and offers the first host that answers
  as RomM. Another machine on that network could answer in its place, so the
  address found is shown before pairing and can be replaced by typing one.
