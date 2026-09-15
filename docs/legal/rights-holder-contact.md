# Rights-holder contact and reporting process — Channel 3

**Status:** draft for counsel review. **Not yet published.**<br>
**Intended location:** `https://channel3.games/legal/report`, linked from the support page,
the App Store support URL, and the in-app legal surface.

Two things make this document worth having before submission rather than after a
complaint. Guideline 4.7.1 requires apps offering software to include "a mechanism to
report content and timely responses to concerns." And Guideline 5.2 rejects apps that
facilitate unlawful file sharing — a published, working process is evidence of good
faith that costs almost nothing to maintain.

---

## 1. The structural facts that shape every response

These are true of the shipped product and should anchor any reply:

- Channel 3 **distributes no game content**. No ROMs, BIOS or firmware images, decryption
  keys, or game data are in the app bundle, in the repository, or on any server the
  developer operates.
- Channel 3 **provides no catalog, index, search, discovery feed, recommendation, or link**
  pointing to any source of game content.
- The app connects **only** to a RomM server that the user operates and authenticates
  to. It cannot browse, search, or reach any other user's library.
- The developer has **no access** to any user's server or its contents, and therefore
  cannot inspect, retrieve, disable, or remove anything stored there.
- There is **no user-to-user surface**: no sharing, uploading between users, messaging,
  comments, or public content of any kind.
- Emulator cores are lawfully licensed open-source software, each used under its own
  license, with source and notices published at [SOURCE URL].

A takedown request directed at the app is therefore usually misdirected — the content
lives on a private server belonging to a user the developer cannot identify. That should
be explained plainly and courteously, not used as a brush-off.

## 2. Draft public page

---

### Reporting a rights or content concern

We take intellectual property seriously. Channel 3 is a client for a game library server
that each user runs themselves; **we do not host, distribute, index, or supply any game
content**, and we have no access to any user's server or files.

If you believe Channel 3 itself infringes your rights, or you have a concern about how the
app presents your work, contact us and we will respond promptly.

**Contact:** **[LEGAL CONTACT EMAIL]**<br>
**Postal:** **[POSTAL ADDRESS]**

Please include:

1. Your name, organization, and contact information.
2. Identification of the right you hold and the work or mark concerned.
3. Specifically what in Channel 3 you believe infringes it — a screen, an asset, a name, a
   piece of source code, or store metadata — with enough detail to locate it.
4. A statement of your good-faith belief that the use is not authorized by the rights
   holder, its agent, or the law.
5. A statement that the information in your notice is accurate, and that you are
   authorized to act on behalf of the rights holder.
6. Your signature (electronic is fine).

**What we will do:** acknowledge within **3 business days**, and give a substantive
response within **10 business days**. Where we agree, or where the question is close, we
will remove or change the material in the next release and confirm what we did. Where we
believe the use is licensed — for example, an open-source component used under its
license — we will show you the license and the exact source provenance rather than
simply disagreeing.

**What we cannot do:** we cannot remove files from a user's private server. We do not
know who our users are, what is in their libraries, or where their servers are. If your
concern is about files a specific person is storing, we are not able to act on it and
you will need to pursue it with that person or their service provider.

**Counter-notice.** If material of yours was removed and you believe that was a mistake,
write to the same address with an explanation and your contact information, and we will
reconsider.

**Repeat infringement.** Channel 3 has no user accounts, no hosted content, and no upload or
sharing feature, so there is no account to terminate. If that ever changes, this policy
will be updated first.

---

## 3. Internal handling procedure

| Step | Action |
| --- | --- |
| 1 | Log the request with its date, sender, and the right asserted. Retain everything |
| 2 | Acknowledge within 3 business days, even if the substantive answer will take longer |
| 3 | Classify: (a) app's own content or code; (b) a bundled open-source component; (c) name, icon, or store metadata; (d) content on a user's server; (e) unclear |
| 4 | For (b), reply with the component's license, its pinned upstream commit, and the published source URL |
| 5 | For (c), route to the brand analysis in [`trademark.md`](trademark.md) |
| 6 | For (d), explain the architecture and that no action is possible, with the reason |
| 7 | Anything not plainly resolvable by the licenses on file goes to counsel before a reply is sent |
| 8 | Substantive response within 10 business days; record the outcome and any release that carried a fix |

**Never** respond by inspecting, requesting, or discussing the contents of any user's
library. The developer's inability to see user content is a structural property of the
product and must stay that way.

## 4. Open items

- **[DECISION NEEDED]** Whether to designate a DMCA agent with the U.S. Copyright
  Office. Channel 3 hosts no user content, so the §512(c) safe harbor is not obviously
  engaged; counsel should confirm before either registering or deciding not to.
- **[ACTION]** Publish the page and use a dedicated legal address rather than the general
  support inbox.
- **[ACTION]** Link it from the App Store support URL and the in-app legal surface, so
  the 4.7.1 reporting mechanism is genuinely reachable.
