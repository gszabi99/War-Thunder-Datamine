from "dagor.http" import httpRequest
from "httpResponse.nut" import httpResponseBody, httpSucceeded, statusText
from "types" import String, Table, Array, Function
from "functools.nut" import *
let { Task } = require("monads.nut")

function mkHttpCallback(resolveFn, rejectFn, url){
  return tryCatch(
    function(response){
      println($"http status for '{url}' = {statusText?[response.status]}")
      resolveFn(httpResponseBody(response))
    },
    rejectFn
  )
}
function httpGet(url, resolveFn, rejectFn=null, params=null){
  assert(url instanceof String, "url should be string")
  assert(resolveFn instanceof Function, "resolveFn should be function that accepts responce body blob object (has 'as_string' method)")
  assert(rejectFn==null || rejectFn instanceof Function, "rejectFn should be null or function that accepts error object that can be string or object with 'status', 'http_code' and 'body' fields, or any other error")
  httpRequest({url, method = "GET", callback = mkHttpCallback(resolveFn, rejectFn, url)}.__update(params ?? {}))
}

function httpPost(url, resolveFn, rejectFn=null, params=null){
  assert(url instanceof String, "url should be string")
  assert(resolveFn instanceof Function, "resolveFn should be function that accepts responce body blob object (has 'as_string' method)")
  assert(rejectFn==null || rejectFn instanceof Function, "rejectFn should be null or function that accepts error object that can be string or object with 'status', 'http_code' and 'body' fields, or any other error")
  httpRequest({ method = "POST", url, callback=mkHttpCallback(resolveFn, rejectFn, url)}.__update(params ?? {}))
}

function httpFormPost(url, data, resolveFn, rejectFn=null) {
  assert(url instanceof String, "url should be string")
  assert(resolveFn instanceof Function, "resolveFn should be function that accepts responce body blob object (has 'as_string' method)")
  assert(rejectFn==null || rejectFn instanceof Function, "rejectFn should be null or function that accepts error object that can be string or object with 'status', 'http_code' and 'body' fields, or any other error")
  assert(data instanceof Table, "data should be object with string keys")
  httpRequest({ method = "POST", url, data, callback=mkHttpCallback(resolveFn, rejectFn, url)})
}

function httpJson(url, json, resolveFn, rejectFn=null){
  assert(url instanceof String, "url should be string")
  assert(resolveFn instanceof Function, "resolveFn should be function that accepts responce body blob object (has 'as_string' method)")
  assert(rejectFn==null || rejectFn instanceof Function, "rejectFn should be null or function that accepts error object that can be string or object with 'status', 'http_code' and 'body' fields, or any other error")
  assert(json instanceof Table || json instanceof String, "'json`' should be object or string")
  httpRequest({ method = "POST", url, json, callback=mkHttpCallback(resolveFn, rejectFn, url)})
}


function getTaskResponseBody(url, response) {
  let { status, http_code, body = null } = response
  let sttxt = statusText?[status]
  println($"http status for '{url}' = {sttxt}")
  if (!httpSucceeded(status, http_code)) {
    let message = $"http error status = {sttxt}, http_code = {http_code}"
    throw(body == null ? message : $"{message}: {body.as_string()}")
  }
  return body
}

function TaskHttpGet(url) {
  return Task(function(rejectFn, resolveFn) {
    println($"http 'get' requested for '{url}'")
    httpRequest({
      url
      method = "GET"
      callback = tryCatch(
        @(response) resolveFn(getTaskResponseBody(url, response)),
        rejectFn
      )
    })
  })
}

let UNRESOLVED = persist("UNRESOLVED", @() {})
let RESOLVED = persist("RESOLVED", @() {})
let REJECTED = persist("REJECTED", @() {})

function TaskHttpMultiGet(urls, rejectOne=@(x) x, resolveOne=@(x) x) {
  assert(urls instanceof Array, @() $"expected urls as 'array' got '{type(urls)}'")
  assert(rejectOne instanceof Function && resolveOne instanceof Function, "incorrect type of arguments")
  return Task(function(rejectFn, resolveFn) {
    let total = urls.len()
    let res = array(total)
    let statuses = array(total, UNRESOLVED)
    local executed = false
    function checkStatus(){
      let rejected = statuses.findindex(@(v) v==REJECTED) != null
      let resolved = !rejected && statuses.filter(@(v) v==RESOLVED).len() == total
      if (resolved && !executed){
        executed = true
        resolveFn(res)
      }
      if (rejected && !executed){
        executed = true
        rejectFn(res)
      }
    }
    foreach (i, u in urls) {
      let id = i
      let url = u
      println($"http requested get for '{url}'")
      httpRequest({
        url
        method = "GET"
        callback = tryCatch(
          function(response){
            res[id] = resolveOne(getTaskResponseBody(url, response))
            statuses[id] = RESOLVED
            checkStatus()
          },
          function(r) {
            res[id] = rejectOne(r)
            statuses[id] = REJECTED
            checkStatus()
          }
        )
      })
    }
    if (total == 0)
      checkStatus()
  })
}

return freeze({
  TaskHttpGet
  TaskHttpMultiGet
  httpGet
  httpPost
  httpJson
  httpFormPost
})
