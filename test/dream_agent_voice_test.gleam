//// Check the public feed boundary without a media device.

import dream_agent/agent.{agent}
import dream_agent/event.{
  Cursor, Entry, EventId, FeedId, RunStarted, create_checked_text, get_text,
}
import dream_agent/identity.{RunId}
import dream_test/coverage.{json_path, minimum_percent, show_missing}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/reporters/bdd
import dream_test/runner.{exit_on_failure, results_reporters, run}
import dream_test/unit.{describe, it}
import dream_uuid.{namespace_dns, namespace_oid, namespace_url}
import gleam/option.{None, Some}
import snippets/speech.{speech}

pub fn main() {
  runner.new([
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
