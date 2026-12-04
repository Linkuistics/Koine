#!/usr/bin/env python3
"""Runs inside the VM: an app input client that knows only the endpoint
descriptor, a protected credential file and the example operations of the app
input design. It sends each operation with the text that
docs/design/input-operations.graphql has for it, unchanged.
Prints one JSON object on one line: {"case", "variables", "response"}.

usage: vm-verify-app-input-client.py <credential file> <operations file> front
       vm-verify-app-input-client.py <credential file> <operations file> send <reference> <chord>
       vm-verify-app-input-client.py <credential file> <operations file> switch <number>
       vm-verify-app-input-client.py <credential file> <operations file> disclosures
       vm-verify-app-input-client.py <credential file> <operations file> grants
       vm-verify-app-input-client.py <credential file> <operations file> revoke <grant id>
       vm-verify-app-input-client.py <credential file> <operations file> start <reference> process|session
       vm-verify-app-input-client.py <credential file> <operations file> step <hold> next|previous
       vm-verify-app-input-client.py <credential file> <operations file> renew|confirm|cancel <hold>
       vm-verify-app-input-client.py <credential file> <operations file> renew-loop <hold> <stop file> <log file>
A chord is modifiers and one key joined by "+", as Modaliser's configuration names
them: cmd+shift+t, cmd+alt+l, cmd+shift+., ctrl+2. The cases disclosures, grants
and revoke are management operations under a koine:manage grant, outside the
operations file.

The hold cases send the operations of Dia's recent-tab walk, which hold Control,
send Tab and name Escape. Zed's tab switcher takes the same keys. So a process
start sends OpenZedTabSwitcher, and a session start sends OpenRecentTabs.
renew-loop is a client whose user reads the list: it renews the hold every two
seconds until the stop file exists, a renewal reports another outcome, or a call
fails. It appends each answer to the log file as one JSON line.
"""
import json, os, sys, time, urllib.request

MODIFIERS = {"ctrl": "CONTROL", "shift": "SHIFT", "alt": "OPTION", "cmd": "COMMAND"}
PUNCTUATION = {".": "PERIOD", ",": "COMMA", "/": "SLASH", "-": "MINUS", "=": "EQUAL", ";": "SEMICOLON",
               "'": "QUOTE", "`": "GRAVE", "[": "LEFT_BRACKET", "]": "RIGHT_BRACKET", "\\": "BACKSLASH"}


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


def chord(text):
    """The InputKey and the InputModifier list of a chord in Modaliser's naming."""
    *modifiers, key = text.split("+")
    if key in PUNCTUATION:
        key = PUNCTUATION[key]
    elif key.isdigit():
        key = "DIGIT_" + key
    else:
        key = key.upper()
    return key, [MODIFIERS[modifier] for modifier in modifiers]


def ask(credential, query, variables):
    data = os.path.expanduser("~/Library/Application Support/Koine")
    with open(os.path.join(data, "endpoint.json")) as file:
        endpoint = json.load(file)
    request = urllib.request.Request(
        "http://127.0.0.1:%d%s" % (endpoint["port"], endpoint["path"]),
        data=json.dumps({"query": query, "variables": variables}).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer " + credential},
    )
    with urllib.request.urlopen(request, timeout=20) as response:
        return json.load(response)


DISCLOSURES = "{ koineManagement { capabilityDisclosures { capability disclosure } } }"
GRANTS = "{ koineManagement { grants { grantId clientLabel capabilities state } } }"
REVOKE = "mutation Revoke($grantId: ID!) { koineRevokeGrant(grantId: $grantId) { grantId clientLabel state } }"
HOLD_CALLS = {"renew": "KeepRecentTabsOpen", "confirm": "ChooseRecentTab", "cancel": "LeaveRecentTabs"}


def renew_loop(credential, operations, hold, stop, log):
    """Renews the hold every two seconds, as a client whose user reads the list."""
    query = operation(operations, "KeepRecentTabsOpen")
    with open(log, "a") as out:
        while not os.path.exists(stop):
            try:
                response = ask(credential, query, {"hold": hold})
            except Exception as error:  # a refused or closed connection ends the loop
                out.write(json.dumps({"time": time.time(), "error": str(error)}) + "\n")
                return
            out.write(json.dumps({"time": time.time(), "response": response}) + "\n")
            out.flush()
            if ((response.get("data") or {}).get("inputRenewHold") or {}).get("outcome") != "RENEWED":
                return
            for _ in range(10):
                if os.path.exists(stop):
                    return
                time.sleep(0.2)


def main():
    credential = open(sys.argv[1]).read().strip()
    operations, case, rest = sys.argv[2], sys.argv[3], sys.argv[4:]
    if case == "front":
        name, variables = "InputFrontTarget", {}
    elif case == "send":
        key, modifiers = chord(rest[1])
        name, variables = "SendChord", {"target": rest[0], "key": key, "modifiers": modifiers}
    elif case == "switch":
        name, variables = "SwitchSpace", {"number": int(rest[0])}
    elif case in ("disclosures", "grants"):
        query = DISCLOSURES if case == "disclosures" else GRANTS
        print(json.dumps({"case": case, "variables": {}, "response": ask(credential, query, {})}))
        return
    elif case == "revoke":
        variables = {"grantId": rest[0]}
        print(json.dumps({"case": case, "variables": variables, "response": ask(credential, REVOKE, variables)}))
        return
    elif case == "start":
        name = {"process": "OpenZedTabSwitcher", "session": "OpenRecentTabs"}[rest[1]]
        variables = {"target": rest[0]}
    elif case == "step":
        name = {"next": "NextRecentTab", "previous": "PreviousRecentTab"}[rest[1]]
        variables = {"hold": rest[0]}
    elif case in HOLD_CALLS:
        name, variables = HOLD_CALLS[case], {"hold": rest[0]}
    elif case == "renew-loop":
        renew_loop(credential, operations, rest[0], rest[1], rest[2])
        return
    else:
        raise SystemExit("unknown case %s" % case)
    print(json.dumps({"case": case, "variables": variables,
                      "response": ask(credential, operation(operations, name), variables)}))


main()
