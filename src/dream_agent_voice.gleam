//// Prepare speech from an authorized public Dream Agent feed.
//// The application must check the current audience before delivery.
//// A speech candidate does not prove that playback started or finished.

import dream_access.{type Principal}
import dream_agent/error.{type AgentError}
import dream_agent/event.{
  type Entry, type ReleasedText, type Update, CheckedText, Entry,
}
import dream_agent/execution.{
  type InputKey, type InputSource, type RunRequest, InputKey,
  create_session_request, set_input, set_readers, set_source,
}
import dream_agent/history.{create_denial}
import dream_agent/identity.{type SessionId}
import dream_errors.{type Error}
import dream_uuid.{type Uuid}
import gleam/list.{all}
import gleam/option.{type Option, None, Some}
import gleam/result.{try}

/// A recognized input for an existing session. Use a trusted, stable source
/// for redelivery. Text and retained media have separate content references.
pub type Turn {
  /// References identify removable payloads and grant no access.
  Turn(
    session: SessionId,
    source: InputSource,
    text: String,
    transcript: TranscriptId,
    media: Option(MediaId),
  )
}

/// A reference to recognized text, independent of an audio recording.
pub type TranscriptId {
  /// The harness supplies the storage identity.
  TranscriptId(id: Uuid)
}

/// A reference to retained audio.
pub type MediaId {
  /// The harness supplies the storage identity.
  MediaId(id: Uuid)
}

/// References to commit with a session request. Keep content out of this record.
pub type Links {
  /// The key includes the caller's organization and the original session.
  Links(key: InputKey, transcript: TranscriptId, media: Option(MediaId))
}

/// A trusted bridge to the harness's session store.
pub type TurnStore(store, services, receipt) {
  /// Accept through the same transaction and ordering as text. Check the current
  /// caller and every reader, verify source ownership and commit links with the
  /// input. On redelivery recheck access before returning the original receipt.
  /// Read must check the current listener against the stored audience and
  /// source permissions in one scoped query, including after revocation.
  TurnStore(
    store: store,
    accept: fn(store, Principal, RunRequest(services, String, String), Links) ->
      Result(receipt, Error(AgentError)),
    read: fn(store, InputKey, Principal) ->
      Result(Option(String), Error(AgentError)),
  )
}

/// Select only checked text and preserve the original event, run and cursor.
/// Keep the resulting value within the authorized audience.
///
/// ### Select checked speech <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/speech.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_agent/event.{type Entry, type ReleasedText, type Update}
/// import dream_agent_voice.{get_speech}
/// import gleam/option.{type Option}
///
/// pub fn speech(entry: Entry(Update)) -> Option(Entry(ReleasedText)) {
///   get_speech(entry)
/// }
/// ```
pub fn get_speech(entry: Entry(Update)) -> Option(Entry(ReleasedText)) {
  case entry.payload {
    CheckedText(text) -> Some(Entry(entry.cursor, entry.id, entry.run_id, text))
    _ -> None
  }
}

/// Submit recognized speech through the active session binding. The store
/// applies the session's persisted order and returns its committed receipt.
///
/// ### Submit speech and check a listener <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/recognition.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_access.{type Principal}
/// import dream_agent/error.{type AgentError}
/// import dream_agent/execution.{type InputKey}
/// import dream_agent_voice.{type Turn, type TurnStore, load_transcript, save_turn}
/// import dream_errors.{type Error}
/// import gleam/option.{type Option}
///
/// pub fn recognize(
///   turn: Turn,
///   store: TurnStore(data, services, receipt),
///   caller: Principal,
///   readers: List(Principal),
/// ) -> Result(receipt, Error(AgentError)) {
///   save_turn(turn, store, by: caller, readers: readers)
/// }
///
/// pub fn listen(
///   key: InputKey,
///   store: TurnStore(data, services, receipt),
///   listener: Principal,
/// ) -> Result(Option(String), Error(AgentError)) {
///   load_transcript(key, store, by: listener)
/// }
/// ```
pub fn save_turn(
  turn: Turn,
  commands: TurnStore(store, services, receipt),
  by caller: Principal,
  readers readers: List(Principal),
) -> Result(receipt, Error(AgentError)) {
  use Nil <- try(require_members(readers, caller.organization))
  let key = InputKey(caller.organization, turn.session, turn.source)
  let request =
    create_session_request(session: turn.session)
    |> set_input(turn.text)
    |> set_source(turn.source)
    |> set_readers(readers)
  commands.accept(
    commands.store,
    caller,
    request,
    Links(key, turn.transcript, turn.media),
  )
}

/// Load recognized text with a fresh listener check. An input key alone
/// never grants access to a transcript.
///
/// ### Submit speech and check a listener <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/recognition.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>
///
/// ```gleam
/// import dream_access.{type Principal}
/// import dream_agent/error.{type AgentError}
/// import dream_agent/execution.{type InputKey}
/// import dream_agent_voice.{type Turn, type TurnStore, load_transcript, save_turn}
/// import dream_errors.{type Error}
/// import gleam/option.{type Option}
///
/// pub fn recognize(
///   turn: Turn,
///   store: TurnStore(data, services, receipt),
///   caller: Principal,
///   readers: List(Principal),
/// ) -> Result(receipt, Error(AgentError)) {
///   save_turn(turn, store, by: caller, readers: readers)
/// }
///
/// pub fn listen(
///   key: InputKey,
///   store: TurnStore(data, services, receipt),
///   listener: Principal,
/// ) -> Result(Option(String), Error(AgentError)) {
///   load_transcript(key, store, by: listener)
/// }
/// ```
pub fn load_transcript(
  key: InputKey,
  commands: TurnStore(store, services, receipt),
  by listener: Principal,
) -> Result(Option(String), Error(AgentError)) {
  use Nil <- try(require_members([listener], key.organization))
  commands.read(commands.store, key, listener)
}

fn require_members(
  readers: List(Principal),
  organization: String,
) -> Result(Nil, Error(AgentError)) {
  case all(readers, is_member(_, organization)) {
    True -> Ok(Nil)
    False -> Error(create_denial("Readers belong to different organizations"))
  }
}

fn is_member(person: Principal, organization: String) -> Bool {
  person.organization == organization
}
