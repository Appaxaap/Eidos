import Quickshell

// A full-width bar and the two rounded screen corners under it.
Region {
    id: root
    property bool corners: true
    CornerRegion {
        size: root.corners ? 18 : 0
        y: root.height
        centreRight: true
    }
    CornerRegion {
        size: root.corners ? 18 : 0
        x: root.width - size
        y: root.height
    }
}
