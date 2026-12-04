from "dagor.http" import httpRequest
from "httpResponse.nut" import httpResponseBody
from "coroutineDispatcher.nut" import spawn, waitFor, fromCallback, onRoot

function request(params) {
  let response = waitFor(fromCallback(@(resolve, _) httpRequest({ ...params, callback = resolve })))
  return httpResponseBody(response)
}

let httpGet = @(url: string, params = null) request({ ...params, url, method = "GET" })
let httpPost = @(url: string, params = null) request({ ...params, url, method = "POST" })
let httpFormPost = @(url, data: table) httpPost(url, { data })
let httpJson = @(url, json: table|string) httpPost(url, { json })

function httpMultiGet(urls: array, rejectOne = @(e) e, resolveOne = @(v) v) {
  let results = array(urls.len())
  if (results.len() == 0)
    return results
  return waitFor(fromCallback(function(resolve, reject) {
    local remaining = results.len()
    foreach (i, url in urls) {
      spawn(function() {
        try {
          let body = httpGet(url)
          results[i] = onRoot(@() resolveOne(body))
        } catch (e) {
          try {
            results[i] = onRoot(@() rejectOne(e))
          } catch (mapError) {
            results[i] = mapError
          }
          reject(results.slice())
          return
        }
        if (--remaining == 0)
          resolve(results)
      })
    }
  }))
}

return { httpGet, httpPost, httpFormPost, httpJson, httpMultiGet }
