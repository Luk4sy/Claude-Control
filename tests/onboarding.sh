#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/onboarding
sed '/^let dockName=/,$d' main.swift >build/onboarding/main.swift
cat >>build/onboarding/main.swift <<'END'
let showName=Notification.Name("preview.show"),dockName=Notification.Name("preview.dock")
let dockTarget:Desktop?=nil
let tmp=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
try fm.createDirectory(at:tmp,withIntermediateDirectories:true)
defer {try? fm.removeItem(at:tmp)}
let cli=CodeSettings(file:tmp.appendingPathComponent("claude/settings.json"),backup:tmp.appendingPathComponent("previous.json"),gateway:local,fallback:"legacy")
try cli.apply(true);try cli.apply(true)
assert(read(cli.file).contains(local))
try cli.apply(false)
assert(!read(cli.file).contains("HTTPS_PROXY"))
let original=#"{"env":{"HTTPS_PROXY":"http://127.0.0.1:8060","KEEP":"yes"},"test":[1,2,3]}"#
try original.write(to:cli.file,atomically:true,encoding:.utf8)
try cli.apply(true);try cli.apply(true)
assert(read(cli.file).contains("KEEP"))
try cli.apply(false)
let result=try JSONSerialization.jsonObject(with:Data(contentsOf:cli.file)) as! NSDictionary
let expected=try JSONSerialization.jsonObject(with:Data(original.utf8)) as! NSDictionary
assert(result==expected)
try "{bad}".write(to:cli.file,atomically:true,encoding:.utf8)
do {try cli.apply(true);fatalError()}catch{}
assert(read(cli.file)=="{bad}")
print("PASS CLI first install, repeat, restore, invalid JSON")
let resources=URL(fileURLWithPath:"build/克学上网 · Claude Control.app/Contents/Resources/Launchers")
var pins:[[String:Any]]=[["existing":true]]
for _ in 0..<2 {
 let links=try Desktop.allCases.map{try Installer.installLauncher($0,from:resources,to:tmp)}
 pins=Installer.pins(links,in:pins)
 assert(pins.count==3 && pins[0]["existing"] as? Bool==true)
}
print("PASS bundled launchers and idempotent Dock entries")
let input="HTTPSEnable : 1\nHTTPSProxy : localhost\nHTTPSPort : "
assert(NetworkProfile.proxyPort(input+"8031")==8031)
assert(NetworkProfile.proxyPort(input+"17897")==nil)
assert(NetworkProfile.proxyPort(input+"99999")==nil)
assert(NetworkProfile.proxyPort("HTTPSEnable : 1\nHTTPSProxy : example.org\nHTTPSPort : 7890")==nil)
assert(NetworkProfile.valid("utun8") && !NetworkProfile.valid("en0"))
print("PASS alternate port, recursive proxy rejected, TUN validation")
END
swiftc -swift-version 5 build/onboarding/main.swift Desktop.swift Dashboard.swift UI/*.swift Setup/*.swift Network/*.swift -o build/onboarding/run
build/onboarding/run
