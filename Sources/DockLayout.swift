import AppKit

struct DockLayout {
    let pet:NSRect,pill:NSRect,card:NSRect
    /// Full square in the clipped pet panel's own coordinate system.
    let drawingRect:NSRect
    let side:Side?
    static let cardSize=NSSize(width:294,height:232)
    static let pillSize=NSSize(width:138,height:28)
    init(screen:NSRect,corner:Corner,size:Double,barSize:NSSize=Self.pillSize,
         place:PetPlace?=nil,cornerGap:Double=0,custom:Bool=false) {
        let area=screen
        let edge=place?.side
        let gap=max(0,min(44,cornerGap))
        let half=size/2
        let left=place.map{$0.x<0.5} ?? corner.left
        let top=place.map{$0.y>=0.5} ?? corner.top
        // The idle drawing only occupies 45% of its square horizontally.
        // Let transparent padding go past the bezel without moving a panel onto another screen.
        let bodySpace=(custom ? 0.47:0.252)*size
        let margin=place==nil ? gap : 0.0
        let cx=area.minX+(place?.x ?? (left ? 0:1))*area.width
        let cy=area.minY+(place?.y ?? (top ? 1:0))*area.height
        let lo=area.minX+bodySpace+margin,hi=area.maxX-bodySpace-margin
        let centerX=edge.map{$0 == .left ? area.minX+size*0.004 : area.maxX-size*0.004} ?? min(hi,max(lo,cx))
        let centerY=min(area.maxY-half-margin,max(area.minY+half+margin,cy))
        let full=NSRect(x:round(centerX-half),y:round(centerY-half),width:size,height:size)
        // Keep elbow room for a full animation in every normal position.
        // Only a deliberately peeking pet uses a half-width panel.
        let window=edge == nil ? NSRect(x:min(area.maxX-size,max(area.minX,full.minX)),y:full.minY,width:size,height:size):full.intersection(area)
        self.pet=window
        self.drawingRect=NSRect(x:full.minX-window.minX,y:0,width:size,height:size)
        self.side=edge
        func fit(_ x:Double,_ y:Double,_ size:NSSize) -> NSRect {
            NSRect(x:round(min(max(area.minX,x),area.maxX-size.width)),
                   y:round(min(max(area.minY,y),area.maxY-size.height)),width:size.width,height:size.height)
        }
        let below=window.minY-area.minY >= CompactNotice.maximum.height-2
        // Near the bottom the countdown goes above the head, keeping the feet at the edge.
        let bar=fit(centerX-barSize.width/2,below ? window.minY-barSize.height+2:window.maxY-2,barSize)
        self.pill=bar
        let occupied=window.union(bar)
        let detail=Self.cardSize
        let isRight = area.maxX-occupied.maxX >= detail.width+4
        let isLeft = occupied.minX-area.minX >= detail.width+4
        let right=left ? (isRight || !isLeft):(!isLeft && isRight)
        let dx=right ? occupied.maxX+5 : occupied.minX-5-detail.width
        let dy:Double
        if isLeft || isRight {
            if occupied.minY<=area.minY+1 || occupied.maxY>=area.maxY-1 {
                dy=top ? occupied.maxY-detail.height:occupied.minY
            } else { dy=occupied.midY-detail.height/2 }
        } else {
            dy=top ? occupied.minY-detail.height-3 : occupied.maxY+3
        }
        let panel=fit(dx,dy,detail)
        self.card=panel
    }
    static func nearest(_ p:NSPoint,in rect:NSRect)->Corner {
        if p.y>=rect.midY{return p.x<rect.midX ? .topLeft:.topRight}
        return p.x<rect.midX ? .bottomLeft : .bottomRight
    }
    static func drop(at center:NSPoint,pointer:NSPoint,in rect:NSRect,size:Double,autoEdge:Bool)->PetPlace {
        let x=(center.x-rect.minX)/max(1,rect.width),y=(center.y-rect.minY)/max(1,rect.height)
        let zone=min(28,max(14,size*0.14))
        if autoEdge {
            if pointer.x<=rect.minX+zone || center.x<=rect.minX+0.09*size {return .peek(.left,y:y)}
            if pointer.x>=rect.maxX-zone || center.x>=rect.maxX-0.09*size {return .peek(.right,y:y)}
        }
        return PetPlace(x:x,y:y)
    }
}
extension NSScreen {
    /// Keep a visible Dock and the menu bar clear. Use the physical edge with auto-hide.
    var deskArea:NSRect {
        var safe=visibleFrame
        if safe.minX-frame.minX<5 {let delta=safe.minX-frame.minX;safe.origin.x=frame.minX;safe.size.width+=delta}
        if frame.maxX-safe.maxX<5 {safe.size.width=frame.maxX-safe.minX}
        if safe.minY-frame.minY<5 {let delta=safe.minY-frame.minY;safe.origin.y=frame.minY;safe.size.height+=delta}
        return safe
    }
}
