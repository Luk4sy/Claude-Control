import SwiftUI
import AppKit

struct Dashboard: View {
    let controller: App
    @ObservedObject var scan:Scan
    @Environment(\.colorScheme) var scheme
    var body: some View {
        VStack(spacing:16){
            Overview(app:controller,scan:controller.scan)
            HStack(spacing:16) {
                TracePanel(app:controller,scan:controller.scan).frame(width:430)
                Activity(app:controller,scan:controller.scan)
            }.frame(height:418)
        }
        .sheet(isPresented:$scan.setup){SetupPanel(app:controller,scan:scan)}
        .sheet(isPresented:$scan.details){PathDetails(scan:scan,monitor:controller.desktop)}
        .padding(20).frame(width:854)
        .background(scheme == .dark ? Color(red:0.105,green:0.095,blue:0.095) : Color(red:0.975,green:0.955,blue:0.935))
    }
}
extension App:NSWindowDelegate {
    @objc func showSetup(){showWindow();if !scan.details {scan.setup=true}}
    @objc func showDetails(){showWindow();if !scan.setup {scan.details=true}}
    @objc func showWindow(){
        desktop.sample()
        if window == nil {
            let w=NSWindow(contentViewController:NSHostingController(rootView:Dashboard(controller:self,scan:scan)))
            w.styleMask=[.titled,.closable,.miniaturizable]
            w.title="克学上网 · Claude Control"
            w.isReleasedWhenClosed=false
            w.delegate=self
            w.collectionBehavior=[.moveToActiveSpace]
            w.setContentSize(NSSize(width:854,height:610))
            w.center()
            window=w
            if read(baseline).isEmpty { DispatchQueue.main.async{ if !self.scan.details { self.scan.setup=true } } }
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps:true)
        window?.deminiaturize(nil)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline:.now()+0.18) { [weak self] in
            guard let w=self?.window, let screen=w.screen ?? NSScreen.main else{return}
            let area=screen.visibleFrame
            if !area.contains(w.frame) {
                w.setFrameOrigin(NSPoint(x:area.midX-w.frame.width/2,y:area.midY-w.frame.height/2))
            }
        }
    }
    func windowWillClose(_ notification:Notification){NSApp.setActivationPolicy(.accessory)}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{
        showWindow();return true
    }
    @objc func requestOpen(_ n:Notification){showWindow()}
}
