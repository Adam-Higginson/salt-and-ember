@tool
class_name SeJobs
extends RefCounted
## Work done off the main thread, so the editor never freezes: external
## programs (studio, the story check) and CPU work. At most one job of each
## kind runs at once; a newer request replaces the one queued behind it. The
## [code]done[/code] callable runs on the main thread.

signal started(kind: StringName)
signal finished(kind: StringName)

## How often a running program's pipes are read, in milliseconds.
const PIPE_POLL_MSEC: int = 15
const PIPE_CHUNK: int = 65536


## What a program did.
class Result extends RefCounted:
	## The program's exit code, or -1 if it couldn't be started.
	var exit_code: int = -1
	var output: String = ""
	var errors: String = ""


class Job extends RefCounted:
	var kind: StringName
	var work: Callable
	var done: Callable
	var task_id: int = -1
	var pid: int = 0
	var cancelled: bool = false
	## Shutting down waits for it instead of killing it.
	var finish_first: bool = false


var _running: Dictionary[StringName, Job] = {}
var _queued: Dictionary[StringName, Job] = {}


## Calls [param work] on a worker thread, then [param done] with what it
## returned. [param work] must not touch the scene tree.
func run_task(kind: StringName, work: Callable, done: Callable) -> void:
	var job: Job = Job.new()
	job.kind = kind
	job.work = work
	job.done = done
	_add(job)


## Runs the program [param path] and calls [param done] with a [Result]. With
## [param finish_first] it is never killed: turning the plugin off, or closing
## Godot, waits for it, because stopping it halfway could harm the user's work.
func run_process(kind: StringName, path: String, arguments: PackedStringArray,
		done: Callable, finish_first: bool = false) -> void:
	var job: Job = Job.new()
	job.kind = kind
	job.finish_first = finish_first
	job.work = _run_program.bind(job, path, arguments)
	job.done = done
	_add(job)


func is_busy(kind: StringName) -> bool:
	return _running.has(kind)


## Stops everything: for when the plugin is turned off.
func shutdown() -> void:
	_queued.clear()
	for job: Job in _running.values():
		if job.finish_first:
			# Whoever asked is going away: let it end, and tell no one.
			job.done = Callable()
		else:
			job.cancelled = true
			if job.pid > 0 and OS.is_process_running(job.pid):
				OS.kill(job.pid)
		if job.task_id >= 0:
			WorkerThreadPool.wait_for_task_completion(job.task_id)
			job.task_id = -1
	_running.clear()


func _add(job: Job) -> void:
	if _running.has(job.kind):
		_queued[job.kind] = job
	else:
		_start(job)


func _start(job: Job) -> void:
	_running[job.kind] = job
	job.task_id = WorkerThreadPool.add_task(_work.bind(job), false, "salt_ember %s" % job.kind)
	started.emit(job.kind)


# On a worker thread.
func _work(job: Job) -> void:
	var result: Variant = job.work.call()
	_finish.call_deferred(job, result)


# Back on the main thread.
func _finish(job: Job, result: Variant) -> void:
	if job.task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(job.task_id)
		job.task_id = -1
	if job.cancelled:
		return
	_running.erase(job.kind)
	if job.done.is_valid():
		job.done.call(result)
	finished.emit(job.kind)
	if _queued.has(job.kind) and not _running.has(job.kind):
		var next: Job = _queued[job.kind]
		_queued.erase(job.kind)
		_start(next)


# On a worker thread: reads both pipes as the program writes, so neither fills.
func _run_program(job: Job, path: String, arguments: PackedStringArray) -> Result:
	var result: Result = Result.new()
	var pipes: Dictionary = OS.execute_with_pipe(path, arguments, false)
	if pipes.is_empty():
		result.errors = "Couldn't start %s." % path
		return result
	job.pid = pipes["pid"]
	var output_pipe: FileAccess = pipes["stdio"]
	var error_pipe: FileAccess = pipes["stderr"]
	var output: PackedByteArray = PackedByteArray()
	var errors: PackedByteArray = PackedByteArray()
	while OS.is_process_running(job.pid) and not job.cancelled:
		output.append_array(output_pipe.get_buffer(PIPE_CHUNK))
		errors.append_array(error_pipe.get_buffer(PIPE_CHUNK))
		OS.delay_msec(PIPE_POLL_MSEC)
	_drain(output_pipe, output)
	_drain(error_pipe, errors)
	result.exit_code = OS.get_process_exit_code(job.pid)
	result.output = output.get_string_from_utf8()
	result.errors = errors.get_string_from_utf8()
	return result


func _drain(pipe: FileAccess, into: PackedByteArray) -> void:
	var more: PackedByteArray = pipe.get_buffer(PIPE_CHUNK)
	while not more.is_empty():
		into.append_array(more)
		more = pipe.get_buffer(PIPE_CHUNK)
