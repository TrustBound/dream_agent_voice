//// Exercise the installed public voice API without audio or an HTTP server.

import dream_access.{Principal}
import dream_agent/agent.{agent}
import dream_agent/event.{
  Cursor, Entry, EventId, FeedId, create_checked_text, get_text,
}
import dream_agent/execution.{
  InputKey, InputSource, create_session_request, set_input, set_readers,
  set_source,
}
import dream_agent/history.{create_denial}
import dream_agent/identity.{RunId, SessionId}
import dream_agent_voice.{
  Links, TranscriptId, Turn, TurnStore, get_speech, load_transcript, save_turn,
}
import dream_agent_voice/playback.{
  Changed, Completed, Heard, Interrupt, Interrupted, Queued, Reconcile,
  Reconnected, Recorder, Stale, Started, Utterance, apply_signal,
  create_recorder, start_playback,
}
import dream_uuid.{namespace_dns, namespace_oid, namespace_url}
import gleam/option.{None, Some}

pub fn main() {
  let assert True =
    check_recognition()
    == Error(create_denial("Readers belong to different organizations"))
  let assert Ok(update) = create_checked_text(agent(name: "speaker"), "Ready")
  let entry =
    Entry(
      Cursor(FeedId(namespace_dns), 1),
      EventId(namespace_oid),
      RunId(namespace_url),
      update,
    )
  let assert Some(speech) = get_speech(entry)
  let assert "Ready" = get_text(speech.payload)
  let transport = create_recorder()
  let id = Utterance(namespace_dns)
  let listener = Principal("reader", "org", [])
  let assert Ok(#(queued, Some(initial))) =
    start_playback(
      entry,
      transport,
      device: Recorder([], []),
      id: id,
      by: listener,
      authorize: check,
    )
  let assert Queued = initial.phase
  let assert None = initial.heard
  let assert Ok(#(device, Changed(active))) =
    apply_signal(
      initial,
      transport,
      device: queued,
      signal: Started(id),
      later: later,
    )
  let assert Ok(#(playing, Changed(progress))) =
    apply_signal(
      active,
      transport,
      device: device,
      signal: Heard(id, 3),
      later: later,
    )
  let assert Ok(#(restored, Reconcile(saved))) =
    apply_signal(
      progress,
      transport,
      device: playing,
      signal: Reconnected,
      later: later,
    )
  let assert True = saved.source.cursor == entry.cursor
  let assert Ok(#(stopped, Changed(final))) =
    apply_signal(
      saved,
      transport,
      device: restored,
      signal: Interrupt(id),
      later: later,
    )
  let assert Interrupted = final.phase
  let assert Some(3) = final.heard
  let assert [] = stopped.pending
  let assert True = stopped.stopped == [id]
  let assert Ok(#(_, Stale)) =
    apply_signal(
      final,
      transport,
      device: stopped,
      signal: Completed(id),
      later: later,
    )
}

fn check(person, entry) {
  let assert Principal("reader", "org", []) = person
  let Entry(_, _, _, text) = entry
  let assert "Ready" = get_text(text)
  Ok(Nil)
}

fn later(previous: Int, current: Int) -> Bool {
  current > previous
}

fn check_recognition() {
  let listener = Principal("reader", "org", [])
  let speaker = Principal("speaker", "org", [])
  let session = SessionId(namespace_dns)
  let source = InputSource("voice", "delivery")
  let key = InputKey("org", session, source)
  let transcript = TranscriptId(namespace_oid)
  let turn = Turn(session, source, "Ready", transcript, None)
  let store = TurnStore(Some("Ready"), accept, read)
  let assert Ok(#(caller, request, links)) =
    save_turn(turn, store, by: speaker, readers: [listener])
  let expected =
    create_session_request(session: session)
    |> set_input("Ready")
    |> set_source(source)
    |> set_readers([listener])
  let assert True =
    #(caller, request, links)
    == #(speaker, expected, Links(key, transcript, None))
  let assert Ok(Some("Ready")) = load_transcript(key, store, by: listener)
  let assert Ok(None) =
    load_transcript(key, TurnStore(..store, store: None), by: listener)
  load_transcript(key, store, by: Principal("reader", "another", []))
}

fn accept(_, caller, request, links) {
  Ok(#(caller, request, links))
}

fn read(payload, key, listener) {
  let assert Principal("reader", "org", []) = listener
  let assert InputKey("org", SessionId(id), InputSource("voice", "delivery")) =
    key
  let assert True = id == namespace_dns
  Ok(payload)
}
