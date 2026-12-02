# The camera is ours, and the viewfinder judges with the same score

拍棋盘 opens a camera built here on AVFoundation, not `UIImagePickerController` and not
VisionKit's document scanner. It opens on the ultra-wide lens, autofocus is set for a close
subject and can be aimed by tapping, the shutter fires only when a thumb presses it, and a box
is drawn live around the board it sees. How a photograph is *read* does not change: the picture
goes into the same pipeline as one picked from the album.

The document scanner, `VNDocumentCameraViewController`, was built in and taken out again. Its
API is a delegate and an `isSupported` flag: no choice of lens, no touch of focus, no way to stop
it firing by itself. A board is looked at from twenty centimetres, inside the wide lens's minimum
focus distance; the lens hunts, and an automatic shutter waits for a steadiness it never reaches.

Its strengths, straightening and crop, this app already does and judges itself (ADR 0007). Its
one new idea, the live box, is kept and re-implemented: candidates from Vision, ranked by the
product of the pipeline's two measures, accepted on the checker score, the recogniser's own gate,
a contrast ratio that means the same at viewfinder resolution as at reading resolution. The
coordinate descent is left out: it costs seconds for corner accuracy a moving preview cannot show.

## Consequences

- Permission, session lifetime, rotation and capture are ours to get right.
- 微距 is the default; the toggle offers 标准 for a whole board from across a table. Both are the
  virtual back camera at a different zoom factor, free to switch lenses when focus demands it.
  A phone with a single wide lens has no 微距, and the toggle is not shown.
- The box is guidance, not a decision: the photograph is searched again at full size, so a frame
  where no box appeared can still be read.
- Frames are scored small, and one arriving while the last is still looked at is dropped, not
  queued; the layer eases between answers so the box does not snap.
- Nothing is auto-captured, ever.
- The Simulator has no back camera, so 拍棋盘 opens on a sentence saying so.
