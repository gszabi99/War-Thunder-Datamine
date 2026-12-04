from "dagor.http" import HTTP_SUCCESS, HTTP_FAILED, HTTP_ABORTED, HTTP_SHUTDOWN

let statusText = freeze({
  [HTTP_SUCCESS] = "SUCCESS",
  [HTTP_FAILED] = "FAILED",
  [HTTP_ABORTED] = "ABORTED",
  [HTTP_SHUTDOWN] = "SHUTDOWN"
})

let httpSucceeded = @(status, code) status == HTTP_SUCCESS && (code == 0 || (code >= 200 && code < 300))

function httpResponseBody(response) {
  let { status, http_code, body = null } = response
  if (!httpSucceeded(status, http_code))
    throw { error = $"http error status = {statusText?[status]}, http_code = {http_code}", status, http_code, body }
  return body
}

return { httpResponseBody, httpSucceeded, statusText }
