import SwiftUI

struct CatView: View {
    @State private var motion = CatMotion()
    @State private var isVikusya = false
    @State private var isActive = false
    @State private var heartJump: CGFloat? = nil
    @State private var meowEffect: MeowEffect? = nil
    @State private var lastFrameTime: TimeInterval = 0
    @State private var sprites: CatSprites?
    let theme: ScheduleTheme
    let onTap: () -> Void
    
    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                guard let sprites = sprites else { return }
                let density = geo.size.width / 375
                let sw = min(90 * density, size.width)
                let sh = isVikusya ? sw : sw * 24 / 36
                let limit = max(0, size.width - sw)
                let now = Date().timeIntervalSince1970 * 1000
                let elapsed = isActive && lastFrameTime > 0 ? min(now - lastFrameTime, 80) : 0
                lastFrameTime = isActive ? now : 0
                if isActive && heartJump == nil { motion.advance(elapsed: elapsed, limit: limit, speed: 42 * density) }
                drawCat(in: ctx, size: size, sprites: sprites, density: density, limit: limit)
                if let eff = meowEffect { drawMeowEffect(in: ctx, effect: eff, sprites: sprites, density: density) }
            }
            .frame(height: isVikusya ? 96 : 64)
            .contentShape(Rectangle())
            .onTapGesture { playMeow() }
            .onAppear { loadSprites(); isActive = true }
            .onDisappear { isActive = false }
            .onChange(of: theme) { isVikusya = $0 == .vikusya }
        }
        .frame(height: isVikusya ? 96 : 64)
    }
    
    private func loadSprites() {
        sprites = CatSprites(idle: load("cat_idle"), walk: load("cat_walk"), meow: load("cat_meow"), laying: load("cat_laying"), meowVfx: load("cat_meow_vfx"), sleepTwo: load("cat_sleep_two"), lickingOne: load("cat_licking_one"), lickingTwo: load("cat_licking_two"), stretch: load("cat_stretch"), vikusyaSheet: load("cat_vikusya"))
    }
    private func load(_ name: String) -> CGImage? { guard let url = Bundle.main.url(forResource: name, withExtension: "png"), let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }; return img }
    
    private func playMeow() { guard isActive, heartJump == nil, motion.startMeow() else { return }; meowEffect = MeowEffect(startTime: Date().timeIntervalSince1970 * 1000) }
    
    private func drawCat(in ctx: GraphicsContext, size: CGSize, sprites: CatSprites, density: CGFloat, limit: CGFloat) {
        let playing = heartJump != nil
        let speaking = playing ? nil : motion.meowAge
        let state = motion.state
        let stateAge = motion.stateAge
        let (sheet, frames, frame): (CGImage, Int, Int) = {
            if playing { return (sprites.walk, sprites.walk.width / 36, 2) }
            else if let sp = speaking, state == .idle { let f = sprites.meow.width / 36; return (sprites.meow, f, Int(sp / 220) % f) }
            else { switch state { case .idle: let f = sprites.idle.width / 36; return (sprites.idle, f, Int((stateAge/180) % Double(f))) ; case .walk: let f = sprites.walk.width / 36; return (sprites.walk, f, Int((stateAge/105) % Double(f))) ; case .lay, .rise: let f = sprites.laying.width / 36; return (sprites.laying, f, Int((stateAge/140) % Double(f))) ; case .sleep: let ld = Double(sprites.laying.width/36)*140; if stateAge < ld { let f = sprites.laying.width/36; return (sprites.laying, f, Int((stateAge/140) % Double(f))) }; let f = sprites.sleepTwo.width/36; return (sprites.sleepTwo, f, Int((stateAge/180) % Double(f))) ; case .lickOne: let f = sprites.lickingOne.width/36; return (sprites.lickingOne, f, Int((stateAge/240) % Double(f))) ; case .lickTwo: let f = sprites.lickingTwo.width/36; return (sprites.lickingTwo, f, Int((stateAge/240) % Double(f))) ; case .stretch: let f = sprites.stretch.width/36; return (sprites.stretch, f, Int((stateAge/140) % Double(f))) } }
        }()
        let srcRect = CGRect(x: frame*36, y: 0, width: 36, height: 24)
        let top = max(0, size.height - (isVikusya ? sw : sw*24/36)) - jumpHeight()
        let left = motion.position.clamped(to: limit*0.25...limit*0.75)
        let tgtRect = CGRect(x: left, y: top, width: isVikusya ? sw : sw, height: isVikusya ? sw : sw*24/36)
        var c = ctx
        if motion.direction < 0 { c.translateBy(x: tgtRect.midX, y: tgtRect.midY); c.scaleBy(x: -1, y: 1); c.translateBy(x: -tgtRect.midX, y: -tgtRect.midY) }
        c.draw(sheet, in: tgtRect, sourceRect: srcRect)
    }
    
    private func drawMeowEffect(in ctx: GraphicsContext, effect: MeowEffect, sprites: CatSprites, density: CGFloat) {
        let age = Date().timeIntervalSince1970*1000 - effect.startTime
        let fc = sprites.meowVfx.width/16
        let ft = age - 140
        guard ft >= 0 && ft < Double(fc)*260 else { return }
        let fr = Int(ft/260)
        let src = CGRect(x: fr*16, y: 0, width: 16, height: 16)
        let tgt = CGRect(x: 100, y: 100, width: 16*density, height: 16*density)
        ctx.draw(sprites.meowVfx, in: tgt, sourceRect: src)
    }
    private func jumpHeight() -> CGFloat { guard let hj = heartJump else { return 0 }; return sin(hj.clamped(to: 0...1) * .pi) * 28 }
}

struct CatSprites { let idle, walk, meow, laying, meowVfx, sleepTwo, lickingOne, lickingTwo, stretch, vikusyaSheet: CGImage }
struct MeowEffect { let startTime: TimeInterval }
enum CatState { case idle, walk, lay, rise, sleep, lickOne, lickTwo, stretch }
struct CatMotion { var state: CatState = .idle; var stateAge: TimeInterval = 0; var position: CGFloat = 0; var direction: CGFloat = 1; var meowAge: TimeInterval? = nil; mutating func advance(elapsed: TimeInterval, limit: CGFloat, speed: CGFloat) { stateAge += elapsed; switch state { case .idle: if Double.random(in: 0...1) < 0.001*elapsed { state = .walk; stateAge = 0; direction = Bool.random() ? 1 : -1 } else if Double.random(in: 0...1) < 0.0005*elapsed { state = .lay; stateAge = 0 } ; case .walk: position += direction*speed*elapsed/1000; if position <= limit*0.25 || position >= limit*0.75 { direction *= -1; position = position.clamped(to: limit*0.25...limit*0.75) }; if Double.random(in: 0...1) < 0.002*elapsed { state = .idle; stateAge = 0 } ; case .lay: if stateAge > 2000 { state = .sleep; stateAge = 0 } ; case .sleep: if Double.random(in: 0...1) < 0.0002*elapsed { state = .rise; stateAge = 0 } ; case .rise: if stateAge > 1000 { state = .idle; stateAge = 0 } ; case .lickOne, .lickTwo, .stretch: if stateAge > 3000 { state = .idle; stateAge = 0 } } } mutating func startMeow() -> Bool { if meowAge != nil { return false }; meowAge = 0; return true } mutating func stopMeow() { meowAge = nil } mutating func sleepFor(_ d: TimeInterval) { state = .sleep; stateAge = 0 } }
extension Comparable { func clamped(to r: ClosedRange<Self>) -> Self { min(max(self, r.lowerBound), r.upperBound) } }
