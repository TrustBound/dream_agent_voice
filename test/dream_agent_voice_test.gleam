//// Check the public feed boundary without a media device.

import dream_access.{Principal}
import dream_agent/agent.{agent}
import dream_agent/event.{
  Cursor, Entry, EventId, FeedId, RunStarted, create_checked_text, get_text,
}
import dream_agent/execution.{
  InputKey, InputSource, create_session_request, set_input, set_readers,
  set_source,
}
import dream_agent/history.{create_denial}
import dream_agent/identity.{RunId, SessionId}
import dream_agent_voice.{Links, MediaId, TranscriptId, Turn, TurnStore}
import dream_agent_voice/playback_test.{tests}
import dream_test/coverage.{json_path, minimum_percent, show_missing}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/reporters/bdd
import dream_test/runner.{exit_on_failure, results_reporters, run}
import dream_test/unit.{describe, it}
import dream_uuid.{namespace_dns, namespace_oid, namespace_url}
import gleam/list.{append, contains}
import gleam/option.{None, Some}
import snippets/recognition.{listen, recognize}
import snippets/speech.{speech}

pub fn main() {
  runner.new([
    tests(),
    describe("Recognized turns", [
      it("keep an interleaved text input and its voice namesake distinct", fn() {
        // Arrange
        let caller = Principal("a", "org", [])
        let reader = Principal("b", "org", [])
        let turn = spoken()
        let prior = InputKey("org", turn.session, InputSource("text", "same"))
        let key = InputKey("org", turn.session, InputSource("voice", "same"))
        let expected =
          create_session_request(session: turn.session)
          |> set_input("Hello")
          |> set_source(key.source)
          |> set_readers([reader])
        let store = TurnStore([prior], accept, read)
        // Act
        let receipt = recognize(turn, store, caller, [reader])
        // Assert
        receipt
        |> should
        |> be_equal(
          Ok(#(
            [prior, key],
            caller,
            expected,
            Links(
              key,
              TranscriptId(namespace_oid),
              Some(MediaId(namespace_url)),
            ),
          )),
        )
        |> or_fail_with(
          "Keep the session request, links and committed order together",
        )
      }),
      it("refuse foreign recipients before admission", fn() {
        // Arrange
        let store = TurnStore([], accept, read)
        let caller = Principal("a", "org", [])
        // Act
        let refused =
          recognize(spoken(), store, caller, [Principal("b", "elsewhere", [])])
        // Assert
        refused
        |> should
        |> be_equal(
          Error(create_denial("Readers belong to different organizations")),
        )
        |> or_fail_with("Do not admit a foreign reader")
      }),
      it("check a listener against the current source permissions", fn() {
        // Arrange
        let key = InputKey("org", spoken().session, spoken().source)
        let store = TurnStore([key], accept, read)
        // Act
        let result = listen(key, store, Principal("revoked", "org", []))
        // Assert
        result
        |> should
        |> be_equal(Error(create_denial("Revoked")))
        |> or_fail_with("A known key does not confer access")
      }),
      it("refuse an equivalent listener in another organization", fn() {
        // Arrange
        let key = InputKey("org", spoken().session, spoken().source)
        let store = TurnStore([key], accept, read)
        // Act
        let result = listen(key, store, Principal("a", "other", []))
        // Assert
        result
        |> should
        |> be_equal(
          Error(create_denial("Readers belong to different organizations")),
        )
        |> or_fail_with("Scope the read before invoking the store")
      }),
      it("return only the source selected by the store", fn() {
        // Arrange
        let key = InputKey("org", spoken().session, spoken().source)
        let store = TurnStore([key], accept, read)
        // Act
        let result = listen(key, store, Principal("a", "org", []))
        // Assert
        result
        |> should
        |> be_equal(Ok(Some("Hello")))
        |> or_fail_with("Return the authorized transcript")
      }),
    ]),
    describe("Speech candidates", [
      it("preserve the cursor, run and event of checked text", fn() {
        // Arrange
        let assert Ok(update) =
          create_checked_text(agent(name: "reader"), "Ready")
        let entry =
          Entry(
            Cursor(FeedId(namespace_dns), 7),
            EventId(namespace_oid),
            RunId(namespace_url),
            update,
          )
        // Act
        let assert Some(selected) = speech(entry)
        // Assert
        #(
          selected.cursor,
          selected.id,
          selected.run_id,
          get_text(selected.payload),
        )
        |> should
        |> be_equal(#(entry.cursor, entry.id, entry.run_id, "Ready"))
        |> or_fail_with(
          "Speech must retain the complete checked event identity",
        )
      }),
      it("exclude a display label even when it contains the same words", fn() {
        // Arrange
        let entry =
          Entry(
            Cursor(FeedId(namespace_dns), 8),
            EventId(namespace_oid),
            RunId(namespace_url),
            RunStarted("Ready"),
          )
        // Act
        let selected = speech(entry)
        // Assert
        selected
        |> should
        |> be_equal(None)
        |> or_fail_with("Keep lifecycle labels out of speech")
      }),
    ]),
  ])
  |> results_reporters([bdd.new()])
  |> runner.coverage(
    coverage.new()
    |> show_missing()
    |> minimum_percent(100.0)
    |> json_path("build/coverage/coverage.json"),
  )
  |> exit_on_failure()
  |> run()
}

fn spoken() {
  Turn(
    SessionId(namespace_dns),
    InputSource("voice", "same"),
    "Hello",
    TranscriptId(namespace_oid),
    Some(MediaId(namespace_url)),
  )
}

fn accept(previous, caller, request, links) {
  let Links(key, _, _) = links
  Ok(#(append(previous, [key]), caller, request, links))
}

fn read(keys, key, listener) {
  case is_allowed(keys, key, listener) {
    True -> Ok(Some("Hello"))
    False -> Error(create_denial("Revoked"))
  }
}

fn is_allowed(keys, key, listener) -> Bool {
  let Principal(id, _, _) = listener
  id == "a" && contains(keys, key)
}
