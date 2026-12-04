from "asyncStream.nut" import Stream, merge
from "dagor.http" import httpRequest, HTTP_FAILED
from "httpResponse.nut" import httpResponseBody
from "eventbus" import eventbus_subscribe, eventbus_unsubscribe
from "modules" import on_module_unload
from "frp.nut" import WatchedImmediate

let batches = persist("batches", @() {})
let serial = persist("serial", @() { value = 0 })
let registered = persist("registered", @() {})
on_module_unload(function(_) {
  foreach (id, channel in registered)
    eventbus_unsubscribe(id, channel.forward)
  registered.clear()
})

let identity = @(value) value

function httpChannel(stableEventId, rejectOne = identity, resolveOne = identity) {
  if (stableEventId in registered)
    throw $"HTTP channel already registered: {stableEventId}"
  let responses = WatchedImmediate(null)
  function deliver(route, ok, value) {
    let { context, batchId = null } = route
    let batch = batches?[batchId]
    if (batchId != null && batch == null)
      return
    local success = ok
    local result = value
    if (success)
      try {
        result = resolveOne(value)
      } catch (e) {
        success = false
        result = e
      }
    if (!success)
      try {
        result = rejectOne(result)
      } catch (e) {
        result = e
      }
    if (batch == null) {
      responses.set(success ? { ok = true, context, value = result } : { ok = false, context, error = result })
      return
    }
    batch.values[route.index] = result
    if (--batch.remaining > 0 && success)
      return

    batches.$rawdelete(batchId)
    responses.set({ ok = success, context, values = batch.values })
  }

  function receive(response) {
    local body
    try {
      body = httpResponseBody(response)
    } catch (e) {
      deliver(response.context, false, e)
      return
    }
    deliver(response.context, true, body)
  }
  let forward = @(response) registered?[stableEventId]?.receive(response)
  registered[stableEventId] <- { receive, forward }
  eventbus_subscribe(stableEventId, forward)

  function submit(url, method, params, route) {
    try {
      httpRequest({ ...params, url, method, context = route, respEventId = stableEventId, callback = null })
    } catch (e) {
      deliver(route, false, { error = e, status = HTTP_FAILED, http_code = 0, body = null })
    }
  }

  function multiGet(urls, context = null) {
    if (urls.len() == 0) {
      responses.set({ ok = true, context, values = [] })
      return
    }
    let batchId = ++serial.value
    batches[batchId] <- { values = array(urls.len()), remaining = urls.len() }
    foreach (index, url in urls) {
      submit(url, "GET", null, { batchId, index, context })
      if (batchId not in batches)
        break
    }
  }

  return {
    responses
    get = @(url, params = null, context = null) submit(url, "GET", params, { context })
    post = @(url, params = null, context = null) submit(url, "POST", params, { context })
    formPost = @(url, data, context = null) submit(url, "POST", { data }, { context })
    json = @(url, json, context = null) submit(url, "POST", { json }, { context })
    multiGet
  }
}

function connect(scope, nodes, failed) {
  foreach (name, _ in nodes)
    if ($"{scope}.{name}" in registered)
      throw $"HTTP channel already registered: {scope}.{name}"
  let requests = {}
  foreach (name, node in nodes) {
    let channel = httpChannel($"{scope}.{name}", identity, node?.decode ?? identity)
    requests[name] <- @(ctx, url) channel.get(url, null, ctx)
    channel.responses.subscribe_with_nasty_disregard_of_frp_update(@(reply)
      reply.ok ? node.done(reply.context, reply.value) : failed(reply.context, reply.error))
  }
  return requests
}

let graphs = persist("graphs", @() {})
let activeScopes = {}

function connectStreams(scope, stages) {
  if (scope in activeScopes)
    throw $"HTTP stream graph already registered: {scope}"
  let listeners = {}
  let deliver = @(id, ok, value) listeners?[id]?(ok, value)
  let channels = connect(scope, stages.$map(@(_) {
    done = @(id, body) deliver(id, true, body)
  }), @(id, reason) deliver(id, false, reason))

  activeScopes[scope] <- true
  if (scope not in graphs)
    graphs[scope] <- { serial = 0, pending = {} }
  let state = graphs[scope]
  let get = {}
  function bind(stage, url, pendingId = null) {
    let body = Stream(function(next, failed, sub) {
      if (pendingId != null && (pendingId not in state.pending || pendingId in listeners))
        return
      let id = pendingId ?? ++state.serial
      function discard() {
        listeners.$rawdelete(id)
        state.pending.$rawdelete(id)
      }
      let forget = sub.onStop(discard)
      listeners[id] <- function(ok, value) {
        forget()
        discard()
        if (ok)
          next(value)
        else
          failed(value)
      }
      if (pendingId == null) {
        state.pending[id] <- { stage, url }
        channels[stage](id, url)
      }
    })
    return stages[stage](body, url, get)
  }
  foreach (stage, _ in stages)
    get[stage] <- @(url) bind(stage, url)

  function pendingResults() {
    let streams = []
    foreach (id in state.pending.keys()) {
      let { stage, url } = state.pending[id]
      if (stage in stages)
        streams.append(bind(stage, url, id))
      else
        state.pending.$rawdelete(id)
    }
    return merge(streams)
  }
  return { get, pendingResults }
}

return { httpChannel, connect, connectStreams }
