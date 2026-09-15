# End User License Agreement — Channel 3 (draft)

**Status:** draft for counsel review. **Not adopted, not submitted.**<br>
**Purpose:** a custom EULA that subordinates itself to the bundled open-source licenses,
for counsel to accept, amend, or reject in favor of Apple's standard EULA.

---

## Read this first: what a custom EULA can and cannot do

A custom EULA **cannot** remove the restriction that conflicts with copyleft.

Apple's [Minimum Terms of Developer's End-User License Agreement](https://www.apple.com/legal/internet-services/itunes/dev/minterms/)
(Exhibit D to Schedule 2, which a paid app must accept) requires that:

> "The license granted to the End-User for the Licensed Application **must be limited to
> a non-transferable license** to use the Licensed Application on any Apple-branded
> Products that the End-User owns or controls and as permitted by the Usage Rules set
> forth in the Apple Media Services Terms and Conditions, except that such Licensed
> Application may be accessed and used by other accounts associated with the purchaser
> via Family Sharing or volume purchasing."

Apple's own standard EULA likewise says "You may not transfer, redistribute or
sublicense the Licensed Application." Its open-source carve-out reaches the
reverse-engineering and modification restrictions — "to the extent as may be permitted by
the licensing terms governing use of any open-sourced components included with the
Licensed Application" — but does not appear to reach transfer and redistribution.

So the sequence is: Apple requires a non-transferable grant; GPLv2 §6 and GPLv3/AGPLv3
§§7 and 10 forbid imposing further restrictions on the rights those licenses grant,
which include redistribution. **A custom EULA can narrow the conflict and can make the
component licenses unambiguously controlling as between the developer and the user. It
cannot make Apple's mandated restriction go away.** Counsel should treat this draft as a
mitigation and a good-faith record, not a cure. See
[`counsel-brief.md`](counsel-brief.md) §4 and question 2.

The draft below is written to include Apple's required minimum terms. Every one of them
must be checked against the current Exhibit D before adoption; the summary in this
document was retrieved July 31, 2026.

---

## Draft

**Channel 3 End User License Agreement**

**Effective date:** [DATE]

### 1. This agreement is with us, not Apple

This agreement is between you and **Brandon Price** ("we", "us"), and not with Apple
Inc. We, not Apple, are solely responsible for Channel 3 (the "Application") and its
content. Apple has no obligation to furnish any maintenance or support for the
Application.

### 2. Open-source components come first

**Read this section before the rest of this agreement.**

The Application includes software licensed under the GNU Affero General Public License
v3, the GNU General Public License v2 and v3, the Mozilla Public License 2.0, and
several permissive licenses. The Application's own source code is licensed under the
GNU Affero General Public License, version 3 (AGPL-3.0-only).

**Your rights in those components are granted by their own licenses, not by this
agreement. Where any term of this agreement conflicts with the license governing a
component, that component's license controls as to that component, and this agreement
does not limit, condition, or restrict any right that license grants you.**

The complete list of components, their licenses, their exact source revisions, the full
text of every applicable license, and instructions for obtaining the corresponding
source code are published at **[SOURCE AND NOTICES URL]** and are also available inside
the Application.

Nothing in this agreement is intended to impose any further restriction on the rights
granted to you by those licenses. Any provision that would have that effect is, to that
extent, of no effect as between you and us.

**[COUNSEL NOTE: this clause disclaims restrictions *we* impose. It cannot disclaim
restrictions Apple imposes through the Usage Rules and the Media Services terms, which
apply to the end user independently of this agreement. That is the unresolved conflict.]**

### 3. License

Subject to section 2, we grant you a non-transferable license to use the Application on
any Apple-branded products that you own or control, as permitted by the Usage Rules in
the Apple Media Services Terms and Conditions, except that the Application may be
accessed and used by other accounts associated with you through Family Sharing or volume
purchasing.

### 4. No games, no content

**The Application contains no games, ROM images, BIOS or firmware files, decryption
keys, or game data of any kind, and we provide no catalog, index, or source for any of
these.**

The Application connects only to a RomM server that you operate and authenticate to. All
content you view or play comes from that server. You are solely responsible for ensuring
that you have the legal right to possess and use every file in your library, and for
complying with all applicable laws. We have no access to your server or its contents and
cannot review, retrieve, or remove anything stored there.

### 5. Third-party terms

You must comply with applicable third-party terms of agreement when using the
Application. This includes the terms governing the open-source components identified in
section 2, and the terms of any service you connect the Application to.

### 6. Privacy

Our handling of information is described in our privacy policy at
**[PRIVACY POLICY URL]**, which forms part of this agreement.

### 7. No warranty

Except where prohibited by law, and except as provided by the licenses referred to in
section 2, the Application is provided "as is" and "as available" without warranty of
any kind, and we disclaim all warranties, express or implied, including merchantability,
fitness for a particular purpose, and non-infringement. Compatibility with any
particular game, system, controller, device, network, or server configuration is not
warranted.

If the Application fails to conform to any applicable warranty, you may notify Apple,
and Apple will refund the purchase price to you. To the maximum extent permitted by law,
Apple has no other warranty obligation whatsoever with respect to the Application, and
any other claims, losses, liabilities, damages, costs, or expenses attributable to any
failure to conform to any warranty are our sole responsibility.

### 8. Limitation of liability

To the maximum extent permitted by law, we are not liable for any indirect, incidental,
special, consequential, or exemplary damages, or for lost data, arising out of your use
of the Application. **[COUNSEL: insert a liability cap and confirm it is enforceable in
every distribution territory; several jurisdictions will not permit the full
disclaimer.]**

### 9. Claims

We, not Apple, are responsible for addressing any claim by you or any third party
relating to the Application or your possession or use of it, including product liability
claims, any claim that the Application fails to conform to a legal or regulatory
requirement, claims under consumer protection or similar law, and claims that the
Application infringes a third party's intellectual property rights. In the event of such
an infringement claim, we are solely responsible for the investigation, defense,
settlement, and discharge of the claim, to the extent required by applicable law.

### 10. Legal compliance

You represent that you are not located in a country subject to a U.S. Government embargo
or designated as a "terrorist supporting" country, and that you are not listed on any
U.S. Government list of prohibited or restricted parties.

### 11. Apple as third-party beneficiary

Apple and its subsidiaries are third-party beneficiaries of this agreement and, upon your
acceptance, will have the right to enforce it against you.

### 12. Contact

Questions, complaints, or claims about the Application should be directed to:

Brandon Price<br>
**[POSTAL ADDRESS — required by Apple's minimum terms]**<br>
**[TELEPHONE — required by Apple's minimum terms]**<br>
**support@channel3.games**

### 13. Governing law

**[COUNSEL: specify, and confirm it does not conflict with mandatory consumer-protection
law in the distribution territories.]**

---

## Adoption checklist

- [ ] Verify every clause against the **current** Exhibit D minimum terms
- [ ] Fill the contact block — Apple requires name, address, telephone, and email
- [ ] Complete the liability cap and governing law
- [ ] Confirm section 2's ordering survives counsel review, since it is the whole point
- [ ] Decide custom EULA vs. Apple's standard EULA
      ([`app-store-submission-pack.md`](app-store-submission-pack.md) §7)
- [ ] If adopted, upload in App Store Connect **and** make it reachable in-app alongside
      the notices and privacy policy
