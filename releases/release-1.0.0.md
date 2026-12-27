# Dream Agent Voice 1.0.0 Release Notes

**Release Date:** Unreleased

## Key Highlights

Select checked speech from an authorized Dream Agent feed without choosing a media transport.

## What's New

Keep the event ID, run ID and feed cursor alongside the checked text. The application checks audience access before delivery. Track playback separately. A committed message is no proof that a device played it.

## Testing

Run `make check` for coverage, public consumer checks and documentation.

### Preview readiness

This development build uses Dream Agent
`09f96e20c268b6daac072d2abab12ed2dde6a913` and its Dream JSON dependency.
The separate consumer must resolve the same graph without Dream Agent HTTP,
a media provider or an audio device. Run the full package check after
changing either lock. Keep the core independent of Voice.

The fixture checks recognized input identity, current transcript access,
checked speech, heard progress, reconnect, interruption and late completion.
Its store and recorder are deterministic. They provide no evidence of
physical playback or production transport behavior.

### Release sequence

1. Before preview, verify the published core, replace development pins
   with tested package ranges, regenerate the locks and rerun registration
   and the downstream consumer. Record the approved preview revision,
   package artifact and clean installation after publication.
2. Exercise the preview in a real harness. Record sanitized versions and
   observations for input order, audience checks, playback position,
   interruption, stale completion, reconnect and independent run status.
   Compare each with the fixture and resolve discrepancies before stable.
3. Review the public interface, dependency graph, documentation and
   downstream installation again. Stable publication needs separate approval.

## Upgrading

### Migration Guide

There is no previous release to migrate from.

## Documentation

[Getting started](../docs/guides/getting-started.md)

## Community

[Contributing](../CONTRIBUTING.md)
