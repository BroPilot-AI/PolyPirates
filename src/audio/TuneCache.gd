extends RefCounted
## Composes tunes on a worker thread, because one takes about a second. Call
## finish() before the owner goes away.

var _tunes: Dictionary = {}
var _jobs: Dictionary = {}


## Returns the tune, or null while it is still being composed: ask again later.
func fetch(key: StringName, compose: Callable) -> AudioStream:
	if _tunes.has(key):
		return _tunes[key]
	if not _jobs.has(key):
		var result: Array[AudioStream] = []
		var id := WorkerThreadPool.add_task(func() -> void: result.append(compose.call()))
		_jobs[key] = {"id": id, "result": result}
		return null
	var job: Dictionary = _jobs[key]
	if not WorkerThreadPool.is_task_completed(job.id):
		return null
	WorkerThreadPool.wait_for_task_completion(job.id)
	_jobs.erase(key)
	_tunes[key] = job.result[0]
	return _tunes[key]


func finish() -> void:
	for job: Dictionary in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.id)
	_jobs.clear()
