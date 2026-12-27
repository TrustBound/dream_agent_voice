//// Prepare speech from an authorized public Dream Agent feed.
//// The application must check the current audience before delivery.
//// A speech candidate does not prove that playback started or finished.

import dream_agent/event.{
  type Entry, type ReleasedText, type Update, CheckedText, Entry,
}
import gleam/option.{type Option, None, Some}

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
