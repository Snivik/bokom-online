# The website, bokom.online

One page in Russian (`site/index.html`) and the same in English (`site/en/index.html`): change both. No framework, nothing loaded from other sites but the version number and the sizes of the files, which GitHub's API tells; without them the page works all the same.

- **Look at it:** `python3 -m http.server -d site`, then http://localhost:8000
- **The downloads** lead to `releases/latest/download/` and fixed names: `BokomOnline-windows.zip`, `-mac.zip`, `-linux.tar.gz`, `-server.tar.gz`. A release that is missing one of them, or is marked as a pre-release, breaks a button.
- **The word** is `tools/film/site_word.py` (Blender): `blender -b --factory-startup -P tools/film/site_word.py -- /tmp/word.png 2600 1080 160`
- **The picture for shared links** is `tools/film/site_share.sh <word.png> site/files/share.jpg`: the word and the night, nothing of the film
- **The film** behind it: [films/site.md](films/site.md). `page.js` takes the small one on phones and small screens, and none for people who want little motion or little data.
- **The font** is Sofia Sans Semi Condensed, under the OFL (`site/files/sofia-licence.txt`).

## Going live
Not done yet; it waits for the owner's yes. Once, in this order:
1. In the settings of the repository, Pages: source "GitHub Actions", custom domain `bokom.online`. GitHub does not read `site/CNAME` when a workflow publishes; it is there in case that changes.
2. At the registrar: A records of `bokom.online` to GitHub's four Pages addresses, and `www` as CNAME to `snivik.github.io`. Look the addresses up in GitHub's help that day. Leave `discovery.bokom.online` (the list of servers) and `kotany.bokom.online` (our server) as they are: the game asks for them. The page names neither, and no bare address ever.
3. Merge: `.github/workflows/site.yml` publishes `site/` after each change to it on `main`. Before step 1 its run ends in an error.
4. When the certificate is there: "Enforce HTTPS".
