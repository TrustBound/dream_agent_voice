//// Track a single utterance independently of session order and run status.
//// The harness serializes transitions per utterance and assigns a fresh ID
//// for every replacement. The transport must fence old audio by that ID.

import dream_access.{type Principal}
import dream_agent/error.{type AgentError}
import dream_agent/event.{type Entry, type ReleasedText, type Update, Entry}
import dream_agent_voice.{type Turn, get_speech}
import dream_errors.{type Error}
import dream_uuid.{type Uuid}
import gleam/list.{append, filter}
import gleam/option.{type Option, None, Some}
import gleam/result.{try}

/// A unique delivery attempt. Never reuse this identity for replacement speech.
pub type Utterance {
  /// Separate from the event, feed, input and run identities.
  Utterance(id: Uuid)
}

/// The harness chooses a progress representation that its device can verify.
pub type Phase {
  /// Accepted for playback without evidence of sound.
  Queued
  /// The transport reported playback.
  Playing
  /// The transport reported completion.
  Played
  /// The transport stopped playback and invalidated pending audio.
  Interrupted
}

/// A content-free checkpoint. Scope persistence and restoration to the session.
pub type Playback(progress) {
  /// Preserve the most recent heard position across interruption and reconnect.
  Playback(
    id: Utterance,
    source: Entry(Nil),
    phase: Phase,
    heard: Option(progress),
  )
}

/// Media operations. None can cancel the agent's run.
pub type Command {
  /// Synthesize only for the authorized audience. Recheck on delayed delivery.
  Speak(id: Utterance, entry: Entry(ReleasedText))
  /// Atomically stop and invalidate every queued part with this identity.
  Stop(id: Utterance)
}

/// A production or test adapter. Errors leave the caller responsible for
/// reconciling uncertain effects against the same utterance identity.
pub type Transport(device) {
  /// Process a command and return the updated device state.
  Transport(send: fn(device, Command) -> Result(device, Error(AgentError)))
}

/// Independently delivered events from a media channel.
pub type Signal(progress) {
  /// Accept through the ordinary authenticated turn store.
  Recognized(turn: Turn)
  /// Playback actually began.
  Started(id: Utterance)
  /// A verified observation, in the harness's own units.
  Heard(id: Utterance, position: progress)
  /// The transport reached the end.
  Completed(id: Utterance)
  /// Stop this utterance without cancelling the run.
  Interrupt(id: Utterance)
  /// Reconcile with the restored checkpoint before accepting device evidence.
  Reconnected
}

/// A turn and a media observation have different effects.
pub type Effect(progress) {
  /// The harness submits the recognized input independently.
  Input(turn: Turn)
  /// No playback is implied by reconnecting.
  Reconcile(checkpoint: Playback(progress))
  /// A current observation or stop updated the checkpoint.
  Changed(checkpoint: Playback(progress))
  /// An obsolete or out-of-order signal cannot affect the active utterance.
  Stale
}

/// Deterministic transport state for device-free harness tests.
pub type Recorder {
  /// Pending speech and stopped IDs are independent of run status.
  Recorder(
    pending: List(#(Utterance, Entry(ReleasedText))),
    stopped: List(Utterance),
  )
}

/// Queue a checked event after a live audience check. A lifecycle event
/// returns no candidate. Persist the feed position independently.
///
/// ### Authorize checked speech <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/queue.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_access.{type Principal}
/// import dream_agent/error.{type AgentError}
/// import dream_agent/event.{type Entry, type ReleasedText, type Update}
/// import dream_agent_voice/playback.{
///   type Playback, type Transport, type Utterance, start_playback,
/// }
/// import dream_errors.{type Error}
/// import gleam/option.{type Option}
///
/// pub fn queue(
///   entry: Entry(Update),
///   transport: Transport(device),
///   device: device,
///   id: Utterance,
///   listener: Principal,
///   check: fn(Principal, Entry(ReleasedText)) -> Result(Nil, Error(AgentError)),
/// ) -> Result(#(device, Option(Playback(progress))), Error(AgentError)) {
///   start_playback(
///     entry,
///     transport,
///     device: device,
///     id: id,
///     by: listener,
///     authorize: check,
///   )
/// }
/// ```
pub fn start_playback(
  entry: Entry(Update),
  transport: Transport(device),
  device device: device,
  id id: Utterance,
  by listener: Principal,
  authorize authorize: fn(Principal, Entry(ReleasedText)) ->
    Result(Nil, Error(AgentError)),
) -> Result(#(device, Option(Playback(progress))), Error(AgentError)) {
  case get_speech(entry) {
    None -> Ok(#(device, None))
    Some(text) -> queue_speech(text, transport, device, id, listener, authorize)
  }
}

/// Apply a device event to its current checkpoint. Supply a comparison for
/// device-specific progress. Only a strictly later observation advances it.
///
/// ### Observe device progress <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/signal.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_agent/error.{type AgentError}
/// import dream_agent_voice/playback.{
///   type Effect, type Playback, type Signal, type Transport, apply_signal,
/// }
/// import dream_errors.{type Error}
///
/// pub fn observe(
///   state: Playback(Int),
///   transport: Transport(device),
///   device: device,
///   signal: Signal(Int),
/// ) -> Result(#(device, Effect(Int)), Error(AgentError)) {
///   apply_signal(
///     state,
///     transport,
///     device: device,
///     signal: signal,
///     later: advanced,
///   )
/// }
///
/// fn advanced(previous: Int, current: Int) -> Bool {
///   current > previous
/// }
/// ```
pub fn apply_signal(
  current: Playback(progress),
  transport: Transport(device),
  device device: device,
  signal signal: Signal(progress),
  later later: fn(progress, progress) -> Bool,
) -> Result(#(device, Effect(progress)), Error(AgentError)) {
  case signal {
    Recognized(turn) -> Ok(#(device, Input(turn)))
    Reconnected -> Ok(#(device, Reconcile(current)))
    Started(id) -> Ok(#(device, start_observation(current, id)))
    Heard(id, position) -> Ok(#(device, observe(current, id, position, later)))
    Completed(id) -> Ok(#(device, finish(current, id)))
    Interrupt(id) -> stop(current, id, transport, device)
  }
}

/// Create a transport that records speech and applies stop commands without
/// a provider. Drive device events directly through apply_signal.
///
/// ### Create a deterministic adapter <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/recorder.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_agent_voice/playback.{
///   type Recorder, type Transport, create_recorder,
/// }
///
/// pub fn adapter() -> Transport(Recorder) {
///   create_recorder()
/// }
/// ```
pub fn create_recorder() -> Transport(Recorder) {
  Transport(record)
}

fn queue_speech(
  text: Entry(ReleasedText),
  transport: Transport(device),
  device,
  id,
  listener,
  authorize,
) {
  use Nil <- try(authorize(listener, text))
  use updated <- try(transport.send(device, Speak(id, text)))
  let source = Entry(text.cursor, text.id, text.run_id, Nil)
  Ok(#(updated, Some(Playback(id, source, Queued, None))))
}

fn is_queued(current: Playback(progress), id: Utterance) -> Bool {
  current.phase == Queued && id == current.id
}

fn start_observation(current: Playback(progress), id) {
  case is_queued(current, id) {
    True -> Changed(Playback(..current, phase: Playing))
    False -> Stale
  }
}

fn observe(current: Playback(progress), id, position, later) {
  case is_playing(current, id) {
    False -> Stale
    True -> advance(current, position, later)
  }
}

fn advance(current: Playback(progress), position, later) {
  case current.heard {
    None -> Changed(Playback(..current, heard: Some(position)))
    Some(previous) -> compare_progress(current, previous, position, later)
  }
}

fn compare_progress(current, previous, position, later) {
  case later(previous, position) {
    True -> Changed(Playback(..current, heard: Some(position)))
    False -> Stale
  }
}

fn is_playing(current: Playback(progress), id) -> Bool {
  current.phase == Playing && current.id == id
}

fn finish(current, id) {
  case is_playing(current, id) {
    True -> Changed(Playback(..current, phase: Played))
    False -> Stale
  }
}

fn stop(current: Playback(progress), id, transport: Transport(device), device) {
  case is_active(current, id) {
    False -> Ok(#(device, Stale))
    True -> invalidate(current, transport, device)
  }
}

fn is_active(current: Playback(progress), id) -> Bool {
  case current.phase {
    Queued | Playing -> current.id == id
    Played | Interrupted -> False
  }
}

fn invalidate(
  current: Playback(progress),
  transport: Transport(device),
  device,
) {
  use updated <- try(transport.send(device, Stop(current.id)))
  Ok(#(updated, Changed(Playback(..current, phase: Interrupted))))
}

fn record(device: Recorder, command) {
  case command {
    Speak(id, entry) ->
      Ok(Recorder(..device, pending: append(device.pending, [#(id, entry)])))
    Stop(id) ->
      Ok(
        Recorder(filter(device.pending, is_other(_, id)), [id, ..device.stopped]),
      )
  }
}

fn is_other(item: #(Utterance, Entry(ReleasedText)), id: Utterance) -> Bool {
  item.0 != id
}
