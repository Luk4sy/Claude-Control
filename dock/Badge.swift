import Cocoa
let ws=NSWorkspace.shared
let icon=ws.icon(forFile:CommandLine.arguments[1])
let mascot=NSImage(contentsOfFile:"build/dock/happy.png")!
let folder=CommandLine.arguments[2]
for base in [16,32,128,256,512] {
    for scale in [1,2] {
        let size=base*scale
        let s=CGFloat(size)
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let context=NSGraphicsContext(bitmapImageRep:bitmap)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=context
        context.imageInterpolation = .high
        icon.draw(in:NSRect(x:0,y:0,width:s,height:s))
        let shadow=NSShadow()
        shadow.shadowOffset=NSSize(width:0,height:-0.012*s)
        shadow.shadowBlurRadius=s*0.023
        shadow.shadowColor=NSColor.black.withAlphaComponent(0.38)
        shadow.set()
        mascot.draw(in:NSRect(x:s*0.456,y:s*0.01,width:s*0.54,height:s*0.56))
        NSGraphicsContext.restoreGraphicsState()
        let file="icon_\(base)x\(base)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:folder+"/"+file))
    }
}
