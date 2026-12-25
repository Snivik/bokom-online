#!/usr/bin/env python3
"""Does data from a server arrive at homes in Russia and in the UAE? Asks measuring points of globalping.io.

    python3 tools/reach.py 203.0.113.7 24650 /servers

Fetches a page, because blocked addresses often still answer a ping. The address becomes public
there, as a test anybody can look up. 250 single tests an hour are free, one run uses 17."""
import json
import statistics
import sys
import time
import urllib.error
import urllib.request

API = 'https://api.globalping.io/v1/measurements'
WHERE = [('Russian homes', {'country': 'RU', 'tags': ['eyeball-network'], 'limit': 10}),
         ('UAE', {'country': 'AE', 'limit': 4}), ('Germany, to compare', {'country': 'DE', 'limit': 3})]


def call(url, body=None):
    asked = urllib.request.Request(url, data=json.dumps(body).encode() if body else None,
                                   headers={'content-type': 'application/json', 'user-agent': 'reach-check'})
    try:
        with urllib.request.urlopen(asked, timeout=20) as answer:
            return json.load(answer)
    except urllib.error.HTTPError as problem:
        if problem.code == 429:
            sys.exit(f"The free tests are used up. More in {int(problem.headers.get('x-ratelimit-reset', 3600)) // 60 + 1} minutes")
        raise


if len(sys.argv) < 2:
    sys.exit(__doc__)
host, port, path = (sys.argv[1:] + ['443', '/'][len(sys.argv) - 2:])[:3]
options = {'protocol': 'HTTPS' if port == '443' else 'HTTP', 'port': int(port), 'request': {'method': 'GET', 'path': path}}
tests = [(name, call(API, {'type': 'http', 'target': host, 'locations': [place], 'measurementOptions': options})['id']) for name, place in WHERE]
for name, test in tests:
    for _ in range(40):
        found = call(f'{API}/{test}')
        if found['status'] != 'in-progress':
            break
        time.sleep(1)
    good, bad = [], []
    for one in found.get('results', []):
        if one['result'].get('statusCode'):
            good.append(one['result']['timings'].get('tcp') or 0)
        else:
            why = (one['result'].get('rawOutput') or one['result']['status']).replace('\n', ' ')[:70]
            bad.append(f"{one['probe']['city']}, {one['probe']['network']}: {why}")
    print(f"{name}: {len(good)} of {len(good) + len(bad)}" + (f", {statistics.median(good):.0f} ms to connect" if good else ''))
    for line in bad:
        print('   not', line)
