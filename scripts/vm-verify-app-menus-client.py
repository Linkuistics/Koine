#!/usr/bin/env python3
"""Runs inside the VM: an app menus client that knows only the endpoint
descriptor, a protected credential file and the example operations of the
menus design. It sends each operation with the text that
docs/design/menus-operations.graphql has for it, unchanged.
Prints one JSON object on one line: {"case", "variables", "status", "response"}.
A refusal before the operation runs, such as a missing capability, is an HTTP
error status with a GraphQL body, and the client prints that body.

usage: vm-verify-app-menus-client.py <credential file> <operations file> front
       vm-verify-app-menus-client.py <credential file> <operations file> target <pid> <start microseconds>
       vm-verify-app-menus-client.py <credential file> <operations file> bar <target reference>
       vm-verify-app-menus-client.py <credential file> <operations file> apple <target reference>
       vm-verify-app-menus-client.py <credential file> <operations file> press <item reference>
       vm-verify-app-menus-client.py <credential file> <operations file> press-apple <item reference>
       vm-verify-app-menus-client.py <credential file> <operations file> disclosures
       vm-verify-app-menus-client.py <credential file> <operations file> grants
       vm-verify-app-menus-client.py <credential file> <operations file> descriptions
The case `target` turns the start instant of a menus target reference into the
MenusProcessStart text, with six fractional digits, so that a client that
captured the process resolves it again. The last three cases are reads outside
the operations file: two management reads under a koine:manage grant, and the
served descriptions of the menus fields.
"""
import datetime, json, os, sys, urllib.error, urllib.request


def operation(path, name):
    """One named operation of a GraphQL document whose operations are separated by
    blank lines. Comment lines before an operation are not part of its text."""
    for block in open(path).read().split("\n\n"):
        lines = [line for line in block.strip().splitlines() if not line.startswith("#")]
        if not lines:
            continue
        words = lines[0].replace("(", " ").replace("{", " ").split()
        if words[:1] in (["query"], ["mutation"]) and words[1:2] == [name]:
            return "\n".join(lines) + "\n"
    raise SystemExit("no operation %s in %s" % (name, path))


def ask(credential, query, variables):
    data = os.path.expanduser("~/Library/Application Support/Koine")
    with open(os.path.join(data, "endpoint.json")) as file:
        endpoint = json.load(file)
    request = urllib.request.Request(
        "http://127.0.0.1:%d%s" % (endpoint["port"], endpoint["path"]),
        data=json.dumps({"query": query, "variables": variables}).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer " + credential},
    )
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            return response.status, json.load(response)
    except urllib.error.HTTPError as error:
        body = error.read()
        try:
            return error.code, json.loads(body)
        except ValueError:
            return error.code, None


def started_at(microseconds):
    """The MenusProcessStart text of a start instant in whole microseconds since the Unix epoch."""
    seconds, fraction = divmod(int(microseconds), 1_000_000)
    instant = datetime.datetime.fromtimestamp(seconds, tz=datetime.timezone.utc)
    return instant.strftime("%Y-%m-%dT%H:%M:%S") + ".%06dZ" % fraction


DISCLOSURES = "{ koineManagement { capabilityDisclosures { capability disclosure } } }"
GRANTS = "{ koineManagement { grants { grantId clientLabel capabilities state } } }"
DESCRIPTIONS = (
    '{ query: __type(name: "Query") { fields { name description } } '
    'mutation: __type(name: "Mutation") { fields { name description } } }'
)


def main():
    credential = open(sys.argv[1]).read().strip()
    operations, case, rest = sys.argv[2], sys.argv[3], sys.argv[4:]
    if case == "front":
        name, variables = "MenusFrontTarget", {}
    elif case == "target":
        name, variables = "MenusTargetForProcess", {"process": {"pid": int(rest[0]), "startedAt": started_at(rest[1])}}
    elif case == "bar":
        name, variables = "AppMenuBar", {"target": rest[0]}
    elif case == "apple":
        name, variables = "AppleMenu", {"target": rest[0]}
    elif case == "press":
        name, variables = "PressItem", {"item": rest[0]}
    elif case == "press-apple":
        name, variables = "PressAppleMenuItem", {"item": rest[0]}
    elif case in ("disclosures", "grants", "descriptions"):
        query = {"disclosures": DISCLOSURES, "grants": GRANTS, "descriptions": DESCRIPTIONS}[case]
        status, response = ask(credential, query, {})
        print(json.dumps({"case": case, "variables": {}, "status": status, "response": response}))
        return
    else:
        raise SystemExit("unknown case %s" % case)
    status, response = ask(credential, operation(operations, name), variables)
    print(json.dumps({"case": case, "variables": variables, "status": status, "response": response}))


main()
