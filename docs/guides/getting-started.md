# Getting started with Dream Agent Voice

[Usage](#usage)

<a id="usage"></a>

## Usage

Keep the event ID, run ID and feed cursor alongside the checked text. The application checks audience access before delivery. Track playback separately. A committed message is no proof that a device played it.

### Select checked speech <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/speech.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_agent/event.{type Entry, type ReleasedText, type Update}
import dream_agent_voice.{get_speech}
import gleam/option.{type Option}

pub fn speech(entry: Entry(Update)) -> Option(Entry(ReleasedText)) {
  get_speech(entry)
}
```
