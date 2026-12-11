/// First wait after a failed cycle, and the cap it doubles up to (FR-013: 2 to 20 seconds).
const backoffFirst = Duration(seconds: 2);
const backoffMax = Duration(seconds: 20);

/// How long to wait before retry number [failures] (0 is the first retry): 2, 4, 8, 16, then 20 seconds.
Duration backoffDelay(int failures) {
  var delay = backoffFirst;
  for (var i = 0; i < failures && delay < backoffMax; i++) {
    delay *= 2;
  }
  return delay > backoffMax ? backoffMax : delay;
}
