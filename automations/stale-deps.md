---
does: says which dependencies have been standing still for a long time and whether any is worrying
when: day 1
reader: the owner, on the phone
asks-owner: never
expires: 2027-06-30
writes: issue
---
```sh
python3 - <<'PY'
import datetime, json, re, urllib.request
now = datetime.datetime.now(datetime.timezone.utc)
day = lambda files: datetime.datetime.fromisoformat(files[0]["upload_time_iso_8601"].replace("Z", "+00:00"))
for line in open("requirements.txt"):
    found = re.match(r"([A-Za-z0-9._-]+)==([^\s;#]+)", line)
    if not found:
        continue
    name, pin = found.groups()
    data = json.load(urllib.request.urlopen(f"https://pypi.org/pypi/{name}/json", timeout=30))
    latest = data["info"]["version"]
    mine, last = day(data["releases"][pin]), day(data["releases"][latest])
    if (now - last).days > 365 or (pin != latest and (now - mine).days > 365):
        print(f"{name}: we use {pin} (released {mine:%Y-%m-%d}); latest is {latest} (released {last:%Y-%m-%d}); "
              f"known vulnerabilities in ours: {len(data.get('vulnerabilities', []))}")
PY
```

These passed one year without moving: either the project published nothing, or our pinned version is that old and behind. Say which of them is worrying and why. Stay silent if none is. Judge only by the facts.
