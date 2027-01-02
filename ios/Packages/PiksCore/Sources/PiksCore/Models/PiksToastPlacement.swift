import CoreGraphics

/// Where a toast goes so that it covers no controls.
public enum PiksToastPlacement {
    /// How far the free spot nearest to the top or the bottom of `free` is from that edge, for a toast of this height. `free` is
    /// what the system bars and the keyboard leave of the page, in the same coordinates as the controls.
    public static func distance(
        free: CGRect,
        bars: [CGRect],
        buttons: [CGRect],
        height: CGFloat,
        atTop: Bool
    ) -> CGFloat {
        func edge(clearOf controls: [CGRect]) -> CGFloat {
            var edge = atTop ? free.minY : free.maxY
            // Pages swiped out of sight keep their controls, next to the visible ones
            let onPage = controls.filter { $0.maxX > free.minX && $0.minX < free.maxX }
            for control in onPage.sorted(by: { atTop ? $0.minY < $1.minY : $0.maxY > $1.maxY }) {
                let covered = atTop
                    ? control.maxY > edge && control.minY < edge + height
                    : control.minY < edge && control.maxY > edge - height
                if covered { edge = atTop ? control.maxY : control.minY }
            }
            return edge
        }
        let clearOfBars = edge(clearOf: bars)
        let clearOfAll = edge(clearOf: bars + buttons)
        // Where buttons fill the page, staying near the edge is better than ending up in the middle
        let spot = abs(clearOfAll - clearOfBars) > free.height * 0.4 ? clearOfBars : clearOfAll
        return max(0, atTop ? spot - free.minY : free.maxY - spot)
    }
}
