# The website, bokom.online

One page in Russian (`site/index.html`) and the same in English (`site/en/index.html`): change both. No framework, nothing loaded from other sites but the version number and the sizes of the files, which GitHub's API tells; without them the page works all the same.

- **Look at it:** `python3 -m http.server -d site`, then http://localhost:8000
- **The downloads** lead to `releases/latest/download/` and fixed names: `BokomOnline-windows.zip`, `-mac.zip`, `-linux.tar.gz`, `-server.tar.gz`. A release that is missing one of them, or is marked as a pre-release, breaks a button.
- **The word** is `tools/film/site_word.py` (Blender): `blender -b --factory-startup -P tools/film/site_word.py -- /tmp/word.png 2600 1080 160`
- **The picture for shared links** is `tools/film/site_share.sh <word.png> site/files/share.jpg`: the word and the night, nothing of the film
- **The film** behind it: [films/site.md](films/site.md), put together by `tools/film/site_film.sh`. `page.js` takes the small one on phones and small screens, and none for people who want little motion or little data.
- **The font** is Sofia Sans Semi Condensed, under the OFL (`site/files/sofia-licence.txt`).

## Going live
Not done yet; it waits for the owner's yes. Once, in this order:
1. In the settings of the repository, Pages: source "GitHub Actions", custom domain `bokom.online`. GitHub does not read `site/CNAME` when a workflow publishes; it is there in case that changes.
2. At the registrar: A records of `bokom.online` to GitHub's four Pages addresses, and `www` as CNAME to `snivik.github.io`. Look the addresses up in GitHub's help that day. Leave `discovery.bokom.online` (the list of servers) and `kotany.bokom.online` (our server) as they are: the game asks for them. The page names neither, and no bare address ever.
3. Merge: `.github/workflows/site.yml` publishes `site/` after each change to it on `main`. Before step 1 its run ends in an error.
4. When the certificate is there: "Enforce HTTPS".

### The DNS records, for the owner
Looked up on 2027-01-02 in [GitHub's help](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site). The domain is at GoDaddy, and parked there until now.

| What | Type | Name | Value |
|---|---|---|---|
| Add first | TXT | `_github-pages-challenge-Snivik` | the code that GitHub shows, see below |
| Delete | A | `@` | `3.33.130.190` and `15.197.148.33`, GoDaddy's parking |
| Add | A | `@` | `185.199.108.153` |
| Add | A | `@` | `185.199.109.153` |
| Add | A | `@` | `185.199.110.153` |
| Add | A | `@` | `185.199.111.153` |
| Add | AAAA | `@` | `2606:50c0:8000::153` |
| Add | AAAA | `@` | `2606:50c0:8001::153` |
| Add | AAAA | `@` | `2606:50c0:8002::153` |
| Add | AAAA | `@` | `2606:50c0:8003::153` |
| Change | CNAME | `www` | `snivik.github.io` instead of `bokom.online` |
| Leave | | `discovery`, `kotany` | as they are |

If GoDaddy forwards the domain somewhere, switch that off first: it puts its own A records back. No record with `*`.

The TXT record proves that the domain is ours, so that nobody else on GitHub can put a site on it should our Pages ever be off. The code comes from the owner's own account: their picture, Settings, Pages, "Add a domain", `bokom.online`. Add the record, press "Verify", and leave it there for good.

Order: TXT and "Verify"; then the domain in the settings of the repository; only then the A, AAAA and CNAME records. GitHub advises this, because a domain that points at Pages without being claimed can be taken by others. The certificate can take up to a day.
