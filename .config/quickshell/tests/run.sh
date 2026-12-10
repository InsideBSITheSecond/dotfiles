#!/usr/bin/env bash
# Run the QML logic tests. Uses Qt 6's runner explicitly: the qmltestrunner
# on PATH may belong to another Qt and silently run nothing.
cd "$(dirname "$0")" && QT_QPA_PLATFORM=offscreen exec /usr/lib/qt6/bin/qmltestrunner -input . "$@"
