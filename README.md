# Dream Agent Voice

## What is Dream Agent Voice?

Select checked speech from an authorized Dream Agent feed without choosing a media transport.

## Features

Keep the event ID, run ID and feed cursor alongside the checked text. The application checks audience access before delivery. Track playback separately. A committed message is no proof that a device played it.

## A Quick Example

### Select checked speech <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/test/snippets/speech.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a> <a href="https://github.com/TrustBound/dream_agent_voice/blob/1.0.0/docs/guides/getting-started.md#usage"><img align="right" alt="Guide: Getting started with Dream Agent Voice" title="Guide: Getting started with Dream Agent Voice" src="https://img.shields.io/badge/%F0%9F%93%96_read-guide-blue.svg?style=flat-square"></a>

```gleam
import dream_agent/event.{type Entry, type ReleasedText, type Update}
import dream_agent_voice.{get_speech}
import gleam/option.{type Option}

pub fn speech(entry: Entry(Update)) -> Option(Entry(ReleasedText)) {
  get_speech(entry)
}
```

## Installation

This package is under development. Use the integration branch locally and run `gleam deps download` from its root. No Hex release is available yet.

## Guides

[Getting started](docs/guides/getting-started.md)

## Requirements

The Erlang target. CI checks Gleam 1.19.2 and Erlang/OTP 28.

## About Dream

Part of the [Dream](https://github.com/TrustBound/dream) family of packages for Gleam.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
