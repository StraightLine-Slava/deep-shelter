extends Node

var initialized: bool = false
var session: SessionState = SessionState.new()

func initialize() -> void:
	session = SessionState.new()
	initialized = true

func start_session() -> void:
	if initialized:
		session.start()
		EventBus.publish_session(session.active, session.generation)

func end_session() -> void:
	session.stop()
	EventBus.publish_session(session.active, session.generation)

func _process(delta: float) -> void:
	session.advance(delta)
