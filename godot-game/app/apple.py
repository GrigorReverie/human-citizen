#!/usr/bin/env python3
"""Talks to App Store Connect with the key from the locked storage (never printed; the build log is public).
  apple.py prepare   registers the app's ID if need be; writes team= and ready= (is there an app entry yet?) to $GITHUB_OUTPUT
  apple.py key FILE  the key itself, for Xcode
  apple.py testers   the group "Me" that gets every build by itself, with the account's holder in it"""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

API = "https://api.appstoreconnect.apple.com/v1/"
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


def key_file():
    with open(os.open(sys.argv[2], os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        f.write(key())


{"prepare": prepare, "key": key_file, "testers": testers}[sys.argv[1]]()
