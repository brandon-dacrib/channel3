# Security reporting

Do not put credentials, private server URLs, ROMs, or exploit details in public
issues. Once this repository is public, use GitHub's **Security → Report a
vulnerability** if private vulnerability reporting has been enabled. A private
reporting channel must be verified before repository publication; its setup is
tracked in docs/distribution-readiness.md.

The latest development revision is the maintenance target. Historical TestFlight
builds are not a promise of ongoing security support. This prototype has not had
an independent security audit.

Reports should describe the affected revision, impact, and minimal reproduction
using synthetic data. Areas of interest include pairing/token handling, archive
extraction, downloaded content, save synchronization, and native emulator cores.
Never include live tokens or third-party game content with a report.
