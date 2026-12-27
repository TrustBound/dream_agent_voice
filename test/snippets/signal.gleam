import dream_agent/error.{type AgentError}
import dream_agent_voice/playback.{
  type Effect, type Playback, type Signal, type Transport, apply_signal,
}
import dream_errors.{type Error}

pub fn observe(
  state: Playback(Int),
  transport: Transport(device),
  device: device,
  signal: Signal(Int),
) -> Result(#(device, Effect(Int)), Error(AgentError)) {
  apply_signal(
    state,
    transport,
    device: device,
    signal: signal,
    later: advanced,
  )
}

fn advanced(previous: Int, current: Int) -> Bool {
  current > previous
}
