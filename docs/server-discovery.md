# RomM server discovery on Apple platforms

**Status:** implemented and verified on the Apple TV Simulator
**Last verified:** July 16, 2026 (discovery); September 14, 2026 (typed addresses)

## Goal

When no server has been saved, the app should look for a host whose single-label DNS
name is `romm`. It must honor the DNS search domains supplied to the Apple TV by DHCP.
It must not embed knowledge of a particular household, domain, address, or reverse
proxy.

For example, if DHCP supplies `dacrib.net` as a search domain, discovery should derive
and test:

```text
https://romm.dacrib.net
```

The domain in this example is learned from the active system resolver. It is not an
application default or preferred server.

## Why testing only `https://romm` is insufficient

The system resolver correctly applies a DHCP search domain when resolving the
single-label host `romm`. However, DNS expansion and TLS server identity are separate
operations.

An HTTPS request whose URL is `https://romm` still uses `romm` as its HTTP host and TLS
server name. The networking stack does not rewrite the URL host to the expanded DNS
name. A name-based reverse proxy can therefore choose its default virtual host instead
of the RomM virtual host, and certificate validation is performed for `romm`, not the
fully qualified name.

This happened on the verification network:

```text
DNS query:      romm
Search domain:  dacrib.net
Resolved host:  romm.dacrib.net
HTTPS URL host: romm
Certificate:    Traefik default self-signed certificate
Result:         secure connection rejected
```

Using the dynamically constructed URL `https://romm.dacrib.net` sent the correct SNI
and HTTP host, selected the intended Traefik route, and returned the publicly trusted
certificate for `romm.dacrib.net`.

Do not work around this by disabling certificate verification, accepting the reverse
proxy's default certificate, connecting to the resolved IP address, or overriding the
`Host` header. Those approaches either weaken transport security or still send the
wrong TLS server name.

## Implemented algorithm

1. If a previously verified server origin exists, use it and skip discovery.
2. Read the current DNS search-domain list from the operating system resolver.
3. For every non-empty search domain, construct candidates for the host `romm`:

   ```text
   https://romm.<search-domain>
   http://romm.<search-domain>
   http://romm.<search-domain>:8080
   ```

4. Add generic fallbacks:

   ```text
   https://romm.local
   http://romm.local
   http://romm.local:8080
   https://romm
   http://romm
   http://romm:8080
   ```

5. Deduplicate normalized origins while preserving priority.
6. Probe candidates concurrently with a three-second request timeout.
7. Accept a candidate only when `GET /api/heartbeat`:

   - returns HTTP 200;
   - decodes as a RomM heartbeat;
   - reports RomM major version 5; and
   - passes normal TLS and certificate validation when using HTTPS.

8. If multiple candidates succeed, retain the earliest candidate in the priority list.
9. Persist only the successfully verified, normalized origin.
10. If nothing succeeds, keep manual URL entry available and show a
    **Find Automatically** retry action.

HTTPS candidates precede HTTP candidates. HTTP remains a compatibility fallback for
home-network and development installations; it is not treated as equivalent transport
security.

## Addresses the user types

Automatic discovery answers "where is RomM?". This section is the other half:
what to do with an address someone entered by hand, which is usually a host and
port copied from a Docker Compose file rather than a URL.

`ServerOrigin.candidates(for:)` (in `Channel3Domain`) expands one typed value into
an ordered candidate list, and `RomMServerValidating.validate(candidates:)`
probes them concurrently, keeping the earliest candidate that returns a valid
RomM 5 heartbeat:

| Typed value | Candidates, in order |
| --- | --- |
| `192.168.7.243:8090` | `http://192.168.7.243:8090`, `https://192.168.7.243:8090` |
| `romm.local` | `http://romm.local`, `https://romm.local`, `http://romm.local:8080` |
| `romm.example.com` | `https://romm.example.com`, `http://romm.example.com` |
| `http://…` or `https://…` | exactly what was typed |

An explicit scheme is never rewritten — the app does not silently upgrade or
downgrade a transport the user chose. Without one, both schemes are candidates;
only their order changes. Plain HTTP leads for a host that looks like it is on
the local network (an IP literal, `localhost`, a single-label name, or a
`.local`, `.lan`, `.home`, `.internal`, or `.home.arpa` suffix), because such a
host rarely has a publicly trusted certificate. HTTPS leads for anything that
looks like a public name, so a properly configured server is not reached over
plaintext while carrying a bearer token. As with discovery, HTTP is a
compatibility fallback for home-network installations, not equivalent transport
security.

The scheme that answered is persisted as the normalized origin, so the probe
runs once rather than on every launch.

### Reporting a failure

`URLError`'s own text is useless on a home network: an address entered without a
scheme and assumed to be HTTPS reported "A TLS error caused the secure
connection to fail", which named neither the address nor the fix.
`ServerConnectionFailure` classifies the error instead, and every message names
the address back:

| Reason | Message shape |
| --- | --- |
| TLS failure, HTTPS only | "… refused a secure connection. If RomM there is not set up for HTTPS, enter the address as `http://…`." |
| TLS failure, both schemes probed | "… refused a secure connection, and plain HTTP did not answer either. Check the port, and whether RomM is behind a reverse proxy." |
| ATS blocked plaintext | "Apple TV blocked a plain HTTP connection to …" |
| Host not found | "Could not find … on this network. Check the spelling, or enter the server's IP address." |
| Connection refused | "Nothing answered at …. Check that RomM is running and that the port is right." |
| Timed out | "… did not respond. Check that this Apple TV is on the same network as RomM." |

When several candidates fail, `RomMServerProbe.representativeError` picks the
most informative one: a candidate that answered and was judged (not RomM, or
RomM 4) outranks one whose connection never opened, and ties go to the earlier
candidate.

`NSAllowsLocalNetworking` in `Channel3/Info.plist` is what permits the plaintext
attempts to private addresses and `.local` names. App Transport Security still
blocks plaintext to a public host, which is the one case that reports
"Apple TV blocked a plain HTTP connection".

## Reading the DHCP search domains

The Swift API layer uses a small C target, `DNSResolverC`, linked with `libresolv`.
`res_ninit` initializes a resolver state from the current system DNS configuration,
including its ordered `dnsrch` list. The wrapper copies search-domain strings into
caller-owned buffers and destroys the resolver state immediately afterward.

This approach keeps DNS policy with the operating system:

- the app does not select its own DNS server;
- the app does not parse macOS-specific command output or configuration files;
- the app does not enumerate or scan the local subnet;
- changes to the Apple TV's active network produce a fresh search-domain list on the
  next discovery attempt; and
- the domain suffix is never hard-coded into the shipping application.

Relevant implementation:

- `Packages/Channel3Shared/Sources/DNSResolverC/DNSResolverC.c`
- `Packages/Channel3Shared/Sources/Channel3API/RomMServerClient.swift`
- `Channel3/App/ServerConnectionCoordinator.swift`
- `Channel3/App/ServerConnectionView.swift`

Apple describes search domains as the list used to fully qualify single-label host
names in [`NEDNSSettings.searchDomains`](https://developer.apple.com/documentation/networkextension/nednssettings/searchdomains).
The app reads the already active resolver configuration; it does not create or modify
DNS settings.

## What `romm` must mean on the network

At least one of these must be true:

- DHCP supplies a search domain and local DNS resolves `romm.<search-domain>`;
- ordinary local DNS directly resolves the single-label name `romm`; or
- mDNS publishes a host named `romm.local`.

A Docker Compose declaration such as `container_name: romm` only creates a name on the
Docker network. By itself, it does not publish `romm` to Apple TV clients on the LAN.
The LAN DNS server or mDNS configuration must expose the host.

RomM also does not currently advertise a dedicated Bonjour service type. Consequently,
the app performs bounded hostname discovery rather than browsing for `_romm._tcp`.
If RomM later publishes a stable Bonjour service, service browsing can be added as a
separate discovery source.

## Verified network behavior

On the July 16, 2026 verification network:

- the active resolver listed `dacrib.net` as its search domain;
- the single-label host `romm` resolved through that search domain;
- the short HTTPS URL reached Traefik but received its default certificate;
- discovery dynamically constructed `https://romm.dacrib.net`;
- normal TLS validation succeeded with the certificate for that FQDN;
- `/api/heartbeat` returned RomM `5.0.0`; and
- the Apple TV Simulator populated and persisted the discovered FQDN and displayed the
  connected state.

No production application source or `Info.plist` contains `romm.dacrib.net`.

The simulator uses the Mac's network path and resolver environment. This verifies the
app logic, system-resolver integration, reverse-proxy selection, and TLS behavior, but
it does not replace a final run on physical Apple TV hardware connected to the target
LAN. Physical-device discovery remains a release qualification item.

## Test coverage

Package tests cover:

- construction and priority of candidates from one or more DHCP search domains;
- candidate order for a typed address — local-looking addresses plaintext-first,
  public names HTTPS-first, an explicit scheme left alone, and the `:8080`
  fallback for a bare local host;
- concurrent probing of a typed address, including the failure chosen to report
  when every candidate fails and the exact text of each connection-failure
  message;
- removal of trailing dots from resolver-provided domains;
- fallback candidates when no search domain is available;
- discovery success on the documented RomM port `8080`;
- no-result behavior;
- heartbeat parsing and RomM 5 version enforcement; and
- server-origin normalization.

Simulator UI tests cover:

- automatic discovery success and persistence through a deterministic fixture;
- an address typed without a scheme (`192.168.7.243:8090`) connecting over plain
  HTTP against a plaintext-only stub server, and the field being rewritten to the
  resolved origin;
- connection-screen focus navigation and validation errors; and
- the existing full-screen gameplay routes, guarding against setup-flow regressions.

An opt-in live UI test exercises the current network and asserts that discovery derives
the expected FQDN from DHCP, completes real TLS validation, and reaches RomM 5. It is
skipped during ordinary test runs so CI and offline development never depend on a
private server being available.

The live test intentionally contains the expected result for the verification network;
that assertion belongs to test code only and is not used to generate production
discovery candidates.

## Operational troubleshooting

If discovery fails:

1. Confirm the Apple TV received the expected search domain from DHCP.
2. Confirm `romm.<search-domain>` resolves from the Apple TV's network segment.
3. Confirm HTTPS presents a certificate valid for that fully qualified name.
4. Confirm the reverse proxy routes that name to RomM rather than its default host.
5. Confirm `/api/heartbeat` is reachable without authentication and reports RomM 5.x.
6. Use manual entry to distinguish discovery failure from general connectivity failure.

Never resolve to an IP and then suppress certificate errors. Fix DNS, the reverse-proxy
route, or the certificate instead.
