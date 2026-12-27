//// Exercise the installed public voice API without audio or an HTTP server.

import dream_agent/agent.{agent}
import dream_agent/event.{
  Cursor, Entry, EventId, FeedId, create_checked_text, get_text,
}
import dream_agent/identity.{RunId}
import dream_agent_voice.{get_speech}
import dream_uuid.{namespace_dns, namespace_oid, namespace_url}
import gleam/option.{Some}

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
}
