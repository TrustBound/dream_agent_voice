# Getting started with Dream Agent Voice

[Usage](#usage) · [Recognition](#recognition) · [Playback](#playback) · [Package checks](#checks)

<a id="usage"></a>

## Usage

Keep the event ID, run ID and feed cursor alongside the checked text. The application checks audience access before delivery. Track playback separately. A committed message is no proof that a device played it.

### Select checked speech <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/speech.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_agent/event.{type Entry, type ReleasedText, type Update}
import dream_agent_voice.{get_speech}
import gleam/option.{type Option}

pub fn speech(entry: Entry(Update)) -> Option(Entry(ReleasedText)) {
  get_speech(entry)
}
```

<a id="recognition"></a>

## Connect a recognized turn

Use a trusted input namespace and a stable delivery ID. The same delivery
keeps its ID across reconnects. A second utterance has its own ID even if
the recognized words match. Supply separate references for the transcript
and any retained media. The harness decides what to retain.

Call `save_turn` with the authenticated caller and the current readers.
The adapter receives a core text request bound to the existing session,
so the active agent and stored session order apply at submission. Forward
the request and caller through the same execution path as typed messages.
Within that transaction verify the source and current audience, persist
the links under the input key and return the committed receipt. On duplicate
delivery verify the original links and current access before returning it.
Keep the source references separate from removable content.

For `load_transcript`, use the authenticated listener. The store must check
current access to the complete source chain and the original audience in
the query that selects the text. Return absent content after removal.
The package rejects other organizations before calling the adapter.

### Submit a turn and load checked text <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/recognition.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_access.{type Principal}
import dream_agent/error.{type AgentError}
import dream_agent/execution.{type InputKey}
import dream_agent_voice.{type Turn, type TurnStore, load_transcript, save_turn}
import dream_errors.{type Error}
import gleam/option.{type Option}

pub fn recognize(
  turn: Turn,
  store: TurnStore(data, services, receipt),
  caller: Principal,
  readers: List(Principal),
) -> Result(receipt, Error(AgentError)) {
  save_turn(turn, store, by: caller, readers: readers)
}

pub fn listen(
  key: InputKey,
  store: TurnStore(data, services, receipt),
  listener: Principal,
) -> Result(Option(String), Error(AgentError)) {
  load_transcript(key, store, by: listener)
}
```

<a id="playback"></a>

## Drive playback

Give each delivery attempt a fresh utterance ID. Route each checked event
through `start_playback` with the current listener and an authorization
function that checks the complete audience and source chain. A display
label never reaches the transport. A queued item has no heard position.
For asynchronous synthesis, enforce access again before audio delivery.

### Queue speech for an authorized listener <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/queue.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_access.{type Principal}
import dream_agent/error.{type AgentError}
import dream_agent/event.{type Entry, type ReleasedText, type Update}
import dream_agent_voice/playback.{
  type Playback, type Transport, type Utterance, start_playback,
}
import dream_errors.{type Error}
import gleam/option.{type Option}

pub fn queue(
  entry: Entry(Update),
  transport: Transport(device),
  device: device,
  id: Utterance,
  listener: Principal,
  check: fn(Principal, Entry(ReleasedText)) -> Result(Nil, Error(AgentError)),
) -> Result(#(device, Option(Playback(progress))), Error(AgentError)) {
  start_playback(
    entry,
    transport,
    device: device,
    id: id,
    by: listener,
    authorize: check,
  )
}
```

The adapter handles `Speak` and `Stop`. A successful stop must silence
the device and invalidate every queued part for that ID before returning.
Keep other utterances intact. The recorder simulates those commands without
a device. It records accepted speech until stopped. Its log is not evidence
that anyone heard the text. Protect and discard test data appropriately.

Serialize `apply_signal` calls per utterance. Emit `Started` when playback
begins, then supply observations using a monotone position and a comparison
function in the device's units. A completion belongs to its own playing
utterance. A stale signal changes nothing. Keep the returned checkpoint
and the committed feed cursor separately. Persist the checkpoint under
the authorized session. A transport failure can leave an uncertain effect,
so reconcile it with the device before submitting another command.

After reconnect, compare the saved checkpoint with actual device evidence.
Reconnecting does not play audio, acknowledge speech or advance the cursor.
Check current access again before resuming delivery. Send recognized turns
through the authenticated session store. Interrupting speech leaves the run
and its committed effects intact. Request run cancellation separately.

### Create a deterministic transport <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/recorder.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_agent_voice/playback.{
  type Recorder, type Transport, create_recorder,
}

pub fn adapter() -> Transport(Recorder) {
  create_recorder()
}
```

### Apply playback evidence <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/signal.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_agent/error.{type AgentError}
import dream_agent_voice/playback.{
  type Effect, type Playback, type Signal, type Transport, apply_signal,
}
import dream_errors.{type Error}

pub fn observe(
  state: Playback(Int),
  transport: Transport(device),
  device: device,
  signal: Signal(Int),
) -> Result(#(device, Effect(Int)), Error(AgentError)) {
  apply_signal(
    state,
    transport,
    device: device,
    signal: signal,
    later: advanced,
  )
}

fn advanced(previous: Int, current: Int) -> Bool {
  current > previous
}
```

<a id="checks"></a>

## Package checks

Run `make check` to build the separate consumer and compare its resolved
dependencies with the package lock. The fixture exercises the public API
without an audio device, provider, microphone or HTTP server. It checks
that a queued utterance has no heard position, records progress, reconnects,
interrupts playback and rejects a late completion. The same check compiles
the examples and verifies local documentation links.

Before a preview release, install the published core and development
dependencies, refresh the consumer lock, run `make check-registration`
and repeat the package checks from a clean checkout. Before stable release,
also record the actual harness, transport, versions, device observations,
interruption and reconnect behavior from a real integration.
