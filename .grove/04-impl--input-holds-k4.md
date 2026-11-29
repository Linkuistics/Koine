# input-holds-k4

## Goal

Serve the four hold operations in the input provider, as `held-interactions-k3`
designs them. Include the end on a change of the front app, the receipts, the
disclosure and the host feature. Add L and G tests.

## Context

- The design leaf `held-interactions-k3` fixes the schema, the descriptions,
  the version numbers and the disclosure text.
- The commit of `input-keystrokes-k4` (9cf2ffdb) bundled input 1.0.0. It shows
  each file that an input bundle touches.
- `Providers/InputProvider/Logic` is the pure logic module. It builds the
  events of a chord from plain values.

## Done when

- Under input control, Start, Step, Confirm and Cancel act on a captured target
  with `CGEventPostToPid`, in the designed order of events.
- A change of the front app ends an open hold as a cancel, after the target was
  the front app. Koine never brings the target to the front.
- A later call on an ended hold reports the end and its reason. Koine reports a
  cleanup that it cannot complete as unconfirmed.
- Koine refuses its own process before it issues a hold and again before each
  effect.
- The core serves the new disclosure and advertises the host feature, and the
  input bundle requires it. The sealed catalogue names the new input release,
  and `task check:provider-catalogue` passes.
- L tests in `InputProviderLogicTests` cover the events, the states and the
  front change. G tests cover the authority, the descriptions, the served
  disclosure and the refusal by a host without the feature.
- `swift test` passes, and the documents that the design leaf named describe
  the served state.

## Notes

- G safety applies. A G test calls a hold operation only where Koine refuses
  before it posts. No test holds a modifier in a real app on the host.
