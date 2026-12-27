import dream_agent_voice/playback.{
  type Recorder, type Transport, create_recorder,
}

pub fn adapter() -> Transport(Recorder) {
  create_recorder()
}
