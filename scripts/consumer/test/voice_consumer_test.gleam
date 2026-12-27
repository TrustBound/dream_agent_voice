//// Exercise the installed public voice API without audio or an HTTP server.

import dream_access.{Principal}
import dream_agent/agent.{agent}
import dream_agent/event.{
  Cursor, Entry, EventId, FeedId, create_checked_text, get_text,
}
import dream_agent/identity.{RunId}
import dream_agent_voice.{get_speech}
import dream_agent_voice/playback.{
  Changed, Completed, Heard, Interrupt, Interrupted, Queued, Reconcile,
  Reconnected, Recorder, Stale, Started, Utterance, apply_signal,
  create_recorder, start_playback,
}
import dream_uuid.{namespace_dns, namespace_oid, namespace_url}
import gleam/option.{None, Some}

pub fn main() {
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
