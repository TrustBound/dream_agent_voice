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

## Connect a recognized turn

Use a trusted input namespace and a stable delivery ID. The same delivery
keeps its ID across reconnects. A second utterance has its own ID even if
the recognized words match. Supply separate references for the transcript
and any retained media. The harness decides what to retain.

Call `save_turn` with the authenticated caller and the current readers.
The adapter receives a core text request bound to the existing session,
so the active agent and stored session order apply at submission. Forward
the request and caller through the same execution path as typed messages.
Within that transaction verify the source and current audience, persist
the links under the input key and return the committed receipt. On duplicate
delivery verify the original links and current access before returning it.
Keep the source references separate from removable content.

For `load_transcript`, use the authenticated listener. The store must check
current access to the complete source chain and the original audience in
the query that selects the text. Return absent content after removal.
The package rejects other organizations before calling the adapter.
