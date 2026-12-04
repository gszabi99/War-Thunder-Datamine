class Subscription {
  active = true
  cleanups = null
  constructor() { this.cleanups = {} }

  function onStop(cleanup) {
    let hooks = this.cleanups
    hooks[cleanup] <- true
    return @() hooks.$rawdelete(cleanup)
  }

  function stop() {
    this.active = false
    foreach (cleanup in this.cleanups.keys())
      cleanup()
    this.cleanups.clear()
  }
}

class Stream {
  start = null
  constructor(producer) { this.start = producer }

  function subscribe(next, failed, sub = null) {
    let scope = sub ?? Subscription()
    if (scope.active)
      this.start(@(v) scope.active ? next(v) : null, @(e) scope.active ? failed(e) : null, scope)
    return @() scope.stop()
  }

  function derive(producer) { return this.getclass()(producer) }

  function map(transform) {
    let source = this
    return this.derive(@(next, failed, sub) source.subscribe(function(value) {
      local mapped
      try {
        mapped = transform(value)
      } catch (e) {
        failed(e)
        return
      }
      next(mapped)
    }, failed, sub))
  }

  function mapError(recover) {
    let source = this
    return this.derive(@(next, failed, sub) source.subscribe(next, function(reason) {
      local value
      try {
        value = recover(reason)
      } catch (e) {
        failed(e)
        return
      }
      next(value)
    }, sub))
  }

  function flatMap(transform) {
    let children = this.map(transform)
    return this.derive(@(next, failed, sub) children.subscribe(@(child) child.subscribe(next, failed, sub), failed, sub))
  }

  function flatMapLatest(transform) {
    let source = this
    return this.derive(function(next, failed, sub) {
      local current = null
      sub.onStop(@() current?.stop())
      source.subscribe(function(value) {
        current?.stop()
        let child = Subscription()
        current = child
        local stream
        try {
          stream = transform(value)
        } catch (e) {
          failed(e)
          return
        }
        stream.subscribe(next, failed, child)
      }, failed, sub)
    })
  }
}

function bus() {
  let listeners = {}
  let stream = Stream(function(next, _, sub) {
    listeners[next] <- true
    sub.onStop(@() listeners.$rawdelete(next))
  })
  function emit(value) {
    foreach (send in listeners.keys())
      send(value)
  }
  return { stream, emit }
}

function fromArray(values) {
  return Stream(function(next, _failed, _sub) {
    foreach (value in values)
      next(value)
  })
}
let once = @(value) fromArray([value])

function merge(streams) {
  return Stream(function(next, failed, sub) {
    foreach (stream in streams)
      stream.subscribe(next, failed, sub)
  })
}

return { Stream, bus, fromArray, once, merge }
