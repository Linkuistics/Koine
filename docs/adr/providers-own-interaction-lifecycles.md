# Providers own interaction lifecycles, and the framework reports grant ends

A provider can own an interaction that lasts across requests, such as a hold
of the input provider. That provider runs the lifecycle of the interaction
itself. It watches the front app, runs its own inactivity timer, and ends its
interactions in `Provider.stop()` when Koine quits in order. Provider framework
minor 2 adds only the end that a provider cannot see.

Each request carries an
opaque grant scope. The host calls `grantEnded(_:)` on each started provider
after it commits a revocation. The host feature `grant-bound-lifetimes-v1`
makes an older host refuse a provider that relies on the notice. The
[machine contract](../specs/machine.md#grant-bound-lifetimes) states the
rules, and the [app input spec](../specs/app-input.md#the-grant-binding)
designs the first consumer.

The alternative put the lifecycle in the host. A provider would register each
interaction with the host. The host would run the timers, watch the front app
and call the provider to clean up. One implementation would then serve input
and menus.

Koine rejected it, because the interface of the framework is a permanent
promise within a major version, as the
[framework decision](resilient-provider-framework.md) records. A host registry
would fix the rules of a lifecycle in that interface before context menus show
what they need. The cleanup of each provider is also its own: a cancel chord
for input, and a native dismissal for menus. The cost is that each provider
repeats the lifecycle logic. Input and menus share one source module, compiled
under the module name of each provider.

A second alternative gave providers the identifier of the grant. Koine
rejected it, because a request carries no grant by design. The scope is random
for each grant in each run of Koine. So it names no grant across runs, and it
confers no authority.

A host registry would earn its place under one condition. A third provider
would need the same lifecycle rules unchanged after context menus ship. Koine
would then move the rules that all three share into the host, under a new
framework minor.
