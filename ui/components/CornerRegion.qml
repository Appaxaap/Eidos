import Quickshell

// A square with a quarter circle cut out, for blurring behind a rounded corner.
Region {
    id: root
    property int size: 0
    property bool centreRight: false   // which side of the square the circle is centred on
    width: size
    height: size
    Region {
        shape: RegionShape.Ellipse
        intersection: Intersection.Subtract
        x: root.centreRight ? root.x : root.x - root.size
        y: root.y
        width: root.size * 2
        height: root.size * 2
    }
}
