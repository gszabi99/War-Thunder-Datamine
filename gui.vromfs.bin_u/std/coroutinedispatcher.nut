from "dagor.workcycle" import defer, setTimeout
from "modules" import on_module_unload

const JOBS_PER_UPDATE = 256
local queue = []
local head = 0
local current = null
local active = true

on_module_unload(function(_) {
  active = false
  queue.clear()
  head = 0
})

function drain() {
  let limit = head + JOBS_PER_UPDATE
  while (head < queue.len() && head < limit) {
    let job = queue[head]
    queue[head++] = null
    job()
  }
  if (head >= queue.len() - head) {
    queue = queue.slice(head)
    head = 0
  }
  if (head < queue.len())
    defer(drain)
}

function enqueue(fn) {
  if (!active)
    return
  queue.append(fn)
  if (queue.len() == 1)
    defer(drain)
}

class Result {
  waiters = null
  observed = false
  failed = false
  value = null
  owner = null
  childFaults = null

  constructor() {
    this.waiters = []
    this.owner = current?.weakref()
  }

  function markHandled() {
    this.observed = true
    this.owner?.childFaults?.$rawdelete(this)
    this.owner = null
  }
}

let nextStep = {}
function reportLater(result) {
  enqueue(@() defer(function() {
    if (active && !result.observed)
      errorln("Unhandled coroutine error:", result.value)
  }))
}

function settle(result, failed, value) {
  let waiters = result.waiters
  if (waiters == null)
    return
  result.waiters = null
  result.failed = failed
  result.value = value
  foreach (step in waiters)
    enqueue(step)
  if (result.childFaults != null) {
    foreach (child, _ in result.childFaults)
      reportLater(child)
    result.childFaults = null
  }
  if (failed && !result.observed) {
    let owner = result.owner
    if (owner?.waiters != null) {
      if (owner.childFaults == null)
        owner.childFaults = {}
      owner.childFaults[result] <- true
    }
    else
      reportLater(result)
  }
}

function spawn(fn) {
  let result = Result()
  let co = newthread(function() {
    try {
      settle(result, false, fn())
    } catch (e) {
      settle(result, true, e)
    }
  })
  enqueue(function step() {
    current = result
    local request
    try {
      request = co.getstatus() == "idle" ? co.call() : co.wakeup()
    } catch (e) {
      settle(result, true, e)
    }
    current = null
    if (result.waiters == null)
      return
    if (request instanceof Result) {
      request.markHandled()
      if (request.waiters != null) {
        request.waiters.append(callee())
        return
      }
    }
    else if (request != nextStep)
      return
    enqueue(callee())
  })
  return result
}

function waitFor(result) {
  assert(current != null, "waitFor must run inside spawn")
  if (!(result instanceof Result)) {
    suspend(nextStep)
    return result
  }
  suspend(result)
  if (result.failed)
    throw result.value
  return result.value
}

let spawnTask = @(body) spawn(@() body(waitFor))

function fromCallback(register) {
  let result = Result()
  enqueue(function() {
    try {
      register(@(value) settle(result, false, value), @(reason) settle(result, true, reason))
    } catch (e) {
      settle(result, true, e)
    }
  })
  return result
}

let delay = @(seconds) fromCallback(@(resolve, _) setTimeout(seconds, @() resolve(null)))

let onRoot = @(fn) current == null ? fn() : waitFor(fromCallback(@(resolve, _) resolve(fn())))

return { spawn, spawnTask, waitFor, fromCallback, delay, onRoot }
