# Where to host for friends in Russia and the UAE, checked 2026-12-25

Measured with [Globalping](https://globalping.io) from home connections in Russia and points in the UAE, by opening HTTPS connections. A handful of points and one day, so a hint and not proof. UDP from Russia could not be tried without a server of our own.

## Result
**A small server in Frankfurt at an ordinary hoster.** What decides is whether Russia blocks the hoster's addresses, not the country.

| Place (test machines of [EDIS](https://www.edisglobal.com/vps-hosting/germany-frankfurt)) | Reached from Russia | From the UAE | Connecting, Russia / UAE |
|---|---|---|---|
| Frankfurt | 8 of 8, later 9 of 10 | 4 of 4 | 50 / 114 ms |
| Helsinki | 8 of 8 | 4 of 4 | 46 / 156 ms |
| Belgrade | 8 of 8 | 4 of 4 | 70 / 138 ms |
| Sofia | 8 of 8 | 4 of 4 | 86 / 139 ms |
| Limassol | 8 of 8 | 4 of 4 | 96 / 135 ms |
| Dubai | 8 of 8 | 4 of 4 | 188 / 11 ms |
| Railway, web addresses | **1 of 10** | 5 of 5 | |
| Railway, TCP proxy in Amsterdam, which a game would use | **1 of 10** | 3 of 3 | |

Price in Frankfurt on 2026-12-25, without VAT: €8.49 a month for 2 GB, one core and 2 TB of traffic (KVM Starter), €4.99 for 1 GB, which would be tight. Debian 13 and Ubuntu 24 are offered. Eight players around the clock would use about 0.13 TB. Checked in their own pages the same day: billed monthly, [cancelled in the portal at any time](https://docs.edisglobal.com/faq/billing-lifecycle/cancel-a-service), [refundable within 24 hours](https://docs.edisglobal.com/faq/billing-lifecycle/cancellation-and-refund-policy), [no ports blocked, UDP included](https://docs.edisglobal.com/faq/ip-addresses/ports-firewalls-and-connectivity). Their [use policy](https://docs.edisglobal.com/getting-started/acceptable-use-policy) does not mention game servers. An address under attack may be [switched off](https://docs.edisglobal.com/faq/traffic-bandwidth/dos-attacks/edis-global-ddos-protection-overview).

## Railway
- About $5 to 8 a month: [Hobby is $5 with $5 of use included](https://docs.railway.com/reference/pricing/plans), memory $10 per GB, a processor core $20.
- From 9 of 10 Russian homes a connection opens, but the first data never comes back, whatever the name, encrypted or not. So a ping or an open port proves nothing; ask for data. The TCP proxy was tried on ports 80 and 443 only, not on a game's own port.
- [No UDP from outside](https://station.railway.com/feedback/adding-inbound-udp-fad19847), only HTTP and a [TCP proxy](https://docs.railway.com/reference/tcp-proxy).

## Reported by others, not checked
- Hetzner, DigitalOcean, OVH, Vultr, Contabo and Scaleway are partly blocked or slowed in Russia ([a collection of reports](https://gist.github.com/nothing-holding/b7f30332411dabbd151abe8184e591fd)).
- Mobile internet in Russia is at times limited to a list of allowed sites, and [limits on all foreign traffic are discussed](https://meduza.io/en/cards/russia-still-hasn-t-found-an-effective-way-to-curb-vpns-now-officials-are-considering-limits-on-all-foreign-internet-traffic). No foreign server helps against that.

Rent by the month, and let one friend in Russia and one in the UAE try before paying for longer.
