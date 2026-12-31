#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/ViewerCheck
xcrun swiftc -swift-version 5 -O Shared/FlightRenderer.swift Viewer/FrameExporter.swift Tests/ViewerCheck.swift -o build/ViewerCheck/export
cp Resources/Flight.msl build/ViewerCheck/
build/ViewerCheck/export "$PWD/build/ViewerCheck"
