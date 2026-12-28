mkdir -p build/visual build/CC.iconset
swift dock/Icon.swift build/visual
set -e
sed '/^let showName=/,$d' main.swift >build/visual/main.swift
cat >>build/visual/main.swift <<'END'
let showName=Notification.Name("local.preview")
let app=NSApplication.shared
let a=App()
a.online=true;a.ready=true
let scan=a.scan
var c=Check()
let r=c.sample(true){_,_ in}
assert(r.count==5);print(c.issue,r.values.map{$0.ms})
let small=c.sample(false){_,_ in}
assert(small.count==3)
scan.finish(r);scan.finish(small)
assert(scan.readings.count==5)
a.check=c
a.desktop.states=Dictionary(uniqueKeysWithValues:Desktop.allCases.map{($0,$0.snapshot())})
scan.update(a,true)
scan.allowed=true;scan.gateway="本地网关已放行"
let vc=NSHostingController(rootView:Dashboard(controller:a,scan:scan))
let win=NSWindow(contentViewController:vc)
func shot(_ name:String){
 RunLoop.main.run(until:Date().addingTimeInterval(0.2))
 let v=vc.view;v.layoutSubtreeIfNeeded()
 print(name,v.bounds)
 let rep=v.bitmapImageRepForCachingDisplay(in:v.bounds)!
 v.cacheDisplay(in:v.bounds,to:rep)
 try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/visual/"+name+".png"))
}
let setup=NSHostingController(rootView:SetupPanel(app:a,scan:scan))
let setupWindow=NSWindow(contentViewController:setup)
RunLoop.main.run(until:Date().addingTimeInterval(0.25))
let view=setup.view
let image=view.bitmapImageRepForCachingDisplay(in:view.bounds)!
view.cacheDisplay(in:view.bounds,to:image)
try! image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/visual/setup.png"))
shot("ready");scan.checkingFull=true;shot("inspect");scan.checkingFull=false;scan.manualPass+=1;RunLoop.main.run(until:Date().addingTimeInterval(1.4));shot("replay");RunLoop.main.run(until:Date().addingTimeInterval(3.6))
scan.allowed=false;scan.gateway="TUN 路由偏离预期";scan.readings[.v6]=Reading(phase:.fail,value:"en0",time:"10:22:34",ms:16);scan.readings[.dns]=Reading(phase:.skipped,value:"前置检查未通过");scan.readings[.exitIP]=scan.readings[.dns]
win.appearance=NSAppearance(named:.darkAqua)
shot("failure")
scan.reset();scan.gateway="已手动锁定";scan.locked=true
shot("locked")
END
swiftc -swift-version 5 build/visual/main.swift Dashboard.swift Desktop.swift UI/*.swift Setup/*.swift -o build/visual/test
build/visual/test
for f in ready inspect replay failure locked;do sips -Z 850 "build/visual/$f.png" --out "build/visual/$f-small.png" >/dev/null;done
