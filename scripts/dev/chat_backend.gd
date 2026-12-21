class_name ChatBackend
extends RefCounted
## Where DevChat messages go. Swap the backend to change how chat works,
## e.g. a future backend that calls the Claude API for live answers.

## Sends one message. Returns a short status line to show in the chat.
func send(_message: String, _context: Dictionary, _screenshot: Image) -> String:
	return "Not sent: no backend."
