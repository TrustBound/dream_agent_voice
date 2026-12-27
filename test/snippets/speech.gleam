import dream_agent/event.{type Entry, type ReleasedText, type Update}
import dream_agent_voice.{get_speech}
import gleam/option.{type Option}

pub fn speech(entry: Entry(Update)) -> Option(Entry(ReleasedText)) {
  get_speech(entry)
}
