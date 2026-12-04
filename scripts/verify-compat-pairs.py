#!/usr/bin/env python3
"""Runs the binary compatibility pairs that scripts/build-compat-pairs.sh built.

A pair is one revision's provider bundle installed, with its approval record, in
the per-user provider root of another revision's headless host
(Fixtures/CompatibilityHost). Each case is its own host process over its own data
directory, driven as a client drives Koine: loopback HTTP with a grant. What a
case cannot see over HTTP it reads from the host's ready line (the mapped
framework images) and from the fixture's initializer log (whether any of the
bundle's code ran).

The workspace pairs (docs/verification/workspace-compatibility.md) put the RETAINED 1.0.0
workspace bundle, the released Koine 0.3.0's 1.0.1 one and this tree's 1.0.2 one each under
the hosts that can serve them, and the per-user 1.0.1 and 1.0.2 variants under this tree's
host over a bundled 1.0.0; the released 0.3.0 host and the retained 1.0.0 host each refuse
1.0.2 before it loads, naming the feature they lack. The same fixtures are probed through
every pair that serves a release and the outcomes compared.

The desktop pairs (docs/verification/desktop-window-layout-compatibility.md) put this tree's desktop 1.0.2
under this tree's host, held to its profile, and under the released Koine 0.4.1 and 0.5.0 hosts, bundled and as an
approved per-user update over their bundled desktop 1.0.0 and 1.0.1. Each released host refuses it before it loads,
naming desktop-disclosures-v2. docs/verification/desktop-pointer-media-compatibility.md records a run.

The input pairs (docs/verification/held-interactions-compatibility.md) put this tree's input 1.1.0 under this tree's
host, held to the Koine 0.9.0 profile, and under the released Koine 0.8.0, whose host supplies framework 1.1. That
release refuses it before it loads, bundled in place of its input 1.0.0 and as an approved per-user update over it,
naming framework 1.2. The released Koine 0.6.0, whose sealed catalogue keeps input reserved-only, refuses it too: its
headless host refuses the bundle inside its sealed root as unexpected, and its signed selection host refuses the
approved per-user bundle as reserved-only (docs/verification/app-input-compatibility.md).

The menus pairs (docs/verification/app-menus-compatibility.md) put this tree's menus 1.0.0 under this tree's host,
held to the Koine 0.8.0 profile, and under the released Koine 0.7.0, whose sealed catalogue keeps menus reserved-only.
That release refuses it before it loads, in the same two ways as the input pairs.

usage: verify-compat-pairs.py [debug|release]

Writes <pairs>/results.json and prints a summary. Exits 1 if any check fails.
docs/verification/binary-compatibility.md records a run.
"""

import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.request

REPOSITORY = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONFIGURATION = sys.argv[1] if len(sys.argv) > 1 else "debug"
PAIRS = os.path.join(REPOSITORY, ".build", "compat", CONFIGURATION)

BASE_GREETING = "hello from the fixture provider"
REVISION_2_GREETING = "hello from the fixture provider, revision 2"
ADDITIONAL_GREETING = "hello from the fixture provider, revision 2, using additional capabilities"
FEATURE = "additional-capabilities-v1"
GRANT_BOUND = "grant-bound-lifetimes-v1"

ITEMS = "{ fixtureItems { ref name note tags detail { size } } }"
CALLS = "{ fixtureCalls { resolver count } }"
STATUS = "{ koineManagement { providers { provider version state diagnostic } } }"
CANDIDATES = (
    "{ koineManagement { providers { provider version schemaVersion state diagnostic "
    "candidateId origin selection selectedCandidateId reason } } }"
)


def products(revision):
    return os.path.realpath(os.path.join(PAIRS, revision, "products"))


def host_binary(revision):
    return os.path.join(products(revision), "KoineCompatibilityHost")


def framework_image(revision):
    return os.path.realpath(
        os.path.join(products(revision), "PackageFrameworks", "KoineProviderAPI.framework", "KoineProviderAPI")
    )


def digest(path):
    with open(path, "rb") as file:
        return hashlib.sha256(file.read()).hexdigest()


class Host:
    """One run of a revision's host over a fresh data directory holding `root`'s content."""

    def __init__(self, revision, root, bundled=None, executable=None):
        """`bundled` stands in for Contents/PlugIns; only a host of this release takes one. `executable` replaces the
        revision's headless host with another host of that revision, such as a signed selection host whose own
        Contents/PlugIns and sealed catalogue are its bundled root."""
        self.directory = tempfile.mkdtemp(prefix="koine-compat-")
        self.data = os.path.join(self.directory, "data")
        shutil.copytree(root, os.path.join(self.data, "Providers"), symlinks=True)
        os.chmod(self.data, 0o700)
        self.initializer_log = os.path.join(self.directory, "initializers.log")
        environment = dict(os.environ, KOINE_FIXTURE_INITIALIZER_LOG=self.initializer_log)
        self.process = subprocess.Popen(
            [executable or host_binary(revision), self.data] + ([bundled] if bundled else []),
            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, env=environment, text=True,
        )
        line = self.process.stdout.readline()
        if not line:
            raise RuntimeError(f"The {revision} host exited: {self.process.stderr.read()}")
        self.ready = json.loads(line)
        if "error" in self.ready:
            raise RuntimeError(f"The {revision} host failed: {self.ready['error']}")

    def post(self, query, variables=None, timeout=30, bearer=None):
        """(HTTP status, decoded GraphQL response or None). `bearer` defaults to the host's own grant."""
        request = urllib.request.Request(
            f"http://127.0.0.1:{self.ready['port']}/graphql",
            data=json.dumps({"query": query, "variables": variables or {}}).encode(),
            headers={
                "Content-Type": "application/json",
                "Authorization": f"Bearer {bearer or self.ready['credential']}",
            },
        )
        try:
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return response.status, json.loads(response.read())
        except urllib.error.HTTPError as error:
            body = error.read()
            return error.code, json.loads(body) if body else None

    def data_of(self, query, variables=None):
        status, reply = self.post(query, variables)
        if status != 200 or reply.get("errors"):
            raise RuntimeError(f"{query} answered {status} {reply}")
        return reply["data"]

    def calls(self):
        return {call["resolver"]: call["count"] for call in self.data_of(CALLS)["fixtureCalls"]}

    def initializers(self):
        try:
            with open(self.initializer_log) as file:
                return file.read().split()
        except FileNotFoundError:
            return []

    def stop(self):
        """Ends standard input, which stops the server. Returns the host's last line."""
        self.process.stdin.close()
        line = self.process.stdout.readline()
        code = self.process.wait(timeout=30)
        shutil.rmtree(self.directory, ignore_errors=True)
        return (json.loads(line) if line else {}), code


class Case:
    def __init__(self, name, plugin, host):
        self.record = {"case": name, "plugin": plugin, "host": host, "checks": []}

    def check(self, name, passed, observed):
        self.record["checks"].append({"check": name, "passed": bool(passed), "observed": observed})
        return passed

    @property
    def passed(self):
        return all(check["passed"] for check in self.record["checks"])


def in_background(function):
    result = {}

    def run():
        try:
            result["value"] = function()
        except Exception as error:  # reported as the check's observation
            result["value"] = ("exception", repr(error))

    thread = threading.Thread(target=run)
    thread.start()
    return thread, result


def wait_for(predicate, seconds=10):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if predicate():
            return True
        time.sleep(0.02)
    return False


def working_pair(name, plugin_root, plugin, host_revision, greeting, version, extra=None, after_stop=None):
    """A pair that must load and work: every check the native binary seam names.

    `extra(host, case)` adds the checks one pair alone can make, after the shared ones
    that read the fixture's items, and before the ones that stop the host.
    `after_stop(case)` adds the checks of what the provider did at the orderly stop."""
    case = Case(name, plugin, host_revision)
    host = Host(host_revision, plugin_root)
    try:
        providers = host.data_of(STATUS)["koineManagement"]["providers"]
        case.check(
            "factory cast, descriptor and start: the provider is ACTIVE",
            [(p["provider"], p["state"], p["version"]) for p in providers] == [("fixture", "ACTIVE", version)],
            providers,
        )
        images = [os.path.realpath(image) for image in host.ready["frameworkImages"]]
        case.check(
            "shared framework identity: one KoineProviderAPI image, the host's own",
            images == [framework_image(host_revision)], images,
        )
        staged = host.initializers()
        case.check(
            "control: the bundle's initializer ran, from the staged copy",
            len(staged) == 1 and "/ProviderStaging/" in staged[0], staged,
        )
        info = host.data_of("{ fixtureInfo { greeting } }")["fixtureInfo"]
        case.check("resolve: this revision's greeting", info["greeting"] == greeting, info)

        # Owned values in both directions: argument values into the plugin, value
        # trees out of it, nested resolvers handed the parent the plugin returned.
        first = host.data_of(ITEMS)["fixtureItems"]
        expected_first = {
            "ref": "koine://fixture/item/1", "name": "first", "note": "the first item",
            "tags": ["fixture", "item-1"], "detail": {"size": 10},
        }
        case.check("value trees out: lists, objects, null, references", first[0] == expected_first and first[1]["note"] is None, first)
        renamed = host.data_of(
            "mutation($ref: Reference!, $name: String!) { fixtureRenameItem(ref: $ref, name: $name) { ref affected { name } } }",
            {"ref": "koine://fixture/item/2", "name": "renamed across the boundary"},
        )["fixtureRenameItem"]
        case.check(
            "argument values in: a reference and a string reach the plugin",
            renamed == {"ref": "koine://fixture/item/2", "affected": [{"name": "renamed across the boundary"}]},
            renamed,
        )
        after = host.data_of(ITEMS)["fixtureItems"]
        workers = [in_background(lambda: [host.data_of(ITEMS)["fixtureItems"] for _ in range(50)]) for _ in range(8)]
        for thread, _ in workers:
            thread.join()
        same = all(result["value"] == [after] * 50 for _, result in workers)
        case.check(
            "ARC ownership: 400 overlapping resolutions return equal trees and the host survives",
            same and host.process.poll() is None,
            "all equal" if same else [result["value"] for _, result in workers][:1],
        )

        kinds = {}
        for outcome in ["UNAVAILABLE", "FAILED", "OS_PERMISSION"]:
            _, reply = host.post("query($o: FixtureOutcome!) { fixtureProbe(outcome: $o) }", {"o": outcome})
            kinds[outcome] = reply["errors"][0]["extensions"].get("kind")
        _, reply = host.post('{ fixtureItem(ref: "koine://fixture/item/9") { name } }')
        kinds["stale reference"] = reply["errors"][0]["extensions"].get("kind")
        case.check(
            "structured failures cross the boundary",
            kinds == {"UNAVAILABLE": "unavailable", "FAILED": "failed", "OS_PERMISSION": "permission", "stale reference": "unavailable"},
            kinds,
        )

        # Async resolution: a resolve suspended inside the plugin blocks no other.
        before = host.calls().get("info", 0)
        host.data_of('mutation { fixtureCloseGate(resolver: "info") }')
        thread, held = in_background(lambda: host.post("{ fixtureInfo { greeting } }"))
        arrived = wait_for(lambda: host.calls().get("info", 0) == before + 1)
        overlapped = host.data_of(ITEMS)["fixtureItems"] == after
        still_held = thread.is_alive()
        host.data_of("mutation { fixtureOpenGate }")
        thread.join(timeout=10)
        case.check(
            "async resolution: a held resolve suspends in the plugin while another completes, then resumes",
            arrived and overlapped and still_held and held.get("value", (None,))[0] == 200
            and held["value"][1]["data"]["fixtureInfo"]["greeting"] == greeting,
            {"arrived": arrived, "overlapped": overlapped, "held while gated": still_held, "reply": held.get("value")},
        )

        if extra:
            extra(host, case)

        # Cancellation by the execution deadline: the caller is answered, and the
        # plugin's resolver, which returns only on cancellation, counts having seen it.
        began = time.monotonic()
        status, reply = host.post("{ fixtureAwaitCancellation }")
        waited = time.monotonic() - began
        seen = wait_for(lambda: host.calls().get("awaitCancellation.cancelled", 0) == 1)
        case.check(
            "cancellation: the deadline's cancellation reaches the plugin's task",
            seen and reply.get("errors"),
            {"status": status, "seconds": round(waited, 2), "errors": reply.get("errors"), "plugin saw cancellation": seen},
        )

        # Stop: cancellation requested, outstanding work awaited. This resolver
        # returns only on cancellation and stop waits for it, so a stop that
        # returns has cancelled the plugin's task. The held caller is answered
        # before the host exits.
        thread, held = in_background(lambda: host.post("{ fixtureAwaitCancellation }"))
        arrived = wait_for(lambda: host.calls().get("awaitCancellation", 0) == 2)
        stopped, code = host.stop()
        thread.join(timeout=10)
        host = None
        case.check(
            "stop: cancels the resolve outstanding in the plugin, waits for it, answers its caller and exits cleanly",
            arrived and code == 0 and stopped.get("stopped") and stopped.get("stopMilliseconds", 1e9) < 3000
            and held.get("value", (None,))[0] == 200 and held["value"][1].get("errors"),
            {"arrived": arrived, "exit": code, "host": stopped, "caller": held.get("value")},
        )
        if after_stop:
            after_stop(case)
    finally:
        if host is not None:
            host.stop()
    return case


def grant_ends_pair(plugin_root):
    """The provider relying on grant-bound-lifetimes-v1, in the newer host."""
    ends = GrantEnds()
    return working_pair(
        f"{GRANT_BOUND}: the provider relying on it, newer host", plugin_root,
        "fixture relying on grant ends (built against 1.2, declares 1.2 and the feature)", "newer",
        BASE_GREETING, "1.2.0", extra=ends.during, after_stop=ends.after,
    )


class GrantEnds:
    """What only a host that serves grant-bound-lifetimes-v1 can show of a provider relying on it: the scope of each
    request, the notice after a revocation, and the orderly stop after the notice. The fixture appends each lifecycle
    call of the host to a file outside the host's directory, so the file outlives the host."""

    def __init__(self):
        handle, self.log = tempfile.mkstemp(prefix="koine-compat-lifecycle-")
        os.close(handle)
        self.revoked_scope = None

    def lines(self):
        with open(self.log) as file:
            return file.read().split("\n")[:-1]

    def during(self, host, case):
        def grant(label, capabilities):
            created = host.data_of(
                'mutation($l: String!, $c: [String!]!) { koineCreateGrant(input: { clientLabel: $l, capabilities: $c })'
                " { credential grant { grantId } } }",
                {"l": label, "c": capabilities},
            )["koineCreateGrant"]
            return created["credential"], created["grant"]["grantId"]

        def scope(bearer):
            status, reply = host.post("{ fixtureGrantScope }", bearer=bearer)
            return reply["data"]["fixtureGrantScope"] if status == 200 and not reply.get("errors") else (status, reply)

        revoked, revoked_id = grant("revoked", ["fixture:read", "fixture:control"])
        kept, _ = grant("kept", ["fixture:read"])
        status, reply = host.post(
            "mutation($p: String!) { fixtureRecordLifecycle(path: $p) }", {"p": self.log}, bearer=revoked)
        case.check("the provider records its lifecycle calls", status == 200 and not reply.get("errors"), reply)
        first, again, other = scope(revoked), scope(revoked), scope(kept)
        self.revoked_scope = first
        case.check(
            "each request carries the scope of its grant: one random scope for each grant, 32 lowercase hexadecimal"
            " digits, no part of the grant identifier, and another for another grant",
            isinstance(first, str) and first == again and first != other and len(first) == 32
            and all(c in "0123456789abcdef" for c in first) and revoked_id.replace("-", "") not in first
            and first not in revoked_id.replace("-", ""),
            {"revoked": first, "again": again, "kept": other},
        )
        revocation = host.data_of('mutation($id: ID!) { koineRevokeGrant(grantId: $id) { state } }', {"id": revoked_id})
        case.check(
            "after the revocation commits, the provider receives grantEnded once with the scope of that grant",
            revocation["koineRevokeGrant"]["state"] == "REVOKED" and self.lines() == [f"grantEnded {first}"],
            {"revocation": revocation, "lifecycle": self.lines()},
        )
        status, reply = host.post("{ fixtureEndedScopes }", bearer=kept)
        case.check(
            "the provider keeps the ended scope, and a request of another grant reads it",
            status == 200 and reply["data"]["fixtureEndedScopes"] == [first], reply,
        )
        status, _ = host.post("{ fixtureGrantScope }", bearer=revoked)
        case.check("the revoked grant makes no later request", status == 401, status)

    def after(self, case):
        lines = self.lines()
        os.remove(self.log)
        case.check(
            "the orderly stop reaches the provider after the notice",
            lines == [f"grantEnded {self.revoked_scope}", "stop"], lines,
        )


def enforce_additional(host, case):
    """What only a host that serves additional-capabilities-v1 can show of a provider using it."""
    def limited(capabilities):
        created = host.data_of(
            'mutation($c: [String!]!) { koineCreateGrant(input: { clientLabel: "limited", capabilities: $c }) { credential } }',
            {"c": capabilities},
        )
        return created["koineCreateGrant"]["credential"]

    checked = 'mutation { renamed: fixtureRenameItemChecked(ref: "koine://fixture/item/1", name: "checked") { ref } }'
    plain = 'mutation { fixtureRenameItem(ref: "koine://fixture/item/1", name: "plain") { ref } }'
    control_only = limited(["fixture:control"])
    before = host.calls().get("renameItem", 0)

    status, reply = host.post(checked, bearer=control_only)
    error = (reply.get("errors") or [{}])[0]
    extensions = error.get("extensions", {})
    case.check(
        "the additional read is required beside the field's own control: refused before any action, naming the first unmet member and the whole ordered set",
        status == 403 and error.get("path") == ["renamed"] and extensions.get("phase") == "authorization"
        and extensions.get("requiredCapability") == "fixture:read"
        and extensions.get("requiredCapabilities") == ["fixture:control", "fixture:read"],
        {"status": status, "error": error},
    )
    case.check(
        "no resolver ran for the refused action", host.calls().get("renameItem", 0) == before,
        host.calls().get("renameItem", 0),
    )

    status, reply = host.post(plain, bearer=limited(["fixture:read"]))
    extensions = (reply.get("errors") or [{}])[0].get("extensions", {})
    case.check(
        "a registration without the set keeps its baseline error exactly: no requiredCapabilities, the same keys",
        status == 403 and set(extensions) == {"kind", "permissionClass", "phase", "requiredCapability"}
        and extensions.get("requiredCapability") == "fixture:control",
        extensions,
    )

    status, reply = host.post(checked, bearer=limited(["fixture:control", "fixture:read"]))
    case.check(
        "with the whole set the action runs once",
        status == 200 and not reply.get("errors") and host.calls().get("renameItem", 0) == before + 1
        and reply["data"]["renamed"]["ref"] == "koine://fixture/item/1",
        {"status": status, "reply": reply, "calls": host.calls().get("renameItem", 0)},
    )


def refusal(name, plugin_root, plugin, host_revision, state, diagnostic):
    """A pair the host must refuse, with none of the bundle's code having run."""
    case = Case(name, plugin, host_revision)
    host = Host(host_revision, plugin_root)
    try:
        providers = host.data_of(STATUS)["koineManagement"]["providers"]
        case.check(
            f"refused as {state}: {diagnostic}",
            len(providers) == 1 and providers[0]["state"] == state and diagnostic in (providers[0]["diagnostic"] or ""),
            providers,
        )
        case.check("no code of the bundle ran: its initializer log is empty", host.initializers() == [], host.initializers())
        images = [os.path.realpath(image) for image in host.ready["frameworkImages"]]
        case.check("the host still maps only its own framework image", images == [framework_image(host_revision)], images)
        status, _ = host.post("{ fixtureInfo { greeting } }")
        case.check("the schema has no contribution: fixtureInfo does not validate", status == 400, status)
    finally:
        _, code = host.stop()
    case.check("the host stops cleanly", code == 0, code)
    return case


def refused_after_loading(name, plugin_root, plugin, host_revision, state, diagnostic):
    """A pair the host loads and then refuses: the bundle's code ran, and none of it is served."""
    case = Case(name, plugin, host_revision)
    host = Host(host_revision, plugin_root)
    try:
        providers = host.data_of(STATUS)["koineManagement"]["providers"]
        case.check(
            f"refused as {state}: {diagnostic}",
            len(providers) == 1 and providers[0]["state"] == state and diagnostic in (providers[0]["diagnostic"] or ""),
            providers,
        )
        staged = host.initializers()
        case.check(
            "control: the bundle was loaded, so the refusal is the host's judgement of what it loaded",
            len(staged) == 1 and "/ProviderStaging/" in staged[0], staged,
        )
        status, _ = host.post("{ fixtureInfo { greeting } }")
        case.check("the schema has no contribution: fixtureInfo does not validate", status == 400, status)
        _, reply = host.post("{ koine { availableCapabilities } }")
        available = reply["data"]["koine"]["availableCapabilities"]
        case.check(
            "no fixture capability is offered", not any(name.startswith("fixture:") for name in available), available,
        )
    finally:
        _, code = host.stop()
    case.check("the host stops cleanly", code == 0, code)
    return case


def desktop_pair(name, host_revision, conformance, bundled=None, profile="core-desktop-extension-host.json",
                 plugin="desktop provider built from the released revision (against 1.0)", release="1.0.0"):
    """The desktop provider built from the released revision, in this release's host. With `bundled`, `profile`,
    `plugin` and `release`, another desktop bundle held to another profile in the same way: this tree's desktop 1.0.2
    (pointer and media) and the extension-host core + desktop 1.0.2 profile.

    It is bundled, as the application supplies it, so `desktop` is its to own. The
    served schema and the candidates it runs are held to the extension-host
    core + desktop profile (docs/design/profiles/) by the conformance check the
    release runs, with its own positive controls: the same check against a design
    text with one description changed, and against a profile that pins another
    release, must come back red. The original core + desktop design file is the
    old-host profile's; only a released host serves it, and the V run owns that."""
    bundled = bundled or os.path.join(products("baseline"), "DesktopProviders")
    case = Case(name, plugin, host_revision)
    empty = tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host(host_revision, empty, bundled=bundled)
    try:
        providers = host.data_of(STATUS)["koineManagement"]["providers"]
        case.check(
            f"the desktop provider {release} is ACTIVE beside the new core",
            [(p["provider"], p["state"]) for p in providers] == [("desktop", "ACTIVE")], providers,
        )
        koine = host.data_of("{ koine { schemaDigest availableCapabilities } }")["koine"]
        case.check(
            "both of its capabilities are offered",
            {"desktop:read", "desktop:control"} <= set(koine["availableCapabilities"]), koine["availableCapabilities"],
        )
        absent = host.post(
            '{ desktopApplication(process: { pid: 999999, startedAt: "2001-01-01T00:00:00.000000Z" }) { ref } }'
        )
        case.check(
            "an absent process is null without an error, as the baseline contract says",
            absent[0] == 200 and absent[1].get("data") == {"desktopApplication": None} and not absent[1].get("errors"),
            absent,
        )
        query = subprocess.run([conformance, "--print-query"], capture_output=True, text=True, check=True).stdout
        status, introspection = host.post(query)
        directory = tempfile.mkdtemp(prefix="koine-compat-conformance-")
        capture = os.path.join(directory, "introspection.json")
        with open(capture, "w") as file:
            json.dump(introspection, file)
        profile = os.path.join(REPOSITORY, "docs", "design", "profiles", profile)
        with open(profile) as file:
            pinned = json.load(file)
        design = os.path.normpath(os.path.join(os.path.dirname(profile), pinned["design"]))
        providers_path = os.path.join(directory, "providers.json")
        _, candidates = host.post(CANDIDATES)
        with open(providers_path, "w") as file:
            json.dump(candidates, file)
        run = subprocess.run(
            [conformance, "--introspection", capture, "--profile", profile, "--providers", providers_path,
             "--served-digest", koine["schemaDigest"]],
            capture_output=True, text=True,
        )
        case.check(
            "the served schema is the extension-host contract and the candidate run is the profile's pin: "
            f"no difference from the design SDL, the served digest is that text's, and desktop {release} is BUNDLED and SELECTED",
            status == 200 and run.returncode == 0, {"exit": run.returncode, "output": (run.stdout + run.stderr)[-400:]},
        )
        with open(design) as file:
            text = file.read()
        mutated = os.path.join(directory, "mutated.graphql")
        with open(mutated, "w") as file:
            file.write(text.replace("Opaque koine:// URI string", "Opaque koine:// URI text", 1))
        red = subprocess.run(
            [conformance, "--introspection", capture, "--design", mutated, "--served-digest", koine["schemaDigest"]],
            capture_output=True, text=True,
        )
        case.check(
            "control: the same check is red against a design text with one description changed",
            text != open(mutated).read() and red.returncode == 1, {"exit": red.returncode},
        )
        wrong = dict(pinned, design=design)
        wrong["providers"] = [dict(pinned["providers"][0], version="9.9.9")]
        wrong_path = os.path.join(directory, "wrong-profile.json")
        with open(wrong_path, "w") as file:
            json.dump(wrong, file)
        pin_red = subprocess.run(
            [conformance, "--introspection", capture, "--profile", wrong_path, "--providers", providers_path,
             "--served-digest", koine["schemaDigest"]],
            capture_output=True, text=True,
        )
        case.check(
            "control: the same schema and digest are red against a profile that pins another release",
            pin_red.returncode == 1 and "is not served as expected" in pin_red.stdout,
            {"exit": pin_red.returncode, "output": pin_red.stdout[-300:]},
        )
        # Composition positions and origins as the host really reported them.
        served = candidates["data"]["koineManagement"]["providers"]
        case.check(
            "the desktop row is the bundled designated copy the host selected, and names itself",
            len(served) == 1 and served[0]["origin"] == "BUNDLED" and served[0]["selection"] == "SELECTED"
            and served[0]["candidateId"] == served[0]["selectedCandidateId"] and served[0]["reason"] is None,
            served,
        )
        shutil.rmtree(directory, ignore_errors=True)
    finally:
        _, code = host.stop()
        shutil.rmtree(empty, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


# --- The desktop pairs ----------------------------------------------------------------------------------------
#
# This tree's desktop 1.0.2 (pointer and media) requires desktop-disclosures-v2 alone (docs/specs/machine.md, "Versions
# and host feature"). The released Koine 0.4.1 host lacks that feature, so it must refuse the bundle before load:
# bundled in place of its desktop 1.0.0, and as an approved per-user update over it, where its desktop 1.0.0 stays
# selected. The released Koine 0.5.0 host has desktop-disclosures-v1 and lacks v2, so it refuses the bundle in the
# same two ways, and its bundled desktop 1.0.1 stays selected.
# docs/verification/desktop-pointer-media-compatibility.md records a run.

RELEASED_041 = "released-0.4.1"
RELEASED_050 = "released-0.5.0"
FEATURE_DESKTOP_DISCLOSURES = "desktop-disclosures-v2"


def released_041_bundled():
    return os.path.join(PAIRS, RELEASED_041, "bundled")


def released_050_bundled():
    return os.path.join(PAIRS, RELEASED_050, "bundled")


def desktop_per_user_variant():
    return os.path.join(PAIRS, "newer", "desktop-per-user")


def desktop_refused(name, plugin, host_revision, bundled, per_user, expected_rows, served_desktop_images,
                    kept_release=None):
    """One host of `host_revision` over `bundled` (Contents/PlugIns) and `per_user` (a root with the per-user bundle,
    or None). The candidate rows must be exactly `expected_rows`. The desktop 1.0.2 row must be INCOMPATIBLE with a
    diagnostic that names desktop-disclosures-v2. The desktop images that the host mapped must be exactly
    `served_desktop_images` (SHA-256), each from its staging: the refused bundle is never loaded. The pointer read
    that desktop 1.0.2 adds must not validate. Where `kept_release` names the bundled desktop that stays selected, it
    must still answer a read."""
    case = Case(name, plugin, host_revision)
    per_user_root = per_user or tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host(host_revision, per_user_root, bundled=bundled)
    try:
        providers = host.data_of(CANDIDATES)["koineManagement"]["providers"]
        case.check("the candidate rows are exactly the ones this pair is pinned to",
                   rows_of(providers) == sorted(expected_rows), {"served": rows_of(providers), "pinned": sorted(expected_rows)})
        diagnostics = [p["diagnostic"] for p in providers
                       if p["provider"] == "desktop" and p["version"] == "1.0.2" and p["state"] == "INCOMPATIBLE"]
        case.check(f"the refused desktop 1.0.2 names the missing feature {FEATURE_DESKTOP_DISCLOSURES} alone and says "
                   "it is a requirement the host lacks",
                   len(diagnostics) == 1 and diagnostics[0] is not None and FEATURE_DESKTOP_DISCLOSURES in diagnostics[0]
                   and "requires host features this Koine lacks" in diagnostics[0]
                   and "desktop-disclosures-v1" not in diagnostics[0], diagnostics)
        images = [os.path.realpath(image) for image in host.ready["frameworkImages"]]
        case.check("shared framework identity: one KoineProviderAPI image, the host's own",
                   images == [framework_image(host_revision)], images)
        mapped = mapped_images(host, "libDesktopProvider.dylib")
        case.check("the desktop images the host mapped are exactly the served ones, each from the host's own staging "
                   "(the refused desktop 1.0.2 was never loaded)" if served_desktop_images else
                   "no desktop image is mapped: the refused bundle was never loaded",
                   sorted(digest(path) for path in mapped) == sorted(served_desktop_images)
                   and all("/ProviderStaging/" in path for path in mapped),
                   {"mapped": [os.path.relpath(path, host.data) for path in mapped], "wanted": sorted(served_desktop_images)})
        status, reply = host.post("{ desktopPointer { location { x y } } }")
        case.check("the pointer read of desktop 1.0.2 is not in the schema: desktopPointer does not validate",
                   status == 400, [status, reply])
        if kept_release:
            absent = host.post(
                '{ desktopApplication(process: { pid: 999999, startedAt: "2001-01-01T00:00:00.000000Z" }) { ref } }')
            case.check(f"the selected desktop {kept_release} still serves: an absent process is null without an error",
                       absent[0] == 200 and absent[1].get("data") == {"desktopApplication": None}
                       and not absent[1].get("errors"), absent)
    finally:
        _, code = host.stop()
        shutil.rmtree(per_user_root, ignore_errors=True)
        shutil.rmtree(bundled, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


# --- The workspace pairs ---------------------------------------------------------------------------------------
#
# The old sides are the retained 1.0.0 bundle and the released Koine 0.3.0's 1.0.1 (scripts/build-retained-workspace.sh,
# one pin each), the new side this tree's 1.0.2 (scripts/build-compat-pairs.sh); a host is a retained revision's own,
# or this tree's. Each case is one headless host over a bundled root that stands in for Contents/PlugIns and a per-user
# root.

# --- The input pairs -----------------------------------------------------------------------------------------
#
# This tree's input 1.1.0 holds modifier keys, and it needs framework 1.2 with grant-bound-lifetimes-v1 and
# input-disclosures-v1. Koine's first input provider was 1.0.0. The released Koine 0.6.0 seals a catalogue that keeps
# input reserved-only (docs/specs/machine.md, "Reserved identities"), so it cannot load an input bundle from either
# root. Its headless host builds its catalogue from the approval records beside its bundled root, as its own
# application seals desktop and workspace: an input bundle there with no record is a bundle that catalogue does not
# designate. Only its signed selection host reads the released App/ProviderCatalogue.json, with the reserved-only
# input entry, so that host holds the per-user case. docs/verification/app-input-compatibility.md records a run.

RELEASED_060 = "released-0.6.0"
INPUT_IMAGE = "libInputProvider.dylib"
INPUT_READ = '{ inputTarget(process: { pid: 999999, startedAt: "2001-01-01T00:00:00.000000Z" }) { ref } }'
DESKTOP_READ = '{ desktopApplication(process: { pid: 999999, startedAt: "2001-01-01T00:00:00.000000Z" }) { ref } }'
HOLD_TYPE = '{ __type(name: "InputHoldReceipt") { name } }'


def released_060_bundled():
    return os.path.join(PAIRS, RELEASED_060, "bundled")


def released_060_selection_host():
    return os.path.join(PAIRS, RELEASED_060, "selection-hosts", "production", "KoineSelectionHost.app", "Contents",
                        "MacOS", "KoineSelectionHost")


def newer_input():
    return os.path.join(products("newer"), "InputProviders")


def with_input(root, approved):
    """`root` with this tree's sealed input bundle added, and its approval record only when `approved`."""
    shutil.copytree(os.path.join(newer_input(), "Input.koineprovider"), os.path.join(root, "Input.koineprovider"),
                    symlinks=True)
    if approved:
        shutil.copy(os.path.join(newer_input(), "input.approval.json"), os.path.join(root, "input.approval.json"))
    return root


def input_pair(name, conformance, profile="core-desktop-input-menus-workspace-extension-host.json"):
    """This tree's desktop 1.0.2, input 1.1.0, menus 1.0.0 and workspace 1.0.2, bundled as the Koine 0.9.0
    application bundles them, in this tree's host. The served schema and the candidates are held to the 0.9.0
    profile with the same two red controls as desktop_pair, the input read answers, the hold types are served, and
    the host mapped the input image from its staging."""
    case = Case(name, "input 1.1.0, this tree's, sealed as the application seals it", "newer")
    bundled = with_menus(with_input(compose(newer_desktop(), newer_workspace()), approved=True), approved=True)
    empty = tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host("newer", empty, bundled=bundled)
    try:
        _, candidates = host.post(CANDIDATES)
        served = candidates["data"]["koineManagement"]["providers"]
        case.check("desktop 1.0.2, input 1.1.0, menus 1.0.0 and workspace 1.0.2 are each ACTIVE, BUNDLED and SELECTED",
                   rows_of(served) == sorted([
                       ("desktop", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None),
                       ("input", "1.1.0", "1.1.0", "ACTIVE", "BUNDLED", "SELECTED", None),
                       ("menus", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", None),
                       ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)]), rows_of(served))
        koine = host.data_of("{ koine { schemaDigest availableCapabilities } }")["koine"]
        case.check("both input capabilities are offered", {"input:read", "input:control"} <= set(
            koine["availableCapabilities"]), koine["availableCapabilities"])
        absent = host.post(INPUT_READ)
        case.check("the input read answers: an absent process is null without an error",
                   absent[0] == 200 and absent[1].get("data") == {"inputTarget": None} and not absent[1].get("errors"),
                   absent)
        hold = host.post(HOLD_TYPE)
        case.check("the hold types of input 1.1.0 are served: InputHoldReceipt is in the schema",
                   hold[0] == 200 and hold[1].get("data") == {"__type": {"name": "InputHoldReceipt"}}, hold)
        mapped = mapped_images(host, INPUT_IMAGE)
        case.check("the host mapped exactly one input image, from its staging, with the sealed bundle's bytes",
                   len(mapped) == 1 and "/ProviderStaging/" in mapped[0]
                   and digest(mapped[0]) == digest(os.path.join(newer_input(), "Input.koineprovider", INPUT_IMAGE)),
                   [os.path.relpath(path, host.data) for path in mapped])
        query = subprocess.run([conformance, "--print-query"], capture_output=True, text=True, check=True).stdout
        status, introspection = host.post(query)
        directory = tempfile.mkdtemp(prefix="koine-compat-conformance-")
        capture = os.path.join(directory, "introspection.json")
        with open(capture, "w") as file:
            json.dump(introspection, file)
        profile = os.path.join(PROFILES, profile)
        with open(profile) as file:
            pinned = json.load(file)
        design = os.path.normpath(os.path.join(os.path.dirname(profile), pinned["design"]))
        providers_path = os.path.join(directory, "providers.json")
        with open(providers_path, "w") as file:
            json.dump(candidates, file)
        run = subprocess.run(
            [conformance, "--introspection", capture, "--profile", profile, "--providers", providers_path,
             "--served-digest", koine["schemaDigest"]], capture_output=True, text=True)
        case.check("the served schema is the Koine 0.9.0 contract and the candidate run is the profile's pin: no "
                   "difference from the design SDL, and the served digest is that text's",
                   status == 200 and run.returncode == 0,
                   {"exit": run.returncode, "output": (run.stdout + run.stderr)[-400:]})
        with open(design) as file:
            text = file.read()
        mutated = os.path.join(directory, "mutated.graphql")
        with open(mutated, "w") as file:
            file.write(text.replace("The front app as an input target.", "The front app as an input subject.", 1))
        red = subprocess.run(
            [conformance, "--introspection", capture, "--design", mutated, "--served-digest", koine["schemaDigest"]],
            capture_output=True, text=True)
        case.check("control: the same check is red against a design text with one input description changed",
                   text != open(mutated).read() and red.returncode == 1, {"exit": red.returncode})
        wrong = dict(pinned, design=design)
        wrong["providers"] = [dict(p, version="9.9.9") if p["provider"] == "input" else p for p in pinned["providers"]]
        wrong_path = os.path.join(directory, "wrong-profile.json")
        with open(wrong_path, "w") as file:
            json.dump(wrong, file)
        pin_red = subprocess.run(
            [conformance, "--introspection", capture, "--profile", wrong_path, "--providers", providers_path,
             "--served-digest", koine["schemaDigest"]], capture_output=True, text=True)
        case.check("control: the same schema and digest are red against a profile that pins another input release",
                   pin_red.returncode == 1 and "is not served as expected" in pin_red.stdout,
                   {"exit": pin_red.returncode, "output": pin_red.stdout[-300:]})
        shutil.rmtree(directory, ignore_errors=True)
    finally:
        _, code = host.stop()
        shutil.rmtree(empty, ignore_errors=True)
        shutil.rmtree(bundled, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


def input_refused(name, plugin, host, expected_rows, reason, roots):
    """A released Koine 0.6.0 host, already started over this tree's input bundle. The candidate rows must be exactly
    `expected_rows`, the input row must carry `reason` and a diagnostic, no input capability is offered, no input
    image is mapped, the input read does not validate, and the bundled desktop 1.0.2 still answers a read. `roots`
    are removed afterwards."""
    case = Case(name, plugin, RELEASED_060)
    try:
        _, candidates = host.post(CANDIDATES)
        served = candidates["data"]["koineManagement"]["providers"]
        case.check("the candidate rows are exactly the pinned ones", rows_of(served) == sorted(expected_rows),
                   {"served": rows_of(served), "pinned": sorted(expected_rows)})
        refused = [p for p in served if p["provider"] == "input"]
        case.check(f"the input row is refused as {reason}, with a diagnostic",
                   len(refused) == 1 and refused[0]["reason"] == reason and bool(refused[0]["diagnostic"]), refused)
        koine = host.data_of("{ koine { availableCapabilities } }")["koine"]
        case.check("no input capability is offered",
                   not any(c.startswith("input:") for c in koine["availableCapabilities"]),
                   koine["availableCapabilities"])
        mapped = mapped_images(host, INPUT_IMAGE)
        case.check("the input image is never mapped: the bundle is refused before it loads", mapped == [], mapped)
        status, reply = host.post(INPUT_READ)
        case.check("the input read is not in the schema: inputTarget does not validate", status == 400, [status, reply])
        absent = host.post(DESKTOP_READ)
        case.check("the bundled desktop 1.0.2 still serves: an absent process is null without an error",
                   absent[0] == 200 and absent[1].get("data") == {"desktopApplication": None}
                   and not absent[1].get("errors"), absent)
    finally:
        _, code = host.stop()
        for root in roots:
            shutil.rmtree(root, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


def input_refused_bundled():
    """The released 0.6.0 headless host over its own bundled desktop and workspace and this tree's input bundle with
    no approval record, so its catalogue designates desktop and workspace alone, as the 0.6.0 application's does."""
    bundled = with_input(compose(released_060_bundled(), released_060_bundled()), approved=False)
    empty = tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host(RELEASED_060, empty, bundled=bundled)
    return input_refused(
        "this tree's input 1.1.0 in the sealed root, released Koine 0.6.0 host: refused before it loads",
        "input 1.1.0, this tree's, sealed as the application seals it", host,
        [("desktop", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None),
         ("input", "1.1.0", "1.1.0", "REJECTED", "BUNDLED", "NOT_SELECTED", "unexpected-bundled-candidate"),
         ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)],
        "unexpected-bundled-candidate", [bundled, empty])


def input_refused_per_user():
    """The released 0.6.0 signed selection host, with its sealed catalogue and bundles, and this tree's approved input
    bundle in the per-user root."""
    per_user = with_input(tempfile.mkdtemp(prefix="koine-compat-peruser-"), approved=True)
    host = Host(RELEASED_060, per_user, executable=released_060_selection_host())
    return input_refused(
        "the approved per-user input 1.1.0, released Koine 0.6.0 signed selection host with its sealed catalogue: "
        "refused before it loads as reserved-only",
        "input 1.1.0, this tree's, approved per user", host,
        [("desktop", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None),
         ("input", "1.1.0", "1.1.0", "REJECTED", "PER_USER", "NOT_SELECTED", "reserved-only"),
         ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)],
        "reserved-only", [per_user])


# --- The menus pairs -----------------------------------------------------------------------------------------
#
# This tree's menus 1.0.0 is Koine's first menus provider. The released Koine 0.7.0 seals a catalogue that keeps
# menus reserved-only, so it cannot load a menus bundle from either root. Its headless host holds the bundled case
# over the three bundles of the 0.7.0 application with their records, and this tree's menus bundle with none. Its
# signed selection host holds the per-user case. The 0.7.0 tree defines that host with input reserved-only too, so
# the per-user case checks that the menus entry of its sealed catalogue is the shipped one, and that input is the
# only other difference. docs/verification/app-menus-compatibility.md records a run.

RELEASED_070 = "released-0.7.0"
MENUS_IMAGE = "libMenusProvider.dylib"
MENUS_READ = '{ menusTarget(process: { pid: 999999, startedAt: "2001-01-01T00:00:00.000000Z" }) { ref } }'
ENABLED_KEYS = ("bundle", "release", "schema", "signingIdentifier")


def released_070_bundled():
    """The sealed root of the released Koine 0.7.0: its Desktop 1.0.2 and Workspace 1.0.2 from
    build-retained-workspace.sh and its Input 1.0.0 from build-compat-pairs.sh, each with its record."""
    root = compose(os.path.join(PAIRS, RELEASED_070, "bundled"), os.path.join(PAIRS, RELEASED_070, "bundled"))
    inputs = os.path.join(PAIRS, RELEASED_070, "InputProviders")
    shutil.copytree(os.path.join(inputs, "Input.koineprovider"), os.path.join(root, "Input.koineprovider"), symlinks=True)
    shutil.copy(os.path.join(inputs, "input.approval.json"), os.path.join(root, "input.approval.json"))
    return root


def released_070_selection_host():
    return os.path.join(PAIRS, RELEASED_070, "selection-hosts", "production", "KoineSelectionHost.app", "Contents",
                        "MacOS", "KoineSelectionHost")


def released_070_sealed_catalogue():
    return os.path.join(os.path.dirname(os.path.dirname(released_070_selection_host())), "Resources",
                        "ProviderCatalogue.json")


def newer_menus():
    return os.path.join(products("newer"), "MenusProviders")


def with_menus(root, approved):
    """`root` with this tree's sealed menus bundle added, and its approval record only when `approved`."""
    shutil.copytree(os.path.join(newer_menus(), "Menus.koineprovider"), os.path.join(root, "Menus.koineprovider"),
                    symlinks=True)
    if approved:
        shutil.copy(os.path.join(newer_menus(), "menus.approval.json"), os.path.join(root, "menus.approval.json"))
    return root


def menus_pair(name, conformance, profile="core-desktop-input-menus-workspace-extension-host.json"):
    """This tree's desktop 1.0.2, input 1.1.0, menus 1.0.0 and workspace 1.0.2, bundled as the Koine 0.9.0
    application bundles them, in this tree's host. The served schema and the candidates are held to the 0.9.0
    profile with the same two red controls as input_pair, the menus read answers, and the host mapped the menus
    image from its staging."""
    case = Case(name, "menus 1.0.0, this tree's, sealed as the application seals it", "newer")
    bundled = with_menus(with_input(compose(newer_desktop(), newer_workspace()), approved=True), approved=True)
    empty = tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host("newer", empty, bundled=bundled)
    try:
        _, candidates = host.post(CANDIDATES)
        served = candidates["data"]["koineManagement"]["providers"]
        case.check("desktop 1.0.2, input 1.1.0, menus 1.0.0 and workspace 1.0.2 are each ACTIVE, BUNDLED and SELECTED",
                   rows_of(served) == sorted([
                       ("desktop", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None),
                       ("input", "1.1.0", "1.1.0", "ACTIVE", "BUNDLED", "SELECTED", None),
                       ("menus", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", None),
                       ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)]), rows_of(served))
        koine = host.data_of("{ koine { schemaDigest availableCapabilities } }")["koine"]
        case.check("both menus capabilities are offered", {"menus:read", "menus:control"} <= set(
            koine["availableCapabilities"]), koine["availableCapabilities"])
        absent = host.post(MENUS_READ)
        case.check("the menus read answers: an absent process is null without an error",
                   absent[0] == 200 and absent[1].get("data") == {"menusTarget": None} and not absent[1].get("errors"),
                   absent)
        mapped = mapped_images(host, MENUS_IMAGE)
        case.check("the host mapped exactly one menus image, from its staging, with the sealed bundle's bytes",
                   len(mapped) == 1 and "/ProviderStaging/" in mapped[0]
                   and digest(mapped[0]) == digest(os.path.join(newer_menus(), "Menus.koineprovider", MENUS_IMAGE)),
                   [os.path.relpath(path, host.data) for path in mapped])
        query = subprocess.run([conformance, "--print-query"], capture_output=True, text=True, check=True).stdout
        status, introspection = host.post(query)
        directory = tempfile.mkdtemp(prefix="koine-compat-conformance-")
        capture = os.path.join(directory, "introspection.json")
        with open(capture, "w") as file:
            json.dump(introspection, file)
        profile = os.path.join(PROFILES, profile)
        with open(profile) as file:
            pinned = json.load(file)
        design = os.path.normpath(os.path.join(os.path.dirname(profile), pinned["design"]))
        providers_path = os.path.join(directory, "providers.json")
        with open(providers_path, "w") as file:
            json.dump(candidates, file)
        run = subprocess.run(
            [conformance, "--introspection", capture, "--profile", profile, "--providers", providers_path,
             "--served-digest", koine["schemaDigest"]], capture_output=True, text=True)
        case.check("the served schema is the Koine 0.9.0 contract and the candidate run is the profile's pin: no "
                   "difference from the design SDL, and the served digest is that text's",
                   status == 200 and run.returncode == 0,
                   {"exit": run.returncode, "output": (run.stdout + run.stderr)[-400:]})
        with open(design) as file:
            text = file.read()
        mutated = os.path.join(directory, "mutated.graphql")
        with open(mutated, "w") as file:
            file.write(text.replace("The front app as a menus target.", "The front app as a menus subject.", 1))
        red = subprocess.run(
            [conformance, "--introspection", capture, "--design", mutated, "--served-digest", koine["schemaDigest"]],
            capture_output=True, text=True)
        case.check("control: the same check is red against a design text with one menus description changed",
                   text != open(mutated).read() and red.returncode == 1, {"exit": red.returncode})
        wrong = dict(pinned, design=design)
        wrong["providers"] = [dict(p, version="9.9.9") if p["provider"] == "menus" else p for p in pinned["providers"]]
        wrong_path = os.path.join(directory, "wrong-profile.json")
        with open(wrong_path, "w") as file:
            json.dump(wrong, file)
        pin_red = subprocess.run(
            [conformance, "--introspection", capture, "--profile", wrong_path, "--providers", providers_path,
             "--served-digest", koine["schemaDigest"]], capture_output=True, text=True)
        case.check("control: the same schema and digest are red against a profile that pins another menus release",
                   pin_red.returncode == 1 and "is not served as expected" in pin_red.stdout,
                   {"exit": pin_red.returncode, "output": pin_red.stdout[-300:]})
        shutil.rmtree(directory, ignore_errors=True)
    finally:
        _, code = host.stop()
        shutil.rmtree(empty, ignore_errors=True)
        shutil.rmtree(bundled, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


def menus_refused(name, plugin, host, expected_rows, reason, roots, input_served):
    """A released Koine 0.7.0 host, already started over this tree's menus bundle. The candidate rows must be exactly
    `expected_rows`, the menus row must carry `reason` and a diagnostic, no menus capability is offered, no menus
    image is mapped, the menus read does not validate, and the bundled desktop 1.0.2 still answers a read. When
    `input_served`, the bundled input 1.0.0 answers a read too. `roots` are removed afterwards."""
    case = Case(name, plugin, RELEASED_070)
    try:
        _, candidates = host.post(CANDIDATES)
        served = candidates["data"]["koineManagement"]["providers"]
        case.check("the candidate rows are exactly the pinned ones", rows_of(served) == sorted(expected_rows),
                   {"served": rows_of(served), "pinned": sorted(expected_rows)})
        refused = [p for p in served if p["provider"] == "menus"]
        case.check(f"the menus row is refused as {reason}, with a diagnostic",
                   len(refused) == 1 and refused[0]["reason"] == reason and bool(refused[0]["diagnostic"]), refused)
        koine = host.data_of("{ koine { availableCapabilities } }")["koine"]
        case.check("no menus capability is offered",
                   not any(c.startswith("menus:") for c in koine["availableCapabilities"]),
                   koine["availableCapabilities"])
        mapped = mapped_images(host, MENUS_IMAGE)
        case.check("the menus image is never mapped: the bundle is refused before it loads", mapped == [], mapped)
        status, reply = host.post(MENUS_READ)
        case.check("the menus read is not in the schema: menusTarget does not validate", status == 400, [status, reply])
        absent = host.post(DESKTOP_READ)
        case.check("the bundled desktop 1.0.2 still serves: an absent process is null without an error",
                   absent[0] == 200 and absent[1].get("data") == {"desktopApplication": None}
                   and not absent[1].get("errors"), absent)
        if input_served:
            absent = host.post(INPUT_READ)
            case.check("the bundled input 1.0.0 still serves: an absent process is null without an error",
                       absent[0] == 200 and absent[1].get("data") == {"inputTarget": None}
                       and not absent[1].get("errors"), absent)
    finally:
        _, code = host.stop()
        for root in roots:
            shutil.rmtree(root, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


def menus_refused_bundled():
    """The released 0.7.0 headless host over the three bundles of the 0.7.0 application with their records and this
    tree's menus bundle with none, so its catalogue designates desktop, input and workspace, as the 0.7.0
    application's does."""
    bundled = with_menus(released_070_bundled(), approved=False)
    empty = tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host(RELEASED_070, empty, bundled=bundled)
    return menus_refused(
        "this tree's menus 1.0.0 in the sealed root, released Koine 0.7.0 host: refused before it loads",
        "menus 1.0.0, this tree's, sealed as the application seals it", host,
        [("desktop", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None),
         ("input", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", None),
         ("menus", "1.0.0", "1.0.0", "REJECTED", "BUNDLED", "NOT_SELECTED", "unexpected-bundled-candidate"),
         ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)],
        "unexpected-bundled-candidate", [bundled, empty], input_served=True)


def menus_refused_per_user():
    """The released 0.7.0 signed selection host, with its sealed catalogue and bundles, and this tree's approved menus
    bundle in the per-user root. Its catalogue is first compared with the shipped 0.7.0 catalogue."""
    with open(os.path.join(PAIRS, RELEASED_070, "src", "App", "ProviderCatalogue.json")) as file:
        shipped = {i["providerId"]: i for i in json.load(file)["identities"]}
    with open(released_070_sealed_catalogue()) as file:
        sealed = {i["providerId"]: i for i in json.load(file)["identities"]}
    expected = {k: ({key: v for key, v in i.items() if key not in ENABLED_KEYS} if k == "input" else i)
                for k, i in shipped.items()}
    per_user = with_menus(tempfile.mkdtemp(prefix="koine-compat-peruser-"), approved=True)
    host = Host(RELEASED_070, per_user, executable=released_070_selection_host())
    case = menus_refused(
        "the approved per-user menus 1.0.0, released Koine 0.7.0 signed selection host with its sealed catalogue: "
        "refused before it loads as reserved-only",
        "menus 1.0.0, this tree's, approved per user", host,
        [("desktop", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None),
         ("menus", "1.0.0", "1.0.0", "REJECTED", "PER_USER", "NOT_SELECTED", "reserved-only"),
         ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)],
        "reserved-only", [per_user], input_served=False)
    case.check("the sealed catalogue's menus entry is the shipped 0.7.0 entry, reserved-only",
               sealed.get("menus") == shipped.get("menus") == {"providerId": "menus", "graphQLPrefix": "Menus"},
               {"sealed": sealed.get("menus"), "shipped": shipped.get("menus")})
    case.check("the sealed catalogue is the shipped 0.7.0 catalogue with input reserved-only, and nothing else differs",
               sealed == expected and shipped["input"].get("bundle") == "Input.koineprovider",
               {"sealed": sealed, "expected": expected})
    return case


# --- The input pairs against the released Koine 0.8.0 -----------------------------------------------------------
#
# The released Koine 0.8.0 bundles input 1.0.0 and supplies framework 1.1, without grant-bound-lifetimes-v1 or
# input-disclosures-v1. This tree's input 1.1.0 needs framework 1.2 and both features (docs/specs/app-input.md,
# "Versions and composition"). The released loader checks the framework minor before the features, so it refuses the
# bundle as framework-incompatible, naming 1.2, before it loads: bundled in place of its input 1.0.0, and as an
# approved per-user update over it, where its input 1.0.0 stays selected. The per-user bundle states
# first-party-selection-v1, as a published per-user update must, so the minor and not the selection rule refuses it.
# docs/verification/held-interactions-compatibility.md records a run.

RELEASED_080 = "released-0.8.0"
INPUT_FRAMEWORK_REFUSAL = "requires provider framework 1.2 or later; this Koine supplies 1.1"


def released_080_bundled(with_released_input):
    """The sealed root of the released Koine 0.8.0: its Desktop 1.0.2 and Workspace 1.0.2 from
    build-retained-workspace.sh and its Menus 1.0.0 from build-compat-pairs.sh, each with its record. With
    `with_released_input`, its Input 1.0.0 too, so the root holds the four bundles of the 0.8.0 application."""
    root = compose(os.path.join(PAIRS, RELEASED_080, "bundled"), os.path.join(PAIRS, RELEASED_080, "bundled"))
    names = [("MenusProviders", "Menus")] + ([("InputProviders", "Input")] if with_released_input else [])
    for directory, name in names:
        source = os.path.join(PAIRS, RELEASED_080, directory)
        shutil.copytree(os.path.join(source, name + ".koineprovider"), os.path.join(root, name + ".koineprovider"),
                        symlinks=True)
        shutil.copy(os.path.join(source, name.lower() + ".approval.json"),
                    os.path.join(root, name.lower() + ".approval.json"))
    return root


def released_080_input():
    return os.path.join(PAIRS, RELEASED_080, "InputProviders", "Input.koineprovider", INPUT_IMAGE)


def input_per_user_variant():
    return os.path.join(PAIRS, "newer", "input-per-user")


def input_refused_080(name, plugin, bundled, per_user, expected_rows, served_input_images, kept_release=None):
    """One released Koine 0.8.0 host over `bundled` (Contents/PlugIns) and `per_user` (a root with the per-user
    bundle, or None). The candidate rows must be exactly `expected_rows`. The input 1.1.0 row must be INCOMPATIBLE with
    a diagnostic that names framework 1.2. The input images that the host mapped must be exactly
    `served_input_images` (SHA-256), each from its staging: the refused bundle is never loaded. The hold types that
    input 1.1.0 adds must not be served. Where `kept_release` names the bundled input that stays selected, it must
    still answer a read; otherwise no input capability is offered. The bundled desktop and menus still answer reads."""
    case = Case(name, plugin, RELEASED_080)
    per_user_root = per_user or tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host(RELEASED_080, per_user_root, bundled=bundled)
    try:
        providers = host.data_of(CANDIDATES)["koineManagement"]["providers"]
        case.check("the candidate rows are exactly the ones this pair is pinned to",
                   rows_of(providers) == sorted(expected_rows),
                   {"served": rows_of(providers), "pinned": sorted(expected_rows)})
        diagnostics = [p["diagnostic"] for p in providers
                       if p["provider"] == "input" and p["version"] == "1.1.0" and p["state"] == "INCOMPATIBLE"]
        case.check("the refused input 1.1.0 names the framework minor it needs and the one this Koine supplies",
                   len(diagnostics) == 1 and diagnostics[0] is not None and INPUT_FRAMEWORK_REFUSAL in diagnostics[0],
                   diagnostics)
        images = [os.path.realpath(image) for image in host.ready["frameworkImages"]]
        case.check("shared framework identity: one KoineProviderAPI image, the host's own",
                   images == [framework_image(RELEASED_080)], images)
        mapped = mapped_images(host, INPUT_IMAGE)
        case.check("the input images the host mapped are exactly the served ones, each from the host's own staging "
                   "(the refused input 1.1.0 was never loaded)" if served_input_images else
                   "no input image is mapped: the refused bundle was never loaded",
                   sorted(digest(path) for path in mapped) == sorted(served_input_images)
                   and all("/ProviderStaging/" in path for path in mapped),
                   {"mapped": [os.path.relpath(path, host.data) for path in mapped], "wanted": sorted(served_input_images)})
        hold = host.post(HOLD_TYPE)
        case.check("the hold types of input 1.1.0 are not served: InputHoldReceipt is not in the schema",
                   hold[0] == 200 and hold[1].get("data") == {"__type": None}, hold)
        koine = host.data_of("{ koine { availableCapabilities } }")["koine"]
        if kept_release:
            absent = host.post(INPUT_READ)
            case.check(f"the selected input {kept_release} still serves: an absent process is null without an error",
                       absent[0] == 200 and absent[1].get("data") == {"inputTarget": None}
                       and not absent[1].get("errors"), absent)
            case.check(f"both input capabilities of input {kept_release} are offered",
                       {"input:read", "input:control"} <= set(koine["availableCapabilities"]),
                       koine["availableCapabilities"])
        else:
            case.check("no input capability is offered",
                       not any(c.startswith("input:") for c in koine["availableCapabilities"]),
                       koine["availableCapabilities"])
        for label, query, field in (("desktop 1.0.2", DESKTOP_READ, "desktopApplication"),
                                    ("menus 1.0.0", MENUS_READ, "menusTarget")):
            absent = host.post(query)
            case.check(f"the bundled {label} still serves: an absent process is null without an error",
                       absent[0] == 200 and absent[1].get("data") == {field: None} and not absent[1].get("errors"),
                       absent)
    finally:
        _, code = host.stop()
        shutil.rmtree(per_user_root, ignore_errors=True)
        shutil.rmtree(bundled, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


RETAINED = "workspace-1.0.0"
RELEASED = "workspace-1.0.1"
PROFILES = os.path.join(REPOSITORY, "docs", "design", "profiles")
RETAINED_PROFILE = "core-desktop-workspace-extension-host.json"
REPAIR_PROFILE = "core-desktop-workspace-repair-extension-host.json"
PER_USER_PROFILE = "core-desktop-workspace-repair-per-user-extension-host.json"
DISCOVERY_PROFILE = "core-desktop-workspace-discovery-extension-host.json"
DISCOVERY_PER_USER_PROFILE = "core-desktop-workspace-discovery-per-user-extension-host.json"
FEATURE_NATIVE_DISCLOSURES = "workspace-native-disclosures-v1"
RETAINED_DESIGN = os.path.join(REPOSITORY, "docs", "design", "desktop-workspace-schema-extension-host.graphql")
FEATURE_SELECTION = "first-party-selection-v1"
SELECTION_REFUSED = "requires host features this Koine lacks: " + FEATURE_SELECTION

# Every fixture below is absent, a refusal, or an extant over-limit directory: no probe can reach an application,
# so none launches, opens or reveals anything. A probe that came back AVAILABLE would have, and fails the case.
LONG_NAME = "d" * 200


def retained_bundled():
    return os.path.join(PAIRS, RETAINED, "bundled")


def released_bundled():
    return os.path.join(PAIRS, RELEASED, "bundled")


def released_per_user_variant():
    return os.path.join(PAIRS, RELEASED, "workspace-per-user")


def newer_desktop():
    return os.path.join(products("newer"), "DesktopProviders")


def released_desktop():
    """The desktop provider of the released revision. The workspace pairs compose it, not this tree's desktop 1.0.2
    (pointer and media), because every workspace profile pins desktop 1.0.0 and the pairs are about workspace."""
    return os.path.join(products("baseline"), "DesktopProviders")


def newer_workspace():
    return os.path.join(products("newer"), "WorkspaceProviders")


def per_user_variant():
    return os.path.join(PAIRS, "newer", "workspace-per-user")


def compose(desktop_from, workspace_from):
    """A root as Contents/PlugIns holds the two bundled providers: `desktop_from`'s desktop (with its approval record)
    and `workspace_from`'s workspace (with its own). Returns the directory; the caller removes it."""
    root = tempfile.mkdtemp(prefix="koine-compat-bundled-")
    for source, names in ((desktop_from, ("Desktop.koineprovider", "desktop.approval.json")),
                          (workspace_from, ("Workspace.koineprovider", "workspace.approval.json"))):
        for name in names:
            path = os.path.join(source, name)
            if os.path.isdir(path):
                shutil.copytree(path, os.path.join(root, name), symlinks=True)
            elif os.path.exists(path):
                # A bundle in the application's own root needs no approval, so a missing record is no failure.
                shutil.copy(path, os.path.join(root, name))
    return root


def only(directory, name):
    """A root holding one bundle of `directory` and its approval record."""
    root = tempfile.mkdtemp(prefix="koine-compat-peruser-")
    for entry in (name + ".koineprovider", name.lower() + ".approval.json"):
        path = os.path.join(directory, entry)
        if os.path.isdir(path):
            shutil.copytree(path, os.path.join(root, entry), symlinks=True)
        else:
            shutil.copy(path, os.path.join(root, entry))
    return root


def build_probe_fixtures():
    """Locations whose outcomes the two releases must give alike, and the one whose they must not: an extant
    directory whose spelling is 1,024 bytes or more. Built component by component (a whole-path `mkdir` or `open`
    of it is what 1.0.0 mishandled). Returns (base directory, {name: spelling})."""
    base = tempfile.mkdtemp(prefix="koine-compat-probe-")
    base = os.path.realpath(base)
    paths = {}
    paths["missing"] = os.path.join(base, "missing")
    os.symlink("no-such-target", os.path.join(base, "dangling"))
    paths["dangling link"] = os.path.join(base, "dangling")
    os.symlink("loop-b", os.path.join(base, "loop-a"))
    os.symlink("loop-a", os.path.join(base, "loop-b"))
    paths["link cycle"] = os.path.join(base, "loop-a")
    paths["missing parent"] = os.path.join(base, "no-such-directory", "child")
    with open(os.path.join(base, "file"), "w") as file:
        file.write("x")
    paths["a file used as a directory"] = os.path.join(base, "file", "child")
    paths["a component of 256 bytes"] = os.path.join(base, "x" * 256)
    paths["a missing short path under an extant short directory"] = os.path.join(base, "nothing-here")
    # The deep directory, one component at a time through a directory descriptor.
    descriptor = os.open(base, os.O_RDONLY | os.O_DIRECTORY)
    spelling = base
    try:
        while len(spelling.encode()) < 1100:
            os.mkdir(LONG_NAME, dir_fd=descriptor)
            following = os.open(LONG_NAME, os.O_RDONLY | os.O_DIRECTORY, dir_fd=descriptor)
            os.close(descriptor)
            descriptor = following
            spelling = os.path.join(spelling, LONG_NAME)
    finally:
        os.close(descriptor)
    paths["an extant directory of 1,024 bytes or more"] = spelling
    return base, paths


def remove_deep(base):
    """Removes the fixtures, deepest first and by component: nothing addresses the long path whole."""
    stack = [os.open(base, os.O_RDONLY | os.O_DIRECTORY)]
    try:
        while True:
            try:
                stack.append(os.open(LONG_NAME, os.O_RDONLY | os.O_DIRECTORY, dir_fd=stack[-1]))
            except FileNotFoundError:
                break
        while len(stack) > 1:
            os.close(stack.pop())
            os.rmdir(LONG_NAME, dir_fd=stack[-1])
    finally:
        for descriptor in stack:
            os.close(descriptor)
    shutil.rmtree(base, ignore_errors=True)


def outcome(host, operation, path):
    """What one operation says of one location, as a client sees it: the status and dependency reason of a result,
    or the kind of an error; never anything that could have reached an application."""
    field = {"open": "workspaceOpenPath", "reveal": "workspaceRevealPath"}[operation]
    status, reply = host.post(
        'mutation($p: String!) { %s(path: $p) { status dependency { reason } } }' % field, {"p": path}, timeout=60)
    errors = (reply or {}).get("errors") or []
    if errors:
        return ["error", (errors[0].get("extensions") or {}).get("kind"), status]
    served = ((reply or {}).get("data") or {}).get(field) or {}
    return [served.get("status"), (served.get("dependency") or {}).get("reason"), status]


# case name -> release served -> {probe: {operation: outcome}}: compared by the last case
PROBED = {}


def hold_profile(host, case, conformance, profile, label):
    """What the host serves, held to a bundled profile by the check the release runs, with its own controls: the same
    schema and digest are red against a profile whose workspace rows pin another release, and against the composed
    design of the other release (when the profile's own is the repair's, the retained one, which differs in three
    descriptions alone)."""
    query = subprocess.run([conformance, "--print-query"], capture_output=True, text=True, check=True).stdout
    status, introspection = host.post(query)
    koine = host.data_of("{ koine { schemaDigest } }")["koine"]
    candidates = host.data_of(CANDIDATES)["koineManagement"]["providers"]
    directory = tempfile.mkdtemp(prefix="koine-compat-conformance-")
    try:
        capture = os.path.join(directory, "introspection.json")
        providers_path = os.path.join(directory, "providers.json")
        with open(capture, "w") as file:
            json.dump(introspection, file)
        with open(providers_path, "w") as file:
            json.dump(candidates, file)
        path = os.path.join(PROFILES, profile)
        with open(path) as file:
            pinned = json.load(file)

        def run(document, design=None):
            copy = os.path.join(directory, "profile.json")
            with open(copy, "w") as file:
                json.dump(dict(document, design=design or os.path.normpath(os.path.join(PROFILES, document["design"]))), file)
            return subprocess.run(
                [conformance, "--introspection", capture, "--profile", copy, "--providers", providers_path,
                 "--served-digest", koine["schemaDigest"]], capture_output=True, text=True)

        clean = run(pinned)
        case.check(f"{label}: the host holds {profile} (the served schema is its design's, the digest is that text's, "
                   "and the candidate rows are its pins)",
                   status == 200 and clean.returncode == 0 and "CONFORMANT" in clean.stdout,
                   {"exit": clean.returncode, "output": (clean.stdout + clean.stderr)[-400:]})
        rows = pinned["providers"]
        moved = [dict(r, version="9.9.9") if r["provider"] == "workspace" else r for r in rows]
        wrong = run(dict(pinned, providers=moved))
        case.check(f"{label}, control: the same schema, digest and rows are red against a profile pinning workspace 9.9.9",
                   wrong.returncode == 1 and "is not served as expected" in wrong.stdout,
                   {"exit": wrong.returncode, "output": wrong.stdout[-300:]})
        crossed = REPAIR_PROFILE if profile == RETAINED_PROFILE else RETAINED_PROFILE
        with open(os.path.join(PROFILES, crossed)) as file:
            cross = run(json.load(file))
        case.check(f"{label}, control: the same schema, digest and rows are red against {crossed}, the other release's pin",
                   cross.returncode == 1 and "is not served as expected" in cross.stdout,
                   {"exit": cross.returncode, "output": cross.stdout[-300:]})
        other_design = RETAINED_DESIGN if "repair" in pinned["design"] else os.path.normpath(
            os.path.join(PROFILES, "..", "desktop-workspace-repair-schema-extension-host.graphql"))
        other = run(pinned, design=other_design)
        case.check(f"{label}, control: the same schema and digest are red against the other release's composed design",
                   other.returncode == 1 and "difference(s) between" in other.stdout,
                   {"exit": other.returncode, "output": other.stdout[-300:]})
        return koine["schemaDigest"], candidates
    finally:
        shutil.rmtree(directory, ignore_errors=True)


def rows_of(candidates):
    return sorted(
        (c["provider"], c["version"], c["schemaVersion"], c["state"], c["origin"], c["selection"], c["reason"])
        for c in candidates)


def workspace_pair(name, plugin, host_revision, bundled, per_user, conformance, profile, release, expected_rows,
                   staged_binaries, probes, refused_for=None):
    """One host of `host_revision`, over `bundled` (Contents/PlugIns) and `per_user` (a root with the per-user
    bundle, or None), holding `release` of workspace as its serving candidate.

    `expected_rows` are the candidate rows, exactly; `staged_binaries` the SHA-256 of the workspace image the host
    must have mapped (it loads its staged copy, never the installed one), and no other: a candidate the host did
    not select is never loaded. `probes` is the
    (base, {name: spelling}) the locations are taken from. `refused_for` names a host feature the host lacks: the
    workspace row must then be INCOMPATIBLE with a diagnostic that names it, and no workspace image may be mapped."""
    case = Case(name, plugin, host_revision)
    per_user_root = per_user or tempfile.mkdtemp(prefix="koine-compat-empty-")
    host = Host(host_revision, per_user_root, bundled=bundled)
    try:
        providers = host.data_of(CANDIDATES)["koineManagement"]["providers"]
        case.check("the candidate rows are exactly the ones this pair is pinned to",
                   rows_of(providers) == sorted(expected_rows), {"served": rows_of(providers), "pinned": sorted(expected_rows)})
        if refused_for is not None:
            diagnostics = [p["diagnostic"] for p in providers if p["provider"] == "workspace" and p["state"] == "INCOMPATIBLE"]
            case.check(f"the refused candidate's diagnostic names the missing feature {refused_for} and says it is a requirement the host lacks",
                       len(diagnostics) == 1 and diagnostics[0] is not None and refused_for in diagnostics[0]
                       and "requires host features this Koine lacks" in diagnostics[0], diagnostics)
        if profile is not None:
            hold_profile(host, case, conformance, profile, name)
        images = [os.path.realpath(image) for image in host.ready["frameworkImages"]]
        case.check("shared framework identity: one KoineProviderAPI image, the host's own",
                   images == [framework_image(host_revision)], images)
        mapped = mapped_images(host, "libWorkspaceProvider.dylib")
        case.check("the workspace image the host mapped is exactly one, the expected binary, loaded from the host's own staging "
                   "(a candidate the host did not select is never loaded)" if staged_binaries else
                   "no workspace image is mapped: the refused bundle was never loaded",
                   sorted(digest(path) for path in mapped) == sorted(staged_binaries)
                   and all("/ProviderStaging/" in path for path in mapped),
                   {"mapped": [os.path.relpath(path, host.data) for path in mapped], "wanted": sorted(staged_binaries)})
        if release is not None:
            status, reply = host.post(
                'mutation { workspaceLaunchApplication(application: { bundleIdentifier: "dev.antony.koine.no-such-application" }) '
                "{ status dependency { reason } } }")
            result = ((reply or {}).get("data") or {}).get("workspaceLaunchApplication") or {}
            case.check("an application that is not installed is DEPENDENCY_UNAVAILABLE / APPLICATION_NOT_INSTALLED, as in either release",
                       status == 200 and not (reply or {}).get("errors") and result.get("status") == "DEPENDENCY_UNAVAILABLE"
                       and (result.get("dependency") or {}).get("reason") == "APPLICATION_NOT_INSTALLED", [status, reply])
            base, spellings = probes
            observed = {label: {operation: outcome(host, operation, spelling) for operation in ("open", "reveal")}
                        for label, spelling in spellings.items()}
            case.check("no probe reached an application: none came back AVAILABLE",
                       all(value[0] != "AVAILABLE" for per in observed.values() for value in per.values()), observed)
            PROBED.setdefault(release, {})[name] = observed
            case.record.setdefault("probes", observed)
    finally:
        _, code = host.stop()
        shutil.rmtree(per_user_root, ignore_errors=True)
        shutil.rmtree(bundled, ignore_errors=True)
    case.check("the host stops cleanly", code == 0, code)
    return case


def mapped_images(host, name):
    """The paths of the images called `name` that the host's process has mapped (`lsof` lists them as text segments)."""
    listing = subprocess.run(["lsof", "-p", str(host.process.pid)], capture_output=True, text=True).stdout
    return sorted({line.split(None, 8)[-1] for line in listing.splitlines()
                   if line.rstrip().endswith("/" + name) and " txt " in line})


def probes_agree(cases):
    """The outcomes of the probe fixtures through every pair: alike within a release, and between the releases alike
    but for the one documented class (an extant location whose spelling is 1,024 bytes or more)."""
    case = Case("the same locations through every pair: the releases differ in the long-location correction alone",
                "workspace 1.0.0, 1.0.1 and 1.0.2, in the hosts that serve each", "retained, released and newer")
    by_release = {}
    for release, named in PROBED.items():
        distinct = {json.dumps(value, sort_keys=True) for value in named.values()}
        case.check(f"release {release}: every pair that served it gave the same outcomes ({len(named)} of them)",
                   len(distinct) == 1 and len(named) >= 2, {"pairs": sorted(named), "distinct": len(distinct)})
        if named:
            by_release[release] = next(iter(named.values()))
    old, new, newest = by_release.get("1.0.0"), by_release.get("1.0.1"), by_release.get("1.0.2")
    if old is None or new is None or newest is None:
        case.check("all three releases were probed", False, sorted(by_release))
        return case
    case.check("1.0.2, which adds discovery reads and no action, gives every location the outcome 1.0.1 gives",
               newest == new, {k: [new[k], newest[k]] for k in new if new[k] != newest[k]})
    long_class = "an extant directory of 1,024 bytes or more"
    case.check("every other location has one outcome in both releases (absent, a cycle and an impossible name included)",
               {k: v for k, v in old.items() if k != long_class} == {k: v for k, v in new.items() if k != long_class},
               {k: [old[k], new[k]] for k in old if k != long_class and old[k] != new[k]})
    case.check("the retained 1.0.0 reads the extant long directory as absent: DEPENDENCY_UNAVAILABLE / PATH_NOT_FOUND for open and reveal",
               all(v[:2] == ["DEPENDENCY_UNAVAILABLE", "PATH_NOT_FOUND"] for v in old[long_class].values()), old[long_class])
    case.check("1.0.1 refuses it as failed, a kind it already had, with no dependency reason: the correction Antony accepted",
               all(v[0] == "error" and v[1] == "failed" for v in new[long_class].values()), new[long_class])
    return case


def main():
    fixture = {revision: os.path.join(products(revision), "FixtureProviders") for revision in ["baseline", "newer"]}
    variants = {revision: os.path.join(products(revision), "FixtureVariants") for revision in ["baseline", "newer"]}
    later = lambda name: os.path.join(PAIRS, "later", name)

    # Everything a run executes or loads, frozen: a subject that moved under the
    # run is not a measurement of the binaries reported.
    subjects = {}
    for revision in ["baseline", "newer"]:
        subjects[f"{revision} host"] = host_binary(revision)
        subjects[f"{revision} framework"] = framework_image(revision)
        subjects[f"{revision} fixture"] = os.path.join(fixture[revision], "Fixture.koineprovider", "libFixtureProvider.dylib")
    later_names = [
        "revision2", "revision2-built-against-newer", "additional", "additional-feature-only",
        "additional-undeclared", "additional-manifest-omits", "additional-built-against-1.1", "grant-bound",
        "grant-bound-feature-only",
    ]
    for name in later_names:
        subjects[f"later {name}"] = os.path.join(later(name), "Fixture.koineprovider", "libFixtureProvider.dylib")
    # The desktop provider of the released revision, and the conformance tool that reads the served schema.
    subjects["baseline desktop provider"] = os.path.join(
        products("baseline"), "DesktopProviders", "Desktop.koineprovider", "libDesktopProvider.dylib")
    conformance = os.path.join(products("newer"), "KoineConformance")
    subjects["newer conformance tool"] = conformance
    # The workspace pairs' subjects: the retained 1.0.0 bundle and its host, the released 1.0.1 bundle, its per-user
    # variant and its host, this tree's 1.0.2 bundle and its variant.
    workspace_images = {
        "retained 1.0.0": os.path.join(retained_bundled(), "Workspace.koineprovider", "libWorkspaceProvider.dylib"),
        "released 1.0.1": os.path.join(released_bundled(), "Workspace.koineprovider", "libWorkspaceProvider.dylib"),
        "released 1.0.1 per-user variant": os.path.join(
            released_per_user_variant(), "Workspace.koineprovider", "libWorkspaceProvider.dylib"),
        "newer 1.0.2": os.path.join(newer_workspace(), "Workspace.koineprovider", "libWorkspaceProvider.dylib"),
        "newer 1.0.2 per-user variant": os.path.join(per_user_variant(), "Workspace.koineprovider", "libWorkspaceProvider.dylib"),
    }
    for label, path in workspace_images.items():
        subjects[f"workspace {label} image"] = path
        subjects[f"workspace {label} manifest"] = os.path.join(os.path.dirname(path), "manifest.json")
        subjects[f"workspace {label} SDL"] = os.path.join(os.path.dirname(path), "schema.graphql")
    subjects["retained host"] = host_binary(RETAINED)
    subjects["retained framework"] = framework_image(RETAINED)
    subjects["retained desktop provider"] = os.path.join(retained_bundled(), "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["released host"] = host_binary(RELEASED)
    subjects["released framework"] = framework_image(RELEASED)
    subjects["released desktop provider"] = os.path.join(released_bundled(), "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["newer desktop provider"] = os.path.join(newer_desktop(), "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["newer desktop provider manifest"] = os.path.join(newer_desktop(), "Desktop.koineprovider", "manifest.json")
    subjects["newer desktop per-user variant"] = os.path.join(
        desktop_per_user_variant(), "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["newer desktop per-user variant manifest"] = os.path.join(
        desktop_per_user_variant(), "Desktop.koineprovider", "manifest.json")
    subjects["released 0.4.1 host"] = host_binary(RELEASED_041)
    subjects["released 0.4.1 framework"] = framework_image(RELEASED_041)
    subjects["released 0.4.1 desktop provider"] = os.path.join(
        released_041_bundled(), "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["released 0.4.1 workspace provider"] = os.path.join(
        released_041_bundled(), "Workspace.koineprovider", "libWorkspaceProvider.dylib")
    subjects["released 0.5.0 host"] = host_binary(RELEASED_050)
    subjects["released 0.5.0 framework"] = framework_image(RELEASED_050)
    subjects["released 0.5.0 desktop provider"] = os.path.join(
        released_050_bundled(), "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["released 0.5.0 workspace provider"] = os.path.join(
        released_050_bundled(), "Workspace.koineprovider", "libWorkspaceProvider.dylib")
    subjects["newer input provider"] = os.path.join(newer_input(), "Input.koineprovider", INPUT_IMAGE)
    subjects["newer input provider manifest"] = os.path.join(newer_input(), "Input.koineprovider", "manifest.json")
    subjects["released 0.6.0 host"] = host_binary(RELEASED_060)
    subjects["released 0.6.0 framework"] = framework_image(RELEASED_060)
    subjects["released 0.6.0 selection host"] = released_060_selection_host()
    subjects["released 0.6.0 sealed catalogue"] = os.path.join(
        os.path.dirname(os.path.dirname(released_060_selection_host())), "Resources", "ProviderCatalogue.json")
    subjects["newer menus provider"] = os.path.join(newer_menus(), "Menus.koineprovider", MENUS_IMAGE)
    subjects["newer menus provider manifest"] = os.path.join(newer_menus(), "Menus.koineprovider", "manifest.json")
    subjects["released 0.7.0 host"] = host_binary(RELEASED_070)
    subjects["released 0.7.0 framework"] = framework_image(RELEASED_070)
    subjects["released 0.7.0 selection host"] = released_070_selection_host()
    subjects["released 0.7.0 sealed catalogue"] = released_070_sealed_catalogue()
    subjects["released 0.7.0 desktop provider"] = os.path.join(
        PAIRS, RELEASED_070, "bundled", "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["released 0.7.0 input provider"] = os.path.join(
        PAIRS, RELEASED_070, "InputProviders", "Input.koineprovider", INPUT_IMAGE)
    subjects["released 0.7.0 workspace provider"] = os.path.join(
        PAIRS, RELEASED_070, "bundled", "Workspace.koineprovider", "libWorkspaceProvider.dylib")
    subjects["newer input per-user variant"] = os.path.join(input_per_user_variant(), "Input.koineprovider", INPUT_IMAGE)
    subjects["newer input per-user variant manifest"] = os.path.join(
        input_per_user_variant(), "Input.koineprovider", "manifest.json")
    subjects["released 0.8.0 host"] = host_binary(RELEASED_080)
    subjects["released 0.8.0 framework"] = framework_image(RELEASED_080)
    subjects["released 0.8.0 desktop provider"] = os.path.join(
        PAIRS, RELEASED_080, "bundled", "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["released 0.8.0 workspace provider"] = os.path.join(
        PAIRS, RELEASED_080, "bundled", "Workspace.koineprovider", "libWorkspaceProvider.dylib")
    subjects["released 0.8.0 input provider"] = released_080_input()
    subjects["released 0.8.0 menus provider"] = os.path.join(
        PAIRS, RELEASED_080, "MenusProviders", "Menus.koineprovider", MENUS_IMAGE)
    subjects["released 0.6.0 desktop provider"] = os.path.join(
        released_060_bundled(), "Desktop.koineprovider", "libDesktopProvider.dylib")
    subjects["released 0.6.0 workspace provider"] = os.path.join(
        released_060_bundled(), "Workspace.koineprovider", "libWorkspaceProvider.dylib")
    before = {name: digest(path) for name, path in subjects.items()}

    cases = [
        working_pair("old plugin, newer host", fixture["baseline"], "baseline fixture (built against 1.0)",
                     "newer", BASE_GREETING, "1.0.0"),
        working_pair("newer plugin, old host", later("revision2"), "fixture revision 2 (built against 1.0)",
                     "baseline", REVISION_2_GREETING, "1.1.0"),
        working_pair("control: newer plugin, newer host", later("revision2"), "fixture revision 2 (built against 1.0)",
                     "newer", REVISION_2_GREETING, "1.1.0"),
        # Minor 2 adds a requirement to a protocol with a default. A plugin compiled against it records that default,
        # so it needs 1.2 whatever its manifest declares: the old host's dynamic loader refuses it, before any of its
        # code runs. That is why a plugin is compiled against the oldest minor it declares.
        refusal("built against 1.2 and declaring 1.0, old host: the dynamic loader refuses it",
                later("revision2-built-against-newer"), "fixture revision 2 (built against 1.2, declares 1.0)",
                "baseline", "REJECTED", "The dynamic loader refused"),
        working_pair("control: built against 1.2 and declaring 1.0, newer host", later("revision2-built-against-newer"),
                     "fixture revision 2 (built against 1.2, declares 1.0)", "newer", REVISION_2_GREETING, "1.1.0"),
        # A provider of minor 1, compiled against the released framework 1.1, runs unchanged in the newer host: the
        # default of grantEnded(_:) serves it. Its control is the released 0.7.0 host it was built for.
        working_pair("a provider of minor 1 built against the released framework 1.1, newer host",
                     later("additional-built-against-1.1"),
                     "fixture revision 2 using additional capabilities (built against 1.1 of Koine 0.7.0, declares 1.1)",
                     "newer", ADDITIONAL_GREETING, "1.1.0", extra=enforce_additional),
        working_pair("control: the same provider of minor 1, released Koine 0.7.0 host",
                     later("additional-built-against-1.1"),
                     "fixture revision 2 using additional capabilities (built against 1.1 of Koine 0.7.0, declares 1.1)",
                     RELEASED_070, ADDITIONAL_GREETING, "1.1.0", extra=enforce_additional),
        # The feature, working: the whole set is required, and the baseline error is untouched.
        working_pair("additional-capabilities-v1: the provider using it, newer host", later("additional"),
                     "fixture revision 2 using additional capabilities (built against 1.2, declares 1.1 and the feature)",
                     "newer", ADDITIONAL_GREETING, "1.1.0", extra=enforce_additional),
        refusal("additional-capabilities-v1: the provider using it, released host", later("additional"),
                "fixture revision 2 using additional capabilities (built against 1.2, declares 1.1 and the feature)",
                "baseline", "INCOMPATIBLE", "requires provider framework 1.1 or later; this Koine supplies 1.0"),
        refusal("additional-capabilities-v1: refused by the feature alone, released host", later("additional-feature-only"),
                "the same provider declaring minimum minor 0 and the feature", "baseline",
                "INCOMPATIBLE", f"requires host features this Koine lacks: {FEATURE}"),
        # The feature named under a minimum minor that cannot carry it: refused before any code loads.
        refusal("additional-capabilities-v1: the feature under minimum minor 0 is an inconsistent manifest, newer host",
                later("additional-feature-only"), "the same provider declaring minimum minor 0 and the feature", "newer",
                "REJECTED", f"requires {FEATURE} but declares framework minimum minor 0"),
        # grant-bound-lifetimes-v1, working, and refused before load by each host of an earlier minor.
        grant_ends_pair(later("grant-bound")),
        refusal(f"{GRANT_BOUND}: the provider relying on it, released Koine 0.7.0 host (framework 1.1)",
                later("grant-bound"), "fixture relying on grant ends (built against 1.2, declares 1.2 and the feature)",
                RELEASED_070, "INCOMPATIBLE", "requires provider framework 1.2 or later; this Koine supplies 1.1"),
        refusal(f"{GRANT_BOUND}: the provider relying on it, released baseline host (framework 1.0)",
                later("grant-bound"), "fixture relying on grant ends (built against 1.2, declares 1.2 and the feature)",
                "baseline", "INCOMPATIBLE", "requires provider framework 1.2 or later; this Koine supplies 1.0"),
        refusal(f"{GRANT_BOUND}: refused by the feature alone, released Koine 0.7.0 host",
                later("grant-bound-feature-only"), "the same provider declaring minimum minor 1 and the feature",
                RELEASED_070, "INCOMPATIBLE", f"requires host features this Koine lacks: {GRANT_BOUND}"),
        refusal(f"{GRANT_BOUND}: the feature under minimum minor 1 is an inconsistent manifest, newer host",
                later("grant-bound-feature-only"), "the same provider declaring minimum minor 1 and the feature",
                "newer", "REJECTED", f"requires {GRANT_BOUND} but declares framework minimum minor 1; the feature needs 1.2"),
        refused_after_loading("undeclared use is refused, newer host", later("additional-undeclared"),
                "the same source with neither the manifest nor the descriptor declaring the feature", "newer",
                "REJECTED", f"does not declare {FEATURE}"),
        refused_after_loading("a descriptor declaring what its manifest does not is refused, newer host",
                later("additional-manifest-omits"),
                "the same source, the descriptor declaring the feature and the manifest not", "newer",
                "REJECTED", "disagrees with its manifest"),
        desktop_pair("the released desktop provider, newer host", "newer", conformance),
        desktop_pair("this tree's desktop 1.0.2 bundled, newer host: the new bundle loads in the new host", "newer",
                     conformance, bundled=newer_desktop(), profile="core-desktop-pointer-media-extension-host.json",
                     plugin="desktop 1.0.2, this tree's, sealed as the application seals it", release="1.0.2"),
    ]
    refused = [
        ("unsupported-major", "INCOMPATIBLE", "framework major 2"),
        ("unavailable-minor", "INCOMPATIBLE", "or later; this Koine supplies"),
        ("missing-feature", "INCOMPATIBLE", "requires host features this Koine lacks: time-travel"),
        ("identity-mismatch", "REJECTED", "not by the approved identity, Team ID ZZZZZZZZZZ"),
        ("adhoc-signed", "REJECTED", "it is ad-hoc signed, not by the approved identity"),
        ("unsigned", "REJECTED", "it is not signed"),
    ]
    for plugin_revision, host_revision in [("baseline", "newer"), ("newer", "baseline")]:
        for variant, state, diagnostic in refused:
            cases.append(refusal(
                f"{variant}: {plugin_revision} plugin, {host_revision} host",
                os.path.join(variants[plugin_revision], variant), f"{plugin_revision} variant {variant}",
                host_revision, state, diagnostic,
            ))

    # --- The desktop pairs: the released Koine 0.4.1 host refuses this tree's desktop 1.0.2 before load ---
    released_041_desktop = digest(subjects["released 0.4.1 desktop provider"])
    D102_REFUSED = ("desktop", "1.0.2", "1.0.2", "INCOMPATIBLE", "BUNDLED", "NOT_SELECTED", "feature-unavailable")
    D102_USER_REFUSED = ("desktop", "1.0.2", "1.0.2", "INCOMPATIBLE", "PER_USER", "NOT_SELECTED", "feature-unavailable")
    D_SLOT_UNAVAILABLE = ("desktop", "unknown", "unknown", "REJECTED", None, "UNAVAILABLE", "no-eligible-candidate")
    D100_KEPT = ("desktop", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", "selected-with-refusals")
    W102_041 = ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)
    # With no desktop selected, nothing owns desktop:control, which workspace needs: the capability-owner cascade.
    W102_041_NO_OWNER = ("workspace", "1.0.2", "1.0.2", "REJECTED", "BUNDLED", "SELECTED", "missing-capability-owner")
    cases += [
        desktop_refused("this tree's desktop 1.0.2 bundled, released Koine 0.4.1 host: refused before it loads",
                        "desktop 1.0.2, this tree's, sealed as the application seals it", RELEASED_041,
                        compose(newer_desktop(), released_041_bundled()), None,
                        [D102_REFUSED, D_SLOT_UNAVAILABLE, W102_041_NO_OWNER], []),
        desktop_refused("the approved per-user desktop 1.0.2 over the bundled 1.0.0, released Koine 0.4.1 host: "
                        "refused before it loads, and desktop 1.0.0 stays selected",
                        "desktop 1.0.2 stating first-party-selection-v1, approved per user", RELEASED_041,
                        compose(released_041_bundled(), released_041_bundled()),
                        only(desktop_per_user_variant(), "Desktop"),
                        [D102_USER_REFUSED, D100_KEPT, W102_041], [released_041_desktop], kept_release="1.0.0"),
    ]

    # --- The desktop pairs: the released Koine 0.5.0 host refuses this tree's desktop 1.0.2 before load ---
    # That host has desktop-disclosures-v1, which its bundled desktop 1.0.1 requires, and lacks v2.
    released_050_desktop = digest(subjects["released 0.5.0 desktop provider"])
    D101_KEPT = ("desktop", "1.0.1", "1.0.1", "ACTIVE", "BUNDLED", "SELECTED", "selected-with-refusals")
    W102_050 = ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)
    W102_050_NO_OWNER = ("workspace", "1.0.2", "1.0.2", "REJECTED", "BUNDLED", "SELECTED", "missing-capability-owner")
    cases += [
        desktop_refused("this tree's desktop 1.0.2 bundled, released Koine 0.5.0 host: refused before it loads",
                        "desktop 1.0.2, this tree's, sealed as the application seals it", RELEASED_050,
                        compose(newer_desktop(), released_050_bundled()), None,
                        [D102_REFUSED, D_SLOT_UNAVAILABLE, W102_050_NO_OWNER], []),
        desktop_refused("the approved per-user desktop 1.0.2 over the bundled 1.0.1, released Koine 0.5.0 host: "
                        "refused before it loads, and desktop 1.0.1 stays selected",
                        "desktop 1.0.2 stating first-party-selection-v1, approved per user", RELEASED_050,
                        compose(released_050_bundled(), released_050_bundled()),
                        only(desktop_per_user_variant(), "Desktop"),
                        [D102_USER_REFUSED, D101_KEPT, W102_050], [released_050_desktop], kept_release="1.0.1"),
    ]

    # --- The input pairs: this tree's input 1.1.0 loads in this tree's host, and the released Koine 0.8.0 and 0.6.0
    # refuse it before it loads, in the sealed root and as an approved per-user update ---
    released_080_input_image = digest(subjects["released 0.8.0 input provider"])
    I110_REFUSED = ("input", "1.1.0", "1.1.0", "INCOMPATIBLE", "BUNDLED", "NOT_SELECTED", "framework-incompatible")
    I110_USER_REFUSED = ("input", "1.1.0", "1.1.0", "INCOMPATIBLE", "PER_USER", "NOT_SELECTED", "framework-incompatible")
    I_SLOT_UNAVAILABLE = ("input", "unknown", "unknown", "REJECTED", None, "UNAVAILABLE", "no-eligible-candidate")
    I100_KEPT = ("input", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", "selected-with-refusals")
    D102_080 = ("desktop", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)
    M100_080 = ("menus", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", None)
    W102_080 = ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)
    cases += [
        input_pair("this tree's input 1.1.0 bundled, newer host: the new bundle loads in the new host", conformance),
        input_refused_080("this tree's input 1.1.0 bundled, released Koine 0.8.0 host: refused before it loads",
                          "input 1.1.0, this tree's, sealed as the application seals it",
                          with_input(released_080_bundled(with_released_input=False), approved=True), None,
                          [D102_080, I110_REFUSED, I_SLOT_UNAVAILABLE, M100_080, W102_080], []),
        input_refused_080("the approved per-user input 1.1.0 over the bundled 1.0.0, released Koine 0.8.0 host: "
                          "refused before it loads, and input 1.0.0 stays selected",
                          "input 1.1.0 stating first-party-selection-v1, approved per user",
                          released_080_bundled(with_released_input=True), only(input_per_user_variant(), "Input"),
                          [D102_080, I110_USER_REFUSED, I100_KEPT, M100_080, W102_080], [released_080_input_image],
                          kept_release="1.0.0"),
        input_refused_bundled(),
        input_refused_per_user(),
    ]

    # --- The menus pairs: this tree's menus 1.0.0 loads in this tree's host, and the released Koine 0.7.0 refuses
    # it before it loads, in its sealed root and as an approved per-user update ---
    cases += [
        menus_pair("this tree's menus 1.0.0 bundled, newer host: the new bundle loads in the new host", conformance),
        menus_refused_bundled(),
        menus_refused_per_user(),
    ]

    # --- The workspace pairs: independently built old and new providers under each revision's host ---
    old_image, released_image, released_variant_image, new_image, variant_image = (
        digest(workspace_images[k]) for k in
        ("retained 1.0.0", "released 1.0.1", "released 1.0.1 per-user variant", "newer 1.0.2", "newer 1.0.2 per-user variant"))
    probes = build_probe_fixtures()
    D = ("desktop", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", None)
    W100 = ("workspace", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", None)
    W101 = ("workspace", "1.0.1", "1.0.1", "ACTIVE", "BUNDLED", "SELECTED", None)
    W101_USER = ("workspace", "1.0.1", "1.0.1", "ACTIVE", "PER_USER", "SELECTED", None)
    W102 = ("workspace", "1.0.2", "1.0.2", "ACTIVE", "BUNDLED", "SELECTED", None)
    W102_USER = ("workspace", "1.0.2", "1.0.2", "ACTIVE", "PER_USER", "SELECTED", None)
    W100_SUPERSEDED = ("workspace", "1.0.0", "1.0.0", "REJECTED", "BUNDLED", "NOT_SELECTED", "superseded-candidate")
    # The refused bundle keeps its own row, and the reserved slot, with no eligible candidate, is a row beside it.
    W102_REFUSED = ("workspace", "1.0.2", "1.0.2", "INCOMPATIBLE", "BUNDLED", "NOT_SELECTED", "feature-unavailable")
    W_SLOT_UNAVAILABLE = ("workspace", "unknown", "unknown", "REJECTED", None, "UNAVAILABLE", "no-eligible-candidate")
    try:
        retained_root = lambda: compose(retained_bundled(), retained_bundled())
        released_root = lambda: compose(released_bundled(), released_bundled())
        cases += [
            workspace_pair("the retained 1.0.0 workspace in the retained host (the old pair)",
                           "workspace 1.0.0, retained", RETAINED, retained_root(), None, conformance, RETAINED_PROFILE,
                           "1.0.0", [D, W100], [old_image], probes),
            workspace_pair("the retained 1.0.0 workspace, newer host",
                           "workspace 1.0.0, retained", "newer", compose(released_desktop(), retained_bundled()), None,
                           conformance, RETAINED_PROFILE, "1.0.0", [D, W100], [old_image], probes),
            workspace_pair("the released 1.0.1 workspace in the released Koine 0.3.0 host (the 1.0.1 pair)",
                           "workspace 1.0.1, released with Koine 0.3.0", RELEASED, released_root(), None, conformance,
                           REPAIR_PROFILE, "1.0.1", [D, W101], [released_image], probes),
            workspace_pair("the released 1.0.1 workspace bundled, retained host",
                           "workspace 1.0.1, released with Koine 0.3.0", RETAINED,
                           compose(retained_bundled(), released_bundled()), None, conformance, REPAIR_PROFILE,
                           "1.0.1", [D, W101], [released_image], probes),
            workspace_pair("the released 1.0.1 workspace bundled, newer host",
                           "workspace 1.0.1, released with Koine 0.3.0", "newer",
                           compose(released_desktop(), released_bundled()), None, conformance, REPAIR_PROFILE,
                           "1.0.1", [D, W101], [released_image], probes),
            workspace_pair("the approved per-user 1.0.1 variant over the bundled 1.0.0, retained host",
                           "workspace 1.0.1 stating first-party-selection-v1, approved per user", RETAINED,
                           retained_root(), only(released_per_user_variant(), "Workspace"), conformance, PER_USER_PROFILE,
                           "1.0.1", [D, W101_USER, W100_SUPERSEDED], [released_variant_image], probes),
            workspace_pair("the approved per-user 1.0.1 variant over the bundled 1.0.0, newer host",
                           "workspace 1.0.1 stating first-party-selection-v1, approved per user", "newer",
                           compose(released_desktop(), retained_bundled()), only(released_per_user_variant(), "Workspace"),
                           conformance, PER_USER_PROFILE, "1.0.1", [D, W101_USER, W100_SUPERSEDED],
                           [released_variant_image], probes),
            workspace_pair("the shipped 1.0.1 bundle installed per user does not state the feature: refused, 1.0.0 keeps the slot, retained host",
                           "workspace 1.0.1 as shipped, approved per user", RETAINED, retained_root(),
                           only(released_bundled(), "Workspace"), conformance, None, "1.0.0",
                           [D, ("workspace", "1.0.1", "1.0.1", "INCOMPATIBLE", "PER_USER", "NOT_SELECTED", "selection-feature-required"),
                            ("workspace", "1.0.0", "1.0.0", "ACTIVE", "BUNDLED", "SELECTED", "selected-with-refusals")],
                           [old_image], probes),
            # This tree's 1.0.2: it loads in this tree's host, and the two older hosts refuse it before it loads.
            workspace_pair("the 1.0.2 workspace bundled, newer host: the new bundle loads in the new host",
                           "workspace 1.0.2, this tree's, sealed as the application seals it", "newer",
                           compose(released_desktop(), newer_workspace()), None, conformance, DISCOVERY_PROFILE, "1.0.2",
                           [D, W102], [new_image], probes),
            workspace_pair("the approved per-user 1.0.2 variant over the bundled 1.0.0, newer host",
                           "workspace 1.0.2 stating first-party-selection-v1, approved per user", "newer",
                           compose(released_desktop(), retained_bundled()), only(per_user_variant(), "Workspace"),
                           conformance, DISCOVERY_PER_USER_PROFILE, "1.0.2", [D, W102_USER, W100_SUPERSEDED],
                           [variant_image], probes),
            workspace_pair("the 1.0.2 workspace bundled, released Koine 0.3.0 host: refused before it loads",
                           "workspace 1.0.2, this tree's", RELEASED, compose(released_bundled(), newer_workspace()), None,
                           conformance, None, None, [D, W102_REFUSED, W_SLOT_UNAVAILABLE], [], probes,
                           refused_for=FEATURE_NATIVE_DISCLOSURES),
            workspace_pair("the 1.0.2 workspace bundled, retained 1.0.0 host: refused before it loads",
                           "workspace 1.0.2, this tree's", RETAINED, compose(retained_bundled(), newer_workspace()), None,
                           conformance, None, None, [D, W102_REFUSED, W_SLOT_UNAVAILABLE], [], probes,
                           refused_for=FEATURE_NATIVE_DISCLOSURES),
        ]
        cases.append(probes_agree(cases))
    finally:
        remove_deep(probes[0])

    after = {name: digest(path) for name, path in subjects.items()}
    results = {
        "configuration": CONFIGURATION,
        "subjects": {name: {"path": os.path.relpath(subjects[name], REPOSITORY), "sha256": before[name],
                            "unchanged": before[name] == after[name]} for name in subjects},
        "cases": [case.record for case in cases],
    }
    with open(os.path.join(PAIRS, "results.json"), "w") as file:
        json.dump(results, file, indent=2)

    failed = 0
    for case in cases:
        print(f"{'PASS' if case.passed else 'FAIL'}  {case.record['case']}  [{case.record['plugin']} in the {case.record['host']} host]")
        for check in case.record["checks"]:
            if not check["passed"]:
                failed += 1
                print(f"      FAILED: {check['check']}\n        observed: {json.dumps(check['observed'])}")
    moved = [name for name, subject in results["subjects"].items() if not subject["unchanged"]]
    if moved:
        failed += 1
        print(f"FAIL  binaries changed during the run: {', '.join(moved)}")
    print(f"{len(cases)} cases, {failed} failed checks. Details: {os.path.relpath(os.path.join(PAIRS, 'results.json'), REPOSITORY)}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
