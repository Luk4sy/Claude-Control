import Cocoa
import ImageIO

let src=CGImageSourceCreateWithURL(URL(fileURLWithPath:"Assets/Keke.png") as CFURL,nil)!
let sheet=CGImageSourceCreateImageAtIndex(src,0,nil)!
let folder=URL(fileURLWithPath:CommandLine.arguments[1])
let rects=[CGRect(x:14,y:0,width:600,height:625),CGRect(x:635,y:0,width:605,height:623),CGRect(x:10,y:626,width:610,height:628),CGRect(x:626,y:626,width:623,height:628)]
let sprites=rects.map{sheet.cropping(to:$0)!}
for (i,name) in ["happy","inspect","sleep","alert"].enumerated(){
    let rep=NSBitmapImageRep(cgImage:sprites[i])
    try rep.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name+".png"))
}
for base in [16,32,128,256,512] {
    for scale in [1,2] {
        let n=base*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let context=NSGraphicsContext(bitmapImageRep:bitmap)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=context
        let c=context.cgContext
        c.interpolationQuality = .high
        c.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
        let tile=NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:189,yRadius:189)
        func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->NSColor{NSColor(srgbRed:r,green:g,blue:b,alpha:1)}
        c.saveGState()
        c.setShadow(offset:CGSize(width:0,height:-13),blur:26,color:NSColor.black.withAlphaComponent(0.25).cgColor)
        color(0.98,0.65,0.37).setFill();tile.fill()
        c.restoreGState()
        NSGradient(starting:color(1,0.96,0.81),ending:color(1,0.62,0.4))!.draw(in:tile,angle:-80)
        tile.addClip()
        c.setShadow(offset:.init(width:0,height:-6),blur:12,color:color(0.5,0.21,0.09).withAlphaComponent(0.32).cgColor)
        let h:CGFloat = n<64 ? 1020:790
        c.draw(sprites[0],in:CGRect(x:512-h*0.48,y:910-h,width:h*0.96,height:h))
        NSGraphicsContext.restoreGraphicsState()
        let file="build/CC.iconset/icon_\(base)x\(base)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
    }
}
