import dream_access.{type Principal}
import dream_agent/error.{type AgentError}
import dream_agent/execution.{type InputKey}
import dream_agent_voice.{type Turn, type TurnStore, load_transcript, save_turn}
import dream_errors.{type Error}
import gleam/option.{type Option}

pub fn recognize(
  turn: Turn,
  store: TurnStore(data, services, receipt),
  caller: Principal,
  readers: List(Principal),
) -> Result(receipt, Error(AgentError)) {
  save_turn(turn, store, by: caller, readers: readers)
}

pub fn listen(
  key: InputKey,
  store: TurnStore(data, services, receipt),
  listener: Principal,
) -> Result(Option(String), Error(AgentError)) {
  load_transcript(key, store, by: listener)
}
