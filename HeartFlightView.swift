import SwiftUI

struct HeartFlightView: View {
    @State private var particles: [HeartParticle] = []
    @State private var heartImg: CGImage?
    @State private var catPos: CGPoint = .zero
    @State private var catSize: CGSize = .zero
    @State private var viewSize: CGSize = .zero
    
    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { tl in
                Canvas { ctx, sz in
                    guard let img = heartImg else { return }
                    viewSize = sz
                    let now = tl.date.timeIntervalSince1970 * 1000
                    var active: [HeartParticle] = []
                    for p in particles {
                        let age = now - p.startTime
                        if age < 0 || age >= p.duration { continue }
                        let frac = age / p.duration
                        let arc = sin(frac * .pi)
                        let (x, y): (CGFloat, CGFloat)
                        if p.aimed {
                            let hx = catPos.x + catSize.width/2
                            let hy = catPos.y - 19*density - 32*density*arc
                            x = p.startX + (hx - p.startX)*frac + p.dx*arc
                            y = p.startY + (hy - p.startY)*frac - 32*density*arc
                        } else {
                            x = p.startX + p.dx*frac*(0.3+0.7*frac)
                            y = p.startY + p.dy*frac*(1.25-0.25*frac)
                        }
                        let ps = p.size * (1 - 0.15*frac)
                        let alpha = p.aimed && frac > 0.72 ? (1-frac)/0.28 : 1
                        let rect = CGRect(x: x-ps/2, y: y-ps/2, width: ps, height: ps)
                        var c = ctx; c.translateBy(x: rect.midX, y: rect.midY); c.rotate(by: .radians(p.rotation*frac)); c.translateBy(x: -rect.midX, y: -rect.midY); c.opacity = alpha; c.draw(img, in: rect)
                        active.append(p)
                    }
                    particles = active
                }
            }
        }
        .onAppear { if let url = Bundle.main.url(forResource: "theme_heart_flight", withExtension: "png"), let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) { heartImg = img } }
        .allowsHitTesting(false)
    }
    private var density: CGFloat { viewSize.width / 375 }
    func launch(from pawPos: CGPoint, pawSize: CGSize, catPos: CGPoint, catSize: CGSize, in viewSize: CGSize) {
        self.catPos = catPos; self.catSize = catSize; self.viewSize = viewSize
        let d = viewSize.width/375
        let x = pawPos.x + pawSize.width/2, y = pawPos.y + pawSize.height/2
        let now = Date().timeIntervalSince1970*1000
        while particles.count + 14 > 140 { particles.removeFirst() }
        for i in 0..<14 {
            let aimed = i < 3; let side = i%2==0 ? -1.0 : 1.0
            let dx: CGFloat = aimed ? side*(18+CGFloat.random(in: 0...48))*d : (i<11 ? (side<0 ? -viewSize.width*(0.12+CGFloat.random(in: 0...0.5)) : viewSize.width+viewSize.width*(0.12+CGFloat.random(in: 0...0.5))) - x : viewSize.width*CGFloat.random(in: 0...1)-x)
            let sz = (13+CGFloat.random(in: 0...15))*d
            let dy = aimed ? 0 : -y - sz*2 - viewSize.height*(0.08+CGFloat.random(in: 0...0.25))
            particles.append(HeartParticle(startTime: now+TimeInterval.random(in: 0...130), duration: TimeInterval.random(in: aimed ? 1250...1650 : 1500...2400), startX: x, startY: y, dx: dx, dy: dy, size: sz, rotation: side*(15+CGFloat.random(in: 0...45))*.pi/180, aimed: aimed))
        }
    }
}
struct HeartParticle { let startTime, duration, startX, startY, dx, dy, size, rotation: TimeInterval; let aimed: Bool }
