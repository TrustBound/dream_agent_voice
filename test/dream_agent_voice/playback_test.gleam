//// Replay every device signal without a network, clock or audio device.

import dream_access.{Principal}
import dream_agent/agent.{agent}
import dream_agent/event.{
  Cursor, Entry, EventId, FeedId, RunStarted, create_checked_text,
}
import dream_agent/execution.{InputKey, InputSource}
import dream_agent/history.{create_denial}
import dream_agent/identity.{RunId, SessionId}
import dream_agent/outcome.{Completed as Done, Finished, TextOutput}
import dream_agent_voice.{Links, TranscriptId, Turn, TurnStore}
import dream_agent_voice/playback.{
  Changed, Completed, Heard, Input, Interrupt, Interrupted, Played, Playing,
  Queued, Recognized, Reconcile, Reconnected, Recorder, Stale, Started,
  Transport, Utterance,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import dream_uuid.{namespace_dns, namespace_oid, namespace_url, namespace_x500}
import gleam/list.{append, map}
import gleam/option.{None, Some}
import snippets/queue.{queue}
import snippets/recognition.{recognize}
import snippets/recorder.{adapter}
import snippets/signal.{observe}

pub fn tests() -> TestSuite {
  describe("Voice transport", [
    it("keep heard progress separate from checked text and feed position", fn() {
      // Arrange
      let entry = checked()
      // Act
      let assert Ok(#(device, Some(state))) =
        queue(entry, adapter(), Recorder([], []), first(), listener(), allow)
      // Assert
      #(state.phase, state.source.cursor, state.heard, device.stopped)
      |> should
      |> be_equal(#(Queued, entry.cursor, None, []))
      |> or_fail_with("A committed event is not playback evidence")
    }),
    it("reject a revoked listener before synthesis", fn() {
      // Arrange
      let device = Transport(unreachable)
      // Act
      let denied = queue(checked(), device, Nil, first(), listener(), deny)
      // Assert
      denied
      |> should
      |> be_equal(Error(create_denial("Revoked")))
      |> or_fail_with("Never send revoked text to the device")
    }),
    it("omit lifecycle events without consulting the synthesizer", fn() {
      // Arrange
      let entry = Entry(..checked(), payload: RunStarted("private"))
      // Act
      let skipped =
        queue(entry, Transport(unreachable), Nil, first(), listener(), deny)
      // Assert
      skipped
      |> should
      |> be_equal(Ok(#(Nil, None)))
      |> or_fail_with("Only speak checked text")
    }),
    it("invalidate all matching queued parts and preserve other speech", fn() {
      // Arrange
      let #(device, state) = queued()
      let assert [#(_, entry)] = device.pending
      let other = #(second(), entry)
      let mixed = Recorder([#(first(), entry), other, #(first(), entry)], [])
      // Act
      let assert Ok(#(stopped, Changed(current))) =
        observe(state, adapter(), mixed, Interrupt(first()))
      // Assert
      #(stopped, current.phase)
      |> should
      |> be_equal(#(Recorder([other], [first()]), Interrupted))
      |> or_fail_with("Stop only the addressed utterance")
    }),
    it("ignore stale device events during replacement speech", fn() {
      // Arrange
      let #(device, state) = playing()
      let late = [
        Started(second()),
        Heard(second(), 8),
        Completed(second()),
        Interrupt(second()),
        Started(first()),
      ]
      // Act
      let outcomes =
        map(late, fn(signal) { observe(state, adapter(), device, signal) })
      // Assert
      outcomes
      |> should
      |> be_equal(map(late, fn(_) { Ok(#(device, Stale)) }))
      |> or_fail_with("Old callbacks cannot change the replacement or device")
    }),
    it("advance only on later evidence and keep the terminal observation", fn() {
      // Arrange
      let #(device, state) = playing()
      let assert Ok(#(_, Changed(one))) =
        observe(state, adapter(), device, Heard(first(), 2))
      let assert Ok(#(_, Changed(two))) =
        observe(one, adapter(), device, Heard(first(), 6))
      // Act
      let assert Ok(#(_, Stale)) =
        observe(two, adapter(), device, Heard(first(), 3))
      let assert Ok(#(_, Changed(done))) =
        observe(two, adapter(), device, Completed(first()))
      let assert Ok(#(_, stop)) =
        observe(done, adapter(), device, Interrupt(first()))
      // Assert
      #(done.phase, done.heard, stop)
      |> should
      |> be_equal(#(Played, Some(6), Stale))
      |> or_fail_with("Late progress cannot rewind the position")
    }),
    it("preserve the checkpoint when stopping the device fails", fn() {
      // Arrange
      let #(device, state) = playing()
      // Act
      let result =
        observe(state, Transport(offline), device, Interrupt(first()))
      // Assert
      result
      |> should
      |> be_equal(Error(create_denial("Offline")))
      |> or_fail_with("Do not claim a stop without evidence")
    }),
    it(
      "restore pending speech and accept a new turn without cancelling execution",
      fn() {
        // Arrange
        let #(device, state) = playing()
        let execution = Finished(Done(TextOutput("committed")))
        let assert Ok(#(_, Changed(progress))) =
          observe(state, adapter(), device, Heard(first(), 4))
        let assert Ok(#(restored, Reconcile(saved))) =
          observe(progress, adapter(), device, Reconnected)
        let assert Ok(#(stopped, Changed(interrupted))) =
          observe(saved, adapter(), restored, Interrupt(first()))
        let turn =
          Turn(
            SessionId(namespace_dns),
            InputSource("voice", "next"),
            "Next",
            TranscriptId(namespace_x500),
            None,
          )
        let prior =
          InputKey("org", turn.session, InputSource("text", "earlier"))
        let store = TurnStore(#([prior], execution), accept, read)
        // Act
        let assert Ok(#(_, Input(next))) =
          observe(interrupted, adapter(), stopped, Recognized(turn))
        let assert Ok(#(inputs, after)) = recognize(next, store, listener(), [])
        let assert Ok(#(replacement, Some(active))) =
          queue(checked(), adapter(), stopped, second(), listener(), allow)
        let assert Ok(#(_, Changed(started))) =
          observe(active, adapter(), replacement, Started(second()))
        let assert Ok(#(_, late)) =
          observe(started, adapter(), replacement, Completed(first()))
        // Assert
        #(
          saved.source.cursor,
          interrupted.heard,
          inputs,
          after,
          started.phase,
          started.heard,
          late,
        )
        |> should
        |> be_equal(#(
          state.source.cursor,
          Some(4),
          [prior, InputKey("org", turn.session, turn.source)],
          execution,
          Playing,
          None,
          Stale,
        ))
        |> or_fail_with(
          "Reconnect must preserve source order, heard progress and committed effects",
        )
      },
    ),
  ])
}

fn first() {
  Utterance(namespace_oid)
}

fn second() {
  Utterance(namespace_url)
}

fn listener() {
  Principal("member", "org", [])
}

fn allow(person, _entry) {
  let assert True = person == listener()
  Ok(Nil)
}

fn deny(_person, _entry) {
  Error(create_denial("Revoked"))
}

fn unreachable(_device, _command) {
  panic as "Unauthorized transport invocation"
}

fn offline(_device, _command) {
  Error(create_denial("Offline"))
}

fn checked() {
  let assert Ok(update) = create_checked_text(agent(name: "speaker"), "Ready")
  Entry(
    Cursor(FeedId(namespace_dns), 7),
    EventId(namespace_oid),
    RunId(namespace_url),
    update,
  )
}

fn queued() {
  let assert Ok(#(device, Some(state))) =
    queue(checked(), adapter(), Recorder([], []), first(), listener(), allow)
  #(device, state)
}

fn playing() {
  let #(device, state) = queued()
  let assert Ok(#(_, Changed(started))) =
    observe(state, adapter(), device, Started(first()))
  #(device, started)
}

fn accept(store, _caller, _request, links) {
  let #(prior, execution) = store
  let Links(key, _, _) = links
  Ok(#(append(prior, [key]), execution))
}

fn read(_store, _key, _listener) {
  Ok(None)
}
