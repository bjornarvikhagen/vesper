// Run from the project directory with swift Tests/MakeIcon.swift.
import CoreGraphics
import ImageIO
import Foundation
import UniformTypeIdentifiers

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ red: CGFloat,_ green: CGFloat,_ blue: CGFloat,_ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace:space,components:[red,green,blue,alpha])!
}

func icon(_ size: Int) -> CGImage {
    let canvas = CGContext(data:nil, width:size, height:size, bitsPerComponent:8,
                           bytesPerRow:0, space:space, bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    canvas.scaleBy(x:CGFloat(size)/1024,y:CGFloat(size)/1024)
    let tile = CGPath(roundedRect:CGRect(x:100,y:100,width:824,height:824),
                      cornerWidth:190,cornerHeight:190,transform:nil)
    canvas.setShadow(offset:CGSize(width:0,height:-9),blur:16,color:color(0,0,0,0.32))
    canvas.addPath(tile)
    canvas.fillPath()
    canvas.setShadow(offset:.zero,blur:0,color:nil)
    canvas.addPath(tile)
    canvas.clip()
    let background = CGGradient(colorsSpace: space,colors:[
        color(0.58,0.49,0.64),color(0.26,0.21,0.34),color(0.12,0.11,0.19)
    ] as CFArray,locations:[0,0.56,1])!
    canvas.drawLinearGradient(background,start:CGPoint(x:340,y:925),end:CGPoint(x:620,y:100),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
    for i in 0...90 {
        let t=CGFloat(i)
        canvas.move(to:CGPoint(x:50,y:385-t))
        canvas.addCurve(to:CGPoint(x:975,y:528+t),control1:CGPoint(x:635,y:90+t),control2:CGPoint(x:598,y:751-t))
        canvas.setStrokeColor(color(0.87,0.82,1,i==0 ? 0.75 : 0.08*(1-t/91)))
        canvas.setLineWidth(3)
        canvas.strokePath()
    }
    let pad = CGMutablePath()
    pad.move(to:CGPoint(x:250,y:431))
    pad.addLine(to:CGPoint(x:295,y:622))
    pad.addCurve(to:CGPoint(x:451,y:660),control1:CGPoint(x:313,y:706),control2:CGPoint(x:402,y:719))
    pad.addLine(to:CGPoint(x:573,y:660))
    pad.addCurve(to:CGPoint(x:729,y:622),control1:CGPoint(x:622,y:719),control2:CGPoint(x:711,y:706))
    pad.addLine(to:CGPoint(x:774,y:431))
    pad.addCurve(to:CGPoint(x:661,y:397),control1:CGPoint(x:791,y:357),control2:CGPoint(x:694,y:333))
    pad.addLine(to:CGPoint(x:620,y:478))
    pad.addLine(to:CGPoint(x:404,y:478))
    pad.addLine(to:CGPoint(x:363,y:397))
    pad.addCurve(to:CGPoint(x:250,y:431),control1:CGPoint(x:330,y:333),control2:CGPoint(x:233,y:357))
    canvas.setShadow(offset:.zero,blur:45,color:color(0.8,0.73,1))
    canvas.setFillColor(color(1,1,1))
    canvas.addPath(pad)
    canvas.fillPath()
    canvas.addPath(pad)
    canvas.clip()
    let gradient = CGGradient(colorsSpace:space,colors:[color(1,1,1),color(0.83,0.79,1),color(1,1,1)] as CFArray,locations:[0,0.45,1])!
    canvas.drawLinearGradient(gradient,start:CGPoint(x:490,y:685),end:CGPoint(x:540,y:365),options:[])
    return canvas.makeImage()!
}

func chunk(_ tag: String, _ bytes: Data) -> Data {
    var size = UInt32(bytes.count + 8).bigEndian
    return Data(tag.utf8) + Data(bytes:&size,count:4) + bytes
}
var body = Data()
for (key,size) in [("icp4",16),("icp5",32),("icp6",64),("ic07",128),("ic08",256),
                   ("ic09",512),("ic10",1024),("ic11",32),("ic12",64),("ic13",256),("ic14",512)] {
    let data = NSMutableData()
    let dest = CGImageDestinationCreateWithData(data,UTType.png.identifier as CFString,1,nil)!
    CGImageDestinationAddImage(dest,icon(size),nil)
    precondition(CGImageDestinationFinalize(dest))
    body.append(chunk(key,data as Data))
}
try chunk("icns",body).write(to:URL(fileURLWithPath:"Crosswall.icns"))
