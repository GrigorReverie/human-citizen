#!/usr/bin/env python3
"""form.py FILE: where the app sends its bug reports. Takes the form's link from the locked storage (REPORT_FORM), finds the
form's id and its one question's, sends one test line and writes both for the app. Nothing of it is printed: the build log is public.
Without a working form the app is built all the same and keeps its reports on the phone."""
import json, os, re, sys, urllib.parse, urllib.request


def read(html, url):
    """(form id, field id) out of the form's own page"""
    fid = re.search(r"/forms/d/e/([\w-]+)/", url + " " + html)
    data = re.search(r"FB_PUBLIC_LOAD_DATA_\s*=\s*(.*?);\s*</script>", html, re.S)
    if not fid or not data:
        raise ValueError("this is not the form's public page (the link for the people who answer is the one to save)")
    items = [q for q in json.loads(data.group(1))[1][1] if len(q) > 4 and q[4]]
    if len(items) != 1:
        raise ValueError("the form has %d questions, it needs exactly one" % len(items))
    if items[0][3] not in (0, 1):
        raise ValueError("the question has to be of the kind Paragraph")
    return fid.group(1), "entry.%d" % items[0][4][0][0]


def main():
    link = os.environ.get("REPORT_FORM", "").strip()
    if not link:
        print("REPORT_FORM is not saved yet: the app keeps its reports")
        return
    try:
        with urllib.request.urlopen(link, timeout=40) as r:
            fid, field = read(r.read().decode("utf-8", "replace"), r.geturl())
        body = urllib.parse.urlencode({field: json.dumps({"kind": "test", "text": "The app's build can write here", "commit": os.environ.get("GITHUB_SHA", "")[:7]})}).encode()
        with urllib.request.urlopen("https://docs.google.com/forms/d/e/%s/formResponse" % fid, body, timeout=40) as r:
            if r.status != 200:
                raise ValueError("the form refused the test line")
    except ValueError as e:
        print("::warning::Bug reports stay on the phone:", e if "http" not in str(e) else "the link does not work")
        return
    except Exception as e:
        print("::warning::Bug reports stay on the phone:", type(e).__name__)
        return
    with open(sys.argv[1], "w") as f:
        f.write("%s %s\n" % (fid, field))
    print("The form takes reports")


if __name__ == "__main__":
    main()
