# Networking learnings

**Recorded:** September 25, 2026, while chasing a "stuck loading bar" App
Review rejection that turned out to be an input problem
([`app-review-learnings.md`](app-review-learnings.md)). The findings here are
about the ROM download path, Tailscale Funnel in front of the review server,
`URLSession` behaviour, and how to test it. Discovery and TLS findings for the
pairing path are in [`server-discovery.md`](server-discovery.md).

## 1. Measure the path the reviewer used, not the one you use

- With Tailscale running on the Mac, `channel3-review.longhair-tet.ts.net`
  resolves to the tailnet address and never touches Funnel. Stop Tailscale (or
  resolve with `dig @8.8.8.8`) so it resolves to the public ingress
  (`199.38.181.54`, `209.177.145.137`) — that is the reviewer's path.
- Measured that way on September 25: a login timed out at 20 s, the ROM list
  at 30 s, and two of three heartbeats died in the TLS handshake after 30 s;
  minutes later eight of eight heartbeats answered in under a second. Inside
  the cluster the same calls took 34 ms, 0.8 s and 0.3 s. Bandwidth is not the
  issue: an 8 MB GBA title arrives in 3–4 s (about 2–2.5 MB/s) when the path
  is up.
- The failures lined up to the minute with the `ts-romm-funnel` proxy pod
  logging `derp.Recv … i/o timeout` and `home is now derp-1`. Funnel traffic is
  relayed through DERP, so during a relay reconnect the handshake hangs until
  the client's timeout. Windows last one to three minutes and recur several
  times a day; a second funnel pod on another node saw them at the same
  minutes, so it is upstream of the cluster. A Cloudflare Tunnel in front of
  the review server would remove the dependency; the client-side answer is §2.

## 2. An idle timeout is not a total timeout — retry with resume instead

- `URLRequest.timeoutInterval` on `URLSession` means "no data for this long".
  A slow transfer that keeps delivering bytes never trips it; a black-holed
  handshake or a dead connection freezes the bar for the whole interval. Do
  not make it "dynamic on bytes transferred": make it short per attempt and
  resume from the bytes on disk.
- `RomMDownloadRetryPolicy.standard`: 20 s idle per attempt, up to six
  consecutive attempts without a byte, 1/2/4/8/8 s backoff (about 143 s worst
  case, longer than the measured relay windows), the count reset by any
  attempt that delivered bytes, a 20-attempt ceiling, `Range: bytes=N-` from
  the file's current size, `416` restarts from nothing, HTTP errors and
  cancellation never retried, and each attempt announced through the progress
  callback before its first byte so the screen can say "retrying".
- Apple's *Networking Overview* asks for exactly this shape: avoid hard
  timeouts and let the user cancel instead, retry automatically when the
  network is back, offer resume for large files, handle failures gracefully,
  no "babysitting". Cancel stays available throughout, and failure is an
  inline Try Again, never a modal.

## 3. `URLSessionDownloadTask` throws away the bytes you want to keep

- A download task hands over its temporary file only on success and discards
  it on failure — the one case where the partial bytes matter. The transport
  now uses a **data task with a per-task `URLSessionDataDelegate`**
  (`task.delegate`, tvOS 15+) that writes chunks to a `FileHandle`: a `206`
  appends (after checking the `Content-Range` start equals the file's size;
  anything else is `invalidResponse`), any other 2xx replaces the file, a
  non-2xx body is collected in memory and never written where a ROM is
  expected. Progress reports the file's byte count and the expected final
  size (`Content-Range` total, else offset plus `Content-Length`, nil for a
  chunked body), never a per-response fraction.
- Cancellation: `withTaskCancellationHandler` cancelling the task, and rethrow
  `CancellationError` when `Task.isCancelled` so callers can tell it from a
  network failure.
- RomM's content endpoint (nginx) sends `Accept-Ranges: bytes` and honours
  `Range`; `HEAD` answers 405, so probe headers with `GET -D`.

## 4. Testing `URLSession` through a `URLProtocol` stub

- Register the stub in `URLSessionConfiguration.ephemeral.protocolClasses` and
  inject that session into `URLSessionHTTPTransport`; the per-task delegate
  path runs for real.
- **CFNetwork holds a stubbed protocol's small chunks back** until the load
  finishes, and drops them if it fails instead. A "connection dropped after N
  bytes" test that sends a few bytes then fails sees no bytes on disk and
  looks like a transport bug. Send a large chunk (200 KB) to get the
  progressive delivery a real socket gives, and fail asynchronously
  (`asyncAfter`) rather than in the same turn as the data.
- A script that sends headers and then nothing (`.stall`) is how to test
  cancellation without a network.

## 5. Show the stall, and redraw only what changes

- A bar that only ever says "Downloading" cannot tell slow from dead. Five
  seconds without a new byte flips the label to "Waiting for the server…"; a
  resumed attempt says "Connection dropped — retrying (attempt N)…" until its
  first byte and "Downloading (resumed)" after; an unknown total draws an
  indeterminate bar rather than a frozen 0%.
- `URLSession` reports every chunk. Format bytes with `ByteCountFormatter`
  and compare the resulting strings; publish a new value only when the words
  on screen would differ.

## 6. Timing the review server from the outside is cheap — do it

- `curl -sS -m 30 -o /dev/null -w 'http=%{http_code} tls=%{time_appconnect}s
  ttfb=%{time_starttransfer}s total=%{time_total}s'` against the heartbeat,
  the login and a real ROM download, run a few times, shows relay trouble in
  a minute. Pair it with `kubectl -n tailscale-system logs ts-romm-funnel-…`
  filtered for `i/o timeout|home is now`.

## 7. The token goes to one origin — check, don't assume

- **RomM hands back URLs that are not RomM's.** A platform's `url_logo` is an
  absolute URL on a metadata provider's image host. Until December 22, 2026
  `RomMServerClient.artwork` sent the paired server's bearer token with it, to
  whatever host the metadata named, and a unit test asserted exactly that. The
  rule now: `Authorization` is attached only when `ServerOrigin.isSameOrigin(as:)`
  is true for the final URL — same scheme, host and port — and a URL that is not
  HTTP(S) is refused. Same host is not same origin: `http://` on an `https://`
  server, another port, or `romm.example.com.evil.test` all go without the token.
- **Redirects do not carry the token.** Measured on this Mac (Xcode 27.1) with two
  local servers: `URLSession` dropped a hand-set `Authorization` header on every
  redirect, same-origin included. So a redirect cannot leak the token, and a
  server that redirects an authenticated request will see the retry arrive
  unauthenticated — a `401` after a redirect is this, not a bad token.
- **`URLComponents` setters trap; they do not fail.** `percentEncodedPath` ends
  the process on a space, a non-ASCII character, a stray `%` or a bracket. Library
  metadata is full of them ("Super Mario Bros 3.png"), so one scraped file name
  could take the app down on every launch. Escape with
  `ServerOrigin.percentEncodedPath` first; it keeps well-formed escapes and is
  swept across every scalar through Latin Extended-A in
  `testNoServerSuppliedPathCanTrapURLConstruction`. The query half had already
  been fixed the same way — fixing one setter and not its neighbour is the trap.
