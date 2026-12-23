# make.sh NAME CORE [new]: builds main.swift against the AmikaCore folder CORE, in ./NAME. "new" for a core that has the bend driver.
set -e; here=$(cd "$(dirname "$0")" && pwd); core=$(cd "$2" && pwd)
mkdir -p "$1/Sources/drawn"; cp "$here/main.swift" "$1/Sources/drawn/"; cd "$1"
flag=""; [ "$3" = new ] && flag=', swiftSettings: [.define("NEW")]'
cat > Package.swift <<P
// swift-tools-version: 6.2
import PackageDescription
let package = Package(name: "drawn", platforms: [.macOS("15.0")], dependencies: [.package(path: "$core")],
  targets: [.executableTarget(name: "drawn", dependencies: [.product(name: "AmikaCore", package: "AmikaCore")]$flag)])
P
swift build -c release
