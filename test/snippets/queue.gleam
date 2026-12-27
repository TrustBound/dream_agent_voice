import dream_access.{type Principal}
import dream_agent/error.{type AgentError}
import dream_agent/event.{type Entry, type ReleasedText, type Update}
import dream_agent_voice/playback.{
  type Playback, type Transport, type Utterance, start_playback,
}
import dream_errors.{type Error}
import gleam/option.{type Option}

pub fn queue(
  entry: Entry(Update),
  transport: Transport(device),
  device: device,
  id: Utterance,
  listener: Principal,
  check: fn(Principal, Entry(ReleasedText)) -> Result(Nil, Error(AgentError)),
) -> Result(#(device, Option(Playback(progress))), Error(AgentError)) {
  start_playback(
    entry,
    transport,
    device: device,
    id: id,
    by: listener,
    authorize: check,
  )
}
