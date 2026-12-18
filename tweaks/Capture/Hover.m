#import "Session.h"

// Finds the element under a point the way Arc's Capture did: media as it is, text up to the block that holds it, and a
// wrapper drawn the same size as its child as one element. Fractions of the visible viewport, so zoom doesn't matter.
static NSString *DPCapHoverScript(CGFloat fx, CGFloat fy) {
    return [NSString stringWithFormat:@"(() => {"
        "const vv = window.visualViewport || {offsetLeft: 0, offsetTop: 0, width: innerWidth, height: innerHeight, scale: 1};"
        "const x = vv.offsetLeft + %f * vv.width, y = vv.offsetTop + %f * vv.height, area = vv.width * vv.height;"
        "const media = /^(img|video|canvas|svg|picture|iframe|embed|object)$/i;"
        "const box = e => e.getBoundingClientRect();"
        "const tiny = r => r.width < 24 || r.height < 16;"
        "const inline = e => { const d = getComputedStyle(e).display; return d === 'inline' || d === 'contents'; };"
        "const root = n => !n || n === document.body || n === document.documentElement;"
        "let e = document.elementFromPoint(x, y);"
        "if (!e) return null;"
        "while (e.ownerSVGElement) e = e.ownerSVGElement;"
        "if (!media.test(e.tagName)) {"
        "  while (!root(e.parentElement) && (inline(e) || tiny(box(e)))) e = e.parentElement;"
        "  while (!root(e.parentElement)) {"
        "    const a = box(e), b = box(e.parentElement);"
        "    if (Math.abs(a.left - b.left) + Math.abs(a.top - b.top) + Math.abs(a.right - b.right) + Math.abs(a.bottom - b.bottom) > 8) break;"
        "    e = e.parentElement;"
        "  }"
        "}"
        "if (root(e)) return null;"
        "const r = box(e);"
        "if (tiny(r) || r.width * r.height > area * 0.85) return null;"
        "const left = Math.max(r.left, vv.offsetLeft), top = Math.max(r.top, vv.offsetTop);"
        "const right = Math.min(r.right, vv.offsetLeft + vv.width), bottom = Math.min(r.bottom, vv.offsetTop + vv.height);"
        "if (right - left < 4 || bottom - top < 4) return null;"
        "const radius = parseFloat(getComputedStyle(e).borderTopLeftRadius) || 0;"
        "return JSON.stringify({x: (left - vv.offsetLeft) / vv.width, y: (top - vv.offsetTop) / vv.height,"
        "  w: (right - left) / vv.width, h: (bottom - top) / vv.height, r: radius / vv.width});"
        "})()", fx, fy];
}

@implementation DPCapSession (Hover)

// One question in flight at a time; when it comes back the mouse may have moved, so ask again from where it is now.
- (void)askHoverAt:(NSPoint)point {
    self.lastPoint = point;
    NSSize size = self.bounds.size;
    if (self.hoverInFlight || size.width <= 0 || size.height <= 0) return;
    self.hoverInFlight = YES;
    self.hoverAskedFor = point;
    __weak DPCapSession *weakSelf = self;
    DPCapRunJavaScript(self.page, DPCapHoverScript(point.x / size.width, point.y / size.height), ^(id result) {
        DPCapSession *session = weakSelf;
        if (!session || session.ended) return;
        session.hoverInFlight = NO;
        NSDictionary *box = [result isKindOfClass:NSDictionary.class] ? result : nil;
        if ([box[@"x"] isKindOfClass:NSNumber.class] && [box[@"w"] isKindOfClass:NSNumber.class]) {
            NSRect hover = NSMakeRect([box[@"x"] doubleValue] * size.width, [box[@"y"] doubleValue] * size.height, [box[@"w"] doubleValue] * size.width,
                                      [box[@"h"] doubleValue] * size.height);
            session.hover = hover;
            session.hoverRadius = MIN([box[@"r"] doubleValue] * size.width, MIN(hover.size.width, hover.size.height) / 2);
        } else {
            session.hover = NSZeroRect;
            session.hoverRadius = 0;
        }
        [session redraw];
        if (!NSEqualPoints(session.lastPoint, session.hoverAskedFor) && !session.mouseDown && !session.overlay.frozen) [session askHoverAt:session.lastPoint];
    });
}

@end
