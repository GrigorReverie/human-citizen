#!/usr/bin/env python3
"""Talks to App Store Connect with the key from the locked storage (never printed; the build log is public).
  apple.py prepare   registers the app's ID if need be; writes team= and ready= (is there an app entry yet?) to $GITHUB_OUTPUT
  apple.py key FILE  the key itself, for Xcode
  apple.py notes DIR  his TestFlight notes (words, pictures, crash logs) into DIR, newest first; nothing of them is printed
  apple.py testers   the group "Me" that gets every build by itself, with the account's holder in it"""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

API = os.environ.get("APPLE_API", "https://api.appstoreconnect.apple.com/v1/")     # (another one: tests)
BUNDLE = "com.haldenflats.game"
GROUP = "Me"


def key():
    k = os.environ["APPLE_KEY"].replace("\\n", "\n").strip()
    b, e = "-----BEGIN PRIVATE KEY-----", "-----END PRIVATE KEY-----"
    if b not in k or e not in k:
        sys.exit("APPLE_KEY is not the whole text of the key file (its BEGIN and END lines are missing)")
    # a phone may paste it on one line
    body = "".join(k.split(b)[1].split(e)[0].split())
    return "\n".join([b] + [body[i:i + 64] for i in range(0, len(body), 64)] + [e, ""])


def call(method, path, body=None):
    now = int(time.time())
    tok = jwt.encode({"iss": os.environ["APPLE_ISSUER_ID"].strip(), "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                     key(), algorithm="ES256", headers={"kid": os.environ["APPLE_KEY_ID"].strip()})
    r = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None,
                               headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=60) as a:
            t = a.read()
            return json.loads(t) if t else {}
    except urllib.error.HTTPError as e:
        try:
            why = "; ".join("%s: %s" % (x.get("code"), x.get("title")) for x in json.loads(e.read())["errors"])
        except Exception:
            why = "no reason given"
        sys.exit("Apple refused %s %s: %d %s" % (method, path.split("?")[0], e.code, why))


def app():
    d = call("GET", "apps?" + urllib.parse.urlencode({"filter[bundleId]": BUNDLE}))["data"]
    return d[0]["id"] if d else None


def prepare():
    q = "bundleIds?" + urllib.parse.urlencode({"filter[identifier]": BUNDLE, "limit": 200})
    d = [x for x in call("GET", q)["data"] if x["attributes"]["identifier"] == BUNDLE]      # (Apple also returns longer ones)
    if d:
        b = d[0]
    else:
        b = call("POST", "bundleIds", {"data": {"type": "bundleIds", "attributes": {"identifier": BUNDLE, "name": "Halden Flats", "platform": "IOS"}}})["data"]
        print("Registered the app's ID")
    ready = app() is not None
    print("App entry in App Store Connect:", "there" if ready else "NOT made yet, so nothing is sent")
    with open(os.environ["GITHUB_OUTPUT"], "a") as f:
        f.write("team=%s\nready=%s\n" % (b["attributes"]["seedId"], str(ready).lower()))


def testers():
    a = app()
    g = [x for x in call("GET", "apps/%s/betaGroups?limit=200" % a)["data"] if x["attributes"].get("isInternalGroup")]
    if g:
        gid = g[0]["id"]
    else:
        gid = call("POST", "betaGroups", {"data": {"type": "betaGroups", "attributes": {"name": GROUP, "isInternalGroup": True, "hasAccessToAllBuilds": True},
                                                    "relationships": {"app": {"data": {"type": "apps", "id": a}}}}})["data"]["id"]
        print("Made the test group")
    if call("GET", "betaGroups/%s/betaTesters?limit=1" % gid)["data"]:
        print("The test group has its tester")
        return
    me = [u for u in call("GET", "users?limit=200")["data"] if "ACCOUNT_HOLDER" in u["attributes"]["roles"]]
    if not me:
        sys.exit("No account holder found to invite")
    u = me[0]["attributes"]
    call("POST", "betaTesters", {"data": {"type": "betaTesters", "attributes": {"email": u["username"], "firstName": u["firstName"], "lastName": u["lastName"]},
                                          "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": gid}]}}}})
    print("Invited the account's holder")


def notes():
    a, out = app(), sys.argv[2]
    os.makedirs(out, exist_ok=True)
    if a is None:
        print("No app entry yet")
        return
    keep = []
    for kind in ("betaFeedbackScreenshotSubmissions", "betaFeedbackCrashSubmissions"):
        got = call("GET", "apps/%s/%s?limit=40&sort=-createdDate&include=build" % (a, kind))
        builds = {x["id"]: x["attributes"].get("version") for x in got.get("included", [])}
        for n in got["data"]:
            t = dict(n["attributes"])
            t.pop("email", None)                    # (not needed, so it stays at Apple)
            b = ((n.get("relationships") or {}).get("build") or {}).get("data")
            e = {"id": n["id"], "kind": "crash" if "Crash" in kind else "note", "build": builds.get(b["id"]) if b else None, "pictures": [], **t}
            for i, p in enumerate(t.pop("screenshots", None) or []):
                f = "%s_%d.%s" % (n["id"], i, "png" if "png" in p["url"].split("?")[0].lower() else "jpg")
                try:
                    with urllib.request.urlopen(p["url"], timeout=60) as r, open(os.path.join(out, f), "wb") as w:
                        w.write(r.read())
                    e["pictures"].append(f)
                except Exception as x:              # (the link lapses after a while)
                    e["pictures"].append("could not be fetched: " + type(x).__name__)
            e.pop("screenshots", None)
            if e["kind"] == "crash":
                try:
                    log = call("GET", "%s/%s/crashLog" % (kind, n["id"]))["data"]["attributes"].get("logText") or ""
                    with open(os.path.join(out, n["id"] + ".crash.txt"), "w") as w:
                        w.write(log)
                except (SystemExit, KeyError, TypeError):
                    e["log"] = "not there"
            keep.append(e)
    with open(os.path.join(out, "notes.json"), "w") as w:
        json.dump(keep, w, indent=1, ensure_ascii=False)
    print("Notes fetched:", len(keep))


def key_file():
    with open(os.open(sys.argv[2], os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        f.write(key())


{"prepare": prepare, "key": key_file, "testers": testers, "notes": notes}[sys.argv[1]]()
