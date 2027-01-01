# Commits carry GitHub's hidden address

The repository is public. Everything published up to 0.0.1 has the author `4119879+Snivik@users.noreply.github.com`. On the Linux computer git is set up with the owner's private address, and the commits for 0.1.0 had it until just before the push (2027-01-01).

**Why:** an address in a pushed commit is public for good.

**How to apply:** before a push run `git log origin/main..HEAD --format='%ae %ce' | sort -u`. If anything but the hidden address shows, write those commits again with the right author before they go out.
