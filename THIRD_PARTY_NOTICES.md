# Third-party notices

Beep Reminder is released under the MIT License (see [LICENSE](LICENSE)). It
includes the following work by others, under their own licenses.

## Beep sound

`assets/sounds/beep_single.wav` and
`android/app/src/main/res/raw/beep_single.wav` are `beep.mp3` from
[Itsycal](https://github.com/sfsam/Itsycal) by Sanjay Madan, converted to
mono 16-bit WAV (iOS notifications cannot play MP3). The file was obtained
through [Calendo](https://github.com/vipinsight/calendo) by Vipin Yadav, which
credits Itsycal. No code from either project is used.

```
The MIT License (MIT)
Copyright (c) 2016 Sanjay Madan

Permission is hereby granted, free of charge, to any person
obtaining a copy of this software and associated documentation
files (the "Software"), to deal in the Software without
restriction, including without limitation the rights to use,
copy, modify, merge, publish, distribute, sublicense, and/or
sell copies of the Software, and to permit persons to whom the
Software is furnished to do so, subject to the following
conditions:

The above copyright notice and this permission notice shall be
included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES
OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
OTHER DEALINGS IN THE SOFTWARE.
```

The other sounds were generated for this project and fall under its license.

## Dart and Flutter packages

| Package | License |
| --- | --- |
| [Flutter](https://github.com/flutter/flutter) | BSD-3-Clause |
| [cupertino_ui](https://pub.dev/packages/cupertino_ui) | BSD-3-Clause |
| [cupertino_icons](https://pub.dev/packages/cupertino_icons) | MIT |
| [flutter_local_notifications](https://pub.dev/packages/flutter_local_notifications) | BSD-3-Clause |
| [flutter_timezone](https://pub.dev/packages/flutter_timezone) | Apache-2.0 |
| [shared_preferences](https://pub.dev/packages/shared_preferences) | BSD-3-Clause |
| [timezone](https://pub.dev/packages/timezone) | BSD-2-Clause |

The app shows the full text of every package license, including indirect ones,
under About > Open Source Licenses.

## Android libraries

Apache License 2.0:
- AndroidX libraries (androidx.*), The Android Open Source Project
- Kotlin standard library, kotlinx.coroutines, kotlinx.serialization and
  JetBrains annotations, JetBrains s.r.o. and contributors
- Gson and Error Prone annotations, Google Inc.
- Guava ListenableFuture, The Guava Authors
- Okio, Square, Inc.
- ReLinker, KeepSafe Software, Inc.
- JSpecify, The JSpecify Authors

BSD 3-Clause:
- Protocol Buffers (inside AndroidX DataStore), Google Inc.
  https://github.com/protocolbuffers/protobuf/blob/main/LICENSE

GNU GPL version 2 with the Classpath Exception:
- desugar_jdk_libs 2.1.4, source and license at
  https://github.com/google/desugar_jdk_libs

The Apache 2.0 text is in
[assets/licenses/android_libraries.txt](assets/licenses/android_libraries.txt).
