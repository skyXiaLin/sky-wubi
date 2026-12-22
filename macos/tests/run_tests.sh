#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p build/bin
clang -fobjc-arc -O2 -Wall -Wextra -Werror -Wno-unused-parameter \
    -framework Foundation -I Vendor/dist/include -I Sources Sources/QWEngine.m tests/engine_tests.m \
    -L Vendor/dist/lib -lrime -Wl,-rpath,"$ROOT/Vendor/dist/lib" -o build/bin/engine_tests
TEST_DIR=$(mktemp -d "$ROOT/build/test.XXXXXX")
DATA="${1:-$ROOT/build/data}"
# This sandbox is for the test process; it is NOT an entitlement of the app.
sandbox-exec -p '(version 1)(allow default)(deny network*)' build/bin/engine_tests "$DATA" "$TEST_DIR/engine"
clang -fobjc-arc -O2 -Wall -Wextra -Werror -Wno-unused-parameter \
    -framework Foundation -I Vendor/dist/include -I Sources Sources/QWEngine.m tests/sentence_tests.m \
    -L Vendor/dist/lib -lrime -Wl,-rpath,"$ROOT/Vendor/dist/lib" -o build/bin/sentence_tests
sandbox-exec -p '(version 1)(allow default)(deny network*)' build/bin/sentence_tests "$DATA" "$TEST_DIR/sentence"
clang -fobjc-arc -O2 -Wall -Wextra -Werror -Wno-unused-parameter \
    -framework Foundation -I Vendor/dist/include -I Sources Sources/QWEngine.m tests/mode_tests.m \
    -L Vendor/dist/lib -lrime -Wl,-rpath,"$ROOT/Vendor/dist/lib" -o build/bin/mode_tests
sandbox-exec -p '(version 1)(allow default)(deny network*)' build/bin/mode_tests "$DATA" "$TEST_DIR/modes"
TEST_APP="$TEST_DIR/ControllerTests.app"
mkdir -p "$TEST_APP/Contents/MacOS" "$TEST_APP/Contents/Resources"
cp Resources/SkyWubiLogo.png "$TEST_APP/Contents/Resources/"
cp Resources/Info.plist "$TEST_APP/Contents/Info.plist"
plutil -replace CFBundleExecutable -string ControllerTests "$TEST_APP/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string org.qingwubi.inputmethod.ControllerTests "$TEST_APP/Contents/Info.plist"
clang -fobjc-arc -O2 -Wall -Wextra -Werror -Wno-unused-parameter \
    -framework Cocoa -framework InputMethodKit -framework Carbon \
    -I Vendor/dist/include -I Sources Sources/QWEngine.m Sources/QWCandidatePanel.m Sources/QWInputController.m tests/controller_tests.m \
    -L Vendor/dist/lib -lrime -Wl,-rpath,"$ROOT/Vendor/dist/lib" -o "$TEST_APP/Contents/MacOS/ControllerTests"
"$TEST_APP/Contents/MacOS/ControllerTests" "$DATA" "$TEST_DIR/controller"
clang -fobjc-arc -O2 -Wall -Wextra -Werror -Wno-unused-parameter \
    -framework Cocoa -I Sources Sources/QWCandidatePanel.m tests/panel_tests.m -o "$TEST_DIR/panel_tests"
"$TEST_DIR/panel_tests" "$ROOT/Resources/SkyWubiLogo.png"
