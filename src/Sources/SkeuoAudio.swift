import Foundation
import AVFoundation
import AudioToolbox
import SwiftUI

public class SkeuoSoundEngine: ObservableObject {
    public static let shared = SkeuoSoundEngine()
    
    @AppStorage("hapticSoundEnabled") public var isSoundEnabled: Bool = true
    
    private var downPlayers: [AVAudioPlayer] = []
    private var upPlayers: [AVAudioPlayer] = []
    private var thockPlayers: [AVAudioPlayer] = []
    
    private var downIndex: Int = 0
    private var upIndex: Int = 0
    private var thockIndex: Int = 0
    private let poolSize = 6
    
    private init() {
        setupAudioPlayers()
    }
    
    private func setupAudioPlayers() {
        let bundle = Bundle.main
        
        // Find audio files in bundle or app resources
        let downURL = bundle.url(forResource: "switch_blue_down", withExtension: "wav")
            ?? URL(fileURLWithPath: "src/Resources/switch_blue_down.wav")
        let upURL = bundle.url(forResource: "switch_blue_up", withExtension: "wav")
            ?? URL(fileURLWithPath: "src/Resources/switch_blue_up.wav")
        let thockURL = bundle.url(forResource: "switch_thock_down", withExtension: "wav")
            ?? URL(fileURLWithPath: "src/Resources/switch_thock_down.wav")
        
        downPlayers = createPlayerPool(url: downURL, count: poolSize, volume: 0.85)
        upPlayers = createPlayerPool(url: upURL, count: poolSize, volume: 0.65)
        thockPlayers = createPlayerPool(url: thockURL, count: 4, volume: 0.90)
    }
    
    private func createPlayerPool(url: URL, count: Int, volume: Float) -> [AVAudioPlayer] {
        var pool: [AVAudioPlayer] = []
        for _ in 0..<count {
            if let player = try? AVAudioPlayer(contentsOf: url) {
                player.volume = volume
                player.prepareToPlay()
                pool.append(player)
            }
        }
        return pool
    }
    
    /// Play crisp mechanical key switch actuation click (authentic Blue switch downstroke)
    public func playKeyClick() {
        guard isSoundEnabled else { return }
        if !downPlayers.isEmpty {
            let player = downPlayers[downIndex]
            downIndex = (downIndex + 1) % downPlayers.count
            player.currentTime = 0
            player.play()
        } else {
            AudioServicesPlaySystemSound(1104)
        }
    }
    
    /// Play mechanical key switch release click (tactile return leaf snap)
    public func playKeyUp() {
        guard isSoundEnabled else { return }
        if !upPlayers.isEmpty {
            let player = upPlayers[upIndex]
            upIndex = (upIndex + 1) % upPlayers.count
            player.currentTime = 0
            player.play()
        }
    }
    
    /// Play tactile toggle / rocker switch thock
    public func playSwitchThock() {
        guard isSoundEnabled else { return }
        if !thockPlayers.isEmpty {
            let player = thockPlayers[thockIndex]
            thockIndex = (thockIndex + 1) % thockPlayers.count
            player.currentTime = 0
            player.play()
        } else {
            AudioServicesPlaySystemSound(1057)
        }
    }
    
    /// Play firmware flash / profile sync completion confirmation
    public func playSuccessChime() {
        guard isSoundEnabled else { return }
        AudioServicesPlaySystemSound(1054)
    }
}
