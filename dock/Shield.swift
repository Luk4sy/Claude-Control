import Cocoa
for base in [16,32,128,256,512] {
    for scale in [1,2] {
        let n=base*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let context=NSGraphicsContext(bitmapImageRep:bitmap)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=context
        let c=context.cgContext
        c.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
        let tile=NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:189,yRadius:189)
        func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->NSColor{NSColor(srgbRed:r,green:g,blue:b,alpha:1)}
        c.saveGState()
        c.setShadow(offset:CGSize(width:0,height:-13),blur:26,color:NSColor.black.withAlphaComponent(0.28).cgColor)
        color(0.81,0.31,0.17).setFill();tile.fill()
        c.restoreGState()
        NSGradient(starting:color(1,0.63,0.39),ending:color(0.79,0.27,0.14))!.draw(in:tile,angle:-65)
        let p=NSBezierPath()
        p.move(to:.init(x:512,y:834))
        p.curve(to:.init(x:798,y:742),controlPoint1:.init(x:640,y:775),controlPoint2:.init(x:680,y:772))
        p.line(to:.init(x:798,y:550))
        p.curve(to:.init(x:512,y:187),controlPoint1:.init(x:798,y:364),controlPoint2:.init(x:670,y:250))
        p.curve(to:.init(x:226,y:550),controlPoint1:.init(x:354,y:250),controlPoint2:.init(x:226,y:364))
        p.line(to:.init(x:226,y:742))
        p.curve(to:.init(x:512,y:834),controlPoint1:.init(x:344,y:772),controlPoint2:.init(x:384,y:775))
        p.close()
        c.saveGState()
        c.setShadow(offset:.init(width:0,height:-10),blur:20,color:color(0.67,0.19,0.08).withAlphaComponent(0.35).cgColor)
        let ivory=color(1,0.974,0.92)
        ivory.setFill();p.fill();c.restoreGState()
        ivory.setStroke();p.lineWidth=21;p.lineJoinStyle = .round;p.stroke()
        c.translateBy(x:512,y:539)
        color(0.86,0.34,0.17).setStroke()
        for _ in 0..<3 {
            let ring=NSBezierPath(ovalIn:NSRect(x:-219,y:-79,width:438,height:158))
            ring.lineWidth=n<=32 ? 31:24;ring.stroke()
            c.rotate(by:.pi/3)
        }
        color(0.85,0.28,0.12).setFill()
        NSBezierPath(ovalIn:NSRect(x:-36,y:-36,width:72,height:72)).fill()
        NSGraphicsContext.restoreGraphicsState()
        let file="build/CC.iconset/icon_\(base)x\(base)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
    }
}
